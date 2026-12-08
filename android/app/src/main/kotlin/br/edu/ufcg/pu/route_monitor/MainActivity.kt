package br.edu.ufcg.pu.route_monitor

import android.os.SystemClock
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, MONOTONIC_CLOCK_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method != "read") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                result.success(readMonotonicClock())
            }
    }

    /**
     * elapsedRealtime counts from boot and ignores any wall-clock change the
     * user makes, so the app can tell how much time really passed since the
     * last sync. BOOT_COUNT tells a reboot apart (elapsedRealtime restarts at
     * zero then); null when the device does not expose it.
     */
    private fun readMonotonicClock(): Map<String, Any?> {
        val bootCount = try {
            Settings.Global.getInt(contentResolver, Settings.Global.BOOT_COUNT)
        } catch (error: Settings.SettingNotFoundException) {
            null
        }
        return mapOf(
            "elapsedRealtimeMs" to SystemClock.elapsedRealtime(),
            "bootCount" to bootCount,
        )
    }

    companion object {
        // Must match `PlatformMonotonicClock.channelName` in
        // lib/sync/monotonic_clock.dart.
        private const val MONOTONIC_CLOCK_CHANNEL = "br.edu.ufcg.pu.route_monitor/monotonic_clock"
    }
}
