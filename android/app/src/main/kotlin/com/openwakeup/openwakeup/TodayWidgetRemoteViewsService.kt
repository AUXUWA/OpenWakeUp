package com.openwakeup.openwakeup

import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import java.util.Calendar

class TodayWidgetRemoteViewsService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory {
        return TodayWidgetRemoteViewsFactory(applicationContext)
    }
}

private class TodayWidgetRemoteViewsFactory(
    private val context: Context
) : RemoteViewsService.RemoteViewsFactory {

    private var courses: List<NativeResolvedCourse> = emptyList()
    private var showingTomorrow: Boolean = false
    private var showRoom: Boolean = true

    override fun onCreate() {
        loadData()
    }

    override fun onDataSetChanged() {
        loadData()
    }

    private fun loadData() {
        val timetable = ScheduleStoreNative.loadTimetable(context)
        val widgetCfg = ScheduleStoreNative.loadWidgetSettings(context)
        showRoom = widgetCfg.showRoom
        val (targetDate, isTomorrow) = TodayScheduleWidgetProvider.resolveTargetDate(timetable, widgetCfg)
        showingTomorrow = isTomorrow
        courses = if (timetable != null) {
            ScheduleStoreNative.coursesForDate(timetable, targetDate)
        } else emptyList()
    }

    override fun onDestroy() {
        courses = emptyList()
    }

    override fun getCount(): Int = courses.size

    override fun getViewAt(position: Int): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_today_item)
        if (position !in courses.indices) return views

        val occ = courses[position]
        val course = occ.course
        val now = Calendar.getInstance()
        val nowMin = now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE)
        val isOngoing = !showingTomorrow && nowMin in occ.startMin..occ.endMin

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

    override fun getLoadingView(): RemoteViews? = null
    override fun getViewTypeCount(): Int = 1
    override fun getItemId(position: Int): Long = courses.getOrNull(position)?.course?.id?.toLong() ?: position.toLong()
    override fun hasStableIds(): Boolean = true
}
