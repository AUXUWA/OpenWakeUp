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
    private var targetDayKey: Long = 0L
    private var snapshotNowMin: Int = 0

    override fun onCreate() {
        loadData()
    }

    override fun onDataSetChanged() {
        loadData()
    }

    private fun loadData() {
        val now = Calendar.getInstance()
        snapshotNowMin = now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE)
        val timetable = ScheduleStoreNative.loadTimetable(context)
        val widgetCfg = ScheduleStoreNative.loadWidgetSettings(context)
        showRoom = widgetCfg.showRoom
        val (targetDate, isTomorrow) = TodayScheduleWidgetProvider.resolveTargetDate(
            timetable,
            widgetCfg,
            now
        )
        showingTomorrow = isTomorrow
        targetDayKey = ScheduleStoreNative.dateKey(targetDate).toLong()
        courses = if (timetable != null) {
            ScheduleStoreNative.coursesForDate(timetable, targetDate)
        } else emptyList()
    }

    override fun onDestroy() {
        courses = emptyList()
    }

    override fun getCount(): Int = courses.size

    override fun getViewAt(position: Int): RemoteViews {
        if (position !in courses.indices) {
            return RemoteViews(context.packageName, R.layout.widget_today_item)
        }
        return TodayScheduleWidgetProvider.buildCourseRowRemoteViews(
            context = context,
            occ = courses[position],
            showingTomorrow = showingTomorrow,
            showRoom = showRoom,
            nowMin = snapshotNowMin
        )
    }

    override fun getLoadingView(): RemoteViews? = null
    override fun getViewTypeCount(): Int = 1

    override fun getItemId(position: Int): Long {
        val occ = courses.getOrNull(position) ?: return position.toLong()
        val ongoingBit = if (!showingTomorrow && snapshotNowMin in occ.startMin until occ.endMin) 1L else 0L
        return (targetDayKey shl 24) or
            ((occ.course.id.toLong() and 0xFFFFL) shl 8) or
            ((position.toLong() and 0x7FL) shl 1) or
            ongoingBit
    }

    override fun hasStableIds(): Boolean = true
}
