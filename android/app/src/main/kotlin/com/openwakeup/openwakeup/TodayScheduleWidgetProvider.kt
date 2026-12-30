package com.openwakeup.openwakeup

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.ColorStateList
import android.content.res.Configuration
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import androidx.core.content.ContextCompat
import androidx.core.graphics.ColorUtils
import java.util.Calendar

object WidgetUpdater {
    const val ACTION_REFRESH_WIDGETS = "com.openwakeup.ACTION_REFRESH_WIDGETS"
    const val ACTION_WIDGET_PINNED = "com.openwakeup.ACTION_WIDGET_PINNED"

    fun isNightMode(context: Context): Boolean {
        val uiMode = context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK
        return uiMode == Configuration.UI_MODE_NIGHT_YES
    }

    /**
     * Resolves an accent color synced from Flutter's ThemeController into a high-contrast
     * foreground tint + translucent pill fill appropriate for the current system dark/light mode.
     */
    fun resolveAccentColors(context: Context, customAccent: Int?): Pair<Int, Int> {
        if (customAccent == null || customAccent == 0) {
            return ContextCompat.getColor(context, R.color.widget_accent) to
                ContextCompat.getColor(context, R.color.widget_accent_soft)
        }
        val dark = isNightMode(context)
        val fg = if (dark) {
            ColorUtils.blendARGB(customAccent, Color.WHITE, 0.24f)
        } else {
            ColorUtils.blendARGB(customAccent, Color.BLACK, 0.08f)
        }
        val soft = ColorUtils.setAlphaComponent(fg, if (dark) 44 else 32)
        return fg to soft
    }

    fun onAccentColor(bgColor: Int): Int {
        return if (ColorUtils.calculateLuminance(bgColor) > 0.45) {
            0xFF0F172A.toInt()
        } else {
            Color.WHITE
        }
    }

    fun refreshAll(context: Context) {
        val manager = AppWidgetManager.getInstance(context)

        val todayIds = manager.getAppWidgetIds(
            ComponentName(context, TodayScheduleWidgetProvider::class.java)
        )
        if (todayIds.isNotEmpty()) {
            TodayScheduleWidgetProvider.updateWidgets(context, manager, todayIds)
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
                @Suppress("DEPRECATION")
                manager.notifyAppWidgetViewDataChanged(todayIds, R.id.widget_course_list)
            }
        }

        val weekIds = manager.getAppWidgetIds(
            ComponentName(context, WeekScheduleWidgetProvider::class.java)
        )
        if (weekIds.isNotEmpty()) {
            WeekScheduleWidgetProvider.updateWidgets(context, manager, weekIds)
        }
    }
}

data class TodayWidgetDisplayState(
    val targetDate: Calendar,
    val showingTomorrow: Boolean,
    val termStatus: NativeTermStatus,
    val allCourses: List<NativeResolvedCourse>,
    val visibleCourses: List<NativeResolvedCourse>,
    val emptyMessage: String,
    val statusHint: String,
    val nowMin: Int
)

class TodayScheduleWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        ReminderScheduler.deliverDueClassReminders(context)
        ReminderScheduler.rescheduleAll(context)
        updateWidgets(context, appWidgetManager, appWidgetIds)
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
            @Suppress("DEPRECATION")
            appWidgetManager.notifyAppWidgetViewDataChanged(appWidgetIds, R.id.widget_course_list)
        }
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
        fun resolveTargetDate(
            timetable: NativeTimetable?,
            widgetCfg: NativeWidgetSettings,
            now: Calendar = Calendar.getInstance()
        ): Pair<Calendar, Boolean> {
            if (timetable == null) return now to false
            val todayCourses = ScheduleStoreNative.coursesForDate(timetable, now)
            val nowMin = now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE)
            val todayStatus = ScheduleStoreNative.calcTermStatus(
                timetable.startDate,
                timetable.maxWeek,
                now
            )
            val allFinished = todayCourses.isNotEmpty() && todayCourses.all { nowMin >= it.endMin }
            if (widgetCfg.showTomorrowAfterFinish) {
                if (allFinished) {
                    val tomorrow = (now.clone() as Calendar).apply { add(Calendar.DAY_OF_YEAR, 1) }
                    return tomorrow to true
                }
                if (todayCourses.isEmpty() && nowMin >= 20 * 60) {
                    val tomorrow = (now.clone() as Calendar).apply { add(Calendar.DAY_OF_YEAR, 1) }
                    val tomorrowCourses = ScheduleStoreNative.coursesForDate(timetable, tomorrow)
                    val tomorrowStatus = ScheduleStoreNative.calcTermStatus(
                        timetable.startDate,
                        timetable.maxWeek,
                        tomorrow
                    )
                    // During vacation, only flip to tomorrow at 20:00 if tomorrow is active
                    // (e.g. tomorrow is Week 1 Day 1 or a make-up day).
                    if (todayStatus.phase == NativeTermPhase.IN_TERM ||
                        todayStatus.phase == NativeTermPhase.UNSET ||
                        tomorrowStatus.phase == NativeTermPhase.IN_TERM ||
                        tomorrowCourses.isNotEmpty()
                    ) {
                        return tomorrow to true
                    }
                }
            }
            return now to false
        }

        fun resolveDisplayState(
            timetable: NativeTimetable?,
            widgetCfg: NativeWidgetSettings,
            now: Calendar = Calendar.getInstance()
        ): TodayWidgetDisplayState {
            val nowMin = now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE)
            val (targetDate, showingTomorrow) = resolveTargetDate(timetable, widgetCfg, now)
            val termStatus = if (timetable != null) {
                ScheduleStoreNative.calcTermStatus(timetable.startDate, timetable.maxWeek, targetDate)
            } else {
                NativeTermStatus(NativeTermPhase.UNSET, 0)
            }
            val allCourses = if (timetable != null) {
                ScheduleStoreNative.coursesForDate(timetable, targetDate)
            } else {
                emptyList()
            }
            val visibleCourses = if (!showingTomorrow && widgetCfg.hideFinishedToday && allCourses.isNotEmpty()) {
                allCourses.filter { nowMin < it.endMin }
            } else {
                allCourses
            }

            val override = timetable?.dateOverrides?.get(ScheduleStoreNative.formatDateStr(targetDate))
            val emptyMessage = when {
                !showingTomorrow && override?.isHolidayOff == true -> {
                    if (override.label.isNotBlank()) "${override.label} · 今日停课" else "今日停课休息"
                }
                !showingTomorrow && termStatus.phase == NativeTermPhase.BEFORE_TERM -> {
                    "距开学还有 ${termStatus.daysUntilStart} 天"
                }
                termStatus.phase == NativeTermPhase.AFTER_TERM -> {
                    "本学期已结束"
                }
                showingTomorrow -> {
                    "明天暂无课程安排"
                }
                allCourses.isNotEmpty() && visibleCourses.isEmpty() -> {
                    "今日课程已全部结束"
                }
                else -> {
                    "今日无课，放松休息吧"
                }
            }

            val statusHint = when {
                allCourses.isEmpty() -> {
                    when (termStatus.phase) {
                        NativeTermPhase.BEFORE_TERM -> "${termStatus.daysUntilStart}天"
                        NativeTermPhase.AFTER_TERM -> "结课"
                        else -> "无课"
                    }
                }
                visibleCourses.isEmpty() -> "已结束"
                !showingTomorrow && visibleCourses.size < allCourses.size -> "余 ${visibleCourses.size} 节"
                else -> "${allCourses.size} 节"
            }

            return TodayWidgetDisplayState(
                targetDate = targetDate,
                showingTomorrow = showingTomorrow,
                termStatus = termStatus,
                allCourses = allCourses,
                visibleCourses = visibleCourses,
                emptyMessage = emptyMessage,
                statusHint = statusHint,
                nowMin = nowMin
            )
        }

        fun buildCourseRowRemoteViews(
            context: Context,
            occ: NativeResolvedCourse,
            showingTomorrow: Boolean,
            showRoom: Boolean,
            nowMin: Int,
            accentFg: Int,
            accentSoft: Int
        ): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.widget_today_item)
            val course = occ.course
            val isOngoing = !showingTomorrow && nowMin in occ.startMin until occ.endMin
            val isFinished = !showingTomorrow && nowMin >= occ.endMin

            val primaryText = ContextCompat.getColor(context, R.color.widget_text_primary)
            val secondaryText = ContextCompat.getColor(context, R.color.widget_text_secondary)
            val courseColor = ScheduleStoreNative.colorForCourse(course.colorIdx)

            val barColor = if (isFinished) {
                ColorUtils.setAlphaComponent(courseColor, 115)
            } else {
                courseColor
            }
            views.setInt(R.id.item_color_bar, "setColorFilter", barColor)
            views.setTextViewText(R.id.item_course_name, course.name)
            views.setTextColor(
                R.id.item_course_name,
                if (isFinished) ColorUtils.setAlphaComponent(primaryText, 132) else primaryText
            )

            val metaParts = mutableListOf("${occ.startTime}–${occ.endTime}")
            if (showRoom && course.room.isNotBlank()) {
                metaParts.add("@${course.room}")
            }
            views.setTextViewText(R.id.item_course_meta, metaParts.joinToString("  "))
            views.setTextColor(
                R.id.item_course_meta,
                if (isFinished) ColorUtils.setAlphaComponent(secondaryText, 128) else secondaryText
            )

            views.setTextViewText(
                R.id.item_course_badge,
                if (isOngoing) "上课中" else "${course.startNode}-${course.endNode}节"
            )
            val badgeFg = when {
                isFinished -> ColorUtils.setAlphaComponent(secondaryText, 140)
                isOngoing -> WidgetUpdater.onAccentColor(accentFg)
                else -> accentFg
            }
            views.setTextColor(R.id.item_course_badge, badgeFg)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val badgeBg = when {
                    isFinished -> ColorUtils.setAlphaComponent(secondaryText, 24)
                    isOngoing -> accentFg
                    else -> accentSoft
                }
                views.setColorStateList(
                    R.id.item_course_badge,
                    "setBackgroundTintList",
                    ColorStateList.valueOf(badgeBg)
                )
            }

            val fillIn = Intent().apply {
                putExtra(NotificationHelper.EXTRA_OPEN_TAB, 1)
                putExtra(NotificationHelper.EXTRA_COURSE_ID, course.id)
            }
            views.setOnClickFillInIntent(R.id.item_root, fillIn)
            return views
        }

        fun updateWidgets(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetIds: IntArray
        ) {
            val now = Calendar.getInstance()
            val timetable = ScheduleStoreNative.loadTimetable(context)
            val widgetCfg = ScheduleStoreNative.loadWidgetSettings(context)
            val state = resolveDisplayState(timetable, widgetCfg, now)
            val (accentFg, accentSoft) = WidgetUpdater.resolveAccentColors(
                context,
                widgetCfg.accentColor
            )

            val targetDate = state.targetDate
            val targetDayKey = ScheduleStoreNative.dateKey(targetDate).toLong()
            val month = targetDate.get(Calendar.MONTH) + 1
            val day = targetDate.get(Calendar.DAY_OF_MONTH)
            val isoDay = ScheduleStoreNative.isoWeekday(targetDate)
            val weekdayStr = ScheduleStoreNative.WEEKDAY_SHORT[(isoDay - 1).coerceIn(0, 6)]

            val dateTitle = if (state.showingTomorrow) {
                "明日 · ${month}/${day} 周$weekdayStr"
            } else {
                "${month}/${day} 周$weekdayStr"
            }
            val weekBadge = when (state.termStatus.phase) {
                NativeTermPhase.IN_TERM -> "第${state.termStatus.week}周"
                NativeTermPhase.BEFORE_TERM -> "未开学"
                NativeTermPhase.AFTER_TERM -> "已结课"
                NativeTermPhase.UNSET -> timetable?.termName ?: "OpenWakeUp"
            }
            val alphaInt = (widgetCfg.glassAlpha * 255).toInt().coerceIn(85, 255)
            val courses = state.visibleCourses

            for (appWidgetId in appWidgetIds) {
                val views = RemoteViews(context.packageName, R.layout.widget_today)
                views.setInt(R.id.widget_backdrop, "setImageAlpha", alphaInt)
                views.setTextViewText(R.id.widget_date_title, dateTitle)
                views.setTextViewText(R.id.widget_week_badge, weekBadge)
                views.setTextColor(R.id.widget_week_badge, accentFg)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    views.setColorStateList(
                        R.id.widget_week_badge,
                        "setBackgroundTintList",
                        ColorStateList.valueOf(accentSoft)
                    )
                }
                views.setTextViewText(R.id.widget_status_hint, state.statusHint)
                views.setTextViewText(R.id.widget_empty_view, state.emptyMessage)

                views.setViewVisibility(
                    R.id.widget_course_list,
                    if (courses.isEmpty()) View.GONE else View.VISIBLE
                )
                views.setViewVisibility(
                    R.id.widget_empty_view,
                    if (courses.isEmpty()) View.VISIBLE else View.GONE
                )

                // On Android 12+ (API 31+), push collection items atomically inside RemoteViews
                // to eliminate RemoteViewsService bind races & OEM background service drops.
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    val itemsBuilder = RemoteViews.RemoteCollectionItems.Builder()
                        .setHasStableIds(true)
                        .setViewTypeCount(1)
                    for ((index, occ) in courses.withIndex()) {
                        val rowViews = buildCourseRowRemoteViews(
                            context = context,
                            occ = occ,
                            showingTomorrow = state.showingTomorrow,
                            showRoom = widgetCfg.showRoom,
                            nowMin = state.nowMin,
                            accentFg = accentFg,
                            accentSoft = accentSoft
                        )
                        val phaseBits = when {
                            !state.showingTomorrow && state.nowMin in occ.startMin until occ.endMin -> 1L
                            !state.showingTomorrow && state.nowMin >= occ.endMin -> 2L
                            else -> 0L
                        }
                        val itemId = (targetDayKey shl 24) or
                            ((occ.course.id.toLong() and 0xFFFFL) shl 8) or
                            ((index.toLong() and 0x3FL) shl 2) or
                            phaseBits
                        itemsBuilder.addItem(itemId, rowViews)
                    }
                    views.setRemoteAdapter(R.id.widget_course_list, itemsBuilder.build())
                } else {
                    val serviceIntent = Intent(context, TodayWidgetRemoteViewsService::class.java).apply {
                        putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
                        data = Uri.parse(toUri(Intent.URI_INTENT_SCHEME))
                    }
                    @Suppress("DEPRECATION")
                    views.setRemoteAdapter(R.id.widget_course_list, serviceIntent)
                }
                views.setEmptyView(R.id.widget_course_list, R.id.widget_empty_view)

                val launchPi = NotificationHelper.launchAppPendingIntent(
                    context = context,
                    requestCode = appWidgetId,
                    openTab = 1
                )
                views.setOnClickPendingIntent(R.id.widget_header, launchPi)
                views.setOnClickPendingIntent(R.id.widget_empty_view, launchPi)

                // Explicit PendingIntent template with FLAG_MUTABLE on API 31+ so row
                // fillInIntent extras (courseId) are delivered to MainActivity.
                val templateIntent = Intent(context, MainActivity::class.java).apply {
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
                    putExtra(NotificationHelper.EXTRA_OPEN_TAB, 1)
                }
                val templateFlags = PendingIntent.FLAG_UPDATE_CURRENT or
                    (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0)
                val templatePi = PendingIntent.getActivity(
                    context,
                    appWidgetId + 6000,
                    templateIntent,
                    templateFlags
                )
                views.setPendingIntentTemplate(R.id.widget_course_list, templatePi)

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
