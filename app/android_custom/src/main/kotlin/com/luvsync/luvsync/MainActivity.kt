package com.luvsync.luvsync

import android.Manifest
import android.app.Activity
import android.app.KeyguardManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.media.projection.MediaProjectionManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.luvsync.app/native"
    private val requestScreenCapture = 9001

    private var nativeChannel: MethodChannel? = null
    private var pendingScreenResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        nativeChannel = channel

        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "vibrate" -> {
                    val pattern = call.argument<String>("pattern") ?: "heartbeat"
                    val custom = call.argument<List<Int>>("customPattern")
                    triggerVibration(pattern, custom)
                    result.success(null)
                }
                "showPokePopup" -> {
                    val senderName = call.argument<String>("senderName") ?: "Ta"
                    val title = call.argument<String>("title") ?: "发来了心动震动"
                    val message = call.argument<String>("message") ?: ""
                    showHighPriorityPopup(senderName, title, message)
                    result.success(null)
                }
                "startKeepAlive" -> {
                    startKeepAliveService()
                    result.success(true)
                }
                "stopKeepAlive" -> {
                    stopKeepAliveService()
                    result.success(null)
                }
                "isIgnoringBatteryOptimizations" -> {
                    result.success(isIgnoringBattery())
                }
                "requestIgnoreBatteryOptimizations" -> {
                    requestIgnoreBattery()
                    result.success(true)
                }
                "requestNotificationPermission" -> {
                    requestNotificationPerm()
                    result.success(true)
                }
                "openAppSettings" -> {
                    openAppDetailsSettings()
                    result.success(true)
                }
                "isScreenOn" -> {
                    result.success(checkIsScreenActive())
                }
                "updateWidget" -> {
                    val note = call.argument<String>("note") ?: ""
                    val senderName = call.argument<String>("senderName") ?: "Ta"
                    val photoBase64 = call.argument<String>("photoBase64") ?: ""
                    val lovePoints = call.argument<Int>("lovePoints") ?: 0
                    val petName = call.argument<String>("petName") ?: "糯米团"
                    saveAndRefreshWidget(note, senderName, photoBase64, lovePoints, petName)
                    result.success(null)
                }
                "startScreenShare" -> {
                    if (pendingScreenResult != null) {
                        result.error("BUSY", "正在请求屏幕共享权限", null)
                        return@setMethodCallHandler
                    }
                    pendingScreenResult = result
                    val projectionManager =
                        getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
                    @Suppress("DEPRECATION")
                    startActivityForResult(
                        projectionManager.createScreenCaptureIntent(),
                        requestScreenCapture
                    )
                }
                "stopScreenShare" -> {
                    stopScreenShareService()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun checkIsScreenActive(): Boolean {
        return try {
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            val interactive = pm.isInteractive
            val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
            val locked = km.isKeyguardLocked
            interactive && !locked
        } catch (_: Exception) {
            false
        }
    }

    private fun startKeepAliveService() {
        try {
            val intent = Intent(this, KeepAliveService::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                startForegroundService(intent)
            } else {
                startService(intent)
            }
        } catch (_: Exception) {}
    }

    private fun requestNotificationPerm() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 9002)
            }
        }
    }

    private fun openAppDetailsSettings() {
        try {
            val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                data = Uri.parse("package:$packageName")
            }
            startActivity(intent)
        } catch (_: Exception) {}
    }

    private fun stopKeepAliveService() {
        val intent = Intent(this, KeepAliveService::class.java).apply {
            action = KeepAliveService.ACTION_STOP
        }
        startService(intent)
    }

    private fun isIgnoringBattery(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        return pm.isIgnoringBatteryOptimizations(packageName)
    }

    private fun requestIgnoreBattery() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        try {
            val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                data = Uri.parse("package:$packageName")
            }
            startActivity(intent)
        } catch (_: Exception) {
            try {
                startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
            } catch (_: Exception) {}
        }
    }

    private fun showHighPriorityPopup(senderName: String, title: String, message: String) {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val channelId = "luvsync_poke_alert_v2"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val soundUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                .build()
            val channel = NotificationChannel(
                channelId,
                "心动震动与查岗弹窗",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "收到另一半的心动震动、查岗或惩罚时弹出横幅提醒"
                enableVibration(true)
                vibrationPattern = longArrayOf(0, 150, 100, 220)
                setSound(soundUri, attrs)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }
            manager.createNotificationChannel(channel)
        }

        val pendingFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }

        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val fullScreenPending = PendingIntent.getActivity(this, 101, openIntent, pendingFlags)

        val contentText = if (message.isNotEmpty()) "$senderName：$message" else "$senderName 正在想你，快点开看看~"
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, channelId)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        @Suppress("DEPRECATION")
        val notification = builder
            .setContentTitle("$senderName · $title")
            .setContentText(contentText)
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setAutoCancel(true)
            .setContentIntent(fullScreenPending)
            .setFullScreenIntent(fullScreenPending, true)
            .setCategory(Notification.CATEGORY_CALL)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .build()

        manager.notify((System.currentTimeMillis() % 100000).toInt(), notification)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == requestScreenCapture) {
            val pending = pendingScreenResult
            pendingScreenResult = null
            if (resultCode == Activity.RESULT_OK && data != null) {
                ScreenShareService.onFrameCaptured = { base64, width, height ->
                    nativeChannel?.invokeMethod(
                        "onScreenFrame",
                        mapOf(
                            "frameBase64" to base64,
                            "width" to width,
                            "height" to height
                        )
                    )
                }
                ScreenShareService.onStoppedBySystem = {
                    nativeChannel?.invokeMethod("onScreenShareStopped", null)
                }

                val serviceIntent = Intent(this, ScreenShareService::class.java).apply {
                    putExtra(ScreenShareService.EXTRA_RESULT_CODE, resultCode)
                    putExtra(ScreenShareService.EXTRA_RESULT_DATA, data)
                }
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    startForegroundService(serviceIntent)
                } else {
                    startService(serviceIntent)
                }
                pending?.success(true)
            } else {
                pending?.success(false)
            }
        }
    }

    private fun stopScreenShareService() {
        ScreenShareService.onFrameCaptured = null
        ScreenShareService.onStoppedBySystem = null
        val stopIntent = Intent(this, ScreenShareService::class.java).apply {
            action = ScreenShareService.ACTION_STOP
        }
        startService(stopIntent)
    }

    private fun getVibrator(): Vibrator? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val manager = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
            manager?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
    }

    private fun triggerVibration(pattern: String, custom: List<Int>?) {
        val vibrator = getVibrator() ?: return
        if (!vibrator.hasVibrator()) return

        val timings: LongArray = when {
            custom != null && custom.isNotEmpty() -> custom.map { it.toLong() }.toLongArray()
            pattern == "heartbeat" -> longArrayOf(0, 120, 100, 220, 350, 120, 100, 220)
            pattern == "kiss" -> longArrayOf(0, 80, 70, 80, 70, 140)
            pattern == "hug" -> longArrayOf(0, 650)
            pattern == "sos" -> longArrayOf(0, 100, 80, 100, 80, 100, 180, 300, 100, 300, 100, 300)
            else -> longArrayOf(0, 180, 100, 180)
        }

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                val attrs = VibrationAttributes.Builder()
                    .setUsage(VibrationAttributes.USAGE_ALARM)
                    .build()
                vibrator.vibrate(VibrationEffect.createWaveform(timings, -1), attrs)
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val audioAttrs = AudioAttributes.Builder()
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .build()
                vibrator.vibrate(VibrationEffect.createWaveform(timings, -1), audioAttrs)
            } else {
                @Suppress("DEPRECATION")
                val audioAttrs = AudioAttributes.Builder()
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .build()
                @Suppress("DEPRECATION")
                vibrator.vibrate(timings, -1, audioAttrs)
            }
        } catch (_: Exception) {
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    vibrator.vibrate(VibrationEffect.createWaveform(timings, -1))
                } else {
                    @Suppress("DEPRECATION")
                    vibrator.vibrate(timings, -1)
                }
            } catch (_: Exception) {}
        }
    }

    private fun saveAndRefreshWidget(
        note: String,
        senderName: String,
        photoBase64: String,
        lovePoints: Int,
        petName: String
    ) {
        val prefs = getSharedPreferences("luvsync_widget", Context.MODE_PRIVATE)
        prefs.edit()
            .putString("note", note)
            .putString("senderName", senderName)
            .putString("photoBase64", photoBase64)
            .putInt("lovePoints", lovePoints)
            .putString("petName", petName)
            .apply()

        val manager = AppWidgetManager.getInstance(this)
        val component = ComponentName(this, LuvSyncWidgetProvider::class.java)
        val ids = manager.getAppWidgetIds(component)
        if (ids.isNotEmpty()) {
            LuvSyncWidgetProvider.updateAllWidgets(this, manager, ids)
        }
    }
}
