import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/schedule_models.dart';

@immutable
class NativeSyncStatus {
  const NativeSyncStatus({
    required this.notificationsGranted,
    required this.canScheduleExactAlarms,
    required this.scheduledCount,
    required this.todayWidgetCount,
    required this.weekWidgetCount,
    required this.pinWidgetSupported,
  });

  final bool notificationsGranted;
  final bool canScheduleExactAlarms;
  final int scheduledCount;
  final int todayWidgetCount;
  final int weekWidgetCount;
  final bool pinWidgetSupported;

  static const fallback = NativeSyncStatus(
    notificationsGranted: false,
    canScheduleExactAlarms: false,
    scheduledCount: 0,
    todayWidgetCount: 0,
    weekWidgetCount: 0,
    pinWidgetSupported: false,
  );

  factory NativeSyncStatus.fromMap(Map<Object?, Object?> map) =>
      NativeSyncStatus(
        notificationsGranted: map['notificationsGranted'] == true,
        canScheduleExactAlarms: map['canScheduleExactAlarms'] == true,
        scheduledCount: (map['scheduledCount'] as num?)?.toInt() ?? 0,
        todayWidgetCount: (map['todayWidgetCount'] as num?)?.toInt() ?? 0,
        weekWidgetCount: (map['weekWidgetCount'] as num?)?.toInt() ?? 0,
        pinWidgetSupported: map['pinWidgetSupported'] == true,
      );
}

/// Native Android bridge for:
/// - Pushing active timetable + widget settings to Android Home Screen Widgets
///   (`TodayScheduleWidgetProvider` & `WeekScheduleWidgetProvider`)
/// - Pinning Android widgets via `AppWidgetManager.requestPinAppWidget`
/// - Scheduling exact pre-class reminders, daily brief & ongoing notification
/// - Requesting Android 13+ notification permissions
class AndroidBridge {
  AndroidBridge({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('com.openwakeup.app/native');

  final MethodChannel _channel;

  bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<NativeSyncStatus> syncAll({
    required Timetable timetable,
    required ReminderSettings reminder,
    required WidgetSettings widgetSettings,
  }) async {
    if (!isSupported) return NativeSyncStatus.fallback;
    try {
      final res = await _channel.invokeMapMethod<Object?, Object?>('syncAll', {
        'timetableJson': jsonEncode(timetable.toJson()),
        'reminderJson': jsonEncode(reminder.toJson()),
        'widgetJson': jsonEncode(widgetSettings.toJson()),
      });
      return res == null
          ? NativeSyncStatus.fallback
          : NativeSyncStatus.fromMap(res);
    } catch (_) {
      return NativeSyncStatus.fallback;
    }
  }

  Future<NativeSyncStatus> getStatus() async {
    if (!isSupported) return NativeSyncStatus.fallback;
    try {
      final res = await _channel.invokeMapMethod<Object?, Object?>('getStatus');
      return res == null
          ? NativeSyncStatus.fallback
          : NativeSyncStatus.fromMap(res);
    } catch (_) {
      return NativeSyncStatus.fallback;
    }
  }

  Future<bool> requestNotificationPermission() async {
    if (!isSupported) return false;
    try {
      return await _channel.invokeMethod<bool>(
            'requestNotificationPermission',
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openExactAlarmSettings() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('openExactAlarmSettings');
    } catch (_) {}
  }

  Future<bool> sendTestNotification({
    required String title,
    required String body,
  }) async {
    if (!isSupported) return false;
    try {
      return await _channel.invokeMethod<bool>('sendTestNotification', {
            'title': title,
            'body': body,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Requests Android 8+ launcher to pin either `'today'` or `'week'` widget.
  Future<bool> requestPinWidget(String kind) async {
    if (!isSupported) return false;
    try {
      return await _channel.invokeMethod<bool>('requestPinWidget', {
            'kind': kind,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }
}
