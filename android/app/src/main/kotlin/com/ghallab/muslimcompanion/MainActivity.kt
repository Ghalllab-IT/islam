package com.ghallab.muslimcompanion

import android.content.Context
import android.content.Intent
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.net.Uri
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import androidx.core.content.FileProvider
import androidx.core.content.pm.PackageInfoCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.sin

class MainActivity : FlutterActivity() {
    companion object {
        private const val COMPASS_CHANNEL = "com.ghallab.muslimcompanion/compass"
        private const val WIDGET_CHANNEL = "com.ghallab.muslimcompanion/widgets"
        private const val LAUNCHER_CHANNEL = "com.ghallab.muslimcompanion/launcher"
        private const val UPDATER_CHANNEL = "com.ghallab.muslimcompanion/updater"
        private const val AUTH_CHANNEL = "com.ghallab.muslimcompanion/auth"
        private const val HAPTICS_CHANNEL = "com.ghallab.muslimcompanion/haptics"
    }

    private var authMethodChannel: MethodChannel? = null
    private var pendingAuthToken: String? = null

    private fun extractAuthToken(intent: Intent?): String? {
        val data = intent?.data ?: return null
        if (data.scheme == "islamapp" && data.host == "auth-callback") {
            return data.getQueryParameter("token")
        }
        return null
    }

    private fun isAuthCallbackIntent(intent: Intent?): Boolean {
        val data = intent?.data ?: return false
        return data.scheme == "islamapp" && data.host == "auth-callback"
    }

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        val token = extractAuthToken(intent)
        if (!token.isNullOrBlank()) {
            pendingAuthToken = token
        }
        if (isAuthCallbackIntent(intent)) {
            intent = Intent(intent).apply {
                data = null
                action = Intent.ACTION_MAIN
            }
        }
        super.onCreate(savedInstanceState)
        try {
            AnnouncementSyncJobService.schedule(applicationContext)
        } catch (_: Throwable) {
        }
    }

    override fun onNewIntent(intent: Intent) {
        val token = extractAuthToken(intent)
        if (!token.isNullOrBlank()) {
            pendingAuthToken = token
            authMethodChannel?.invokeMethod("onAuthCallback", token)
        }
        if (isAuthCallbackIntent(intent)) {
            val cleanIntent = Intent(intent).apply {
                data = null
                action = Intent.ACTION_MAIN
            }
            super.onNewIntent(cleanIntent)
            setIntent(cleanIntent)
            return
        }
        super.onNewIntent(intent)
        setIntent(intent)
    }

    @Suppress("DEPRECATION")
    private fun triggerNativeVibration(durationMs: Long, amplitude: Int): Boolean {
        return try {
            val vibrator: Vibrator? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vm = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
                vm?.defaultVibrator
            } else {
                getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
            }
            if (vibrator == null || !vibrator.hasVibrator()) return false
            val safeDuration = durationMs.coerceIn(10L, 200L)
            val safeAmplitude = amplitude.coerceIn(1, 255)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val effect = if (vibrator.hasAmplitudeControl()) {
                    VibrationEffect.createOneShot(safeDuration, safeAmplitude)
                } else {
                    VibrationEffect.createOneShot(safeDuration, VibrationEffect.DEFAULT_AMPLITUDE)
                }
                vibrator.vibrate(effect)
            } else {
                vibrator.vibrate(safeDuration)
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // 0. قناة استقبال عودة تسجيل الدخول بحساب جوجل (islamapp://auth-callback)
        extractAuthToken(intent)?.let { pendingAuthToken = it }
        authMethodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, AUTH_CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "consumePendingToken" -> {
                        val tok = pendingAuthToken
                        pendingAuthToken = null
                        result.success(tok)
                    }
                    else -> result.notImplemented()
                }
            }
        }

        // 0.5 قناة الاهتزاز الفعلي للأذكار والسبحة عبر Vibrator الأصلي
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, HAPTICS_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "vibrate") {
                    val durationMs = (call.argument<Number>("durationMs")?.toLong()) ?: 24L
                    val amplitude = (call.argument<Number>("amplitude")?.toInt()) ?: 150
                    result.success(triggerNativeVibration(durationMs, amplitude))
                } else {
                    result.notImplemented()
                }
            }

        // 1. قناة مستشعر البوصلة الأصلي لبوصلة القبلة
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, COMPASS_CHANNEL)
            .setStreamHandler(AndroidCompassStreamHandler(applicationContext))

        // 2. قناة تحديث ويدجتَي الشاشة الرئيسية لأندرويد
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WIDGET_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "updatePrayerWidgets") {
                    val args = call.arguments as? Map<*, *>
                    if (args != null) {
                        PrayerWidgetStorage.save(applicationContext, args)
                        PrayerWidgetStorage.refreshAllWidgets(applicationContext)
                        result.success(true)
                    } else {
                        result.success(false)
                    }
                } else {
                    result.notImplemented()
                }
            }

        // 3. قناة فتح الروابط الخارجية (مثل رابط التواصل المباشر عبر واتساب أو تسجيل جوجل)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, LAUNCHER_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "openExternalUrl") {
                    val url = call.argument<String>("url")
                    if (url.isNullOrBlank()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    try {
                        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                } else {
                    result.notImplemented()
                }
            }

        // 4. قناة التحديث التلقائي داخل التطبيق (قراءة الإصدار المثبّت وتثبيت APK عبر FileProvider)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, UPDATER_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getAppInfo" -> {
                        try {
                            val pkgInfo = packageManager.getPackageInfo(packageName, 0)
                            val versionCode = PackageInfoCompat.getLongVersionCode(pkgInfo).toInt()
                            val versionName = pkgInfo.versionName ?: "1.0.0"
                            val abis = Build.SUPPORTED_ABIS?.toList() ?: emptyList<String>()
                            result.success(
                                mapOf(
                                    "versionName" to versionName,
                                    "versionCode" to versionCode,
                                    "abis" to abis,
                                ),
                            )
                        } catch (_: Exception) {
                            result.success(null)
                        }
                    }

                    "canInstallPackages" -> {
                        val canInstall = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            packageManager.canRequestPackageInstalls()
                        } else {
                            true
                        }
                        result.success(canInstall)
                    }

                    "openInstallPermissionSettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            try {
                                val intent = Intent(
                                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                    Uri.parse("package:$packageName"),
                                ).apply {
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                startActivity(intent)
                                result.success(true)
                            } catch (_: Exception) {
                                result.success(false)
                            }
                        } else {
                            result.success(true)
                        }
                    }

                    "installApk" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            result.success("invalid_path")
                            return@setMethodCallHandler
                        }
                        val file = File(path)
                        if (!file.exists()) {
                            result.success("file_not_found")
                            return@setMethodCallHandler
                        }
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                            !packageManager.canRequestPackageInstalls()
                        ) {
                            try {
                                val permIntent = Intent(
                                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                    Uri.parse("package:$packageName"),
                                ).apply {
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                startActivity(permIntent)
                            } catch (_: Exception) {
                            }
                            result.success("needs_permission")
                            return@setMethodCallHandler
                        }
                        try {
                            val authority = "$packageName.update_fileprovider"
                            val apkUri = FileProvider.getUriForFile(this, authority, file)
                            val installIntent = Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(apkUri, "application/vnd.android.package-archive")
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(installIntent)
                            result.success("started")
                        } catch (_: Exception) {
                            result.success("error")
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }
}

private class AndroidCompassStreamHandler(
    private val context: Context,
) : EventChannel.StreamHandler, SensorEventListener {

    private var sensorManager: SensorManager? = null
    private var eventSink: EventChannel.EventSink? = null
    private var usingRotationVector = false
    private var lastAccuracy = SensorManager.SENSOR_STATUS_ACCURACY_MEDIUM
    private var smoothedRad: Double? = null

    private val gravity = FloatArray(3)
    private val geomagnetic = FloatArray(3)
    private var hasGravity = false
    private var hasGeomagnetic = false

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
        smoothedRad = null
        val manager = context.getSystemService(Context.SENSOR_SERVICE) as? SensorManager
        sensorManager = manager
        if (manager == null) {
            events?.success(mapOf("hasSensor" to false, "heading" to 0.0, "accuracy" to 0))
            return
        }

        val rotationSensor = manager.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
        if (rotationSensor != null) {
            usingRotationVector = true
            manager.registerListener(this, rotationSensor, SensorManager.SENSOR_DELAY_UI)
            return
        }

        val accel = manager.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        val magnet = manager.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)
        if (accel != null && magnet != null) {
            usingRotationVector = false
            manager.registerListener(this, accel, SensorManager.SENSOR_DELAY_UI)
            manager.registerListener(this, magnet, SensorManager.SENSOR_DELAY_UI)
        } else {
            events?.success(mapOf("hasSensor" to false, "heading" to 0.0, "accuracy" to 0))
        }
    }

    override fun onCancel(arguments: Any?) {
        sensorManager?.unregisterListener(this)
        eventSink = null
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {
        if (sensor?.type == Sensor.TYPE_MAGNETIC_FIELD ||
            sensor?.type == Sensor.TYPE_ROTATION_VECTOR
        ) {
            lastAccuracy = accuracy
        }
    }

    override fun onSensorChanged(event: SensorEvent?) {
        val ev = event ?: return
        val sink = eventSink ?: return

        var azimuthRad: Double? = null

        if (usingRotationVector && ev.sensor.type == Sensor.TYPE_ROTATION_VECTOR) {
            val rotationMatrix = FloatArray(9)
            val orientation = FloatArray(3)
            SensorManager.getRotationMatrixFromVector(rotationMatrix, ev.values)
            SensorManager.getOrientation(rotationMatrix, orientation)
            azimuthRad = orientation[0].toDouble()
        } else {
            when (ev.sensor.type) {
                Sensor.TYPE_ACCELEROMETER -> {
                    System.arraycopy(ev.values, 0, gravity, 0, 3)
                    hasGravity = true
                }
                Sensor.TYPE_MAGNETIC_FIELD -> {
                    System.arraycopy(ev.values, 0, geomagnetic, 0, 3)
                    hasGeomagnetic = true
                }
            }
            if (hasGravity && hasGeomagnetic) {
                val r = FloatArray(9)
                val i = FloatArray(9)
                if (SensorManager.getRotationMatrix(r, i, gravity, geomagnetic)) {
                    val orientation = FloatArray(3)
                    SensorManager.getOrientation(r, orientation)
                    azimuthRad = orientation[0].toDouble()
                }
            }
        }

        val rawRad = azimuthRad ?: return
        // تنعيم دائري سلس يمنع القفز عند 0° / 360°
        val prev = smoothedRad
        val nextRad = if (prev == null) {
            rawRad
        } else {
            val alpha = 0.18
            val sx = (1.0 - alpha) * cos(prev) + alpha * cos(rawRad)
            val sy = (1.0 - alpha) * sin(prev) + alpha * sin(rawRad)
            atan2(sy, sx)
        }
        smoothedRad = nextRad

        var deg = Math.toDegrees(nextRad)
        if (deg < 0) deg += 360.0

        sink.success(
            mapOf(
                "hasSensor" to true,
                "heading" to deg,
                "accuracy" to lastAccuracy,
            ),
        )
    }
}
