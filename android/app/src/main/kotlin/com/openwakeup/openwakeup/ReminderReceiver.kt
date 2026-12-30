package com.openwakeup.openwakeup

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.PowerManager

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
        val wakeLock = try {
            pm?.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "openwakeup:reminder_receiver")?.apply {
                setReferenceCounted(false)
                acquire(10_000L)
            }
        } catch (_: Exception) {
            null
        }

        try {
            when (intent.action) {
                ReminderScheduler.ACTION_CLASS_REMINDER -> {
                    val delivered = ReminderScheduler.deliverDueClassReminders(context)
                    if (delivered == 0) {
                        // Fallback if fired right on an edge where dynamic lookup found nothing
                        // but valid explicit extras were attached and timetable is unavailable.
                        val timetable = ScheduleStoreNative.loadTimetable(context)
                        if (timetable == null) {
                            val title = intent.getStringExtra(ReminderScheduler.EXTRA_TITLE)
                                ?: "OpenWakeUp 课前提醒"
                            val body = intent.getStringExtra(ReminderScheduler.EXTRA_BODY)
                                ?: "即将开始上课"
                            val notifId = intent.getIntExtra(ReminderScheduler.EXTRA_NOTIF_ID, 20001)
                            val courseId = intent.getIntExtra(ReminderScheduler.EXTRA_COURSE_ID, -1)
                            NotificationHelper.showClassReminder(context, notifId, title, body, courseId)
                        }
                    }
                    // Always re-chain next reminder (promote to setAlarmClock) & heal boundary alarms.
                    ReminderScheduler.rescheduleAll(context)
                    WidgetUpdater.refreshAll(context)
                }
                ReminderScheduler.ACTION_DAILY_BRIEF -> {
                    NotificationHelper.showDailyBrief(context)
                    ReminderScheduler.deliverDueClassReminders(context)
                    ReminderScheduler.rescheduleAll(context)
                    WidgetUpdater.refreshAll(context)
                }
                ReminderScheduler.ACTION_BOUNDARY_REFRESH,
                ReminderScheduler.ACTION_MIDNIGHT_REFRESH -> {
                    ReminderScheduler.deliverDueClassReminders(context)
                    ReminderScheduler.rescheduleAll(context)
                    WidgetUpdater.refreshAll(context)
                }
            }
        } finally {
            try {
                if (wakeLock?.isHeld == true) wakeLock.release()
            } catch (_: Exception) {}
        }
    }
}
