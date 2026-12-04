package id.sch.baktiidhata.biexam_exambro

import android.content.res.Configuration
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Blokir screenshot, perekaman layar, dan preview di recent apps
        window.setFlags(
            WindowManager.LayoutParams.FLAG_SECURE,
            WindowManager.LayoutParams.FLAG_SECURE
        )
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "exambro/lock")
        channel!!.setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        try { startLockTask(); result.success(true) }
                        catch (e: Exception) { result.success(false) }
                    }
                    "stop" -> {
                        try { stopLockTask() } catch (e: Exception) {}
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    // Dipanggil saat siswa masuk/keluar mode split screen atau jendela mengambang
    @Suppress("DEPRECATION")
    override fun onMultiWindowModeChanged(isInMultiWindowMode: Boolean, newConfig: Configuration) {
        super.onMultiWindowModeChanged(isInMultiWindowMode, newConfig)
        channel?.invokeMethod("multiWindow", isInMultiWindowMode)
    }
}
