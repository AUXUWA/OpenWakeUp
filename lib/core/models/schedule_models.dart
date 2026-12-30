import 'dart:math' as math;

import 'package:flutter/widgets.dart';

const int kMaxNodes = 16;
const int kMaxWeeks = 30;
const List<String> kWeekdayShort = ['一', '二', '三', '四', '五', '六', '日'];

/// Curated 12-color WakeUp + Material 3 Expressive course palette.
const List<Color> kCoursePalette = [
  Color(0xFF38BDF8), // 0: Sky Blue
  Color(0xFF34D399), // 1: Mint Emerald
  Color(0xFFFB923C), // 2: Warm Amber
  Color(0xFFA78BFA), // 3: Lavender Violet
  Color(0xFFFB7185), // 4: Coral Rose
  Color(0xFF22D3EE), // 5: Glacier Cyan
  Color(0xFFFACC15), // 6: Sun Gold
  Color(0xFFF472B6), // 7: Blossom Pink
  Color(0xFF60A5FA), // 8: Cobalt Blue
  Color(0xFF4ADE80), // 9: Spring Green
  Color(0xFFC084FC), // 10: Prism Orchid
  Color(0xFF2DD4BF), // 11: Lagoon Teal
];

@immutable
class ScheduleNode {
  const ScheduleNode({
    required this.node,
    required this.start,
    required this.end,
  });

  final int node;
  final String start;
  final String end;

  ScheduleNode copyWith({int? node, String? start, String? end}) =>
      ScheduleNode(
        node: node ?? this.node,
        start: start ?? this.start,
        end: end ?? this.end,
      );

  factory ScheduleNode.fromJson(Map<String, dynamic> j, [int fallbackNode = 1]) {
    return ScheduleNode(
      node: (j['node'] as num?)?.toInt() ?? fallbackNode,
      start: (j['start'] ?? j['startTime'] ?? '08:00').toString(),
      end: (j['end'] ?? j['endTime'] ?? '08:45').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'node': node,
    'start': start,
    'end': end,
  };
}

const List<ScheduleNode> kDefaultNodes = [
  ScheduleNode(node: 1, start: '08:00', end: '08:45'),
  ScheduleNode(node: 2, start: '08:55', end: '09:40'),
  ScheduleNode(node: 3, start: '10:00', end: '10:45'),
  ScheduleNode(node: 4, start: '10:55', end: '11:40'),
  ScheduleNode(node: 5, start: '14:00', end: '14:45'),
  ScheduleNode(node: 6, start: '14:55', end: '15:40'),
  ScheduleNode(node: 7, start: '16:00', end: '16:45'),
  ScheduleNode(node: 8, start: '16:55', end: '17:40'),
  ScheduleNode(node: 9, start: '19:00', end: '19:45'),
  ScheduleNode(node: 10, start: '19:55', end: '20:40'),
  ScheduleNode(node: 11, start: '20:50', end: '21:35'),
  ScheduleNode(node: 12, start: '21:40', end: '22:25'),
  ScheduleNode(node: 13, start: '22:30', end: '23:10'),
  ScheduleNode(node: 14, start: '23:15', end: '23:55'),
  ScheduleNode(node: 15, start: '23:55', end: '23:58'),
  ScheduleNode(node: 16, start: '23:58', end: '23:59'),
];

const List<ScheduleNode> kUniversityCompactNodes = [
  ScheduleNode(node: 1, start: '08:20', end: '09:05'),
  ScheduleNode(node: 2, start: '09:10', end: '09:55'),
  ScheduleNode(node: 3, start: '10:15', end: '11:00'),
  ScheduleNode(node: 4, start: '11:05', end: '11:50'),
  ScheduleNode(node: 5, start: '14:30', end: '15:15'),
  ScheduleNode(node: 6, start: '15:20', end: '16:05'),
  ScheduleNode(node: 7, start: '16:25', end: '17:10'),
  ScheduleNode(node: 8, start: '17:15', end: '18:00'),
  ScheduleNode(node: 9, start: '19:30', end: '20:15'),
  ScheduleNode(node: 10, start: '20:20', end: '21:05'),
  ScheduleNode(node: 11, start: '21:15', end: '22:00'),
  ScheduleNode(node: 12, start: '22:05', end: '22:50'),
];

const List<ScheduleNode> kMorning830Nodes = [
  ScheduleNode(node: 1, start: '08:30', end: '09:15'),
  ScheduleNode(node: 2, start: '09:20', end: '10:05'),
  ScheduleNode(node: 3, start: '10:25', end: '11:10'),
  ScheduleNode(node: 4, start: '11:15', end: '12:00'),
  ScheduleNode(node: 5, start: '13:30', end: '14:15'),
  ScheduleNode(node: 6, start: '14:20', end: '15:05'),
  ScheduleNode(node: 7, start: '15:25', end: '16:10'),
  ScheduleNode(node: 8, start: '16:15', end: '17:00'),
  ScheduleNode(node: 9, start: '18:30', end: '19:15'),
  ScheduleNode(node: 10, start: '19:20', end: '20:05'),
  ScheduleNode(node: 11, start: '20:15', end: '21:00'),
  ScheduleNode(node: 12, start: '21:05', end: '21:50'),
];

@immutable
class CourseItem {
  const CourseItem({
    required this.id,
    required this.name,
    this.room = '',
    this.teacher = '',
    this.day = 1,
    this.startNode = 1,
    this.step = 2,
    this.startWeek = 1,
    this.endWeek = 16,
    this.weekType = 0, // 0: all, 1: odd, 2: even
    this.customWeeks = const [],
    this.colorIdx = 0,
    this.customStart = '',
    this.customEnd = '',
    this.note = '',
    this.reminderEnabled = true,
  });

  final int id;
  final String name;
  final String room;
  final String teacher;
  final int day; // 1=Mon..7=Sun
  final int startNode;
  final int step;
  final int startWeek;
  final int endWeek;
  final int weekType;
  final List<int> customWeeks; // non-empty overrides startWeek/endWeek/weekType
  final int colorIdx;
  final String customStart;
  final String customEnd;
  final String note;
  final bool reminderEnabled;

  int get endNode => startNode + step - 1;

  bool get hasCustomWeeks => customWeeks.isNotEmpty;

  Color get accentColor => kCoursePalette[colorIdx % kCoursePalette.length];

  String get weekTypeLabel {
    if (customWeeks.isNotEmpty) return formatCustomWeeksCompact(customWeeks);
    return switch (weekType) {
      1 => '单周',
      2 => '双周',
      _ => '全周',
    };
  }

  CourseItem copyWith({
    int? id,
    String? name,
    String? room,
    String? teacher,
    int? day,
    int? startNode,
    int? step,
    int? startWeek,
    int? endWeek,
    int? weekType,
    List<int>? customWeeks,
    int? colorIdx,
    String? customStart,
    String? customEnd,
    String? note,
    bool? reminderEnabled,
  }) {
    return CourseItem(
      id: id ?? this.id,
      name: name ?? this.name,
      room: room ?? this.room,
      teacher: teacher ?? this.teacher,
      day: day ?? this.day,
      startNode: startNode ?? this.startNode,
      step: step ?? this.step,
      startWeek: startWeek ?? this.startWeek,
      endWeek: endWeek ?? this.endWeek,
      weekType: weekType ?? this.weekType,
      customWeeks: customWeeks ?? this.customWeeks,
      colorIdx: colorIdx ?? this.colorIdx,
      customStart: customStart ?? this.customStart,
      customEnd: customEnd ?? this.customEnd,
      note: note ?? this.note,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
    );
  }

  factory CourseItem.fromJson(Map<String, dynamic> j) {
    final rawCustom = j['custom_weeks'] ?? j['customWeeks'];
    final parsedCustom = rawCustom is List
        ? (rawCustom
              .whereType<num>()
              .map((n) => n.toInt())
              .where((w) => w >= 1 && w <= kMaxWeeks)
              .toSet()
              .toList()
            ..sort())
        : const <int>[];
    return CourseItem(
      id: (j['id'] as num?)?.toInt() ?? 0,
      name: (j['name'] ?? '').toString(),
      room: (j['room'] ?? '').toString(),
      teacher: (j['teacher'] ?? '').toString(),
      day: ((j['day'] as num?)?.toInt() ?? 1).clamp(1, 7),
      startNode: ((j['start_node'] ?? j['startNode']) as num?)?.toInt() ?? 1,
      step: (j['step'] as num?)?.toInt() ?? 2,
      startWeek: ((j['start_week'] ?? j['startWeek']) as num?)?.toInt() ?? 1,
      endWeek: ((j['end_week'] ?? j['endWeek']) as num?)?.toInt() ?? 16,
      weekType: ((j['week_type'] ?? j['weekType']) as num?)?.toInt() ?? 0,
      customWeeks: parsedCustom,
      colorIdx: ((j['color_idx'] ?? j['colorIdx']) as num?)?.toInt() ?? 0,
      customStart: (j['custom_start'] ?? j['customStart'] ?? '').toString(),
      customEnd: (j['custom_end'] ?? j['customEnd'] ?? '').toString(),
      note: (j['note'] ?? '').toString(),
      reminderEnabled: j['reminder_enabled'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'room': room,
    'teacher': teacher,
    'day': day,
    'start_node': startNode,
    'step': step,
    'start_week': startWeek,
    'end_week': endWeek,
    'week_type': weekType,
    if (customWeeks.isNotEmpty) 'custom_weeks': customWeeks,
    'color_idx': colorIdx,
    'custom_start': customStart,
    'custom_end': customEnd,
    'note': note,
    'reminder_enabled': reminderEnabled,
  };
}

/// Single-day schedule override for holidays (no classes) or make-up days
/// (e.g. Saturday following Wednesday's timetable).
@immutable
class ScheduleDateOverride {
  const ScheduleDateOverride({
    this.isHolidayOff = false,
    this.remapToWeekday,
    this.remapToWeek,
    this.label = '',
  });

  final bool isHolidayOff;
  final int? remapToWeekday; // 1=Mon..7=Sun
  final int? remapToWeek; // optional 1..maxWeek override
  final String label;

  factory ScheduleDateOverride.fromJson(Map<String, dynamic> j) {
    final rawDay = (j['remap_to_weekday'] ?? j['remapToWeekday']) as num?;
    final rawWeek = (j['remap_to_week'] ?? j['remapToWeek']) as num?;
    return ScheduleDateOverride(
      isHolidayOff: j['is_holiday_off'] == true || j['isHolidayOff'] == true,
      remapToWeekday: rawDay?.toInt().clamp(1, 7),
      remapToWeek: rawWeek?.toInt().clamp(1, kMaxWeeks),
      label: (j['label'] ?? '').toString().trim(),
    );
  }

  Map<String, dynamic> toJson() => {
    'is_holiday_off': isHolidayOff,
    if (remapToWeekday != null) 'remap_to_weekday': remapToWeekday,
    if (remapToWeek != null) 'remap_to_week': remapToWeek,
    if (label.isNotEmpty) 'label': label,
  };
}

@immutable
class Timetable {
  const Timetable({
    required this.id,
    required this.termName,
    required this.startDate,
    this.maxWeek = 20,
    this.nodeCount = 12,
    this.showWeekend = false,
    this.showNonCurrentWeek = true,
    this.showTimeOnGrid = true,
    this.slotHeight = 56.0,
    required this.nodes,
    required this.items,
    this.dateOverrides = const {},
  });

  final String id;
  final String termName;
  final String startDate; // YYYY-MM-DD (Monday of Week 1)
  final int maxWeek;
  final int nodeCount;
  final bool showWeekend;
  final bool showNonCurrentWeek;
  final bool showTimeOnGrid;
  final double slotHeight;
  final List<ScheduleNode> nodes;
  final List<CourseItem> items;
  final Map<String, ScheduleDateOverride> dateOverrides;

  Timetable copyWith({
    String? id,
    String? termName,
    String? startDate,
    int? maxWeek,
    int? nodeCount,
    bool? showWeekend,
    bool? showNonCurrentWeek,
    bool? showTimeOnGrid,
    double? slotHeight,
    List<ScheduleNode>? nodes,
    List<CourseItem>? items,
    Map<String, ScheduleDateOverride>? dateOverrides,
  }) {
    return Timetable(
      id: id ?? this.id,
      termName: termName ?? this.termName,
      startDate: startDate ?? this.startDate,
      maxWeek: maxWeek ?? this.maxWeek,
      nodeCount: nodeCount ?? this.nodeCount,
      showWeekend: showWeekend ?? this.showWeekend,
      showNonCurrentWeek: showNonCurrentWeek ?? this.showNonCurrentWeek,
      showTimeOnGrid: showTimeOnGrid ?? this.showTimeOnGrid,
      slotHeight: slotHeight ?? this.slotHeight,
      nodes: nodes ?? this.nodes,
      items: items ?? this.items,
      dateOverrides: dateOverrides ?? this.dateOverrides,
    );
  }

  factory Timetable.fromJson(Map<String, dynamic> j) {
    final rawNodes = j['nodes'] is List ? j['nodes'] as List : const [];
    final rawItems = j['items'] is List ? j['items'] as List : const [];
    final rawOverrides = j['date_overrides'];
    final parsedOverrides = <String, ScheduleDateOverride>{};
    if (rawOverrides is Map) {
      for (final entry in rawOverrides.entries) {
        final normKey = normalizeDateStr(entry.key.toString());
        if (normKey.isNotEmpty && entry.value is Map) {
          parsedOverrides[normKey] = ScheduleDateOverride.fromJson(
            Map<String, dynamic>.from(entry.value as Map),
          );
        }
      }
    }
    final parsedNodes = [
      for (var i = 0; i < rawNodes.length; i++)
        if (rawNodes[i] is Map)
          ScheduleNode.fromJson(Map<String, dynamic>.from(rawNodes[i] as Map), i + 1),
    ];
    final nc = ((j['node_count'] as num?)?.toInt() ??
            (parsedNodes.isNotEmpty ? parsedNodes.length : 12))
        .clamp(6, kMaxNodes);
    final nodes = parsedNodes.length >= nc
        ? parsedNodes.take(nc).toList()
        : [
            ...parsedNodes,
            ...kDefaultNodes.skip(parsedNodes.length).take(nc - parsedNodes.length),
          ];

    return Timetable(
      id: (j['id'] ?? 'default').toString(),
      termName: (j['term_name'] ?? '我的课表').toString(),
      startDate: (j['start_date'] ?? '').toString(),
      maxWeek: ((j['max_week'] as num?)?.toInt() ?? 20).clamp(1, kMaxWeeks),
      nodeCount: nc,
      showWeekend: j['show_weekend'] == true,
      showNonCurrentWeek: j['show_non_current_week'] != false,
      showTimeOnGrid: j['show_time_on_grid'] != false,
      slotHeight: ((j['slot_height'] as num?)?.toDouble() ?? 56.0).clamp(44.0, 76.0),
      nodes: nodes,
      items: rawItems
          .whereType<Map>()
          .map((m) => CourseItem.fromJson(Map<String, dynamic>.from(m)))
          .toList(),
      dateOverrides: parsedOverrides,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'term_name': termName,
    'start_date': startDate,
    'max_week': maxWeek,
    'node_count': nodeCount,
    'show_weekend': showWeekend,
    'show_non_current_week': showNonCurrentWeek,
    'show_time_on_grid': showTimeOnGrid,
    'slot_height': slotHeight,
    'nodes': nodes.map((e) => e.toJson()).toList(),
    'items': items.map((e) => e.toJson()).toList(),
    if (dateOverrides.isNotEmpty)
      'date_overrides': {
        for (final e in dateOverrides.entries) e.key: e.value.toJson(),
      },
  };
}

enum DailyBriefMode { off, morning, evening }

@immutable
class ReminderSettings {
  const ReminderSettings({
    this.enabled = true,
    this.leadMinutes = 15,
    this.dailyBriefMode = DailyBriefMode.morning,
    this.morningBriefHour = 7,
    this.morningBriefMinute = 30,
    this.eveningBriefHour = 21,
    this.eveningBriefMinute = 30,
    this.dailyBriefFollowFirstClass = false,
    this.dailyBriefBeforeFirstMinutes = 45,
    this.ongoingNotificationEnabled = false,
  });

  final bool enabled;
  final int leadMinutes; // 5, 10, 15, 20, 30
  final DailyBriefMode dailyBriefMode;
  final int morningBriefHour;
  final int morningBriefMinute;
  final int eveningBriefHour;
  final int eveningBriefMinute;
  final bool dailyBriefFollowFirstClass;
  final int dailyBriefBeforeFirstMinutes; // 30, 45, 60, 90
  final bool ongoingNotificationEnabled;

  bool get dailyBriefEnabled => dailyBriefMode != DailyBriefMode.off;

  int get dailyBriefHour => dailyBriefMode == DailyBriefMode.evening
      ? eveningBriefHour
      : morningBriefHour;

  int get dailyBriefMinute => dailyBriefMode == DailyBriefMode.evening
      ? eveningBriefMinute
      : morningBriefMinute;

  String get morningBriefTimeText =>
      '${morningBriefHour.toString().padLeft(2, '0')}:${morningBriefMinute.toString().padLeft(2, '0')}';

  String get eveningBriefTimeText =>
      '${eveningBriefHour.toString().padLeft(2, '0')}:${eveningBriefMinute.toString().padLeft(2, '0')}';

  String get dailyBriefTimeText => dailyBriefMode == DailyBriefMode.evening
      ? eveningBriefTimeText
      : morningBriefTimeText;

  ReminderSettings copyWith({
    bool? enabled,
    int? leadMinutes,
    DailyBriefMode? dailyBriefMode,
    int? morningBriefHour,
    int? morningBriefMinute,
    int? eveningBriefHour,
    int? eveningBriefMinute,
    bool? dailyBriefFollowFirstClass,
    int? dailyBriefBeforeFirstMinutes,
    bool? ongoingNotificationEnabled,
  }) => ReminderSettings(
    enabled: enabled ?? this.enabled,
    leadMinutes: leadMinutes ?? this.leadMinutes,
    dailyBriefMode: dailyBriefMode ?? this.dailyBriefMode,
    morningBriefHour: morningBriefHour ?? this.morningBriefHour,
    morningBriefMinute: morningBriefMinute ?? this.morningBriefMinute,
    eveningBriefHour: eveningBriefHour ?? this.eveningBriefHour,
    eveningBriefMinute: eveningBriefMinute ?? this.eveningBriefMinute,
    dailyBriefFollowFirstClass:
        dailyBriefFollowFirstClass ?? this.dailyBriefFollowFirstClass,
    dailyBriefBeforeFirstMinutes:
        dailyBriefBeforeFirstMinutes ?? this.dailyBriefBeforeFirstMinutes,
    ongoingNotificationEnabled:
        ongoingNotificationEnabled ?? this.ongoingNotificationEnabled,
  );

  factory ReminderSettings.fromJson(Map<String, dynamic> j) {
    final legacyEnabled = j['daily_brief_enabled'] != false;
    final legacyHour = ((j['daily_brief_hour'] as num?)?.toInt() ?? 7).clamp(
      0,
      23,
    );
    final legacyMinute = ((j['daily_brief_minute'] as num?)?.toInt() ?? 30)
        .clamp(0, 59);

    final rawMode = (j['daily_brief_mode'] ?? '').toString();
    final mode = switch (rawMode) {
      'off' => DailyBriefMode.off,
      'morning' => DailyBriefMode.morning,
      'evening' => DailyBriefMode.evening,
      _ => !legacyEnabled
          ? DailyBriefMode.off
          : legacyHour >= 18
          ? DailyBriefMode.evening
          : DailyBriefMode.morning,
    };

    final mHour = ((j['morning_brief_hour'] as num?)?.toInt() ??
            (legacyHour < 18 ? legacyHour : 7))
        .clamp(5, 12);
    final mMin = ((j['morning_brief_minute'] as num?)?.toInt() ??
            (legacyHour < 18 ? legacyMinute : 30))
        .clamp(0, 59);
    final eHour = ((j['evening_brief_hour'] as num?)?.toInt() ??
            (legacyHour >= 18 ? legacyHour : 21))
        .clamp(18, 23);
    final eMin = ((j['evening_brief_minute'] as num?)?.toInt() ??
            (legacyHour >= 18 ? legacyMinute : 30))
        .clamp(0, 59);

    return ReminderSettings(
      enabled: j['enabled'] != false,
      leadMinutes: ((j['lead_minutes'] as num?)?.toInt() ?? 15).clamp(1, 120),
      dailyBriefMode: mode,
      morningBriefHour: mHour,
      morningBriefMinute: mMin,
      eveningBriefHour: eHour,
      eveningBriefMinute: eMin,
      dailyBriefFollowFirstClass: j['daily_brief_follow_first'] == true,
      dailyBriefBeforeFirstMinutes:
          ((j['daily_brief_before_first_minutes'] as num?)?.toInt() ?? 45)
              .clamp(10, 180),
      ongoingNotificationEnabled: j['ongoing_notification_enabled'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'lead_minutes': leadMinutes,
    'daily_brief_enabled': dailyBriefEnabled,
    'daily_brief_mode': dailyBriefMode.name,
    'daily_brief_hour': dailyBriefHour,
    'daily_brief_minute': dailyBriefMinute,
    'morning_brief_hour': morningBriefHour,
    'morning_brief_minute': morningBriefMinute,
    'evening_brief_hour': eveningBriefHour,
    'evening_brief_minute': eveningBriefMinute,
    'daily_brief_follow_first': dailyBriefFollowFirstClass,
    'daily_brief_before_first_minutes': dailyBriefBeforeFirstMinutes,
    'ongoing_notification_enabled': ongoingNotificationEnabled,
  };
}

@immutable
class WidgetSettings {
  const WidgetSettings({
    this.glassAlpha = 0.84,
    this.showTomorrowAfterFinish = true,
    this.hideFinishedToday = true,
    this.weekWidgetShowWeekend = false,
    this.showRoom = true,
    this.showTeacher = false,
  });

  final double glassAlpha; // 0.35..1.0
  final bool showTomorrowAfterFinish;
  final bool hideFinishedToday;
  final bool weekWidgetShowWeekend;
  final bool showRoom;
  final bool showTeacher;

  WidgetSettings copyWith({
    double? glassAlpha,
    bool? showTomorrowAfterFinish,
    bool? hideFinishedToday,
    bool? weekWidgetShowWeekend,
    bool? showRoom,
    bool? showTeacher,
  }) => WidgetSettings(
    glassAlpha: glassAlpha ?? this.glassAlpha,
    showTomorrowAfterFinish:
        showTomorrowAfterFinish ?? this.showTomorrowAfterFinish,
    hideFinishedToday: hideFinishedToday ?? this.hideFinishedToday,
    weekWidgetShowWeekend: weekWidgetShowWeekend ?? this.weekWidgetShowWeekend,
    showRoom: showRoom ?? this.showRoom,
    showTeacher: showTeacher ?? this.showTeacher,
  );

  factory WidgetSettings.fromJson(Map<String, dynamic> j) => WidgetSettings(
    glassAlpha: ((j['glass_alpha'] as num?)?.toDouble() ?? 0.84).clamp(0.35, 1.0),
    showTomorrowAfterFinish: j['show_tomorrow_after_finish'] != false,
    hideFinishedToday: j['hide_finished_today'] != false,
    weekWidgetShowWeekend: j['week_widget_show_weekend'] == true,
    showRoom: j['show_room'] != false,
    showTeacher: j['show_teacher'] == true,
  );

  Map<String, dynamic> toJson({int? accentColorArgb}) => {
    'glass_alpha': glassAlpha,
    'show_tomorrow_after_finish': showTomorrowAfterFinish,
    'hide_finished_today': hideFinishedToday,
    'week_widget_show_weekend': weekWidgetShowWeekend,
    'show_room': showRoom,
    'show_teacher': showTeacher,
    'accent_color': ?accentColorArgb,
  };
}

/// Formats sorted week numbers into compact ranges like `1-4, 7-12, 15周`.
String formatCustomWeeksCompact(List<int> weeks) {
  if (weeks.isEmpty) return '';
  final sorted = weeks.toSet().toList()..sort();
  final parts = <String>[];
  var runStart = sorted.first;
  var prev = sorted.first;
  for (var i = 1; i < sorted.length; i++) {
    final cur = sorted[i];
    if (cur == prev + 1) {
      prev = cur;
    } else {
      parts.add(runStart == prev ? '$runStart' : '$runStart-$prev');
      runStart = cur;
      prev = cur;
    }
  }
  parts.add(runStart == prev ? '$runStart' : '$runStart-$prev');
  return '${parts.join(', ')}周';
}

enum TermPhase { beforeTerm, inTerm, afterTerm, unset }

@immutable
class TermStatus {
  const TermStatus({
    required this.phase,
    required this.week,
    this.daysUntilStart = 0,
  });

  final TermPhase phase;
  final int week; // 1..maxWeek when inTerm, otherwise 0
  final int daysUntilStart; // > 0 when beforeTerm
}

TermStatus calcTermStatus(String startDate, int maxWeek, [DateTime? now]) {
  final start = parseDateStr(startDate);
  if (start == null) {
    return const TermStatus(phase: TermPhase.unset, week: 0);
  }
  final termMon = mondayOfWeek(start);
  final ref = now ?? DateTime.now();
  final refUtc = DateTime.utc(ref.year, ref.month, ref.day);
  final monUtc = DateTime.utc(termMon.year, termMon.month, termMon.day);
  final startUtc = DateTime.utc(start.year, start.month, start.day);
  final diffFromMon = refUtc.difference(monUtc).inDays;
  if (diffFromMon < 0) {
    final daysUntil = startUtc.difference(refUtc).inDays;
    return TermStatus(
      phase: TermPhase.beforeTerm,
      week: 0,
      daysUntilStart: daysUntil > 0 ? daysUntil : -diffFromMon,
    );
  }
  final week = diffFromMon ~/ 7 + 1;
  if (week > math.max(1, maxWeek)) {
    return const TermStatus(phase: TermPhase.afterTerm, week: 0);
  }
  return TermStatus(phase: TermPhase.inTerm, week: week);
}

// ---- Schedule Time & Week Calculations ----

int hashCourseColor(String name) {
  var h = 2166136261;
  for (var i = 0; i < name.length; i++) {
    h ^= name.codeUnitAt(i);
    h = (h * 16777619) & 0xFFFFFFFF;
  }
  return h % kCoursePalette.length;
}

int parseHhMmToMin(String? raw) {
  if (raw == null) return -1;
  final m = RegExp(r'^(\d{1,2}):(\d{1,2})$').firstMatch(raw.trim());
  if (m == null) return -1;
  final hh = int.tryParse(m.group(1)!) ?? -1;
  final mm = int.tryParse(m.group(2)!) ?? -1;
  if (hh < 0 || hh > 23 || mm < 0 || mm > 59) return -1;
  return hh * 60 + mm;
}

String padHhMm(String? raw, [String fallback = '08:00']) {
  if (raw == null || raw.trim().isEmpty) return fallback;
  final m = RegExp(r'^(\d{1,2}):(\d{1,2})').firstMatch(raw.trim());
  if (m == null) return fallback;
  final hh = (int.tryParse(m.group(1)!) ?? 0).clamp(0, 23);
  final mm = (int.tryParse(m.group(2)!) ?? 0).clamp(0, 59);
  return '${hh.toString().padLeft(2, '0')}:${mm.toString().padLeft(2, '0')}';
}

String normalizeDateStr(String? raw) {
  if (raw == null) return '';
  final m = RegExp(r'(\d{4})[-/](\d{1,2})[-/](\d{1,2})').firstMatch(raw.trim());
  if (m == null) return '';
  final mo = int.parse(m.group(2)!).toString().padLeft(2, '0');
  final d = int.parse(m.group(3)!).toString().padLeft(2, '0');
  return '${m.group(1)}-$mo-$d';
}

DateTime? parseDateStr(String raw) {
  final norm = normalizeDateStr(raw);
  if (norm.isEmpty) return null;
  final parts = norm.split('-').map(int.parse).toList();
  return DateTime(parts[0], parts[1], parts[2]);
}

String formatDateStr(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Computes the Monday of the week containing [date].
DateTime mondayOfWeek(DateTime date) {
  final dayOnly = DateTime(date.year, date.month, date.day);
  return dayOnly.subtract(Duration(days: dayOnly.weekday - 1));
}

/// Computes the 1-based semester week for [now].
/// Returns 0 if outside [1, maxWeek] or if [startDate] is invalid.
int calcCurrentWeek(String startDate, int maxWeek, [DateTime? now]) {
  final start = parseDateStr(startDate);
  if (start == null) return 0;
  final termMon = mondayOfWeek(start);
  final ref = now ?? DateTime.now();
  final refUtc = DateTime.utc(ref.year, ref.month, ref.day);
  final monUtc = DateTime.utc(termMon.year, termMon.month, termMon.day);
  final diffDays = refUtc.difference(monUtc).inDays;
  if (diffDays < 0) return 0;
  final week = diffDays ~/ 7 + 1;
  if (week > math.max(1, maxWeek)) return 0;
  return week;
}

/// Returns the Monday date for 1-based [week] of [timetable].
DateTime? weekMondayFor(Timetable timetable, int week) {
  final start = parseDateStr(timetable.startDate);
  if (start == null) return null;
  return mondayOfWeek(start).add(Duration(days: (week - 1) * 7));
}

bool isCourseActiveInWeek(CourseItem item, int week) {
  if (week <= 0) return true;
  if (item.customWeeks.isNotEmpty) {
    return item.customWeeks.contains(week);
  }
  if (week < item.startWeek || week > item.endWeek) return false;
  if (item.weekType == 1 && week % 2 == 0) return false;
  if (item.weekType == 2 && week % 2 == 1) return false;
  return true;
}

({String start, String end}) resolveCourseTimeRange(
  CourseItem item,
  List<ScheduleNode> nodes,
) {
  final cs = item.customStart.trim();
  final ce = item.customEnd.trim();
  if (cs.isNotEmpty && ce.isNotEmpty) return (start: cs, end: ce);
  final list = nodes.isEmpty ? kDefaultNodes : nodes;
  final sIdx = (item.startNode - 1).clamp(0, list.length - 1);
  final eIdx = (item.startNode + item.step - 2).clamp(sIdx, list.length - 1);
  return (start: list[sIdx].start, end: list[eIdx].end);
}

enum CourseLivePhase { ongoing, upcoming, finished }

@immutable
class ResolvedCourseOccurrence {
  const ResolvedCourseOccurrence({
    required this.course,
    required this.startTime,
    required this.endTime,
    required this.startMinutes,
    required this.endMinutes,
    required this.phase,
    required this.progress,
    required this.minutesUntilStart,
    required this.minutesRemaining,
  });

  final CourseItem course;
  final String startTime;
  final String endTime;
  final int startMinutes;
  final int endMinutes;
  final CourseLivePhase phase;
  final double progress;
  final int minutesUntilStart;
  final int minutesRemaining;
}

List<ResolvedCourseOccurrence> coursesForDate(
  Timetable timetable,
  DateTime date, {
  DateTime? now,
}) {
  final ref = now ?? DateTime.now();
  final dateKey = formatDateStr(date);
  final override = timetable.dateOverrides[dateKey];
  if (override != null && override.isHolidayOff) {
    return const [];
  }

  final termStatus = calcTermStatus(timetable.startDate, timetable.maxWeek, date);
  if (override == null &&
      (termStatus.phase == TermPhase.beforeTerm ||
          termStatus.phase == TermPhase.afterTerm)) {
    return const [];
  }

  final effectiveWeek =
      override?.remapToWeek ?? (termStatus.week > 0 ? termStatus.week : 1);
  final weekday = override?.remapToWeekday ?? date.weekday; // 1..7
  final isToday =
      date.year == ref.year && date.month == ref.month && date.day == ref.day;
  final isPastDay = DateTime(date.year, date.month, date.day)
      .isBefore(DateTime(ref.year, ref.month, ref.day));
  final nowMin = ref.hour * 60 + ref.minute;

  final active = timetable.items
      .where((c) => c.day == weekday && isCourseActiveInWeek(c, effectiveWeek))
      .toList()
    ..sort((a, b) => a.startNode.compareTo(b.startNode));

  return [
    for (final c in active)
      () {
        final range = resolveCourseTimeRange(c, timetable.nodes);
        final sMin = parseHhMmToMin(range.start);
        final eMin = parseHhMmToMin(range.end);
        final safeS = sMin >= 0 ? sMin : 8 * 60;
        final safeE = eMin > safeS ? eMin : safeS + 90;
        final CourseLivePhase phase;
        double progress = 0;
        int untilStart = 0;
        int remaining = 0;
        if (isPastDay) {
          phase = CourseLivePhase.finished;
          progress = 1.0;
        } else if (!isToday) {
          phase = CourseLivePhase.upcoming;
          untilStart = safeS;
        } else if (nowMin < safeS) {
          phase = CourseLivePhase.upcoming;
          untilStart = safeS - nowMin;
        } else if (nowMin < safeE) {
          phase = CourseLivePhase.ongoing;
          remaining = safeE - nowMin;
          progress = ((nowMin - safeS) / math.max(1, safeE - safeS))
              .clamp(0.0, 1.0);
        } else {
          phase = CourseLivePhase.finished;
          progress = 1.0;
        }
        return ResolvedCourseOccurrence(
          course: c,
          startTime: range.start,
          endTime: range.end,
          startMinutes: safeS,
          endMinutes: safeE,
          phase: phase,
          progress: progress,
          minutesUntilStart: untilStart,
          minutesRemaining: remaining,
        );
      }(),
  ];
}

/// Builds a rich, realistic demo university timetable anchored around the
/// current week (Week 6 by default) so first launch feels immediately alive.
Timetable createDemoTimetable({DateTime? now}) {
  final ref = now ?? DateTime.now();
  // Anchor semester start 5 weeks before this Monday so today is Week 6.
  final startMon = mondayOfWeek(ref).subtract(const Duration(days: 5 * 7));
  return Timetable(
    id: 'demo_semester',
    termName: '${ref.year} 秋季学期',
    startDate: formatDateStr(startMon),
    maxWeek: 18,
    nodeCount: 12,
    showWeekend: false,
    showNonCurrentWeek: true,
    showTimeOnGrid: true,
    slotHeight: 56.0,
    nodes: kDefaultNodes.take(12).toList(),
    items: const [
      CourseItem(
        id: 1,
        name: '高等数学（上）',
        room: '教A-301',
        teacher: '林致远',
        day: 1,
        startNode: 1,
        step: 2,
        startWeek: 1,
        endWeek: 16,
        colorIdx: 0,
        note: '携带习题册，每周一交作业',
      ),
      CourseItem(
        id: 2,
        name: '数据结构与算法',
        room: '信息楼 B204',
        teacher: '陈思明',
        day: 1,
        startNode: 5,
        step: 2,
        startWeek: 1,
        endWeek: 16,
        colorIdx: 3,
      ),
      CourseItem(
        id: 3,
        name: '大学物理实验',
        room: '实验楼 402',
        teacher: '周海燕',
        day: 1,
        startNode: 9,
        step: 2,
        startWeek: 2,
        endWeek: 16,
        weekType: 2,
        colorIdx: 11,
        note: '双周实验课，提前预习实验报告',
      ),
      CourseItem(
        id: 4,
        name: '大学英语听说',
        room: '外语楼 208',
        teacher: 'Emma Wu',
        day: 2,
        startNode: 3,
        step: 2,
        startWeek: 1,
        endWeek: 16,
        colorIdx: 1,
      ),
      CourseItem(
        id: 5,
        name: '操作系统原理',
        room: '计科楼 105',
        teacher: '陆明辉',
        day: 2,
        startNode: 5,
        step: 2,
        startWeek: 1,
        endWeek: 16,
        colorIdx: 2,
      ),
      CourseItem(
        id: 6,
        name: '线性代数',
        room: '教B-102',
        teacher: '王静茹',
        day: 3,
        startNode: 1,
        step: 2,
        startWeek: 1,
        endWeek: 14,
        colorIdx: 4,
      ),
      CourseItem(
        id: 7,
        name: '嵌入式系统设计',
        room: '工程中心 312',
        teacher: '赵子轩',
        day: 3,
        startNode: 5,
        step: 3,
        startWeek: 1,
        endWeek: 16,
        colorIdx: 5,
        note: '自带开发板与 Type-C 数据线',
      ),
      CourseItem(
        id: 8,
        name: '高等数学（上）',
        room: '教A-301',
        teacher: '林致远',
        day: 4,
        startNode: 1,
        step: 2,
        startWeek: 1,
        endWeek: 16,
        colorIdx: 0,
      ),
      CourseItem(
        id: 9,
        name: '数字逻辑与电路',
        room: '电信楼 215',
        teacher: '许嘉诚',
        day: 4,
        startNode: 3,
        step: 2,
        startWeek: 1,
        endWeek: 16,
        colorIdx: 8,
      ),
      CourseItem(
        id: 10,
        name: '美学与交互设计导论',
        room: '艺术楼 108',
        teacher: '苏婉清',
        day: 4,
        startNode: 9,
        step: 2,
        startWeek: 1,
        endWeek: 12,
        colorIdx: 7,
      ),
      CourseItem(
        id: 11,
        name: '数据结构上机实训',
        room: '机房 C305',
        teacher: '陈思明',
        day: 5,
        startNode: 3,
        step: 2,
        startWeek: 1,
        endWeek: 16,
        colorIdx: 3,
      ),
      CourseItem(
        id: 12,
        name: '羽毛球俱乐部',
        room: '综合体育馆 2F',
        teacher: '韩教练',
        day: 5,
        startNode: 7,
        step: 2,
        startWeek: 1,
        endWeek: 16,
        colorIdx: 9,
      ),
      CourseItem(
        id: 13,
        name: '创新创业研讨课',
        room: '众创空间 A1',
        teacher: '李博',
        day: 2,
        startNode: 9,
        step: 2,
        startWeek: 7,
        endWeek: 15,
        weekType: 1,
        colorIdx: 10,
        note: '第7周起单周开课',
      ),
    ],
  );
}
