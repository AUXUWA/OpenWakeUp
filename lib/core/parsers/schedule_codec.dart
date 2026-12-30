import 'dart:convert';
import 'dart:math' as math;

import '../models/schedule_models.dart';

/// Bidirectional schedule codec supporting:
/// - WakeUp `.wakeup_schedule` (5-line JSON format) — import & export
/// - RFC 5545 iCalendar `.ics` — import & export (with VALARM)
/// - OpenWakeUp native JSON — import & export
/// - Flat JSON course arrays — import

int _toInt(Object? v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v.trim()) ?? fallback;
  return fallback;
}

List<ScheduleNode> _buildNodes(List<dynamic> rawNodes, int? nodeCountHint) {
  final byNum = <int, ({String start, String end})>{};
  var maxValid = 0;
  for (var i = 0; i < rawNodes.length; i++) {
    final src = rawNodes[i];
    if (src is! Map) continue;
    final nNum = _toInt(src['node'], i + 1);
    if (nNum < 1 || nNum > kMaxNodes) continue;
    final st = padHhMm((src['start'] ?? src['startTime'] ?? '').toString(), '');
    final et = padHhMm((src['end'] ?? src['endTime'] ?? '').toString(), '');
    if (st.isNotEmpty && et.isNotEmpty && et.compareTo(st) > 0) {
      byNum[nNum] = (start: st, end: et);
      if (nNum > maxValid) maxValid = nNum;
    }
  }
  final count = (nodeCountHint ?? (maxValid > 0 ? maxValid : 12)).clamp(
    6,
    kMaxNodes,
  );
  return [
    for (var i = 0; i < count; i++)
      ScheduleNode(
        node: i + 1,
        start: byNum[i + 1]?.start ?? kDefaultNodes[i].start,
        end: byNum[i + 1]?.end ?? kDefaultNodes[i].end,
      ),
  ];
}

CourseItem _clampCourse(Map<String, dynamic> raw, int fallbackId, int maxNodes) {
  final nameRaw = (raw['name'] ?? '未命名课程').toString().trim();
  final name = nameRaw.isEmpty ? '未命名课程' : nameRaw;
  final startNode = _toInt(raw['start_node'], 1).clamp(1, maxNodes);
  final step = _toInt(raw['step'], 2).clamp(1, maxNodes - startNode + 1);
  final startWeek = _toInt(raw['start_week'], 1).clamp(1, kMaxWeeks);
  final endWeek = _toInt(raw['end_week'], startWeek).clamp(startWeek, kMaxWeeks);
  final day = _toInt(raw['day'], 1).clamp(1, 7);
  final wt = _toInt(raw['week_type']);
  final weekType = (wt == 1 || wt == 2) ? wt : 0;
  final rawColor = raw['color_idx'];
  final colorIdx =
      rawColor is num && rawColor >= 0 && rawColor < kCoursePalette.length
      ? rawColor.toInt()
      : hashCourseColor(name);

  final rawCustom = raw['custom_weeks'] ?? raw['customWeeks'];
  final customWeeks = rawCustom is List
      ? (rawCustom
            .whereType<num>()
            .map((n) => n.toInt())
            .where((w) => w >= 1 && w <= kMaxWeeks)
            .toSet()
            .toList()
          ..sort())
      : const <int>[];

  return CourseItem(
    id: _toInt(raw['id']) > 0 ? _toInt(raw['id']) : fallbackId,
    name: name.length > 64 ? name.substring(0, 64) : name,
    room: (raw['room'] ?? '').toString().trim(),
    teacher: (raw['teacher'] ?? '').toString().trim(),
    day: day,
    startNode: startNode,
    step: step,
    startWeek: startWeek,
    endWeek: endWeek,
    weekType: weekType,
    customWeeks: customWeeks,
    colorIdx: colorIdx,
    customStart: raw['custom_start'] != null
        ? padHhMm(raw['custom_start'].toString(), '')
        : '',
    customEnd: raw['custom_end'] != null
        ? padHhMm(raw['custom_end'].toString(), '')
        : '',
    note: (raw['note'] ?? '').toString().trim(),
    reminderEnabled: raw['reminder_enabled'] != false,
  );
}

List<CourseItem> _mapWakeupRows(
  List<Map<String, dynamic>> rows,
  Map<String, int> colorMap,
  int maxNodes,
  int maxWeek,
) {
  final items = <CourseItem>[];
  var nextId = 1;
  for (final r in rows) {
    final cid = (r['id'] ?? '').toString();
    final name = (r['courseName'] ?? r['name'] ?? '').toString().trim();
    if (name.isEmpty && cid.isEmpty) continue;
    final displayName = name.isNotEmpty
        ? name
        : '课程 ${cid.isNotEmpty ? cid : nextId}';
    final colorIdx = colorMap.putIfAbsent(
      displayName,
      () => hashCourseColor(displayName),
    );
    final startNode = _toInt(
      r['startNode'] ?? r['start_node'],
      1,
    ).clamp(1, maxNodes);
    final step = _toInt(r['step'], 2).clamp(1, maxNodes - startNode + 1);
    final startWeek = _toInt(r['startWeek'] ?? r['start_week'], 1)
        .clamp(1, kMaxWeeks);
    final endWeek = _toInt(
      r['endWeek'] ?? r['end_week'],
      maxWeek,
    ).clamp(startWeek, kMaxWeeks);
    final wt = _toInt(r['type'] ?? r['week_type']);
    final ownTime = r['ownTime'] == true;
    items.add(
      _clampCourse(
        {
          'id': nextId++,
          'name': displayName,
          'room': (r['room'] ?? '').toString(),
          'teacher': (r['teacher'] ?? '').toString(),
          'day': _toInt(r['day'], 1),
          'start_node': startNode,
          'step': step,
          'start_week': startWeek,
          'end_week': endWeek,
          'week_type': (wt == 1 || wt == 2) ? wt : 0,
          'custom_weeks': r['custom_weeks'] ?? r['customWeeks'],
          'color_idx': r['color_idx'] ?? colorIdx,
          'custom_start': ownTime
              ? (r['startTime'] ?? '').toString()
              : (r['custom_start'] ?? '').toString(),
          'custom_end': ownTime
              ? (r['endTime'] ?? '').toString()
              : (r['custom_end'] ?? '').toString(),
          'note': (r['note'] ?? '').toString(),
        },
        nextId,
        maxNodes,
      ),
    );
  }
  return items;
}

String _unescapeIcs(String s) => s
    .replaceAll(RegExp(r'\\n', caseSensitive: false), '\n')
    .replaceAll(r'\,', ',')
    .replaceAll(r'\;', ';')
    .replaceAll(r'\\', r'\');

({DateTime dt, DateTime dayUtc, int hh, int mm})? _parseIcsDt(String val) {
  final m = RegExp(
    r'^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2})(Z)?)?',
  ).firstMatch(val.trim());
  if (m == null) return null;
  final y = int.parse(m.group(1)!);
  final mo = int.parse(m.group(2)!);
  final d = int.parse(m.group(3)!);
  final hh = m.group(4) != null ? int.parse(m.group(4)!) : 0;
  final mm = m.group(5) != null ? int.parse(m.group(5)!) : 0;
  final ss = m.group(6) != null ? int.parse(m.group(6)!) : 0;
  final isUtc = m.group(7) != null;
  final raw = DateTime.utc(y, mo, d, hh, mm, ss);
  final dt = isUtc ? raw.add(const Duration(hours: 8)) : raw;
  return (
    dt: dt,
    dayUtc: DateTime.utc(dt.year, dt.month, dt.day),
    hh: dt.hour,
    mm: dt.minute,
  );
}

Timetable _parseIcs(String text, {String? id}) {
  final unfolded = text.replaceAll(RegExp(r'\r?\n[ \t]'), '');
  final rawLines = unfolded.split(RegExp(r'\r?\n'));
  final events = <Map<String, dynamic>>[];
  Map<String, dynamic>? cur;
  var inAlarm = false;

  for (final raw in rawLines) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    if (line == 'BEGIN:VEVENT') {
      cur = {};
      inAlarm = false;
      continue;
    }
    if (line == 'END:VEVENT') {
      if (cur != null && cur['summary'] != null && cur['dtstart'] != null) {
        events.add(cur);
      }
      cur = null;
      inAlarm = false;
      continue;
    }
    if (cur == null) continue;
    if (line == 'BEGIN:VALARM') {
      inAlarm = true;
      continue;
    }
    if (line == 'END:VALARM') {
      inAlarm = false;
      continue;
    }
    if (inAlarm) continue;
    final ci = line.indexOf(':');
    if (ci < 0) continue;
    final key = line.substring(0, ci).split(';').first.toUpperCase();
    final val = line.substring(ci + 1);
    if (key == 'SUMMARY') {
      cur['summary'] = _unescapeIcs(val).trim();
    } else if (key == 'DTSTART') {
      cur['dtstart'] = _parseIcsDt(val);
    } else if (key == 'DTEND') {
      cur['dtend'] = _parseIcsDt(val);
    } else if (key == 'RRULE') {
      cur['rrule'] = val;
    } else if (key == 'LOCATION') {
      cur['location'] = _unescapeIcs(val).trim();
    } else if (key == 'DESCRIPTION') {
      cur['description'] = _unescapeIcs(val);
    }
  }
  if (events.isEmpty) {
    throw const FormatException('ICS 文件中未找到有效课程事件');
  }

  var minDay =
      (events.first['dtstart'] as ({DateTime dt, DateTime dayUtc, int hh, int mm}))
          .dayUtc;
  for (final ev in events) {
    final d =
        (ev['dtstart'] as ({DateTime dt, DateTime dayUtc, int hh, int mm}))
            .dayUtc;
    if (d.isBefore(minDay)) minDay = d;
  }
  final termMon = minDay.subtract(Duration(days: minDay.weekday - 1));
  final startDate =
      '${termMon.year}-${termMon.month.toString().padLeft(2, '0')}-${termMon.day.toString().padLeft(2, '0')}';

  final items = <CourseItem>[];
  var maxEndW = 16;
  var maxEndNode = 10;

  for (final ev in events) {
    final ds =
        ev['dtstart'] as ({DateTime dt, DateTime dayUtc, int hh, int mm});
    final de =
        ev['dtend'] as ({DateTime dt, DateTime dayUtc, int hh, int mm})?;
    final day = ds.dayUtc.weekday;
    final sw = (ds.dayUtc.difference(termMon).inDays ~/ 7 + 1).clamp(1, kMaxWeeks);
    var ew = sw;
    var interval = 1;
    final rrule = ev['rrule'] as String?;
    if (rrule != null) {
      final im = RegExp(r'INTERVAL=(\d+)', caseSensitive: false)
          .firstMatch(rrule);
      if (im != null) interval = math.max(1, int.parse(im.group(1)!));
      final um = RegExp(r'UNTIL=([0-9TZ]+)', caseSensitive: false)
          .firstMatch(rrule);
      final cm = RegExp(r'COUNT=(\d+)', caseSensitive: false)
          .firstMatch(rrule);
      if (um != null) {
        final udt = _parseIcsDt(um.group(1)!);
        if (udt != null && !udt.dt.isBefore(ds.dt)) {
          var last = ds.dt;
          final stepDur = Duration(days: interval * 7);
          while (!last.add(stepDur).isAfter(udt.dt)) {
            last = last.add(stepDur);
          }
          final lastDay = DateTime.utc(last.year, last.month, last.day);
          ew = (lastDay.difference(termMon).inDays ~/ 7 + 1)
              .clamp(sw, kMaxWeeks);
        }
      } else if (cm != null) {
        final count = math.max(1, int.parse(cm.group(1)!));
        ew = (sw + (count - 1) * interval).clamp(sw, kMaxWeeks);
      }
    }
    final wt = interval == 2 ? (sw.isOdd ? 1 : 2) : 0;
    var snode = 1;
    var step = 2;
    var room = '';
    var teacher = '';
    final desc = ev['description'] as String?;
    final dlines =
        desc != null ? desc.split(RegExp(r'\r?\n')) : const <String>[];
    final nm = dlines.isNotEmpty
        ? RegExp(r'第\s*(\d+)\s*(?:[-~到至]\s*(\d+))?\s*节')
            .firstMatch(dlines[0])
        : null;
    if (nm != null) {
      snode = int.parse(nm.group(1)!).clamp(1, kMaxNodes);
      final enode = nm.group(2) != null
          ? int.parse(nm.group(2)!).clamp(snode, kMaxNodes)
          : snode;
      step = (enode - snode + 1).clamp(1, 6);
      room = dlines.length > 1 ? dlines[1].trim() : '';
      teacher = dlines.length > 2 ? dlines[2].trim() : '';
    } else {
      final startMin = ds.hh * 60 + ds.mm;
      var best = 1;
      var bestDiff = 1 << 30;
      for (var i = 0; i < kDefaultNodes.length; i++) {
        final nMin = parseHhMmToMin(kDefaultNodes[i].start);
        if (nMin >= 0 && (nMin - startMin).abs() < bestDiff) {
          bestDiff = (nMin - startMin).abs();
          best = i + 1;
        }
      }
      snode = best;
      if (de != null) {
        final dur = (de.hh * 60 + de.mm) - startMin;
        step = (dur / 50).round().clamp(1, 6);
      }
      room = (ev['location'] ?? '').toString();
    }
    if (ew > maxEndW) maxEndW = ew;
    if (snode + step - 1 > maxEndNode) maxEndNode = snode + step - 1;
    final summary = ev['summary'].toString();
    items.add(
      _clampCourse(
        {
          'id': items.length + 1,
          'name': summary,
          'room': room,
          'teacher': teacher,
          'day': day,
          'start_node': snode,
          'step': step,
          'start_week': sw,
          'end_week': ew,
          'week_type': wt,
          'color_idx': hashCourseColor(summary),
        },
        items.length + 1,
        kMaxNodes,
      ),
    );
  }
  final nc = maxEndNode.clamp(12, kMaxNodes);
  return Timetable(
    id: id ?? 'imp_${DateTime.now().millisecondsSinceEpoch}',
    termName: 'ICS 导入课表',
    startDate: startDate,
    maxWeek: maxEndW.clamp(1, kMaxWeeks),
    nodeCount: nc,
    showWeekend: items.any((it) => it.day > 5),
    nodes: kDefaultNodes.take(nc).toList(),
    items: items,
  );
}

/// Parses `.wakeup_schedule` (5-line JSON), `.ics` iCalendar, OpenWakeUp JSON,
/// or a flat course array into a [Timetable].
Timetable parseScheduleImport(String rawText, {String? id}) {
  final text = rawText.replaceFirst(RegExp(r'^\uFEFF'), '').trim();
  if (text.isEmpty) {
    throw const FormatException('导入内容为空');
  }
  if (RegExp(r'BEGIN:VCALENDAR', caseSensitive: false).hasMatch(text)) {
    return _parseIcs(text, id: id);
  }
  // Auto-heal partial .ics pasted without BEGIN:VCALENDAR / first BEGIN:VEVENT
  if (RegExp(r'END:VEVENT', caseSensitive: false).hasMatch(text) &&
      RegExp(r'SUMMARY:', caseSensitive: false).hasMatch(text)) {
    final normalized = text.startsWith('BEGIN:VEVENT')
        ? 'BEGIN:VCALENDAR\nVERSION:2.0\n$text'
        : 'BEGIN:VCALENDAR\nVERSION:2.0\nBEGIN:VEVENT\n$text';
    return _parseIcs(normalized, id: id);
  }

  final lines = text
      .split(RegExp(r'\r?\n'))
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();

  // Format A: WakeUp 5-line JSON lines
  if (lines.length >= 5 &&
      lines[0].startsWith('{') &&
      lines[1].startsWith('[')) {
    final nodesArr = jsonDecode(lines[1]) as List<dynamic>;
    final tableCfg = jsonDecode(lines[2]) as Map<String, dynamic>;
    final courseDefs = (jsonDecode(lines[3]) as List<dynamic>)
        .whereType<Map<String, dynamic>>()
        .toList();
    final courseEntries = (jsonDecode(lines[4]) as List<dynamic>)
        .whereType<Map<String, dynamic>>()
        .toList();

    final maxWeek = _toInt(tableCfg['maxWeek'], 20).clamp(1, kMaxWeeks);
    final hint = _toInt(tableCfg['nodes']);
    final nodes = _buildNodes(nodesArr, hint >= 6 ? hint : null);

    final defById = <String, Map<String, dynamic>>{};
    final colorMap = <String, int>{};
    for (final def in courseDefs) {
      final cid = (def['id'] ?? '').toString();
      final name = (def['courseName'] ?? '').toString().trim();
      if (cid.isNotEmpty) defById[cid] = def;
      if (name.isNotEmpty) {
        colorMap.putIfAbsent(name, () => hashCourseColor(name));
      }
    }

    final merged = <Map<String, dynamic>>[];
    for (final entry in courseEntries) {
      final def = defById[(entry['id'] ?? '').toString()];
      merged.add({
        ...?def,
        ...entry,
        'courseName':
            def?['courseName'] ?? entry['courseName'] ?? entry['name'] ?? '',
      });
    }

    final items = _mapWakeupRows(merged, colorMap, nodes.length, maxWeek);
    final rawTerm = (tableCfg['tableName'] ?? 'WakeUp 课表').toString().trim();
    return Timetable(
      id: id ?? 'wk_${DateTime.now().millisecondsSinceEpoch}',
      termName: rawTerm.isEmpty ? 'WakeUp 课表' : rawTerm,
      startDate: normalizeDateStr((tableCfg['startDate'] ?? '').toString()),
      maxWeek: maxWeek,
      nodeCount: nodes.length,
      showWeekend:
          tableCfg['showSat'] == true ||
          tableCfg['showSun'] == true ||
          items.any((it) => it.day > 5),
      nodes: nodes,
      items: items,
    );
  }

  // Format B / C: JSON object or flat array (auto-heal hard-wrapped chat copies)
  Object? parsed;
  try {
    parsed = jsonDecode(text);
  } on FormatException {
    final healed = text.replaceAll(RegExp(r'\r?\n\s*'), '');
    parsed = jsonDecode(healed);
  }
  if (parsed is List) {
    final colorMap = <String, int>{};
    final items = _mapWakeupRows(
      parsed.whereType<Map<String, dynamic>>().toList(),
      colorMap,
      12,
      20,
    );
    return Timetable(
      id: id ?? 'arr_${DateTime.now().millisecondsSinceEpoch}',
      termName: '导入课表',
      startDate: formatDateStr(mondayOfWeek(DateTime.now())),
      maxWeek: 20,
      nodeCount: 12,
      showWeekend: items.any((it) => it.day > 5),
      nodes: kDefaultNodes.take(12).toList(),
      items: items,
    );
  }

  if (parsed is Map<String, dynamic>) {
    final rawNodes = parsed['nodes'] is List ? parsed['nodes'] as List : const [];
    final maxWeek = _toInt(parsed['max_week'] ?? parsed['maxWeek'], 20)
        .clamp(1, kMaxWeeks);
    final ncHint = _toInt(parsed['node_count'] ?? parsed['nodeCount']);
    final nodes = _buildNodes(rawNodes, ncHint >= 6 ? ncHint : null);
    final rawItems = parsed['items'] is List
        ? parsed['items'] as List
        : parsed['courses'] is List
        ? parsed['courses'] as List
        : const [];
    final colorMap = <String, int>{};
    final items = _mapWakeupRows(
      rawItems.whereType<Map<String, dynamic>>().toList(),
      colorMap,
      nodes.length,
      maxWeek,
    );
    final rawTerm =
        (parsed['term_name'] ?? parsed['termName'] ?? '我的课表').toString().trim();
    final rawOverrides = parsed['date_overrides'];
    final dateOverrides = <String, ScheduleDateOverride>{};
    if (rawOverrides is Map) {
      for (final entry in rawOverrides.entries) {
        final normKey = normalizeDateStr(entry.key.toString());
        if (normKey.isNotEmpty && entry.value is Map) {
          dateOverrides[normKey] = ScheduleDateOverride.fromJson(
            Map<String, dynamic>.from(entry.value as Map),
          );
        }
      }
    }
    return Timetable(
      id: id ?? 'json_${DateTime.now().millisecondsSinceEpoch}',
      termName: rawTerm.isEmpty ? '我的课表' : rawTerm,
      startDate: normalizeDateStr(
        (parsed['start_date'] ?? parsed['startDate'] ?? '').toString(),
      ),
      maxWeek: maxWeek,
      nodeCount: nodes.length,
      showWeekend: parsed.containsKey('show_weekend')
          ? parsed['show_weekend'] == true
          : items.any((it) => it.day > 5),
      nodes: nodes,
      items: items,
      dateOverrides: dateOverrides,
    );
  }

  throw const FormatException('无法识别的课表格式，请粘贴 .wakeup_schedule、.ics 或 JSON');
}

/// Exports [timetable] to WakeUp's exact 5-line `.wakeup_schedule` format.
String exportToWakeupFormat(Timetable timetable) {
  final line0 = jsonEncode({
    'courseLen': 45,
    'id': 1,
    'name': 'OpenWakeUp',
    'sameBreakLen': false,
    'sameLen': true,
    'theBreakLen': 10,
  });

  final line1 = jsonEncode([
    for (final n in timetable.nodes)
      {
        'node': n.node,
        'startTime': n.start,
        'endTime': n.end,
        'timeTable': 1,
      },
  ]);

  final line2 = jsonEncode({
    'background': '',
    'courseTextColor': -1,
    'id': 1,
    'itemAlpha': 80,
    'itemHeight': timetable.slotHeight.round(),
    'itemTextSize': 12,
    'maxWeek': timetable.maxWeek,
    'nodes': timetable.nodeCount,
    'showOtherWeekCourse': timetable.showNonCurrentWeek,
    'showSat': timetable.showWeekend,
    'showSun': timetable.showWeekend,
    'showTime': timetable.showTimeOnGrid,
    'startDate': timetable.startDate,
    'strokeColor': -2130706433,
    'sundayFirst': false,
    'tableName': timetable.termName,
    'textColor': -16777216,
    'timeTable': 1,
    'type': 0,
    'widgetCourseTextColor': -1,
    'widgetItemAlpha': 80,
    'widgetItemHeight': 64,
    'widgetItemTextSize': 12,
    'widgetStrokeColor': -2130706433,
    'widgetTextColor': -16777216,
  });

  final defs = <String, int>{};
  final courseDefs = <Map<String, dynamic>>[];
  final courseEntries = <Map<String, dynamic>>[];
  for (final item in timetable.items) {
    final defId = defs.putIfAbsent(item.name, () {
      final idx = defs.length;
      final hex =
          '#FF${item.accentColor.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';
      courseDefs.add({
        'color': hex,
        'courseName': item.name,
        'credit': 0.0,
        'id': idx,
        'note': item.note,
        'tableId': 1,
      });
      return idx;
    });
    final ownTime =
        item.customStart.isNotEmpty && item.customEnd.isNotEmpty;
    courseEntries.add({
      'day': item.day,
      'endTime': ownTime ? item.customEnd : '',
      'endWeek': item.endWeek,
      'id': defId,
      'level': 0,
      'ownTime': ownTime,
      'room': item.room,
      'startNode': item.startNode,
      'startTime': ownTime ? item.customStart : '',
      'startWeek': item.startWeek,
      'step': item.step,
      'tableId': 1,
      'teacher': item.teacher,
      'type': item.weekType,
    });
  }

  return [
    line0,
    line1,
    line2,
    jsonEncode(courseDefs),
    jsonEncode(courseEntries),
  ].join('\n');
}

/// Exports [timetable] to standard RFC 5545 `.ics` iCalendar with VALARM.
String exportToIcsFormat(Timetable timetable, {int alarmMinutes = 15}) {
  final start = parseDateStr(timetable.startDate) ?? DateTime.now();
  final termMon = mondayOfWeek(start);
  final buf = StringBuffer()
    ..writeln('BEGIN:VCALENDAR')
    ..writeln('VERSION:2.0')
    ..writeln('PRODID:-//OpenWakeUp//Schedule//CN')
    ..writeln('X-WR-CALNAME:${_escapeIcs(timetable.termName)}');

  String fmtDt(DateTime d, String hhmm) {
    final p = hhmm.split(':');
    final hh = (int.tryParse(p[0]) ?? 8).toString().padLeft(2, '0');
    final mm = (p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0)
        .toString()
        .padLeft(2, '0');
    return '${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}T$hh${mm}00';
  }

  for (final item in timetable.items) {
    final range = resolveCourseTimeRange(item, timetable.nodes);
    var firstWeek = item.startWeek;
    if (item.weekType == 1 && firstWeek.isEven) firstWeek++;
    if (item.weekType == 2 && firstWeek.isOdd) firstWeek++;
    if (firstWeek > item.endWeek) continue;

    final interval = item.weekType == 0 ? 1 : 2;
    final count = ((item.endWeek - firstWeek) ~/ interval) + 1;
    final firstDate = termMon.add(
      Duration(days: (firstWeek - 1) * 7 + (item.day - 1)),
    );

    final desc = [
      '第${item.startNode}-${item.endNode}节',
      if (item.room.isNotEmpty) item.room,
      if (item.teacher.isNotEmpty) item.teacher,
      if (item.note.isNotEmpty) item.note,
    ].join('\n');

    buf
      ..writeln('BEGIN:VEVENT')
      ..writeln('UID:openwakeup-${timetable.id}-${item.id}@openwakeup.local')
      ..writeln('SUMMARY:${_escapeIcs(item.name)}')
      ..writeln('DTSTART:${fmtDt(firstDate, range.start)}')
      ..writeln('DTEND:${fmtDt(firstDate, range.end)}')
      ..writeln('RRULE:FREQ=WEEKLY;INTERVAL=$interval;COUNT=$count')
      ..writeln('LOCATION:${_escapeIcs(item.room)}')
      ..writeln('DESCRIPTION:${_escapeIcs(desc)}')
      ..writeln('BEGIN:VALARM')
      ..writeln('TRIGGER:-PT${alarmMinutes}M')
      ..writeln('ACTION:DISPLAY')
      ..writeln('DESCRIPTION:${_escapeIcs('${item.name} 即将开始')}')
      ..writeln('END:VALARM')
      ..writeln('END:VEVENT');
  }
  buf.writeln('END:VCALENDAR');
  return buf.toString();
}

String exportToJsonFormat(Timetable timetable) =>
    const JsonEncoder.withIndent('  ').convert(timetable.toJson());

String _escapeIcs(String s) => s
    .replaceAll(r'\', r'\\')
    .replaceAll(',', r'\,')
    .replaceAll(';', r'\;')
    .replaceAll('\n', r'\n');
