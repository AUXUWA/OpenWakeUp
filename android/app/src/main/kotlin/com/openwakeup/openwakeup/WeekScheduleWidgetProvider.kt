package com.openwakeup.openwakeup

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.content.res.ColorStateList
import android.graphics.Typeface
import android.os.Build
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.style.ForegroundColorSpan
import android.text.style.RelativeSizeSpan
import android.text.style.StyleSpan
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

        private fun buildDaySummary(
            courses: List<NativeCourse>,
            showRoom: Boolean,
            primaryColor: Int,
            secondaryColor: Int
        ): CharSequence {
            if (courses.isEmpty()) return "—"
            val sb = SpannableStringBuilder()
            val visible = courses.take(5)
            for ((idx, c) in visible.withIndex()) {
                if (idx > 0) sb.append("\n\n")
                val dotStart = sb.length
                sb.append("● ")
                sb.setSpan(
                    ForegroundColorSpan(ScheduleStoreNative.colorForCourse(c.colorIdx)),
                    dotStart,
                    dotStart + 1,
                    Spanned.SPAN_EXCLUSIVE_EXCLUSIVE
                )
                val nodeStart = sb.length
                sb.append("${c.startNode}-${c.endNode}\n")
                sb.setSpan(
                    ForegroundColorSpan(secondaryColor),
                    nodeStart,
                    sb.length,
                    Spanned.SPAN_EXCLUSIVE_EXCLUSIVE
                )
                sb.setSpan(
                    RelativeSizeSpan(0.88f),
                    nodeStart,
                    sb.length,
                    Spanned.SPAN_EXCLUSIVE_EXCLUSIVE
                )

                val nameStart = sb.length
                val shortName = if (c.name.length > 7) c.name.substring(0, 7) + "…" else c.name
                sb.append(shortName)
                sb.setSpan(
                    ForegroundColorSpan(primaryColor),
                    nameStart,
                    sb.length,
                    Spanned.SPAN_EXCLUSIVE_EXCLUSIVE
                )
                sb.setSpan(
                    StyleSpan(Typeface.BOLD),
                    nameStart,
                    sb.length,
                    Spanned.SPAN_EXCLUSIVE_EXCLUSIVE
                )

                if (showRoom && c.room.isNotBlank()) {
                    val roomStart = sb.length
                    val shortRoom = if (c.room.length > 8) c.room.substring(0, 8) + "…" else c.room
                    sb.append("\n@$shortRoom")
                    sb.setSpan(
                        ForegroundColorSpan(secondaryColor),
                        roomStart,
                        sb.length,
                        Spanned.SPAN_EXCLUSIVE_EXCLUSIVE
                    )
                    sb.setSpan(
                        RelativeSizeSpan(0.86f),
                        roomStart,
                        sb.length,
                        Spanned.SPAN_EXCLUSIVE_EXCLUSIVE
                    )
                }
            }
            return sb
        }

        fun updateWidgets(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetIds: IntArray
        ) {
            val timetable = ScheduleStoreNative.loadTimetable(context)
            val widgetCfg = ScheduleStoreNative.loadWidgetSettings(context)
            val now = Calendar.getInstance()
            val todayDay = ScheduleStoreNative.isoWeekday(now)
            val termStatus = if (timetable != null) {
                ScheduleStoreNative.calcTermStatus(timetable.startDate, timetable.maxWeek, now)
            } else {
                NativeTermStatus(NativeTermPhase.UNSET, 0)
            }
            val showWeekend = widgetCfg.weekWidgetShowWeekend || (timetable?.showWeekend == true)
            val alphaInt = (widgetCfg.glassAlpha * 255).toInt().coerceIn(85, 255)

            val (accentFg, accentSoft) = WidgetUpdater.resolveAccentColors(
                context,
                widgetCfg.accentColor
            )
            val accentOnFg = WidgetUpdater.onAccentColor(accentFg)
            val primaryColor = ContextCompat.getColor(context, R.color.widget_text_primary)
            val secondaryColor = ContextCompat.getColor(context, R.color.widget_text_secondary)

            val weekBadgeText = when (termStatus.phase) {
                NativeTermPhase.IN_TERM -> "第${termStatus.week}周"
                NativeTermPhase.BEFORE_TERM -> "未开学"
                NativeTermPhase.AFTER_TERM -> "已结课"
                NativeTermPhase.UNSET -> "本周"
            }

            // Compute Monday of the displayed week so single-date overrides reflect accurately.
            val weekMon = (now.clone() as Calendar).apply {
                add(Calendar.DAY_OF_YEAR, -(todayDay - 1))
            }

            for (appWidgetId in appWidgetIds) {
                val views = RemoteViews(context.packageName, R.layout.widget_week)
                views.setInt(R.id.week_widget_backdrop, "setImageAlpha", alphaInt)
                views.setTextViewText(R.id.week_term_title, timetable?.termName ?: "OpenWakeUp")
                views.setTextViewText(R.id.week_badge, weekBadgeText)
                views.setTextColor(R.id.week_badge, accentFg)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    views.setColorStateList(
                        R.id.week_badge,
                        "setBackgroundTintList",
                        ColorStateList.valueOf(accentSoft)
                    )
                }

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
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        views.setColorStateList(
                            HDR_IDS[idx],
                            "setBackgroundTintList",
                            if (isToday) ColorStateList.valueOf(accentFg) else null
                        )
                    }
                    views.setTextColor(HDR_IDS[idx], if (isToday) accentOnFg else secondaryColor)

                    val dayCal = (weekMon.clone() as Calendar).apply {
                        add(Calendar.DAY_OF_YEAR, idx)
                    }
                    val dayCourses = if (timetable != null) {
                        ScheduleStoreNative.coursesForDate(timetable, dayCal).map { it.course }
                    } else {
                        emptyList()
                    }

                    views.setTextViewText(
                        BODY_IDS[idx],
                        buildDaySummary(dayCourses, widgetCfg.showRoom, primaryColor, secondaryColor)
                    )
                }

                val launchPi = NotificationHelper.launchAppPendingIntent(
                    context = context,
                    requestCode = appWidgetId + 8000,
                    openTab = 0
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
