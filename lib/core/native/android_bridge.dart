import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/schedule_models.dart';

@immutable
class AppVersionInfo {
  const AppVersionInfo({
    required this.versionName,
    required this.versionCode,
  });

  final String versionName;
  final int versionCode;

  static const fallback = AppVersionInfo(versionName: '1.1.3', versionCode: 7);

  factory AppVersionInfo.fromMap(Map<Object?, Object?> map) => AppVersionInfo(
    versionName: (map['versionName'] as String?)?.trim().isNotEmpty == true
        ? (map['versionName'] as String).trim()
        : fallback.versionName,
    versionCode: (map['versionCode'] as num?)?.toInt() ?? fallback.versionCode,
  );
}

enum ApkInstallResult { launched, permissionRequired, failed }

enum NotificationPermissionResult { granted, denied, settingsOpened }

enum WidgetPinResult { requested, unsupported, failed }

@immutable
class NativeSyncStatus {
  const NativeSyncStatus({
    required this.notificationsGranted,
    this.reminderChannelEnabled = true,
    required this.canScheduleExactAlarms,
    this.ignoringBatteryOptimizations = true,
    required this.scheduledCount,
    required this.todayWidgetCount,
    required this.weekWidgetCount,
    required this.pinWidgetSupported,
  });

  final bool notificationsGranted;
  final bool reminderChannelEnabled;
  final bool canScheduleExactAlarms;
  final bool ignoringBatteryOptimizations;
  final int scheduledCount;
  final int todayWidgetCount;
  final int weekWidgetCount;
  final bool pinWidgetSupported;

  static const fallback = NativeSyncStatus(
    notificationsGranted: false,
    reminderChannelEnabled: true,
    canScheduleExactAlarms: false,
    ignoringBatteryOptimizations: true,
    scheduledCount: 0,
    todayWidgetCount: 0,
    weekWidgetCount: 0,
    pinWidgetSupported: false,
  );

  factory NativeSyncStatus.fromMap(Map<Object?, Object?> map) =>
      NativeSyncStatus(
        notificationsGranted: map['notificationsGranted'] == true,
        reminderChannelEnabled: map['reminderChannelEnabled'] != false,
        canScheduleExactAlarms: map['canScheduleExactAlarms'] == true,
        ignoringBatteryOptimizations:
            map['ignoringBatteryOptimizations'] != false,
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

  Future<NotificationPermissionResult> requestNotificationPermission() async {
    if (!isSupported) return NotificationPermissionResult.denied;
    try {
      final res = await _channel.invokeMethod<Object?>(
        'requestNotificationPermission',
      );
      if (res == true || res == 'granted') {
        return NotificationPermissionResult.granted;
      }
      if (res == 'settings_opened') {
        return NotificationPermissionResult.settingsOpened;
      }
      return NotificationPermissionResult.denied;
    } catch (_) {
      return NotificationPermissionResult.denied;
    }
  }

  Future<void> openNotificationSettings() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('openNotificationSettings');
    } catch (_) {}
  }

  Future<void> openExactAlarmSettings() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('openExactAlarmSettings');
    } catch (_) {}
  }

  Future<void> requestIgnoreBatteryOptimizations() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('requestIgnoreBatteryOptimizations');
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
  Future<WidgetPinResult> requestPinWidget(String kind) async {
    if (!isSupported) return WidgetPinResult.unsupported;
    try {
      final res = await _channel.invokeMethod<Object?>('requestPinWidget', {
        'kind': kind,
      });
      if (res == true || res == 'requested') {
        return WidgetPinResult.requested;
      }
      if (res == 'failed') return WidgetPinResult.failed;
      return WidgetPinResult.unsupported;
    } catch (_) {
      return WidgetPinResult.failed;
    }
  }

  Future<AppVersionInfo> getAppVersion() async {
    if (!isSupported) return AppVersionInfo.fallback;
    try {
      final res = await _channel.invokeMapMethod<Object?, Object?>(
        'getAppVersion',
      );
      return res == null
          ? AppVersionInfo.fallback
          : AppVersionInfo.fromMap(res);
    } catch (_) {
      return AppVersionInfo.fallback;
    }
  }

  Future<String?> getOtaCacheDir() async {
    if (!isSupported) return null;
    try {
      return await _channel.invokeMethod<String>('getOtaCacheDir');
    } catch (_) {
      return null;
    }
  }

  Future<ApkInstallResult> installApk(String filePath) async {
    if (!isSupported) return ApkInstallResult.failed;
    try {
      final res = await _channel.invokeMethod<String>('installApk', {
        'path': filePath,
      });
      return switch (res) {
        'launched' => ApkInstallResult.launched,
        'permission_required' => ApkInstallResult.permissionRequired,
        _ => ApkInstallResult.failed,
      };
    } catch (_) {
      return ApkInstallResult.failed;
    }
  }

  Future<bool> openUrl(String url) async {
    if (!isSupported) return false;
    try {
      return await _channel.invokeMethod<bool>('openUrl', {'url': url}) ??
          false;
    } catch (_) {
      return false;
    }
  }
}
