package com.openwakeup.openwakeup

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ReminderScheduler.ACTION_CLASS_REMINDER -> {
                val title = intent.getStringExtra(ReminderScheduler.EXTRA_TITLE) ?: "OpenWakeUp 课前提醒"
                val body = intent.getStringExtra(ReminderScheduler.EXTRA_BODY) ?: "即将开始上课"
                val notifId = intent.getIntExtra(ReminderScheduler.EXTRA_NOTIF_ID, 20001)
                NotificationHelper.showClassReminder(context, notifId, title, body)
                NotificationHelper.updateOngoingNotification(context)
                WidgetUpdater.refreshAll(context)
            }
            ReminderScheduler.ACTION_DAILY_BRIEF -> {
                NotificationHelper.showDailyBrief(context)
                ReminderScheduler.rescheduleAll(context)
                WidgetUpdater.refreshAll(context)
            }
            ReminderScheduler.ACTION_BOUNDARY_REFRESH,
            ReminderScheduler.ACTION_MIDNIGHT_REFRESH -> {
                ReminderScheduler.rescheduleAll(context)
                WidgetUpdater.refreshAll(context)
            }
        }
    }
}
