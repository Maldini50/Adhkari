package com.adhkari.adhkari

import android.content.Intent
import android.net.Uri
import android.hardware.GeomagneticField
import android.provider.Settings
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : AudioServiceActivity() {
    private fun grantSound(id: String) {
        if (!id.matches(Regex("[0-9]+"))) return
        val uri = Uri.parse("content://com.adhkari.adhkari.adhan/" + id)
        for (pkg in listOf("android", "com.android.systemui")) {
            try { grantUriPermission(pkg, uri, Intent.FLAG_GRANT_READ_URI_PERMISSION) }
            catch (_: Exception) { }
        }
    }
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "adhkari/device")
            .setMethodCallHandler { call, result ->
                if (call.method == "batterySettings") {
                    try {
                        startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                        result.success(true)
                    } catch (_: Exception) {
                        try {
                            startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.parse("package:" + packageName)))
                            result.success(true)
                        } catch (_: Exception) { result.success(false) }
                    }
                } else result.notImplemented()
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "adhkari/compass")
            .setMethodCallHandler { call, result ->
                if (call.method == "declination") {
                    val lat = call.argument<Double>("lat")
                    val lon = call.argument<Double>("lon")
                    if (lat == null || lon == null) result.error("coordinates", "Missing coordinates", null)
                    else {
                        val field = GeomagneticField(lat.toFloat(), lon.toFloat(), 0f, System.currentTimeMillis())
                        result.success(field.declination.toDouble())
                    }
                } else result.notImplemented()
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "adhkari/voices")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "grant" -> { grantSound(call.arguments as? String ?: ""); result.success(null) }
                    "grantAll" -> {
                        File(filesDir, "adhan").listFiles()?.forEach { grantSound(it.nameWithoutExtension) }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}

