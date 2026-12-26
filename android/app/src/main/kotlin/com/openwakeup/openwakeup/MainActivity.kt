package com.openwakeup.openwakeup

import android.Manifest
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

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
                    "getAppVersion" -> {
                        result.success(readAppVersion())
                    }
                    "getOtaCacheDir" -> {
                        val dir = File(cacheDir, "ota")
                        if (!dir.exists()) dir.mkdirs()
                        result.success(dir.absolutePath)
                    }
                    "installApk" -> {
                        val path = call.argument<String>("path") ?: ""
                        result.success(installApk(path))
                    }
                    "openUrl" -> {
                        val url = call.argument<String>("url") ?: ""
                        result.success(openUrl(url))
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

    private fun readAppVersion(): Map<String, Any> {
        return try {
            val info = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                packageManager.getPackageInfo(
                    packageName,
                    PackageManager.PackageInfoFlags.of(0)
                )
            } else {
                @Suppress("DEPRECATION")
                packageManager.getPackageInfo(packageName, 0)
            }
            val code = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                info.longVersionCode
            } else {
                @Suppress("DEPRECATION")
                info.versionCode.toLong()
            }
            mapOf(
                "versionName" to (info.versionName ?: "1.0.0"),
                "versionCode" to code
            )
        } catch (_: Exception) {
            mapOf("versionName" to "1.0.0", "versionCode" to 1L)
        }
    }

    private fun installApk(path: String): String {
        val file = File(path)
        if (!file.exists() || !file.isFile) return "failed"

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            !packageManager.canRequestPackageInstalls()
        ) {
            return try {
                val intent = Intent(
                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:$packageName")
                ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(intent)
                "permission_required"
            } catch (_: Exception) {
                "failed"
            }
        }

        return try {
            val uri = FileProvider.getUriForFile(
                this,
                "$packageName.fileprovider",
                file
            )
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            "launched"
        } catch (_: Exception) {
            "failed"
        }
    }

    private fun openUrl(url: String): Boolean {
        if (url.isBlank()) return false
        return try {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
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
