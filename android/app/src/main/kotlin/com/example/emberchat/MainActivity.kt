package com.example.emberchat

import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pyre/system")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // Warna Material You dari wallpaper; null sebelum Android 12.
                    "seed" -> result.success(
                        if (Build.VERSION.SDK_INT >= 31)
                            getColor(android.R.color.system_accent1_500)
                                .toLong() and 0xFFFFFFFFL
                        else null
                    )
                    else -> result.notImplemented()
                }
            }
    }
}
