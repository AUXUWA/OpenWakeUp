package com.openwakeup.openwakeup

import android.Manifest
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import androidx.core.app.ActivityCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.openwakeup.app/native"
        private const val REQ_POST_NOTIFICATIONS = 4012
    }

    private var pendingPermResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        NotificationHelper.ensureChannels(this)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "syncAll" -> {
                        val timetableJson = call.argument<String>("timetableJson") ?: ""
                        val reminderJson = call.argument<String>("reminderJson") ?: ""
                        val widgetJson = call.argument<String>("widgetJson") ?: ""
                        ScheduleStoreNative.saveAll(this, timetableJson, reminderJson, widgetJson)
                        val count = ReminderScheduler.rescheduleAll(this)
                        WidgetUpdater.refreshAll(this)
                        result.success(buildStatusMap(scheduledOverride = count))
                    }
                    "getStatus" -> {
                        result.success(buildStatusMap())
                    }
                    "requestNotificationPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            if (NotificationHelper.hasNotificationPermission(this)) {
                                result.success(true)
                            } else {
                                pendingPermResult = result
                                ActivityCompat.requestPermissions(
                                    this,
                                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                    REQ_POST_NOTIFICATIONS
                                )
                            }
                        } else {
                            result.success(NotificationHelper.hasNotificationPermission(this))
                        }
                    }
                    "openExactAlarmSettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            try {
                                startActivity(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM))
                            } catch (_: Exception) {}
                        }
                        result.success(null)
                    }
                    "sendTestNotification" -> {
                        val title = call.argument<String>("title") ?: "OpenWakeUp 测试通知"
                        val body = call.argument<String>("body") ?: "课前提醒通道工作正常"
                        result.success(NotificationHelper.sendTestNotification(this, title, body))
                    }
                    "requestPinWidget" -> {
                        val kind = call.argument<String>("kind") ?: "today"
                        result.success(requestPinWidget(kind))
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun buildStatusMap(scheduledOverride: Int? = null): Map<String, Any> {
        val manager = AppWidgetManager.getInstance(this)
        val todayCount = manager.getAppWidgetIds(
            ComponentName(this, TodayScheduleWidgetProvider::class.java)
        ).size
        val weekCount = manager.getAppWidgetIds(
            ComponentName(this, WeekScheduleWidgetProvider::class.java)
        ).size
        val pinSupported = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            manager.isRequestPinAppWidgetSupported
        return mapOf(
            "notificationsGranted" to NotificationHelper.hasNotificationPermission(this),
            "canScheduleExactAlarms" to ReminderScheduler.canScheduleExactAlarms(this),
            "scheduledCount" to (scheduledOverride ?: ScheduleStoreNative.getScheduledCount(this)),
            "todayWidgetCount" to todayCount,
            "weekWidgetCount" to weekCount,
            "pinWidgetSupported" to pinSupported
        )
    }

    private fun requestPinWidget(kind: String): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        val manager = AppWidgetManager.getInstance(this)
        if (!manager.isRequestPinAppWidgetSupported) return false
        val provider = if (kind == "week") {
            ComponentName(this, WeekScheduleWidgetProvider::class.java)
        } else {
            ComponentName(this, TodayScheduleWidgetProvider::class.java)
        }
        return manager.requestPinAppWidget(provider, null, null)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_POST_NOTIFICATIONS) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermResult?.success(granted)
            pendingPermResult = null
        }
    }
}
