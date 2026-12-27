package com.openwakeup.openwakeup

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import java.util.Calendar

object ReminderScheduler {
    const val ACTION_CLASS_REMINDER = "com.openwakeup.ACTION_CLASS_REMINDER"
    const val ACTION_DAILY_BRIEF = "com.openwakeup.ACTION_DAILY_BRIEF"
    const val ACTION_MIDNIGHT_REFRESH = "com.openwakeup.ACTION_MIDNIGHT_REFRESH"
    const val ACTION_BOUNDARY_REFRESH = "com.openwakeup.ACTION_BOUNDARY_REFRESH"

    const val EXTRA_TITLE = "extra_title"
    const val EXTRA_BODY = "extra_body"
    const val EXTRA_NOTIF_ID = "extra_notif_id"

    private const val DAILY_BRIEF_REQ_CODE = 50001
    private const val MIDNIGHT_REFRESH_REQ_CODE = 50002
    private const val BOUNDARY_REFRESH_REQ_CODE = 50003
    private const val MAX_CLASS_ALARMS = 64

    fun canScheduleExactAlarms(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        return am.canScheduleExactAlarms()
    }

    private fun scheduleAlarm(
        am: AlarmManager,
        context: Context,
        triggerAtMillis: Long,
        pi: PendingIntent
    ) {
        if (canScheduleExactAlarms(context)) {
            am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
        } else {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
        }
    }

    fun rescheduleAll(context: Context): Int {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

        // 1. Cancel previously scheduled class alarms
        for (oldId in ScheduleStoreNative.getScheduledAlarmIds(context)) {
            val intent = Intent(context, ReminderReceiver::class.java).apply {
                action = ACTION_CLASS_REMINDER
            }
            val pi = PendingIntent.getBroadcast(
                context,
                oldId,
                intent,
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
            )
            if (pi != null) {
                am.cancel(pi)
                pi.cancel()
            }
        }

        // Cancel daily brief
        val oldBriefPi = PendingIntent.getBroadcast(
            context,
            DAILY_BRIEF_REQ_CODE,
            Intent(context, ReminderReceiver::class.java).apply { action = ACTION_DAILY_BRIEF },
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        )
        if (oldBriefPi != null) {
            am.cancel(oldBriefPi)
            oldBriefPi.cancel()
        }

        // Cancel previous boundary refresh
        val oldBoundaryPi = PendingIntent.getBroadcast(
            context,
            BOUNDARY_REFRESH_REQ_CODE,
            Intent(context, ReminderReceiver::class.java).apply {
                action = ACTION_BOUNDARY_REFRESH
            },
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        )
        if (oldBoundaryPi != null) {
            am.cancel(oldBoundaryPi)
            oldBoundaryPi.cancel()
        }

        val timetable = ScheduleStoreNative.loadTimetable(context)
        val reminder = ScheduleStoreNative.loadReminderSettings(context)
        val scheduledIds = mutableSetOf<Int>()

        // 2. Schedule upcoming 14 days of class reminders
        if (timetable != null && reminder.enabled) {
            val nowMillis = System.currentTimeMillis()
            val baseCal = Calendar.getInstance()
            var reqCode = 10000

            outer@ for (dayOffset in 0 until 14) {
                val dateCal = (baseCal.clone() as Calendar).apply {
                    add(Calendar.DAY_OF_YEAR, dayOffset)
                }
                val list = ScheduleStoreNative.coursesForDate(timetable, dateCal)
                for (occ in list) {
                    if (!occ.course.reminderEnabled) continue
                    val triggerCal = (dateCal.clone() as Calendar).apply {
                        set(Calendar.HOUR_OF_DAY, occ.startMin / 60)
                        set(Calendar.MINUTE, occ.startMin % 60)
                        set(Calendar.SECOND, 0)
                        set(Calendar.MILLISECOND, 0)
                        add(Calendar.MINUTE, -reminder.leadMinutes)
                    }
                    if (triggerCal.timeInMillis <= nowMillis + 5_000L) continue

                    val id = reqCode++
                    val roomPart = if (occ.course.room.isNotBlank()) " · ${occ.course.room}" else ""
                    val teacherPart = if (occ.course.teacher.isNotBlank()) " · ${occ.course.teacher}" else ""
                    val title = "即将上课 · ${occ.course.name}"
                    val body = "${occ.startTime}–${occ.endTime}$roomPart$teacherPart（第${occ.course.startNode}-${occ.course.endNode}节）"

                    val intent = Intent(context, ReminderReceiver::class.java).apply {
                        action = ACTION_CLASS_REMINDER
                        putExtra(EXTRA_TITLE, title)
                        putExtra(EXTRA_BODY, body)
                        putExtra(EXTRA_NOTIF_ID, id)
                    }
                    val pi = PendingIntent.getBroadcast(
                        context,
                        id,
                        intent,
                        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                    )
                    scheduleAlarm(am, context, triggerCal.timeInMillis, pi)
                    scheduledIds.add(id)
                    if (scheduledIds.size >= MAX_CLASS_ALARMS) break@outer
                }
            }
        }

        // 3. Schedule daily morning/evening brief (fixed time or synced to first class)
        if (timetable != null && reminder.dailyBriefEnabled && reminder.dailyBriefMode != "off") {
            val nowMillis = System.currentTimeMillis()
            var targetMillis: Long? = null

            if (reminder.dailyBriefMode == "morning" && reminder.dailyBriefFollowFirst) {
                val baseCal = Calendar.getInstance()
                for (dayOffset in 0 until 14) {
                    val dateCal = (baseCal.clone() as Calendar).apply {
                        add(Calendar.DAY_OF_YEAR, dayOffset)
                    }
                    val courses = ScheduleStoreNative.coursesForDate(timetable, dateCal)
                    val first = courses.firstOrNull() ?: continue
                    val triggerCal = (dateCal.clone() as Calendar).apply {
                        set(Calendar.HOUR_OF_DAY, first.startMin / 60)
                        set(Calendar.MINUTE, first.startMin % 60)
                        set(Calendar.SECOND, 0)
                        set(Calendar.MILLISECOND, 0)
                        add(Calendar.MINUTE, -reminder.dailyBriefBeforeFirstMinutes)
                    }
                    if (triggerCal.timeInMillis > nowMillis + 5_000L) {
                        targetMillis = triggerCal.timeInMillis
                        break
                    }
                }
            } else {
                val briefCal = Calendar.getInstance().apply {
                    set(Calendar.HOUR_OF_DAY, reminder.dailyBriefHour)
                    set(Calendar.MINUTE, reminder.dailyBriefMinute)
                    set(Calendar.SECOND, 0)
                    set(Calendar.MILLISECOND, 0)
                    if (timeInMillis <= nowMillis + 5_000L) {
                        add(Calendar.DAY_OF_YEAR, 1)
                    }
                }
                targetMillis = briefCal.timeInMillis
            }

            if (targetMillis != null) {
                val briefPi = PendingIntent.getBroadcast(
                    context,
                    DAILY_BRIEF_REQ_CODE,
                    Intent(context, ReminderReceiver::class.java).apply {
                        action = ACTION_DAILY_BRIEF
                    },
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                scheduleAlarm(am, context, targetMillis, briefPi)
            }
        }

        // 4. Schedule next class start/end boundary refresh so ongoing bar & widgets stay live
        if (timetable != null) {
            val nowCal = Calendar.getInstance()
            val nowMillis = nowCal.timeInMillis
            val todayCourses = ScheduleStoreNative.coursesForDate(timetable, nowCal)
            var nextBoundaryMillis: Long? = null
            for (occ in todayCourses) {
                for (targetMin in listOf(occ.startMin, occ.endMin + 1)) {
                    val cal = (nowCal.clone() as Calendar).apply {
                        set(Calendar.HOUR_OF_DAY, targetMin / 60)
                        set(Calendar.MINUTE, targetMin % 60)
                        set(Calendar.SECOND, 0)
                        set(Calendar.MILLISECOND, 0)
                    }
                    if (cal.timeInMillis > nowMillis + 5_000L) {
                        if (nextBoundaryMillis == null || cal.timeInMillis < nextBoundaryMillis) {
                            nextBoundaryMillis = cal.timeInMillis
                        }
                    }
                }
            }
            if (nextBoundaryMillis != null) {
                val boundaryPi = PendingIntent.getBroadcast(
                    context,
                    BOUNDARY_REFRESH_REQ_CODE,
                    Intent(context, ReminderReceiver::class.java).apply {
                        action = ACTION_BOUNDARY_REFRESH
                    },
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                scheduleAlarm(am, context, nextBoundaryMillis, boundaryPi)
            }
        }

        // 5. Schedule midnight refresh so home screen widgets flip cleanly at 00:01
        val midnightCal = Calendar.getInstance().apply {
            add(Calendar.DAY_OF_YEAR, 1)
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 1)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val midnightPi = PendingIntent.getBroadcast(
            context,
            MIDNIGHT_REFRESH_REQ_CODE,
            Intent(context, ReminderReceiver::class.java).apply { action = ACTION_MIDNIGHT_REFRESH },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        scheduleAlarm(am, context, midnightCal.timeInMillis, midnightPi)

        ScheduleStoreNative.saveScheduledAlarmIds(context, scheduledIds)
        NotificationHelper.updateOngoingNotification(context)
        return scheduledIds.size
    }
}
