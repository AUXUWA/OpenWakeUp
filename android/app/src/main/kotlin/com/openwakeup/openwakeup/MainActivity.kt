package com.openwakeup.openwakeup

import android.Manifest
import android.app.Activity
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.OpenableColumns
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.nio.charset.StandardCharsets
import java.security.MessageDigest

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.openwakeup.app/native"
        private const val REQ_POST_NOTIFICATIONS = 4012
        private const val REQ_PICK_SCHEDULE_FILE = 4013
        private const val MAX_IMPORT_BYTES = 2 * 1024 * 1024 // 2 MB
        private const val PREF_PERM = "openwakeup_perm_state"
        private const val KEY_NOTIF_REQUESTED = "notif_perm_requested"
    }

    private var methodChannel: MethodChannel? = null
    private var pendingPermResult: MethodChannel.Result? = null
    private var pendingFilePickResult: MethodChannel.Result? = null
    private var pendingLaunchAction: Map<String, Any>? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        NotificationHelper.ensureChannels(this)

        // Parse initial cold-start intent (widget tap, notification tap, or Open With file).
        if (pendingLaunchAction == null && intent != null) {
            pendingLaunchAction = extractLaunchAction(intent)
        }

        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannel = channel
        channel.setMethodCallHandler { call, result ->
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
                "getInitialLaunchAction" -> {
                    val action = pendingLaunchAction
                    pendingLaunchAction = null
                    result.success(action)
                }
                "pickScheduleFile" -> {
                    pickScheduleFile(result)
                }
                "getAppVersion" -> {
                    result.success(readAppVersion())
                }
                "getOtaCacheDir" -> {
                    val dir = File(cacheDir, "ota")
                    if (!dir.exists()) dir.mkdirs()
                    result.success(dir.absolutePath)
                }
                "sha256File" -> {
                    val path = call.argument<String>("path") ?: ""
                    result.success(sha256File(path))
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
                    if (NotificationHelper.hasNotificationPermission(this)) {
                        result.success("granted")
                    } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        val prefs = getSharedPreferences(PREF_PERM, Context.MODE_PRIVATE)
                        val askedBefore = prefs.getBoolean(KEY_NOTIF_REQUESTED, false)
                        val canAskAgain = ActivityCompat.shouldShowRequestPermissionRationale(
                            this,
                            Manifest.permission.POST_NOTIFICATIONS
                        )
                        if (askedBefore && !canAskAgain) {
                            openNotificationSettings()
                            result.success("settings_opened")
                        } else {
                            prefs.edit().putBoolean(KEY_NOTIF_REQUESTED, true).apply()
                            pendingPermResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                REQ_POST_NOTIFICATIONS
                            )
                        }
                    } else {
                        openNotificationSettings()
                        result.success("settings_opened")
                    }
                }
                "openNotificationSettings" -> {
                    openNotificationSettings()
                    result.success(null)
                }
                "openExactAlarmSettings" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        try {
                            startActivity(
                                Intent(
                                    Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                                    Uri.parse("package:$packageName")
                                )
                            )
                        } catch (_: Exception) {
                            try {
                                startActivity(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM))
                            } catch (_: Exception) {}
                        }
                    }
                    result.success(null)
                }
                "requestIgnoreBatteryOptimizations" -> {
                    requestIgnoreBatteryOptimizations()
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

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val action = extractLaunchAction(intent) ?: return
        val ch = methodChannel
        if (ch != null) {
            ch.invokeMethod("onLaunchAction", action)
        } else {
            pendingLaunchAction = action
        }
    }

    private fun extractLaunchAction(intent: Intent): Map<String, Any>? {
        val map = mutableMapOf<String, Any>()

        if (intent.hasExtra(NotificationHelper.EXTRA_OPEN_TAB)) {
            map["openTab"] = intent.getIntExtra(NotificationHelper.EXTRA_OPEN_TAB, 0)
        }
        if (intent.hasExtra(NotificationHelper.EXTRA_COURSE_ID)) {
            val cid = intent.getIntExtra(NotificationHelper.EXTRA_COURSE_ID, -1)
            if (cid > 0) map["courseId"] = cid
        }

        when (intent.action) {
            Intent.ACTION_VIEW -> {
                val uri = intent.data
                if (uri != null) {
                    val read = readTextFromUri(uri)
                    if (read != null) {
                        map["importName"] = read.first
                        map["importText"] = read.second
                    }
                }
            }
            Intent.ACTION_SEND -> {
                val streamUri = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
                } else {
                    @Suppress("DEPRECATION")
                    intent.getParcelableExtra(Intent.EXTRA_STREAM)
                }
                if (streamUri != null) {
                    val read = readTextFromUri(streamUri)
                    if (read != null) {
                        map["importName"] = read.first
                        map["importText"] = read.second
                    }
                } else {
                    val sharedText = intent.getStringExtra(Intent.EXTRA_TEXT)?.trim()
                    if (!sharedText.isNullOrEmpty()) {
                        map["importName"] = "分享内容"
                        map["importText"] = sharedText
                    }
                }
            }
        }

        return if (map.isEmpty()) null else map
    }

    private fun pickScheduleFile(result: MethodChannel.Result) {
        if (pendingFilePickResult != null) {
            pendingFilePickResult?.success(null)
            pendingFilePickResult = null
        }
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            putExtra(
                Intent.EXTRA_MIME_TYPES,
                arrayOf(
                    "text/calendar",
                    "application/json",
                    "text/plain",
                    "application/octet-stream",
                    "*/*"
                )
            )
        }
        return try {
            pendingFilePickResult = result
            @Suppress("DEPRECATION")
            startActivityForResult(intent, REQ_PICK_SCHEDULE_FILE)
        } catch (_: Exception) {
            pendingFilePickResult = null
            result.success(null)
        }
    }

    private fun readTextFromUri(uri: Uri): Pair<String, String>? {
        return try {
            var displayName = uri.lastPathSegment?.substringAfterLast('/') ?: "schedule"
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                ?.use { cursor ->
                    if (cursor.moveToFirst()) {
                        val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                        if (idx >= 0) {
                            val name = cursor.getString(idx)
                            if (!name.isNullOrBlank()) displayName = name
                        }
                    }
                }
            val bytes = contentResolver.openInputStream(uri)?.use { stream ->
                val out = java.io.ByteArrayOutputStream()
                val buf = ByteArray(8192)
                var total = 0
                while (true) {
                    val read = stream.read(buf)
                    if (read <= 0) break
                    total += read
                    if (total > MAX_IMPORT_BYTES) return null
                    out.write(buf, 0, read)
                }
                out.toByteArray()
            } ?: return null
            val content = String(bytes, StandardCharsets.UTF_8)
            if (content.isBlank()) null else displayName to content
        } catch (_: Exception) {
            null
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

    private fun sha256File(path: String): String? {
        val file = File(path)
        if (!file.exists() || !file.isFile) return null
        return try {
            val digest = MessageDigest.getInstance("SHA-256")
            FileInputStream(file).use { fis ->
                val buf = ByteArray(16 * 1024)
                while (true) {
                    val read = fis.read(buf)
                    if (read <= 0) break
                    digest.update(buf, 0, read)
                }
            }
            digest.digest().joinToString("") { "%02x".format(it) }
        } catch (_: Exception) {
            null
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
            "reminderChannelEnabled" to NotificationHelper.isReminderChannelEnabled(this),
            "canScheduleExactAlarms" to ReminderScheduler.canScheduleExactAlarms(this),
            "ignoringBatteryOptimizations" to isIgnoringBatteryOptimizations(),
            "scheduledCount" to (scheduledOverride ?: ScheduleStoreNative.getScheduledCount(this)),
            "todayWidgetCount" to todayCount,
            "weekWidgetCount" to weekCount,
            "pinWidgetSupported" to pinSupported
        )
    }

    private fun isIgnoringBatteryOptimizations(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return true
        return pm.isIgnoringBatteryOptimizations(packageName)
    }

    private fun requestIgnoreBatteryOptimizations() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        if (isIgnoringBatteryOptimizations()) return
        try {
            startActivity(
                Intent(
                    Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                    Uri.parse("package:$packageName")
                )
            )
        } catch (_: Exception) {
            try {
                startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
            } catch (_: Exception) {}
        }
    }

    private fun openNotificationSettings() {
        try {
            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                    putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                }
            } else {
                Intent(
                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                    Uri.parse("package:$packageName")
                )
            }
            startActivity(intent)
        } catch (_: Exception) {
            try {
                startActivity(
                    Intent(
                        Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.parse("package:$packageName")
                    )
                )
            } catch (_: Exception) {}
        }
    }

    private fun requestPinWidget(kind: String): String {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return "unsupported"
        val manager = AppWidgetManager.getInstance(this)
        if (!manager.isRequestPinAppWidgetSupported) return "unsupported"
        val targetClass = if (kind == "week") {
            WeekScheduleWidgetProvider::class.java
        } else {
            TodayScheduleWidgetProvider::class.java
        }
        val provider = ComponentName(this, targetClass)
        val callbackIntent = Intent(this, targetClass).apply {
            action = WidgetUpdater.ACTION_WIDGET_PINNED
        }
        val callbackFlags = PendingIntent.FLAG_UPDATE_CURRENT or
            (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0)
        val successCallback = PendingIntent.getBroadcast(
            this,
            if (kind == "week") 9202 else 9201,
            callbackIntent,
            callbackFlags
        )
        return try {
            val ok = manager.requestPinAppWidget(provider, null, successCallback)
            if (ok) "requested" else "unsupported"
        } catch (_: Exception) {
            "failed"
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_PICK_SCHEDULE_FILE) {
            val pending = pendingFilePickResult
            pendingFilePickResult = null
            if (pending == null) return
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                pending.success(null)
                return
            }
            val read = readTextFromUri(data.data!!)
            if (read == null) {
                pending.success(null)
            } else {
                pending.success(mapOf("name" to read.first, "content" to read.second))
            }
        }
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
            pendingPermResult?.success(if (granted) "granted" else "denied")
            pendingPermResult = null
        }
    }
}
