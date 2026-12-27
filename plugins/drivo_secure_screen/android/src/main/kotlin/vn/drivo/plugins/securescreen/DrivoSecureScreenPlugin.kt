package vn.drivo.plugins.securescreen

import android.app.Activity
import android.os.Handler
import android.os.Looper
import android.view.WindowManager
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.EventChannel

/**
 * Plugin bảo vệ màn hình nhạy cảm Android: bật/tắt `WindowManager.LayoutParams.FLAG_SECURE`
 * trên cửa sổ Activity hiện tại (chống chụp màn hình, chống ghi màn hình & ẩn preview Recents).
 */
class DrivoSecureScreenPlugin :
    FlutterPlugin,
    ActivityAware,
    SecureScreenHostApi,
    EventChannel.StreamHandler {

    companion object {
        const val EVENTS_CHANNEL_NAME = "vn.drivo.plugins/drivo_secure_screen/events"
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var activity: Activity? = null
    private var eventsChannel: EventChannel? = null
    private var eventsSink: EventChannel.EventSink? = null

    @Volatile
    private var secureModeEnabled: Boolean = false

    @Volatile
    private var activeWatermarkText: String? = null

    override fun onAttachedToEngine(flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        SecureScreenHostApi.setUp(flutterPluginBinding.binaryMessenger, this)
        eventsChannel = EventChannel(flutterPluginBinding.binaryMessenger, EVENTS_CHANNEL_NAME)
        eventsChannel?.setStreamHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        SecureScreenHostApi.setUp(binding.binaryMessenger, null)
        eventsChannel?.setStreamHandler(null)
        eventsChannel = null
        eventsSink = null
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
        applyWindowSecureFlag(secureModeEnabled)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activity = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activity = binding.activity
        applyWindowSecureFlag(secureModeEnabled)
    }

    override fun onDetachedFromActivity() {
        activity = null
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventsSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventsSink = null
    }

    override fun setSecureModeEnabled(enabled: Boolean) {
        secureModeEnabled = enabled
        if (!enabled) {
            activeWatermarkText = null
        }
        applyWindowSecureFlag(enabled)
        emitEvent("secureModeChanged")
    }

    override fun setDynamicWatermark(config: SecureScreenWatermarkConfig?) {
        activeWatermarkText = config?.let {
            "${it.userLabel} · ${it.screenCode} · ${it.sessionTag} · ${it.timestampIso}"
        }
        emitEvent("watermarkUpdated")
    }

    override fun isSecureModeEnabled(): Boolean {
        return secureModeEnabled
    }

    override fun isScreenCaptured(): Boolean {
        // Khi FLAG_SECURE bật trên Android, hệ điều hành chặn hoàn toàn screenshot & screen recording ở tầng SurfaceFlinger.
        return false
    }

    override fun getStatus(): SecureScreenStatus {
        return SecureScreenStatus(
            isSecureModeEnabled = secureModeEnabled,
            isScreenCaptured = isScreenCaptured(),
            platformMechanism = "Android WindowManager.LayoutParams.FLAG_SECURE",
            activeWatermarkText = activeWatermarkText,
        )
    }

    private fun applyWindowSecureFlag(enabled: Boolean) {
        val currentActivity = activity ?: return
        currentActivity.runOnUiThread {
            val window = currentActivity.window ?: return@runOnUiThread
            if (enabled) {
                window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
            } else {
                window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
            }
        }
    }

    private fun emitEvent(type: String) {
        val payload = mutableMapOf<String, Any>(
            "type" to type,
            "isScreenCaptured" to isScreenCaptured(),
            "isSecureModeEnabled" to secureModeEnabled,
            "platform" to "android",
            "timestampEpochMs" to System.currentTimeMillis(),
        )
        activeWatermarkText?.let { payload["activeWatermarkText"] = it }
        mainHandler.post {
            eventsSink?.success(payload)
        }
    }
}
