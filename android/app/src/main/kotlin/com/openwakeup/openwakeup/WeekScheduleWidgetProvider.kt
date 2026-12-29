package com.openwakeup.openwakeup

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews
import androidx.core.content.ContextCompat
import java.util.Calendar

class WeekScheduleWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        ReminderScheduler.deliverDueClassReminders(context)
        ReminderScheduler.rescheduleAll(context)
        updateWidgets(context, appWidgetManager, appWidgetIds)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == WidgetUpdater.ACTION_REFRESH_WIDGETS ||
            intent.action == WidgetUpdater.ACTION_WIDGET_PINNED
        ) {
            ReminderScheduler.deliverDueClassReminders(context)
            ReminderScheduler.rescheduleAll(context)
            WidgetUpdater.refreshAll(context)
        }
    }

    companion object {
        private val COL_IDS = intArrayOf(
            R.id.col_day_1, R.id.col_day_2, R.id.col_day_3, R.id.col_day_4,
            R.id.col_day_5, R.id.col_day_6, R.id.col_day_7
        )
        private val HDR_IDS = intArrayOf(
            R.id.hdr_day_1, R.id.hdr_day_2, R.id.hdr_day_3, R.id.hdr_day_4,
            R.id.hdr_day_5, R.id.hdr_day_6, R.id.hdr_day_7
        )
        private val BODY_IDS = intArrayOf(
            R.id.body_day_1, R.id.body_day_2, R.id.body_day_3, R.id.body_day_4,
            R.id.body_day_5, R.id.body_day_6, R.id.body_day_7
        )

        fun updateWidgets(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetIds: IntArray
        ) {
            val timetable = ScheduleStoreNative.loadTimetable(context)
            val widgetCfg = ScheduleStoreNative.loadWidgetSettings(context)
            val now = Calendar.getInstance()
            val todayDay = ScheduleStoreNative.isoWeekday(now)
            val week = if (timetable != null) {
                ScheduleStoreNative.calcCurrentWeek(timetable.startDate, timetable.maxWeek, now)
            } else 0
            val effectiveWeek = if (week > 0) week else 1
            val showWeekend = widgetCfg.weekWidgetShowWeekend || (timetable?.showWeekend == true)
            val alphaInt = (widgetCfg.glassAlpha * 255).toInt().coerceIn(85, 255)

            val accentText = ContextCompat.getColor(context, R.color.widget_on_accent)
            val normalHeader = ContextCompat.getColor(context, R.color.widget_text_secondary)

            for (appWidgetId in appWidgetIds) {
                val views = RemoteViews(context.packageName, R.layout.widget_week)
                views.setInt(R.id.week_widget_backdrop, "setImageAlpha", alphaInt)
                views.setTextViewText(R.id.week_term_title, timetable?.termName ?: "OpenWakeUp")
                views.setTextViewText(R.id.week_badge, if (week > 0) "第${week}周" else "本周")

                for (d in 1..7) {
                    val idx = d - 1
                    val visible = d <= 5 || showWeekend
                    views.setViewVisibility(COL_IDS[idx], if (visible) View.VISIBLE else View.GONE)
                    if (!visible) continue

                    val isToday = d == todayDay
                    views.setInt(
                        HDR_IDS[idx],
                        "setBackgroundResource",
                        if (isToday) R.drawable.widget_today_header_bg else 0
                    )
                    views.setTextColor(HDR_IDS[idx], if (isToday) accentText else normalHeader)

                    val dayCourses = timetable?.items
                        ?.filter { it.day == d && ScheduleStoreNative.isCourseActiveInWeek(it, effectiveWeek) }
                        ?.sortedBy { it.startNode }
                        ?: emptyList()

                    val summary = if (dayCourses.isEmpty()) {
                        "—"
                    } else {
                        dayCourses.take(5).joinToString("\n\n") { c ->
                            val shortName = if (c.name.length > 7) c.name.substring(0, 7) + "…" else c.name
                            val roomLine = if (widgetCfg.showRoom && c.room.isNotBlank()) "\n@${c.room}" else ""
                            "${c.startNode}-${c.endNode} $shortName$roomLine"
                        }
                    }
                    views.setTextViewText(BODY_IDS[idx], summary)
                }

                val launchIntent = Intent(context, MainActivity::class.java).apply {
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                }
                val launchPi = PendingIntent.getActivity(
                    context,
                    appWidgetId + 8000,
                    launchIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                views.setOnClickPendingIntent(R.id.week_widget_root, launchPi)

                val refreshIntent = Intent(context, WeekScheduleWidgetProvider::class.java).apply {
                    action = WidgetUpdater.ACTION_REFRESH_WIDGETS
                }
                val refreshPi = PendingIntent.getBroadcast(
                    context,
                    appWidgetId + 9000,
                    refreshIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                views.setOnClickPendingIntent(R.id.week_refresh_btn, refreshPi)

                appWidgetManager.updateAppWidget(appWidgetId, views)
            }
        }
    }
}
