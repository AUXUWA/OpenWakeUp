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
    private var accentFg: Int = 0
    private var accentSoft: Int = 0

    override fun onCreate() {
        loadData()
    }

    override fun onDataSetChanged() {
        loadData()
    }

    private fun loadData() {
        val now = Calendar.getInstance()
        val timetable = ScheduleStoreNative.loadTimetable(context)
        val widgetCfg = ScheduleStoreNative.loadWidgetSettings(context)
        val state = TodayScheduleWidgetProvider.resolveDisplayState(timetable, widgetCfg, now)
        val (fg, soft) = WidgetUpdater.resolveAccentColors(context, widgetCfg.accentColor)
        showRoom = widgetCfg.showRoom
        showingTomorrow = state.showingTomorrow
        snapshotNowMin = state.nowMin
        targetDayKey = ScheduleStoreNative.dateKey(state.targetDate).toLong()
        courses = state.visibleCourses
        accentFg = fg
        accentSoft = soft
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
            nowMin = snapshotNowMin,
            accentFg = accentFg,
            accentSoft = accentSoft
        )
    }

    override fun getLoadingView(): RemoteViews? = null
    override fun getViewTypeCount(): Int = 1

    override fun getItemId(position: Int): Long {
        val occ = courses.getOrNull(position) ?: return position.toLong()
        val phaseBits = when {
            !showingTomorrow && snapshotNowMin in occ.startMin until occ.endMin -> 1L
            !showingTomorrow && snapshotNowMin >= occ.endMin -> 2L
            else -> 0L
        }
        return (targetDayKey shl 24) or
            ((occ.course.id.toLong() and 0xFFFFL) shl 8) or
            ((position.toLong() and 0x3FL) shl 2) or
            phaseBits
    }

    override fun hasStableIds(): Boolean = true
}
