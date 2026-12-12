package com.luvsync.luvsync

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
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

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            vibrator.vibrate(VibrationEffect.createWaveform(timings, -1))
        } else {
            @Suppress("DEPRECATION")
            vibrator.vibrate(timings, -1)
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
