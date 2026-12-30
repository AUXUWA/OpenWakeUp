import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/schedule_models.dart';
import '../native/android_bridge.dart';
import '../parsers/schedule_codec.dart';

typedef BannerCallback = void Function(String message, BannerLevel level);

class ScheduleController extends ChangeNotifier {
  ScheduleController({
    SharedPreferences? prefs,
    AndroidBridge? bridge,
  }) : _prefs = prefs,
       _bridge = bridge ?? AndroidBridge() {
    _load();
  }

  static const _kTimetablesKey = 'ow_timetables_v1';
  static const _kActiveIdKey = 'ow_active_timetable_id_v1';
  static const _kReminderKey = 'ow_reminder_settings_v1';
  static const _kWidgetKey = 'ow_widget_settings_v1';

  final SharedPreferences? _prefs;
  final AndroidBridge _bridge;

  List<Timetable> _timetables = <Timetable>[];
  String _activeId = '';
  ReminderSettings _reminder = const ReminderSettings();
  WidgetSettings _widgetSettings = const WidgetSettings();
  NativeSyncStatus _nativeStatus = NativeSyncStatus.fallback;
  DateTime _now = DateTime.now();
  DateTime? _lastNativeSyncAt;
  int? _accentColorArgb;
  Timer? _clockTimer;
  Timer? _syncDebounceTimer;
  BannerCallback? onBanner;

  List<Timetable> get timetables => List.unmodifiable(_timetables);
  Timetable get activeTimetable => _timetables.firstWhere(
    (t) => t.id == _activeId,
    orElse: () => _timetables.first,
  );
  ReminderSettings get reminder => _reminder;
  WidgetSettings get widgetSettings => _widgetSettings;
  NativeSyncStatus get nativeStatus => _nativeStatus;
  DateTime get now => _now;
  bool get isAndroidBridgeSupported => _bridge.isSupported;

  int get currentWeek {
    final t = activeTimetable;
    return calcCurrentWeek(t.startDate, t.maxWeek, _now);
  }

  TermStatus get termStatus {
    final t = activeTimetable;
    return calcTermStatus(t.startDate, t.maxWeek, _now);
  }

  void setAccentColor(int argb, {bool sync = true}) {
    if (_accentColorArgb == argb) return;
    _accentColorArgb = argb;
    if (!sync) return;
    _syncDebounceTimer?.cancel();
    _syncDebounceTimer = Timer(const Duration(milliseconds: 220), () {
      unawaited(syncNative());
    });
  }

  void start() {
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      final next = DateTime.now();
      if (next.minute != _now.minute || next.day != _now.day) {
        _now = next;
        notifyListeners();
      }
    });
    unawaited(syncNative());
  }

  void notify(String message, {BannerLevel level = BannerLevel.info}) {
    onBanner?.call(message, level);
  }

  void _load() {
    final p = _prefs;
    if (p != null) {
      final rawTables = p.getString(_kTimetablesKey);
      if (rawTables != null && rawTables.isNotEmpty) {
        try {
          final list = jsonDecode(rawTables) as List<dynamic>;
          _timetables = list
              .whereType<Map>()
              .map((m) => Timetable.fromJson(Map<String, dynamic>.from(m)))
              .toList();
        } catch (_) {}
      }
      _activeId = p.getString(_kActiveIdKey) ?? '';

      final rawReminder = p.getString(_kReminderKey);
      if (rawReminder != null && rawReminder.isNotEmpty) {
        try {
          _reminder = ReminderSettings.fromJson(
            Map<String, dynamic>.from(jsonDecode(rawReminder) as Map),
          );
        } catch (_) {}
      }

      final rawWidget = p.getString(_kWidgetKey);
      if (rawWidget != null && rawWidget.isNotEmpty) {
        try {
          _widgetSettings = WidgetSettings.fromJson(
            Map<String, dynamic>.from(jsonDecode(rawWidget) as Map),
          );
        } catch (_) {}
      }
    }

    if (_timetables.isEmpty) {
      final demo = createDemoTimetable(now: _now);
      _timetables = [demo];
      _activeId = demo.id;
      _persist();
    } else if (!_timetables.any((t) => t.id == _activeId)) {
      _activeId = _timetables.first.id;
    }
  }

  void _persist() {
    final p = _prefs;
    if (p == null) return;
    p.setString(
      _kTimetablesKey,
      jsonEncode(_timetables.map((t) => t.toJson()).toList()),
    );
    p.setString(_kActiveIdKey, _activeId);
    p.setString(_kReminderKey, jsonEncode(_reminder.toJson()));
    p.setString(_kWidgetKey, jsonEncode(_widgetSettings.toJson()));
  }

  void _commit({bool sync = true, bool debounceSync = false}) {
    _persist();
    notifyListeners();
    if (!sync) return;
    if (debounceSync) {
      _syncDebounceTimer?.cancel();
      _syncDebounceTimer = Timer(const Duration(milliseconds: 220), () {
        unawaited(syncNative());
      });
    } else {
      _syncDebounceTimer?.cancel();
      unawaited(syncNative());
    }
  }

  Future<void> syncNative({bool showToast = false}) async {
    _syncDebounceTimer?.cancel();
    _lastNativeSyncAt = DateTime.now();
    final status = await _bridge.syncAll(
      timetable: activeTimetable,
      reminder: _reminder,
      widgetSettings: _widgetSettings,
      accentColorArgb: _accentColorArgb,
    );
    _nativeStatus = status;
    notifyListeners();
    if (showToast) {
      notify(
        _bridge.isSupported
            ? '已同步小组件与 ${status.scheduledCount} 条课前提醒'
            : '课表数据已保存',
        level: BannerLevel.success,
      );
    }
  }

  Future<void> refreshNativeStatus() async {
    _nativeStatus = await _bridge.getStatus();
    notifyListeners();
  }

  /// Called when the app returns to foreground (e.g. after pinning a widget
  /// on launcher or granting notification / exact-alarm / battery permission).
  Future<void> onAppResumed() async {
    final now = DateTime.now();
    final clockChanged =
        now.minute != _now.minute || now.day != _now.day || now.hour != _now.hour;
    _now = now;
    if (!_bridge.isSupported) {
      if (clockChanged) notifyListeners();
      return;
    }
    final prev = _nativeStatus;
    final next = await _bridge.getStatus();
    _nativeStatus = next;
    notifyListeners();

    final permissionImproved =
        (!prev.notificationsGranted && next.notificationsGranted) ||
        (!prev.reminderChannelEnabled && next.reminderChannelEnabled) ||
        (!prev.canScheduleExactAlarms && next.canScheduleExactAlarms) ||
        (!prev.ignoringBatteryOptimizations &&
            next.ignoringBatteryOptimizations);
    final staleSync =
        _lastNativeSyncAt == null ||
        now.difference(_lastNativeSyncAt!) >= const Duration(minutes: 1);
    if (permissionImproved || staleSync || clockChanged) {
      await syncNative();
    }
  }

  // ---- Timetable Management ----

  void selectTimetable(String id) {
    if (_activeId == id || !_timetables.any((t) => t.id == id)) return;
    _activeId = id;
    _commit();
    notify('已切换至「${activeTimetable.termName}」', level: BannerLevel.success);
  }

  void createTimetable({
    required String termName,
    String? startDate,
    int maxWeek = 20,
    bool withDemoCourses = false,
  }) {
    final id = 'tb_${DateTime.now().millisecondsSinceEpoch}';
    final base = withDemoCourses
        ? createDemoTimetable(now: _now)
        : Timetable(
            id: id,
            termName: termName.trim().isEmpty ? '新课表' : termName.trim(),
            startDate: startDate?.isNotEmpty == true
                ? normalizeDateStr(startDate)
                : formatDateStr(mondayOfWeek(_now)),
            maxWeek: maxWeek.clamp(1, kMaxWeeks),
            nodeCount: 12,
            nodes: kDefaultNodes.take(12).toList(),
            items: const [],
          );
    final created = base.copyWith(
      id: id,
      termName: termName.trim().isEmpty ? base.termName : termName.trim(),
      startDate: startDate?.isNotEmpty == true
          ? normalizeDateStr(startDate)
          : base.startDate,
      maxWeek: maxWeek.clamp(1, kMaxWeeks),
    );
    _timetables = [..._timetables, created];
    _activeId = created.id;
    _commit();
    notify('已创建课表「${created.termName}」', level: BannerLevel.success);
  }

  void duplicateTimetable(String id) {
    final src = _timetables.firstWhere((t) => t.id == id);
    final copy = src.copyWith(
      id: 'tb_${DateTime.now().millisecondsSinceEpoch}',
      termName: '${src.termName} 副本',
    );
    _timetables = [..._timetables, copy];
    _activeId = copy.id;
    _commit();
    notify('已复制课表', level: BannerLevel.success);
  }

  void deleteTimetable(String id) {
    if (_timetables.length <= 1) {
      notify('至少保留一个课表', level: BannerLevel.warning);
      return;
    }
    _timetables = _timetables.where((t) => t.id != id).toList();
    if (!_timetables.any((t) => t.id == _activeId)) {
      _activeId = _timetables.first.id;
    }
    _commit();
    notify('已删除课表', level: BannerLevel.success);
  }

  void updateActiveTimetable(Timetable Function(Timetable current) transform) {
    final idx = _timetables.indexWhere((t) => t.id == _activeId);
    if (idx < 0) return;
    final next = List<Timetable>.from(_timetables);
    next[idx] = transform(next[idx]);
    _timetables = next;
    _commit();
  }

  // ---- Course CRUD ----

  int _nextCourseId(Timetable t) {
    var maxId = 0;
    for (final c in t.items) {
      if (c.id > maxId) maxId = c.id;
    }
    return maxId + 1;
  }

  void saveCourse(CourseItem course) {
    updateActiveTimetable((t) {
      final exists = course.id > 0 && t.items.any((c) => c.id == course.id);
      if (exists) {
        return t.copyWith(
          items: [
            for (final c in t.items) c.id == course.id ? course : c,
          ],
          showWeekend: t.showWeekend || course.day > 5,
        );
      }
      final added = course.copyWith(id: _nextCourseId(t));
      return t.copyWith(
        items: [...t.items, added],
        showWeekend: t.showWeekend || added.day > 5,
      );
    });
  }

  void deleteCourse(int courseId) {
    updateActiveTimetable(
      (t) => t.copyWith(
        items: t.items.where((c) => c.id != courseId).toList(),
      ),
    );
    notify('已删除课程', level: BannerLevel.success);
  }

  void duplicateCourse(CourseItem course) {
    saveCourse(
      course.copyWith(
        id: 0,
        day: course.day < 7 ? course.day + 1 : 1,
      ),
    );
    notify('已复制课程到次日', level: BannerLevel.success);
  }

  // ---- Single-Day Holiday / Make-up Overrides ----

  void setDateOverride(String dateStr, ScheduleDateOverride override) {
    final norm = normalizeDateStr(dateStr);
    if (norm.isEmpty) return;
    updateActiveTimetable((t) {
      final next = Map<String, ScheduleDateOverride>.from(t.dateOverrides);
      next[norm] = override;
      return t.copyWith(dateOverrides: next);
    });
    notify('已保存调休设置', level: BannerLevel.success);
  }

  void removeDateOverride(String dateStr) {
    final norm = normalizeDateStr(dateStr);
    if (norm.isEmpty) return;
    updateActiveTimetable((t) {
      final next = Map<String, ScheduleDateOverride>.from(t.dateOverrides);
      next.remove(norm);
      return t.copyWith(dateOverrides: next);
    });
    notify('已移除调休设置', level: BannerLevel.success);
  }

  Future<PickedScheduleFile?> pickScheduleFile() => _bridge.pickScheduleFile();

  Future<NativeLaunchAction?> getInitialLaunchAction() =>
      _bridge.getInitialLaunchAction();

  void setLaunchActionHandler(
    void Function(NativeLaunchAction action)? handler,
  ) => _bridge.setLaunchActionHandler(handler);

  // ---- Import / Export ----

  Timetable importFromText(String rawText, {required bool asNewTimetable}) {
    final parsed = parseScheduleImport(rawText);
    final cur = activeTimetable;
    if (asNewTimetable) {
      final inherited = parsed.copyWith(
        slotHeight: cur.slotHeight,
        showNonCurrentWeek: cur.showNonCurrentWeek,
        showTimeOnGrid: cur.showTimeOnGrid,
      );
      _timetables = [..._timetables, inherited];
      _activeId = inherited.id;
      _commit();
    } else {
      updateActiveTimetable(
        (cur) => parsed.copyWith(
          id: cur.id,
          slotHeight: cur.slotHeight,
          showNonCurrentWeek: cur.showNonCurrentWeek,
          showTimeOnGrid: cur.showTimeOnGrid,
        ),
      );
    }
    notify('已导入 ${parsed.items.length} 节课', level: BannerLevel.success);
    return activeTimetable;
  }

  String exportActive(String format) {
    return switch (format) {
      'ics' => exportToIcsFormat(
        activeTimetable,
        alarmMinutes: _reminder.leadMinutes,
      ),
      'json' => exportToJsonFormat(activeTimetable),
      _ => exportToWakeupFormat(activeTimetable),
    };
  }

  // ---- Reminder & Widget Settings ----

  void updateReminder(ReminderSettings Function(ReminderSettings cur) fn) {
    final prev = _reminder;
    final next = fn(prev);
    _reminder = next;
    _commit(debounceSync: true);

    final turnedOnNotificationFeature =
        (!prev.enabled && next.enabled) ||
        (!prev.dailyBriefEnabled && next.dailyBriefEnabled) ||
        (!prev.ongoingNotificationEnabled && next.ongoingNotificationEnabled);
    if (turnedOnNotificationFeature &&
        _bridge.isSupported &&
        !_nativeStatus.notificationsGranted) {
      unawaited(requestNotificationPermission());
    }
  }

  void updateWidgetSettings(WidgetSettings Function(WidgetSettings cur) fn) {
    _widgetSettings = fn(_widgetSettings);
    _commit(debounceSync: true);
  }

  Future<bool> requestNotificationPermission() async {
    final res = await _bridge.requestNotificationPermission();
    if (res == NotificationPermissionResult.settingsOpened) {
      notify('请在系统通知设置中开启权限', level: BannerLevel.info);
      return false;
    }
    final granted = res == NotificationPermissionResult.granted;
    await syncNative();
    notify(
      granted ? '通知权限已开启' : '未获得通知权限，可在系统设置开启',
      level: granted ? BannerLevel.success : BannerLevel.warning,
    );
    return granted;
  }

  Future<void> openNotificationSettings() => _bridge.openNotificationSettings();

  Future<void> openExactAlarmSettings() => _bridge.openExactAlarmSettings();

  Future<void> requestIgnoreBatteryOptimizations() =>
      _bridge.requestIgnoreBatteryOptimizations();

  Future<void> sendTestNotification() async {
    if (_bridge.isSupported && !_nativeStatus.notificationsGranted) {
      final granted = await requestNotificationPermission();
      if (!granted) return;
    }
    final todayList = coursesForDate(activeTimetable, _now, now: _now);
    final upcoming = todayList
        .where((c) => c.phase != CourseLivePhase.finished)
        .toList();
    final title = upcoming.isNotEmpty
        ? '课前提醒 · ${upcoming.first.course.name}'
        : 'OpenWakeUp 课前提醒测试';
    final body = upcoming.isNotEmpty
        ? '${upcoming.first.startTime}–${upcoming.first.endTime}${upcoming.first.course.room.isNotEmpty ? ' · ${upcoming.first.course.room}' : ''}（提前 ${_reminder.leadMinutes} 分钟）'
        : '通知通道工作正常，上课前 ${_reminder.leadMinutes} 分钟将准时提醒你。';
    final ok = await _bridge.sendTestNotification(title: title, body: body);
    notify(
      ok ? '测试通知已发送' : '请先授予通知权限或在 Android 设备运行',
      level: ok ? BannerLevel.success : BannerLevel.warning,
    );
  }

  Future<void> requestPinWidget(String kind) async {
    // Ensure latest timetable and opacity settings are persisted natively first.
    await syncNative();
    final prevCount = kind == 'week'
        ? _nativeStatus.weekWidgetCount
        : _nativeStatus.todayWidgetCount;
    final res = await _bridge.requestPinWidget(kind);
    if (res == WidgetPinResult.requested) {
      notify('请在系统弹窗确认添加', level: BannerLevel.info);
      // Overlay pin dialogs may not pause the Activity, so re-check shortly.
      Future<void>.delayed(const Duration(milliseconds: 1400), () async {
        await refreshNativeStatus();
        final nextCount = kind == 'week'
            ? _nativeStatus.weekWidgetCount
            : _nativeStatus.todayWidgetCount;
        if (nextCount > prevCount) {
          notify('小组件已添加到桌面', level: BannerLevel.success);
        }
      });
    } else {
      notify(
        '当前桌面暂不支持一键添加，请长按桌面空白处选择 OpenWakeUp 小组件',
        level: BannerLevel.info,
      );
    }
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _syncDebounceTimer?.cancel();
    super.dispose();
  }
}
