package com.openwakeup.openwakeup

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.view.View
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
            val allFinished = todayCourses.isNotEmpty() && todayCourses.all { nowMin >= it.endMin }
            if (widgetCfg.showTomorrowAfterFinish &&
                (allFinished || (todayCourses.isEmpty() && nowMin >= 20 * 60))
            ) {
                val tomorrow = (now.clone() as Calendar).apply { add(Calendar.DAY_OF_YEAR, 1) }
                return tomorrow to true
            }
            return now to false
        }

        fun buildCourseRowRemoteViews(
            context: Context,
            occ: NativeResolvedCourse,
            showingTomorrow: Boolean,
            showRoom: Boolean,
            nowMin: Int
        ): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.widget_today_item)
            val course = occ.course
            val isOngoing = !showingTomorrow && nowMin in occ.startMin until occ.endMin

            views.setInt(
                R.id.item_color_bar,
                "setColorFilter",
                ScheduleStoreNative.colorForCourse(course.colorIdx)
            )
            views.setTextViewText(R.id.item_course_name, course.name)

            val metaParts = mutableListOf("${occ.startTime}–${occ.endTime}")
            if (showRoom && course.room.isNotBlank()) {
                metaParts.add("@${course.room}")
            }
            views.setTextViewText(R.id.item_course_meta, metaParts.joinToString("  "))
            views.setTextViewText(
                R.id.item_course_badge,
                if (isOngoing) "上课中" else "${course.startNode}-${course.endNode}节"
            )
            views.setOnClickFillInIntent(R.id.item_root, Intent())
            return views
        }

        fun updateWidgets(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetIds: IntArray
        ) {
            val now = Calendar.getInstance()
            val nowMin = now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE)
            val timetable = ScheduleStoreNative.loadTimetable(context)
            val widgetCfg = ScheduleStoreNative.loadWidgetSettings(context)
            val (targetDate, showingTomorrow) = resolveTargetDate(timetable, widgetCfg, now)
            val targetDayKey = ScheduleStoreNative.dateKey(targetDate).toLong()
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
                            showingTomorrow = showingTomorrow,
                            showRoom = widgetCfg.showRoom,
                            nowMin = nowMin
                        )
                        val ongoingBit = if (!showingTomorrow && nowMin in occ.startMin until occ.endMin) 1L else 0L
                        val itemId = (targetDayKey shl 24) or
                            ((occ.course.id.toLong() and 0xFFFFL) shl 8) or
                            ((index.toLong() and 0x7FL) shl 1) or
                            ongoingBit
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
