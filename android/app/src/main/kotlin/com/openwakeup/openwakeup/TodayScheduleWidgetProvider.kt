package com.openwakeup.openwakeup

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.widget.RemoteViews
import java.util.Calendar

object WidgetUpdater {
    const val ACTION_REFRESH_WIDGETS = "com.openwakeup.ACTION_REFRESH_WIDGETS"
    const val ACTION_WIDGET_PINNED = "com.openwakeup.ACTION_WIDGET_PINNED"

    fun refreshAll(context: Context) {
        val manager = AppWidgetManager.getInstance(context)

        val todayIds = manager.getAppWidgetIds(
            ComponentName(context, TodayScheduleWidgetProvider::class.java)
        )
        if (todayIds.isNotEmpty()) {
            TodayScheduleWidgetProvider.updateWidgets(context, manager, todayIds)
            manager.notifyAppWidgetViewDataChanged(todayIds, R.id.widget_course_list)
        }

        val weekIds = manager.getAppWidgetIds(
            ComponentName(context, WeekScheduleWidgetProvider::class.java)
        )
        if (weekIds.isNotEmpty()) {
            WeekScheduleWidgetProvider.updateWidgets(context, manager, weekIds)
        }
    }
}

class TodayScheduleWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        updateWidgets(context, appWidgetManager, appWidgetIds)
        appWidgetManager.notifyAppWidgetViewDataChanged(appWidgetIds, R.id.widget_course_list)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == WidgetUpdater.ACTION_REFRESH_WIDGETS ||
            intent.action == WidgetUpdater.ACTION_WIDGET_PINNED
        ) {
            WidgetUpdater.refreshAll(context)
            NotificationHelper.updateOngoingNotification(context)
        }
    }

    companion object {
        fun resolveTargetDate(
            timetable: NativeTimetable?,
            widgetCfg: NativeWidgetSettings
        ): Pair<Calendar, Boolean> {
            val now = Calendar.getInstance()
            if (timetable == null) return now to false
            val todayCourses = ScheduleStoreNative.coursesForDate(timetable, now)
            val nowMin = now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE)
            val allFinished = todayCourses.isNotEmpty() && todayCourses.all { nowMin > it.endMin }
            if (widgetCfg.showTomorrowAfterFinish && (allFinished || (todayCourses.isEmpty() && nowMin >= 20 * 60))) {
                val tomorrow = (now.clone() as Calendar).apply { add(Calendar.DAY_OF_YEAR, 1) }
                return tomorrow to true
            }
            return now to false
        }

        fun updateWidgets(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetIds: IntArray
        ) {
            val timetable = ScheduleStoreNative.loadTimetable(context)
            val widgetCfg = ScheduleStoreNative.loadWidgetSettings(context)
            val (targetDate, showingTomorrow) = resolveTargetDate(timetable, widgetCfg)
            val month = targetDate.get(Calendar.MONTH) + 1
            val day = targetDate.get(Calendar.DAY_OF_MONTH)
            val isoDay = ScheduleStoreNative.isoWeekday(targetDate)
            val weekdayStr = ScheduleStoreNative.WEEKDAY_SHORT[(isoDay - 1).coerceIn(0, 6)]
            val week = if (timetable != null) {
                ScheduleStoreNative.calcCurrentWeek(timetable.startDate, timetable.maxWeek, targetDate)
            } else 0
            val courses = if (timetable != null) {
                ScheduleStoreNative.coursesForDate(timetable, targetDate)
            } else emptyList()

            val dateTitle = if (showingTomorrow) {
                "明日 · ${month}/${day} 周$weekdayStr"
            } else {
                "${month}/${day} 周$weekdayStr"
            }
            val weekBadge = if (week > 0) "第${week}周" else (timetable?.termName ?: "OpenWakeUp")
            val statusHint = if (courses.isEmpty()) "无课" else "${courses.size} 节"
            val alphaInt = (widgetCfg.glassAlpha * 255).toInt().coerceIn(85, 255)

            for (appWidgetId in appWidgetIds) {
                val views = RemoteViews(context.packageName, R.layout.widget_today)
                views.setInt(R.id.widget_backdrop, "setImageAlpha", alphaInt)
                views.setTextViewText(R.id.widget_date_title, dateTitle)
                views.setTextViewText(R.id.widget_week_badge, weekBadge)
                views.setTextViewText(R.id.widget_status_hint, statusHint)
                views.setTextViewText(
                    R.id.widget_empty_view,
                    if (showingTomorrow) "明天暂无课程安排" else "今日无课，放松休息吧"
                )

                val serviceIntent = Intent(context, TodayWidgetRemoteViewsService::class.java).apply {
                    putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
                    data = Uri.parse(toUri(Intent.URI_INTENT_SCHEME))
                }
                views.setRemoteAdapter(R.id.widget_course_list, serviceIntent)
                views.setEmptyView(R.id.widget_course_list, R.id.widget_empty_view)

                val launchIntent = Intent(context, MainActivity::class.java).apply {
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                }
                val launchPi = PendingIntent.getActivity(
                    context,
                    appWidgetId,
                    launchIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                views.setOnClickPendingIntent(R.id.widget_header, launchPi)
                views.setOnClickPendingIntent(R.id.widget_empty_view, launchPi)
                views.setPendingIntentTemplate(R.id.widget_course_list, launchPi)

                val refreshIntent = Intent(context, TodayScheduleWidgetProvider::class.java).apply {
                    action = WidgetUpdater.ACTION_REFRESH_WIDGETS
                }
                val refreshPi = PendingIntent.getBroadcast(
                    context,
                    appWidgetId + 7000,
                    refreshIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                views.setOnClickPendingIntent(R.id.widget_refresh_btn, refreshPi)

                appWidgetManager.updateAppWidget(appWidgetId, views)
            }
        }
    }
}
