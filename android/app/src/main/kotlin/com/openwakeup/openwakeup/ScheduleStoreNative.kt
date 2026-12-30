package com.openwakeup.openwakeup

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar
import java.util.Locale
import java.util.TimeZone
import java.util.concurrent.TimeUnit

data class NativeNode(val node: Int, val start: String, val end: String)

data class NativeCourse(
    val id: Int,
    val name: String,
    val room: String,
    val teacher: String,
    val day: Int,
    val startNode: Int,
    val step: Int,
    val startWeek: Int,
    val endWeek: Int,
    val weekType: Int,
    val customWeeks: Set<Int> = emptySet(),
    val colorIdx: Int,
    val customStart: String,
    val customEnd: String,
    val reminderEnabled: Boolean
) {
    val endNode: Int get() = startNode + step - 1
}

data class NativeDateOverride(
    val isHolidayOff: Boolean = false,
    val remapToWeekday: Int? = null,
    val remapToWeek: Int? = null,
    val label: String = ""
)

data class NativeTimetable(
    val termName: String,
    val startDate: String,
    val maxWeek: Int,
    val nodeCount: Int,
    val showWeekend: Boolean,
    val nodes: List<NativeNode>,
    val items: List<NativeCourse>,
    val dateOverrides: Map<String, NativeDateOverride> = emptyMap()
)

data class NativeReminderSettings(
    val enabled: Boolean = true,
    val leadMinutes: Int = 15,
    val dailyBriefEnabled: Boolean = true,
    val dailyBriefMode: String = "morning", // off | morning | evening
    val dailyBriefHour: Int = 7,
    val dailyBriefMinute: Int = 30,
    val dailyBriefFollowFirst: Boolean = false,
    val dailyBriefBeforeFirstMinutes: Int = 45,
    val ongoingNotificationEnabled: Boolean = false
)

data class NativeWidgetSettings(
    val glassAlpha: Float = 0.84f,
    val showTomorrowAfterFinish: Boolean = true,
    val hideFinishedToday: Boolean = true,
    val weekWidgetShowWeekend: Boolean = false,
    val showRoom: Boolean = true,
    val accentColor: Int? = null
)

data class NativeResolvedCourse(
    val course: NativeCourse,
    val startTime: String,
    val endTime: String,
    val startMin: Int,
    val endMin: Int
)

enum class NativeTermPhase { BEFORE_TERM, IN_TERM, AFTER_TERM, UNSET }

data class NativeTermStatus(
    val phase: NativeTermPhase,
    val week: Int,
    val daysUntilStart: Int = 0
)

object ScheduleStoreNative {
    private const val PREFS_NAME = "openwakeup_native_store"
    private const val KEY_TIMETABLE = "timetable_json"
    private const val KEY_REMINDER = "reminder_json"
    private const val KEY_WIDGET = "widget_json"
    private const val KEY_SCHEDULED_IDS = "scheduled_alarm_ids"
    private const val KEY_SCHEDULED_COUNT = "scheduled_alarm_count"
    private const val KEY_SENT_REMINDERS = "sent_reminder_keys"

    val WEEKDAY_SHORT = arrayOf("一", "二", "三", "四", "五", "六", "日")

    val COURSE_PALETTE_ARGB = intArrayOf(
        0xFF38BDF8.toInt(),
        0xFF34D399.toInt(),
        0xFFFB923C.toInt(),
        0xFFA78BFA.toInt(),
        0xFFFB7185.toInt(),
        0xFF22D3EE.toInt(),
        0xFFFACC15.toInt(),
        0xFFF472B6.toInt(),
        0xFF60A5FA.toInt(),
        0xFF4ADE80.toInt(),
        0xFFC084FC.toInt(),
        0xFF2DD4BF.toInt()
    )

    private val DEFAULT_NODES = listOf(
        NativeNode(1, "08:00", "08:45"),
        NativeNode(2, "08:55", "09:40"),
        NativeNode(3, "10:00", "10:45"),
        NativeNode(4, "10:55", "11:40"),
        NativeNode(5, "14:00", "14:45"),
        NativeNode(6, "14:55", "15:40"),
        NativeNode(7, "16:00", "16:45"),
        NativeNode(8, "16:55", "17:40"),
        NativeNode(9, "19:00", "19:45"),
        NativeNode(10, "19:55", "20:40"),
        NativeNode(11, "20:50", "21:35"),
        NativeNode(12, "21:40", "22:25")
    )

    fun saveAll(
        context: Context,
        timetableJson: String,
        reminderJson: String,
        widgetJson: String
    ) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_TIMETABLE, timetableJson)
            .putString(KEY_REMINDER, reminderJson)
            .putString(KEY_WIDGET, widgetJson)
            .commit()
    }

    fun saveScheduledAlarmIds(context: Context, ids: Set<Int>, reminderCount: Int = ids.size) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_SCHEDULED_IDS, ids.joinToString(","))
            .putInt(KEY_SCHEDULED_COUNT, reminderCount)
            .commit()
    }

    fun dateKey(cal: Calendar): Int {
        val y = cal.get(Calendar.YEAR)
        val m = cal.get(Calendar.MONTH) + 1
        val d = cal.get(Calendar.DAY_OF_MONTH)
        return y * 10000 + m * 100 + d
    }

    fun formatDateStr(cal: Calendar): String {
        val y = cal.get(Calendar.YEAR)
        val m = cal.get(Calendar.MONTH) + 1
        val d = cal.get(Calendar.DAY_OF_MONTH)
        return String.format(Locale.US, "%04d-%02d-%02d", y, m, d)
    }

    fun reminderDedupKey(dateKey: Int, courseId: Int, startMin: Int, leadMinutes: Int): String =
        "${dateKey}_${courseId}_${startMin}_${leadMinutes}"

    fun getSentReminderKeys(context: Context): Set<String> {
        val raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_SENT_REMINDERS, "") ?: ""
        if (raw.isBlank()) return emptySet()
        return raw.split(",").map { it.trim() }.filter { it.isNotEmpty() }.toSet()
    }

    fun hasReminderBeenSent(context: Context, key: String): Boolean =
        getSentReminderKeys(context).contains(key)

    fun markReminderSent(context: Context, key: String, keepDateKeys: Set<Int>) {
        val keepPrefixes = keepDateKeys.map { "${it}_" }
        val updated = getSentReminderKeys(context)
            .filter { existing -> keepPrefixes.any { prefix -> existing.startsWith(prefix) } }
            .toMutableSet()
        updated.add(key)
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_SENT_REMINDERS, updated.joinToString(","))
            .commit()
    }

    fun getScheduledAlarmIds(context: Context): List<Int> {
        val raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_SCHEDULED_IDS, "") ?: ""
        if (raw.isBlank()) return emptyList()
        return raw.split(",").mapNotNull { it.trim().toIntOrNull() }
    }

    fun getScheduledCount(context: Context): Int =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getInt(KEY_SCHEDULED_COUNT, 0)

    fun loadTimetable(context: Context): NativeTimetable? {
        val raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_TIMETABLE, null) ?: return null
        return try {
            val obj = JSONObject(raw)
            val nodesArr = obj.optJSONArray("nodes") ?: JSONArray()
            val nodes = mutableListOf<NativeNode>()
            for (i in 0 until nodesArr.length()) {
                val n = nodesArr.optJSONObject(i) ?: continue
                nodes.add(
                    NativeNode(
                        node = n.optInt("node", i + 1),
                        start = n.optString("start", "08:00"),
                        end = n.optString("end", "08:45")
                    )
                )
            }
            val itemsArr = obj.optJSONArray("items") ?: JSONArray()
            val items = mutableListOf<NativeCourse>()
            for (i in 0 until itemsArr.length()) {
                val c = itemsArr.optJSONObject(i) ?: continue
                val customWeeksArr = c.optJSONArray("custom_weeks")
                val customWeeks = mutableSetOf<Int>()
                if (customWeeksArr != null) {
                    for (j in 0 until customWeeksArr.length()) {
                        val w = customWeeksArr.optInt(j, -1)
                        if (w in 1..30) customWeeks.add(w)
                    }
                }
                items.add(
                    NativeCourse(
                        id = c.optInt("id", i + 1),
                        name = c.optString("name", "未命名课程"),
                        room = c.optString("room", ""),
                        teacher = c.optString("teacher", ""),
                        day = c.optInt("day", 1).coerceIn(1, 7),
                        startNode = c.optInt("start_node", 1).coerceAtLeast(1),
                        step = c.optInt("step", 2).coerceAtLeast(1),
                        startWeek = c.optInt("start_week", 1).coerceAtLeast(1),
                        endWeek = c.optInt("end_week", 16).coerceAtLeast(1),
                        weekType = c.optInt("week_type", 0),
                        customWeeks = customWeeks,
                        colorIdx = c.optInt("color_idx", 0),
                        customStart = c.optString("custom_start", ""),
                        customEnd = c.optString("custom_end", ""),
                        reminderEnabled = c.optBoolean("reminder_enabled", true)
                    )
                )
            }
            val overridesObj = obj.optJSONObject("date_overrides")
            val dateOverrides = mutableMapOf<String, NativeDateOverride>()
            if (overridesObj != null) {
                val keys = overridesObj.keys()
                while (keys.hasNext()) {
                    val k = keys.next().trim()
                    val v = overridesObj.optJSONObject(k) ?: continue
                    val remapDay = if (v.has("remap_to_weekday") && !v.isNull("remap_to_weekday")) {
                        v.optInt("remap_to_weekday", 0).takeIf { it in 1..7 }
                    } else null
                    val remapWeek = if (v.has("remap_to_week") && !v.isNull("remap_to_week")) {
                        v.optInt("remap_to_week", 0).takeIf { it in 1..30 }
                    } else null
                    dateOverrides[k] = NativeDateOverride(
                        isHolidayOff = v.optBoolean("is_holiday_off", false),
                        remapToWeekday = remapDay,
                        remapToWeek = remapWeek,
                        label = v.optString("label", "")
                    )
                }
            }
            NativeTimetable(
                termName = obj.optString("term_name", "我的课表"),
                startDate = obj.optString("start_date", ""),
                maxWeek = obj.optInt("max_week", 20).coerceIn(1, 30),
                nodeCount = obj.optInt("node_count", 12).coerceIn(6, 16),
                showWeekend = obj.optBoolean("show_weekend", false),
                nodes = if (nodes.isEmpty()) DEFAULT_NODES else nodes,
                items = items,
                dateOverrides = dateOverrides
            )
        } catch (_: Exception) {
            null
        }
    }

    fun loadReminderSettings(context: Context): NativeReminderSettings {
        val raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_REMINDER, null) ?: return NativeReminderSettings()
        return try {
            val obj = JSONObject(raw)
            val legacyEnabled = obj.optBoolean("daily_brief_enabled", true)
            val briefHour = obj.optInt("daily_brief_hour", 7).coerceIn(0, 23)
            val briefMinute = obj.optInt("daily_brief_minute", 30).coerceIn(0, 59)
            val rawMode = obj.optString("daily_brief_mode", "")
            val resolvedMode = when (rawMode) {
                "off", "morning", "evening" -> rawMode
                else -> when {
                    !legacyEnabled -> "off"
                    briefHour >= 18 -> "evening"
                    else -> "morning"
                }
            }
            NativeReminderSettings(
                enabled = obj.optBoolean("enabled", true),
                leadMinutes = obj.optInt("lead_minutes", 15).coerceIn(1, 120),
                dailyBriefEnabled = resolvedMode != "off",
                dailyBriefMode = resolvedMode,
                dailyBriefHour = briefHour,
                dailyBriefMinute = briefMinute,
                dailyBriefFollowFirst = obj.optBoolean("daily_brief_follow_first", false),
                dailyBriefBeforeFirstMinutes = obj.optInt("daily_brief_before_first_minutes", 45).coerceIn(10, 180),
                ongoingNotificationEnabled = obj.optBoolean("ongoing_notification_enabled", false)
            )
        } catch (_: Exception) {
            NativeReminderSettings()
        }
    }

    fun loadWidgetSettings(context: Context): NativeWidgetSettings {
        val raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_WIDGET, null) ?: return NativeWidgetSettings()
        return try {
            val obj = JSONObject(raw)
            val accentColor = if (obj.has("accent_color") && !obj.isNull("accent_color")) {
                obj.optLong("accent_color", 0L).toInt()
            } else null
            NativeWidgetSettings(
                glassAlpha = obj.optDouble("glass_alpha", 0.84).toFloat().coerceIn(0.35f, 1.0f),
                showTomorrowAfterFinish = obj.optBoolean("show_tomorrow_after_finish", true),
                hideFinishedToday = obj.optBoolean("hide_finished_today", true),
                weekWidgetShowWeekend = obj.optBoolean("week_widget_show_weekend", false),
                showRoom = obj.optBoolean("show_room", true),
                accentColor = accentColor
            )
        } catch (_: Exception) {
            NativeWidgetSettings()
        }
    }

    fun colorForCourse(colorIdx: Int): Int {
        val idx = ((colorIdx % COURSE_PALETTE_ARGB.size) + COURSE_PALETTE_ARGB.size) % COURSE_PALETTE_ARGB.size
        return COURSE_PALETTE_ARGB[idx]
    }

    /** Returns 1=Mon..7=Sun from Calendar. */
    fun isoWeekday(cal: Calendar): Int {
        val dow = cal.get(Calendar.DAY_OF_WEEK)
        return if (dow == Calendar.SUNDAY) 7 else dow - 1
    }

    fun calcTermStatus(
        startDate: String,
        maxWeek: Int,
        target: Calendar = Calendar.getInstance()
    ): NativeTermStatus {
        val parts = startDate.trim().split("-", "/")
        if (parts.size != 3) return NativeTermStatus(NativeTermPhase.UNSET, 0)
        val y = parts[0].toIntOrNull() ?: return NativeTermStatus(NativeTermPhase.UNSET, 0)
        val m = parts[1].toIntOrNull() ?: return NativeTermStatus(NativeTermPhase.UNSET, 0)
        val d = parts[2].toIntOrNull() ?: return NativeTermStatus(NativeTermPhase.UNSET, 0)

        val utc = TimeZone.getTimeZone("UTC")
        val rawStartCal = Calendar.getInstance(utc).apply {
            clear()
            set(y, m - 1, d, 0, 0, 0)
        }
        val startMonCal = (rawStartCal.clone() as Calendar).apply {
            val startIso = isoWeekday(this)
            add(Calendar.DAY_OF_YEAR, -(startIso - 1))
        }
        val refCal = Calendar.getInstance(utc).apply {
            clear()
            set(
                target.get(Calendar.YEAR),
                target.get(Calendar.MONTH),
                target.get(Calendar.DAY_OF_MONTH),
                0,
                0,
                0
            )
        }

        val diffFromMon = refCal.timeInMillis - startMonCal.timeInMillis
        if (diffFromMon < 0) {
            val diffToRaw = TimeUnit.MILLISECONDS.toDays(
                rawStartCal.timeInMillis - refCal.timeInMillis
            ).toInt()
            val diffToMon = TimeUnit.MILLISECONDS.toDays(-diffFromMon).toInt()
            return NativeTermStatus(
                phase = NativeTermPhase.BEFORE_TERM,
                week = 0,
                daysUntilStart = if (diffToRaw > 0) diffToRaw else diffToMon
            )
        }

        val diffDays = TimeUnit.MILLISECONDS.toDays(diffFromMon).toInt()
        val week = diffDays / 7 + 1
        return if (week > maxWeek.coerceAtLeast(1)) {
            NativeTermStatus(NativeTermPhase.AFTER_TERM, 0)
        } else {
            NativeTermStatus(NativeTermPhase.IN_TERM, week)
        }
    }

    fun calcCurrentWeek(startDate: String, maxWeek: Int, target: Calendar = Calendar.getInstance()): Int =
        calcTermStatus(startDate, maxWeek, target).week

    fun isCourseActiveInWeek(course: NativeCourse, week: Int): Boolean {
        if (week <= 0) return true
        if (course.customWeeks.isNotEmpty()) {
            return course.customWeeks.contains(week)
        }
        if (week < course.startWeek || week > course.endWeek) return false
        if (course.weekType == 1 && week % 2 == 0) return false
        if (course.weekType == 2 && week % 2 == 1) return false
        return true
    }

    fun parseHhMmToMin(raw: String): Int {
        val p = raw.trim().split(":")
        if (p.size < 2) return -1
        val hh = p[0].toIntOrNull() ?: return -1
        val mm = p[1].toIntOrNull() ?: return -1
        if (hh !in 0..23 || mm !in 0..59) return -1
        return hh * 60 + mm
    }

    fun resolveTimeRange(course: NativeCourse, nodes: List<NativeNode>): Pair<String, String> {
        if (course.customStart.isNotBlank() && course.customEnd.isNotBlank()) {
            return course.customStart to course.customEnd
        }
        val list = if (nodes.isEmpty()) DEFAULT_NODES else nodes
        val sIdx = (course.startNode - 1).coerceIn(0, list.lastIndex)
        val eIdx = (course.startNode + course.step - 2).coerceIn(sIdx, list.lastIndex)
        return list[sIdx].start to list[eIdx].end
    }

    fun coursesForDate(timetable: NativeTimetable, date: Calendar): List<NativeResolvedCourse> {
        val dateStr = formatDateStr(date)
        val override = timetable.dateOverrides[dateStr]
        if (override != null && override.isHolidayOff) {
            return emptyList()
        }

        val termStatus = calcTermStatus(timetable.startDate, timetable.maxWeek, date)
        if (override == null &&
            (termStatus.phase == NativeTermPhase.BEFORE_TERM ||
                termStatus.phase == NativeTermPhase.AFTER_TERM)
        ) {
            return emptyList()
        }

        val effectiveWeek = override?.remapToWeek ?: if (termStatus.week > 0) termStatus.week else 1
        val weekday = override?.remapToWeekday ?: isoWeekday(date)
        return timetable.items
            .filter { it.day == weekday && isCourseActiveInWeek(it, effectiveWeek) }
            .sortedBy { it.startNode }
            .map { course ->
                val (st, et) = resolveTimeRange(course, timetable.nodes)
                val sMin = parseHhMmToMin(st).let { if (it >= 0) it else 8 * 60 }
                val eMin = parseHhMmToMin(et).let {
                    if (it > sMin) it else (sMin + 90).coerceAtMost(23 * 60 + 59)
                }
                NativeResolvedCourse(course, st, et, sMin, eMin)
            }
    }
}
