package com.openwakeup.openwakeup

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import java.util.Calendar
import java.util.TreeMap

object ReminderScheduler {
    const val ACTION_CLASS_REMINDER = "com.openwakeup.ACTION_CLASS_REMINDER"
    const val ACTION_DAILY_BRIEF = "com.openwakeup.ACTION_DAILY_BRIEF"
    const val ACTION_MIDNIGHT_REFRESH = "com.openwakeup.ACTION_MIDNIGHT_REFRESH"
    const val ACTION_BOUNDARY_REFRESH = "com.openwakeup.ACTION_BOUNDARY_REFRESH"

    const val EXTRA_TITLE = "extra_title"
    const val EXTRA_BODY = "extra_body"
    const val EXTRA_NOTIF_ID = "extra_notif_id"
    const val EXTRA_COURSE_ID = "extra_course_id"

    private const val CLASS_ALARM_BASE = 10000
    private const val MAX_CLASS_ALARM_SLOTS = 24
    private const val ALARM_CLOCK_SHOW_REQ_CODE = 50000
    private const val DAILY_BRIEF_REQ_CODE = 50001
    private const val MIDNIGHT_REFRESH_REQ_CODE = 50002
    private const val BOUNDARY_REFRESH_REQ_CODE = 50003
    private const val TOMORROW_RETRY_REQ_CODE = 50004

    // Promote the very next class reminder within 24h to setAlarmClock so Doze & OEM
    // deep-sleep policies cannot defer or suppress it.
    private const val ALARM_CLOCK_HORIZON_MS = 24L * 60L * 60L * 1000L
    // Deliver if an alarm wakes up slightly early (up to 60s) or late before class starts (+60s).
    private const val EARLY_DELIVERY_TOLERANCE_MS = 60_000L
    private const val LATE_DELIVERY_GRACE_MS = 60_000L
    // Backup refresh 10 min after last-class end (safely past Android's 9-min Doze cooldown).
    private const val TOMORROW_RETRY_DELAY_MS = 10L * 60L * 1000L

    private data class PendingReminderEntry(
        val occ: NativeResolvedCourse,
        val triggerAtMillis: Long,
        val classStartMillis: Long,
        val dateKey: Int,
        val dedupKey: String
    )

    fun canScheduleExactAlarms(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        return am.canScheduleExactAlarms()
    }

    private fun scheduleExactOrFallback(
        am: AlarmManager,
        context: Context,
        triggerAtMillis: Long,
        pi: PendingIntent
    ) {
        if (canScheduleExactAlarms(context)) {
            try {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
                return
            } catch (_: SecurityException) {
                // Fall through to inexact idle-allowed alarm if OEM revokes permission mid-call.
            }
        }
        am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
    }

    private fun scheduleHighPriorityClassAlarm(
        am: AlarmManager,
        context: Context,
        triggerAtMillis: Long,
        pi: PendingIntent
    ) {
        if (canScheduleExactAlarms(context)) {
            val showIntent = PendingIntent.getActivity(
                context,
                ALARM_CLOCK_SHOW_REQ_CODE,
                Intent(context, MainActivity::class.java).apply {
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                },
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            try {
                am.setAlarmClock(AlarmManager.AlarmClockInfo(triggerAtMillis, showIntent), pi)
                return
            } catch (_: SecurityException) {
                // Fall through to exact/inexact alarm below.
            }
        }
        scheduleExactOrFallback(am, context, triggerAtMillis, pi)
    }

    private fun cancelBroadcastAlarm(
        am: AlarmManager,
        context: Context,
        requestCode: Int,
        action: String
    ) {
        val pi = PendingIntent.getBroadcast(
            context,
            requestCode,
            Intent(context, ReminderReceiver::class.java).apply { this.action = action },
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        )
        if (pi != null) {
            am.cancel(pi)
            pi.cancel()
        }
    }

    private fun formatReminderText(occ: NativeResolvedCourse): Pair<String, String> {
        val roomPart = if (occ.course.room.isNotBlank()) " · ${occ.course.room}" else ""
        val teacherPart = if (occ.course.teacher.isNotBlank()) " · ${occ.course.teacher}" else ""
        val title = "即将上课 · ${occ.course.name}"
        val body = "${occ.startTime}–${occ.endTime}$roomPart$teacherPart（第${occ.course.startNode}-${occ.course.endNode}节）"
        return title to body
    }

    private fun notificationIdFor(occ: NativeResolvedCourse): Int =
        20000 + ((occ.course.id * 31 + occ.startMin) and 0x0FFF)

    private fun hasTodayWidget(context: Context): Boolean {
        return try {
            val manager = AppWidgetManager.getInstance(context)
            manager.getAppWidgetIds(
                ComponentName(context, TodayScheduleWidgetProvider::class.java)
            ).isNotEmpty()
        } catch (_: Exception) {
            false
        }
    }

    /**
     * Checks for any class reminders that are due right now (within early tolerance
     * or delayed/missed before class starts) and delivers each at most once.
     * Supports simultaneous courses cleanly without Doze alarm collisions.
     */
    fun deliverDueClassReminders(context: Context): Int {
        val timetable = ScheduleStoreNative.loadTimetable(context) ?: return 0
        val reminder = ScheduleStoreNative.loadReminderSettings(context)
        if (!reminder.enabled) return 0
        if (!NotificationHelper.hasNotificationPermission(context)) return 0

        val nowCal = Calendar.getInstance()
        val nowMillis = nowCal.timeInMillis
        val tomorrowCal = (nowCal.clone() as Calendar).apply { add(Calendar.DAY_OF_YEAR, 1) }
        val keepDateKeys = setOf(
            ScheduleStoreNative.dateKey(nowCal),
            ScheduleStoreNative.dateKey(tomorrowCal)
        )

        var delivered = 0
        for (dayOffset in 0..1) {
            val dateCal = (nowCal.clone() as Calendar).apply {
                add(Calendar.DAY_OF_YEAR, dayOffset)
            }
            val dKey = ScheduleStoreNative.dateKey(dateCal)
            val list = ScheduleStoreNative.coursesForDate(timetable, dateCal)
            for (occ in list) {
                if (!occ.course.reminderEnabled) continue
                val classStartCal = (dateCal.clone() as Calendar).apply {
                    set(Calendar.HOUR_OF_DAY, occ.startMin / 60)
                    set(Calendar.MINUTE, occ.startMin % 60)
                    set(Calendar.SECOND, 0)
                    set(Calendar.MILLISECOND, 0)
                }
                val classStartMillis = classStartCal.timeInMillis
                val triggerMillis = classStartMillis - reminder.leadMinutes * 60_000L
                if (nowMillis < triggerMillis - EARLY_DELIVERY_TOLERANCE_MS) continue
                if (nowMillis >= classStartMillis + LATE_DELIVERY_GRACE_MS) continue

                val dedupKey = ScheduleStoreNative.reminderDedupKey(
                    dKey,
                    occ.course.id,
                    occ.startMin,
                    reminder.leadMinutes
                )
                if (ScheduleStoreNative.hasReminderBeenSent(context, dedupKey)) continue

                val (title, body) = formatReminderText(occ)
                NotificationHelper.showClassReminder(
                    context = context,
                    notificationId = notificationIdFor(occ),
                    title = title,
                    body = body,
                    courseId = occ.course.id
                )
                ScheduleStoreNative.markReminderSent(context, dedupKey, keepDateKeys)
                delivered++
            }
        }
        return delivered
    }

    fun rescheduleAll(context: Context): Int {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

        // 1. Cancel all bounded class alarm slots + any legacy saved IDs
        val idsToCancel = mutableSetOf<Int>()
        idsToCancel.addAll(ScheduleStoreNative.getScheduledAlarmIds(context))
        for (slot in 0 until MAX_CLASS_ALARM_SLOTS) {
            idsToCancel.add(CLASS_ALARM_BASE + slot)
        }
        for (oldId in idsToCancel) {
            cancelBroadcastAlarm(am, context, oldId, ACTION_CLASS_REMINDER)
        }

        cancelBroadcastAlarm(am, context, DAILY_BRIEF_REQ_CODE, ACTION_DAILY_BRIEF)
        cancelBroadcastAlarm(am, context, BOUNDARY_REFRESH_REQ_CODE, ACTION_BOUNDARY_REFRESH)
        cancelBroadcastAlarm(am, context, TOMORROW_RETRY_REQ_CODE, ACTION_BOUNDARY_REFRESH)
        cancelBroadcastAlarm(am, context, MIDNIGHT_REFRESH_REQ_CODE, ACTION_MIDNIGHT_REFRESH)

        val timetable = ScheduleStoreNative.loadTimetable(context)
        val reminder = ScheduleStoreNative.loadReminderSettings(context)
        val widgetCfg = ScheduleStoreNative.loadWidgetSettings(context)
        val scheduledSlotIds = mutableSetOf<Int>()
        var totalScheduledReminders = 0

        val nowCal = Calendar.getInstance()
        val nowMillis = nowCal.timeInMillis

        // 2. Schedule upcoming 14 days of class reminders, grouped by trigger timestamp
        if (timetable != null && reminder.enabled) {
            val sentKeys = ScheduleStoreNative.getSentReminderKeys(context)
            val grouped = TreeMap<Long, MutableList<PendingReminderEntry>>()

            for (dayOffset in 0 until 14) {
                val dateCal = (nowCal.clone() as Calendar).apply {
                    add(Calendar.DAY_OF_YEAR, dayOffset)
                }
                val dKey = ScheduleStoreNative.dateKey(dateCal)
                val list = ScheduleStoreNative.coursesForDate(timetable, dateCal)
                for (occ in list) {
                    if (!occ.course.reminderEnabled) continue
                    val dedupKey = ScheduleStoreNative.reminderDedupKey(
                        dKey,
                        occ.course.id,
                        occ.startMin,
                        reminder.leadMinutes
                    )
                    if (sentKeys.contains(dedupKey)) continue

                    val classStartCal = (dateCal.clone() as Calendar).apply {
                        set(Calendar.HOUR_OF_DAY, occ.startMin / 60)
                        set(Calendar.MINUTE, occ.startMin % 60)
                        set(Calendar.SECOND, 0)
                        set(Calendar.MILLISECOND, 0)
                    }
                    val classStartMillis = classStartCal.timeInMillis
                    val triggerAtMillis = classStartMillis - reminder.leadMinutes * 60_000L
                    if (triggerAtMillis <= nowMillis + 2_000L) continue

                    grouped.getOrPut(triggerAtMillis) { mutableListOf() }.add(
                        PendingReminderEntry(
                            occ = occ,
                            triggerAtMillis = triggerAtMillis,
                            classStartMillis = classStartMillis,
                            dateKey = dKey,
                            dedupKey = dedupKey
                        )
                    )
                }
            }

            var slotIdx = 0
            for ((triggerAtMillis, entries) in grouped) {
                if (slotIdx >= MAX_CLASS_ALARM_SLOTS) break
                val id = CLASS_ALARM_BASE + slotIdx
                val primary = entries.first()
                val (title, body) = formatReminderText(primary.occ)

                val intent = Intent(context, ReminderReceiver::class.java).apply {
                    action = ACTION_CLASS_REMINDER
                    putExtra(EXTRA_TITLE, title)
                    putExtra(EXTRA_BODY, body)
                    putExtra(EXTRA_NOTIF_ID, notificationIdFor(primary.occ))
                    putExtra(EXTRA_COURSE_ID, primary.occ.course.id)
                }
                val pi = PendingIntent.getBroadcast(
                    context,
                    id,
                    intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )

                // Promote the immediate next class reminder within 24h to setAlarmClock
                // to guarantee Doze-exempt, OEM-reliable delivery.
                if (slotIdx == 0 && (triggerAtMillis - nowMillis) <= ALARM_CLOCK_HORIZON_MS) {
                    scheduleHighPriorityClassAlarm(am, context, triggerAtMillis, pi)
                } else {
                    scheduleExactOrFallback(am, context, triggerAtMillis, pi)
                }

                scheduledSlotIds.add(id)
                totalScheduledReminders += entries.size
                slotIdx++
            }
        }

        // 3. Schedule daily morning/evening brief (fixed time or synced to first class)
        if (timetable != null && reminder.dailyBriefEnabled && reminder.dailyBriefMode != "off") {
            var targetMillis: Long? = null

            if (reminder.dailyBriefMode == "morning" && reminder.dailyBriefFollowFirst) {
                for (dayOffset in 0 until 14) {
                    val dateCal = (nowCal.clone() as Calendar).apply {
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
                // Find the next valid active-term day (up to 14 days) so vacation days
                // do not schedule pointless morning/evening briefs.
                for (dayOffset in 0 until 14) {
                    val briefCal = (nowCal.clone() as Calendar).apply {
                        add(Calendar.DAY_OF_YEAR, dayOffset)
                        set(Calendar.HOUR_OF_DAY, reminder.dailyBriefHour)
                        set(Calendar.MINUTE, reminder.dailyBriefMinute)
                        set(Calendar.SECOND, 0)
                        set(Calendar.MILLISECOND, 0)
                    }
                    if (briefCal.timeInMillis <= nowMillis + 5_000L) continue
                    val targetDay = (briefCal.clone() as Calendar).apply {
                        if (reminder.dailyBriefMode == "evening") add(Calendar.DAY_OF_YEAR, 1)
                    }
                    val override = timetable.dateOverrides[ScheduleStoreNative.formatDateStr(targetDay)]
                    val status = ScheduleStoreNative.calcTermStatus(
                        timetable.startDate,
                        timetable.maxWeek,
                        targetDay
                    )
                    if (override == null &&
                        (status.phase == NativeTermPhase.BEFORE_TERM ||
                            status.phase == NativeTermPhase.AFTER_TERM)
                    ) {
                        continue
                    }
                    targetMillis = briefCal.timeInMillis
                    break
                }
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
                scheduleExactOrFallback(am, context, targetMillis, briefPi)
            }
        }

        // 4. Schedule midnight refresh right after 00:00:15 so widgets flip cleanly
        val midnightCal = (nowCal.clone() as Calendar).apply {
            add(Calendar.DAY_OF_YEAR, 1)
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 15)
            set(Calendar.MILLISECOND, 0)
        }
        val midnightPi = PendingIntent.getBroadcast(
            context,
            MIDNIGHT_REFRESH_REQ_CODE,
            Intent(context, ReminderReceiver::class.java).apply { action = ACTION_MIDNIGHT_REFRESH },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        scheduleExactOrFallback(am, context, midnightCal.timeInMillis, midnightPi)

        // 5. Schedule next class start/end or empty-day 20:00 boundary refresh.
        // Uses `targetMin > nowMin` (exact logical complement of `nowMin >= targetMin`)
        // with +3s offset so early RTC wake-ups can never create a missed dead-zone.
        if (timetable != null) {
            val nowMin = nowCal.get(Calendar.HOUR_OF_DAY) * 60 + nowCal.get(Calendar.MINUTE)
            val todayCourses = ScheduleStoreNative.coursesForDate(timetable, nowCal)
            val candidateMins = sortedSetOf<Int>()
            for (occ in todayCourses) {
                candidateMins.add(occ.startMin)
                candidateMins.add(occ.endMin)
            }
            if (todayCourses.isEmpty() && widgetCfg.showTomorrowAfterFinish) {
                candidateMins.add(20 * 60)
            }

            val nextBoundaryMin = candidateMins.firstOrNull { it > nowMin && it < 24 * 60 }
            if (nextBoundaryMin != null) {
                val boundaryCal = (nowCal.clone() as Calendar).apply {
                    set(Calendar.HOUR_OF_DAY, nextBoundaryMin / 60)
                    set(Calendar.MINUTE, nextBoundaryMin % 60)
                    set(Calendar.SECOND, 3)
                    set(Calendar.MILLISECOND, 0)
                }
                val boundaryPi = PendingIntent.getBroadcast(
                    context,
                    BOUNDARY_REFRESH_REQ_CODE,
                    Intent(context, ReminderReceiver::class.java).apply {
                        action = ACTION_BOUNDARY_REFRESH
                    },
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                scheduleExactOrFallback(am, context, boundaryCal.timeInMillis, boundaryPi)

                // If this boundary triggers the switch to tomorrow's widget view, schedule
                // a Doze-safe backup refresh 10 min later (canceled automatically once the
                // primary boundary succeeds).
                val isTomorrowSwitchBoundary = widgetCfg.showTomorrowAfterFinish && (
                    (todayCourses.isNotEmpty() && nextBoundaryMin == todayCourses.maxOf { it.endMin }) ||
                        (todayCourses.isEmpty() && nextBoundaryMin == 20 * 60)
                    )
                if (isTomorrowSwitchBoundary && hasTodayWidget(context)) {
                    val retryAt = boundaryCal.timeInMillis + TOMORROW_RETRY_DELAY_MS
                    if (retryAt < midnightCal.timeInMillis - 60_000L) {
                        val retryPi = PendingIntent.getBroadcast(
                            context,
                            TOMORROW_RETRY_REQ_CODE,
                            Intent(context, ReminderReceiver::class.java).apply {
                                action = ACTION_BOUNDARY_REFRESH
                            },
                            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                        )
                        scheduleExactOrFallback(am, context, retryAt, retryPi)
                    }
                }
            }
        }

        ScheduleStoreNative.saveScheduledAlarmIds(
            context,
            scheduledSlotIds,
            reminderCount = totalScheduledReminders
        )
        NotificationHelper.updateOngoingNotification(context)
        return totalScheduledReminders
    }
}
