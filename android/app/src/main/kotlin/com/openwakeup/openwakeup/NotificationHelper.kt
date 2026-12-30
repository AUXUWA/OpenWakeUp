package com.openwakeup.openwakeup

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import java.util.Calendar

object NotificationHelper {
    const val CHANNEL_REMINDER = "openwakeup_class_reminder"
    const val CHANNEL_BRIEF = "openwakeup_daily_brief"
    const val CHANNEL_ONGOING = "openwakeup_ongoing_status"

    const val EXTRA_OPEN_TAB = "extra_open_tab"
    const val EXTRA_COURSE_ID = "extra_course_id"

    private const val ONGOING_NOTIFICATION_ID = 9001
    private const val DAILY_BRIEF_NOTIFICATION_ID = 9002
    private const val TEST_NOTIFICATION_ID = 9003

    fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val reminderChannel = NotificationChannel(
            CHANNEL_REMINDER,
            "课前提醒",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "上课前准时推送课程名称、教室与上课时间"
            enableVibration(true)
        }

        val briefChannel = NotificationChannel(
            CHANNEL_BRIEF,
            "每日课程简报",
            NotificationManager.IMPORTANCE_DEFAULT
        ).apply {
            description = "每天早/晚汇总今日或明日课程数量与首节教室"
        }

        val ongoingChannel = NotificationChannel(
            CHANNEL_ONGOING,
            "常驻通知栏课表",
            NotificationManager.IMPORTANCE_LOW
        ).apply {
            description = "在系统通知栏常驻显示当前或下一节课程"
            setShowBadge(false)
        }

        nm.createNotificationChannel(reminderChannel)
        nm.createNotificationChannel(briefChannel)
        nm.createNotificationChannel(ongoingChannel)
    }

    fun hasNotificationPermission(context: Context): Boolean {
        val enabled = NotificationManagerCompat.from(context).areNotificationsEnabled()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.POST_NOTIFICATIONS
            ) == PackageManager.PERMISSION_GRANTED
            return granted && enabled
        }
        return enabled
    }

    fun isReminderChannelEnabled(context: Context): Boolean {
        if (!hasNotificationPermission(context)) return false
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return true
        ensureChannels(context)
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val channel = nm.getNotificationChannel(CHANNEL_REMINDER) ?: return true
        return channel.importance != NotificationManager.IMPORTANCE_NONE
    }

    fun launchAppPendingIntent(
        context: Context,
        requestCode: Int,
        openTab: Int = 1,
        courseId: Int = -1
    ): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra(EXTRA_OPEN_TAB, openTab)
            if (courseId > 0) {
                putExtra(EXTRA_COURSE_ID, courseId)
            }
        }
        return PendingIntent.getActivity(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    fun showClassReminder(
        context: Context,
        notificationId: Int,
        title: String,
        body: String,
        courseId: Int = -1
    ) {
        if (!hasNotificationPermission(context)) return
        ensureChannels(context)
        val notification = NotificationCompat.Builder(context, CHANNEL_REMINDER)
            .setSmallIcon(R.drawable.ic_stat_openwakeup)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setDefaults(NotificationCompat.DEFAULT_ALL)
            .setWhen(System.currentTimeMillis())
            .setShowWhen(true)
            .setAutoCancel(true)
            .setContentIntent(
                launchAppPendingIntent(
                    context = context,
                    requestCode = notificationId,
                    openTab = 1,
                    courseId = courseId
                )
            )
            .build()
        NotificationManagerCompat.from(context).notify(notificationId, notification)
    }

    fun showDailyBrief(context: Context) {
        if (!hasNotificationPermission(context)) return
        val timetable = ScheduleStoreNative.loadTimetable(context) ?: return
        val reminder = ScheduleStoreNative.loadReminderSettings(context)
        ensureChannels(context)

        val now = Calendar.getInstance()
        val isEvening = reminder.dailyBriefMode == "evening" ||
            (reminder.dailyBriefMode.isBlank() && reminder.dailyBriefHour >= 18)
        val targetDate = (now.clone() as Calendar).apply {
            if (isEvening) add(Calendar.DAY_OF_YEAR, 1)
        }

        // Skip sending daily briefs during holiday / outside active term unless overridden.
        val override = timetable.dateOverrides[ScheduleStoreNative.formatDateStr(targetDate)]
        val termStatus = ScheduleStoreNative.calcTermStatus(
            timetable.startDate,
            timetable.maxWeek,
            targetDate
        )
        if (override == null &&
            (termStatus.phase == NativeTermPhase.BEFORE_TERM ||
                termStatus.phase == NativeTermPhase.AFTER_TERM)
        ) {
            return
        }

        val list = ScheduleStoreNative.coursesForDate(timetable, targetDate)
        val dayPrefix = if (isEvening) "明天" else "今天"
        val title = if (list.isEmpty()) {
            "$dayPrefix 无课程安排"
        } else {
            "$dayPrefix 共有 ${list.size} 节课"
        }
        val body = if (list.isEmpty()) {
            "好好休息，或安排自主复习计划。"
        } else {
            val first = list.first()
            val roomStr = if (first.course.room.isNotBlank()) " · ${first.course.room}" else ""
            "首节 ${first.startTime}「${first.course.name}」$roomStr"
        }

        val notification = NotificationCompat.Builder(context, CHANNEL_BRIEF)
            .setSmallIcon(R.drawable.ic_stat_openwakeup)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .setContentIntent(
                launchAppPendingIntent(
                    context = context,
                    requestCode = DAILY_BRIEF_NOTIFICATION_ID,
                    openTab = 1
                )
            )
            .build()
        NotificationManagerCompat.from(context).notify(DAILY_BRIEF_NOTIFICATION_ID, notification)
    }

    private fun millisAtMinuteOfDay(base: Calendar, minuteOfDay: Int): Long {
        return (base.clone() as Calendar).apply {
            set(Calendar.HOUR_OF_DAY, (minuteOfDay / 60).coerceIn(0, 23))
            set(Calendar.MINUTE, (minuteOfDay % 60).coerceIn(0, 59))
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis
    }

    fun updateOngoingNotification(context: Context) {
        val reminder = ScheduleStoreNative.loadReminderSettings(context)
        val nm = NotificationManagerCompat.from(context)
        if (!reminder.ongoingNotificationEnabled || !hasNotificationPermission(context)) {
            nm.cancel(ONGOING_NOTIFICATION_ID)
            return
        }
        val timetable = ScheduleStoreNative.loadTimetable(context)
        if (timetable == null) {
            nm.cancel(ONGOING_NOTIFICATION_ID)
            return
        }
        ensureChannels(context)

        val now = Calendar.getInstance()
        val nowMin = now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE)
        val todayList = ScheduleStoreNative.coursesForDate(timetable, now)
        val ongoing = todayList.firstOrNull { nowMin in it.startMin until it.endMin }
        val next = todayList.firstOrNull { nowMin < it.startMin }
        val termStatus = ScheduleStoreNative.calcTermStatus(
            timetable.startDate,
            timetable.maxWeek,
            now
        )
        val weekTag = when (termStatus.phase) {
            NativeTermPhase.IN_TERM -> "第${termStatus.week}周"
            NativeTermPhase.BEFORE_TERM -> "未开学"
            NativeTermPhase.AFTER_TERM -> "已结课"
            NativeTermPhase.UNSET -> timetable.termName
        }

        val builder = NotificationCompat.Builder(context, CHANNEL_ONGOING)
            .setSmallIcon(R.drawable.ic_stat_openwakeup)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setContentIntent(
                launchAppPendingIntent(
                    context = context,
                    requestCode = ONGOING_NOTIFICATION_ID,
                    openTab = 1,
                    courseId = ongoing?.course?.id ?: next?.course?.id ?: -1
                )
            )

        when {
            ongoing != null -> {
                val room = if (ongoing.course.room.isNotBlank()) " @${ongoing.course.room}" else ""
                val endMillis = millisAtMinuteOfDay(now, ongoing.endMin)
                builder
                    .setContentTitle("正在上课 · ${ongoing.course.name}")
                    .setContentText("${ongoing.startTime}–${ongoing.endTime}$room · $weekTag")
                    .setWhen(endMillis)
                    .setShowWhen(true)
                    .setUsesChronometer(true)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                    builder.setChronometerCountDown(true)
                }
            }
            next != null -> {
                val room = if (next.course.room.isNotBlank()) " @${next.course.room}" else ""
                builder
                    .setContentTitle("下节 · ${next.course.name}")
                    .setContentText("${next.startTime}–${next.endTime}$room · $weekTag")
                if (next.startMin - nowMin <= 120) {
                    val startMillis = millisAtMinuteOfDay(now, next.startMin)
                    builder
                        .setWhen(startMillis)
                        .setShowWhen(true)
                        .setUsesChronometer(true)
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                        builder.setChronometerCountDown(true)
                    }
                } else {
                    builder.setShowWhen(false)
                }
            }
            termStatus.phase == NativeTermPhase.BEFORE_TERM -> {
                builder
                    .setContentTitle("OpenWakeUp · 未开学")
                    .setContentText("距开学还有 ${termStatus.daysUntilStart} 天")
                    .setShowWhen(false)
            }
            termStatus.phase == NativeTermPhase.AFTER_TERM -> {
                builder
                    .setContentTitle("OpenWakeUp · ${timetable.termName}")
                    .setContentText("本学期已结束")
                    .setShowWhen(false)
            }
            else -> {
                builder
                    .setContentTitle("OpenWakeUp · $weekTag")
                    .setContentText("今日课程已全部结束")
                    .setShowWhen(false)
            }
        }

        nm.notify(ONGOING_NOTIFICATION_ID, builder.build())
    }

    fun sendTestNotification(context: Context, title: String, body: String): Boolean {
        if (!hasNotificationPermission(context)) return false
        showClassReminder(context, TEST_NOTIFICATION_ID, title, body)
        return true
    }
}
