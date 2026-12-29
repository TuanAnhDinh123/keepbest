package com.example.keepbest

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** Phần Android của `lib/data/transfer_device.dart`. */
class MainActivity : FlutterActivity() {
    private var locationResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "keepbest/transfer")
            .setMethodCallHandler(::handleCall)
    }

    private fun handleCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "requestMediaLocation" -> requestMediaLocation(result)
            "keepScreenOn" -> {
                val flag = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                if (call.arguments == true) window.addFlags(flag) else window.clearFlags(flag)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun requestMediaLocation(result: MethodChannel.Result) {
        // Trước Android 10 hệ thống không che vị trí.
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q || hasMediaLocation()) {
            result.success(true)
            return
        }
        locationResult?.success(false)
        locationResult = result
        requestPermissions(arrayOf(Manifest.permission.ACCESS_MEDIA_LOCATION), LOCATION_REQUEST)
    }

    private fun hasMediaLocation() =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.Q ||
            checkSelfPermission(Manifest.permission.ACCESS_MEDIA_LOCATION) ==
            PackageManager.PERMISSION_GRANTED

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (requestCode != LOCATION_REQUEST) {
            super.onRequestPermissionsResult(requestCode, permissions, grantResults)
            return
        }
        locationResult?.success(hasMediaLocation())
        locationResult = null
    }

    private companion object {
        const val LOCATION_REQUEST = 4207
    }
}
