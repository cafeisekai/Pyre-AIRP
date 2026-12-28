package io.github.cafeisekai.pyreairp

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/** Nama sendiri supaya tidak bentrok dengan FileProvider milik plugin. */
class UpdateProvider : FileProvider()

class MainActivity : FlutterActivity() {
    private var soundsOrNull: Sounds? = null
    private val sounds get() = soundsOrNull ?: Sounds(applicationContext).also { soundsOrNull = it }

    override fun onDestroy() {
        soundsOrNull?.release()
        soundsOrNull = null
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pyre/system")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        // Warna Material You dari wallpaper; null sebelum Android 12.
                        "seed" -> result.success(
                            if (Build.VERSION.SDK_INT >= 31)
                                getColor(android.R.color.system_accent1_500)
                                    .toLong() and 0xFFFFFFFFL
                            else null
                        )
                        // true = pemasang sistem terbuka, false = izin diminta dulu.
                        "install" -> result.success(install(File(call.arguments as String)))
                        "effect" -> {
                            sounds.effect(call.argument<String>("name")!!, call.volume())
                            result.success(null)
                        }
                        "background" -> {
                            sounds.background(call.argument<String>("name"), call.volume())
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("system", e.message, null)
                }
            }
    }

    private fun MethodCall.volume() = argument<Double>("volume")!!.toFloat()

    private fun install(apk: File): Boolean {
        if (Build.VERSION.SDK_INT >= 26 && !packageManager.canRequestPackageInstalls()) {
            startActivity(
                Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName"))
            )
            return false
        }
        val uri = FileProvider.getUriForFile(this, "$packageName.pembaruan", apk)
        startActivity(
            Intent(Intent.ACTION_VIEW)
                .setDataAndType(uri, "application/vnd.android.package-archive")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        )
        return true
    }
}
