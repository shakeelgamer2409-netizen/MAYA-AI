package com.orailnoor.privateagent

import android.Manifest
import android.app.NotificationManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.hardware.camera2.CameraManager
import android.media.AudioManager
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.telecom.TelecomManager
import android.view.KeyEvent
import android.view.View
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.privateagent/accessibility"
    private val EVENT_CHANNEL = "com.privateagent/accessibility_events"
    private val AIRA_NATIVE_CHANNEL = "com.privateagent/aira_native"
    private val WHATSAPP_EVENT_CHANNEL = "com.privateagent/whatsapp_events"
    private val CALL_EVENT_CHANNEL = "com.privateagent/call_events"

    private var eventSink: EventChannel.EventSink? = null
    private var whatsappEventSink: EventChannel.EventSink? = null
    private var callEventSink: EventChannel.EventSink? = null
    private var overlayView: View? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    AgentAccessibilityService.eventListener = { eventMap ->
                        runOnUiThread {
                            eventSink?.success(eventMap)
                        }
                    }
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                    AgentAccessibilityService.eventListener = null
                }
            }
        )

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, WHATSAPP_EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    whatsappEventSink = events
                    AiraNotificationListenerService.eventListener = { eventMap ->
                        runOnUiThread {
                            whatsappEventSink?.success(eventMap)
                        }
                    }
                }

                override fun onCancel(arguments: Any?) {
                    whatsappEventSink = null
                    AiraNotificationListenerService.eventListener = null
                }
            }
        )

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, CALL_EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    callEventSink = events
                    CallStateReceiver.eventListener = { eventMap ->
                        runOnUiThread {
                            callEventSink?.success(eventMap)
                        }
                    }
                }

                override fun onCancel(arguments: Any?) {
                    callEventSink = null
                    CallStateReceiver.eventListener = null
                }
            }
        )

        registerAccessibilityChannel(flutterEngine, this)
        registerAiraNativeChannel(flutterEngine, this)
    }

    companion object {
        private var flashlightOn = false

        fun registerAiraNativeChannel(flutterEngine: FlutterEngine, context: Context) {
            val voiceAuth = VoiceAuthManager(context)
            val mainHandler = Handler(Looper.getMainLooper())

            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.privateagent/aira_native")
                .setMethodCallHandler { call, result ->
                    when (call.method) {
                        // --- Voice Authentication ---
                        "hasEnrolledVoice" -> result.success(voiceAuth.hasEnrolledVoice())
                        "isVoiceLockEnabled" -> result.success(voiceAuth.isVoiceLockEnabled())
                        "setVoiceLockEnabled" -> {
                            val enabled = call.argument<Boolean>("enabled") ?: false
                            voiceAuth.setVoiceLockEnabled(enabled)
                            result.success(true)
                        }
                        "getVoiceThreshold" -> result.success(voiceAuth.getThreshold())
                        "setVoiceThreshold" -> {
                            val threshold = call.argument<Double>("threshold") ?: 0.78
                            voiceAuth.setThreshold(threshold)
                            result.success(true)
                        }
                        "clearVoiceProfile" -> {
                            voiceAuth.clearVoiceProfile()
                            result.success(true)
                        }
                        "enrollOwnerVoice" -> {
                            val durationMs = call.argument<Int>("durationMs") ?: 3500
                            Thread {
                                val res = voiceAuth.enrollOwnerVoice(durationMs)
                                mainHandler.post { result.success(res) }
                            }.start()
                        }
                        "verifySpeaker" -> {
                            val durationMs = call.argument<Int>("durationMs") ?: 2200
                            Thread {
                                val res = voiceAuth.verifySpeaker(durationMs)
                                mainHandler.post { result.success(res) }
                            }.start()
                        }

                        // --- Device Controls ---
                        "toggleFlashlight" -> {
                            val enableArg = call.argument<Boolean>("enable")
                            try {
                                val camManager = context.getSystemService(Context.CAMERA_SERVICE) as CameraManager
                                val cameraId = camManager.cameraIdList.firstOrNull()
                                if (cameraId != null) {
                                    val target = enableArg ?: !flashlightOn
                                    camManager.setTorchMode(cameraId, target)
                                    flashlightOn = target
                                    result.success(mapOf("success" to true, "enabled" to flashlightOn))
                                } else {
                                    result.success(mapOf("success" to false, "error" to "No camera found"))
                                }
                            } catch (e: Exception) {
                                result.success(mapOf("success" to false, "error" to (e.message ?: "Flashlight error")))
                            }
                        }

                        "setRingerMode" -> {
                            val mode = call.argument<String>("mode") ?: "normal"
                            try {
                                val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
                                val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !nm.isNotificationPolicyAccessGranted) {
                                    val intent = Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
                                    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                    context.startActivity(intent)
                                    result.success(mapOf("success" to false, "needsPermission" to true))
                                } else {
                                    audioManager.ringerMode = when (mode.lowercase()) {
                                        "silent" -> AudioManager.RINGER_MODE_SILENT
                                        "vibrate" -> AudioManager.RINGER_MODE_VIBRATE
                                        else -> AudioManager.RINGER_MODE_NORMAL
                                    }
                                    result.success(mapOf("success" to true, "mode" to mode))
                                }
                            } catch (e: Exception) {
                                result.success(mapOf("success" to false, "error" to (e.message ?: "Ringer error")))
                            }
                        }

                        "mediaControl" -> {
                            val action = call.argument<String>("action") ?: "play_pause"
                            try {
                                val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
                                val keyCode = when (action.lowercase()) {
                                    "next" -> KeyEvent.KEYCODE_MEDIA_NEXT
                                    "previous", "prev" -> KeyEvent.KEYCODE_MEDIA_PREVIOUS
                                    "play" -> KeyEvent.KEYCODE_MEDIA_PLAY
                                    "pause" -> KeyEvent.KEYCODE_MEDIA_PAUSE
                                    "stop" -> KeyEvent.KEYCODE_MEDIA_STOP
                                    else -> KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE
                                }
                                audioManager.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_DOWN, keyCode))
                                audioManager.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_UP, keyCode))
                                result.success(true)
                            } catch (_: Exception) {
                                result.success(false)
                            }
                        }

                        "toggleDnd" -> {
                            val enable = call.argument<Boolean>("enable") ?: true
                            try {
                                val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                                    if (!nm.isNotificationPolicyAccessGranted) {
                                        val intent = Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
                                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                        context.startActivity(intent)
                                        result.success(mapOf("success" to false, "needsPermission" to true))
                                    } else {
                                        nm.setInterruptionFilter(
                                            if (enable) NotificationManager.INTERRUPTION_FILTER_PRIORITY
                                            else NotificationManager.INTERRUPTION_FILTER_ALL
                                        )
                                        result.success(mapOf("success" to true, "enabled" to enable))
                                    }
                                } else {
                                    result.success(mapOf("success" to false, "error" to "Requires Android 6+"))
                                }
                            } catch (e: Exception) {
                                result.success(mapOf("success" to false, "error" to (e.message ?: "DND error")))
                            }
                        }

                        "lockScreen" -> {
                            result.success(AgentAccessibilityService.instance?.lockScreen() ?: false)
                        }

                        "openQuickSettings" -> {
                            result.success(AgentAccessibilityService.instance?.openQuickSettings() ?: false)
                        }

                        "openRecents" -> {
                            result.success(AgentAccessibilityService.instance?.openRecents() ?: false)
                        }

                        "openSystemPanel" -> {
                            val panel = call.argument<String>("panel") ?: "internet"
                            try {
                                val action = when (panel.lowercase()) {
                                    "wifi" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) Settings.Panel.ACTION_WIFI else Settings.ACTION_WIFI_SETTINGS
                                    "internet" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) Settings.Panel.ACTION_INTERNET_CONNECTIVITY else Settings.ACTION_WIRELESS_SETTINGS
                                    "volume" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) Settings.Panel.ACTION_VOLUME else Settings.ACTION_SOUND_SETTINGS
                                    "bluetooth" -> Settings.ACTION_BLUETOOTH_SETTINGS
                                    "nfc" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) Settings.Panel.ACTION_NFC else Settings.ACTION_NFC_SETTINGS
                                    else -> Settings.ACTION_SETTINGS
                                }
                                val intent = Intent(action)
                                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                context.startActivity(intent)
                                result.success(true)
                            } catch (_: Exception) {
                                result.success(false)
                            }
                        }

                        "getDeviceStatus" -> {
                            try {
                                val batteryIntent = context.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
                                val level = batteryIntent?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
                                val scale = batteryIntent?.getIntExtra(BatteryManager.EXTRA_SCALE, 100) ?: 100
                                val batteryPct = if (level >= 0 && scale > 0) (level * 100) / scale else -1
                                val status = batteryIntent?.getIntExtra(BatteryManager.EXTRA_STATUS, -1) ?: -1
                                val isCharging = status == BatteryManager.BATTERY_STATUS_CHARGING || status == BatteryManager.BATTERY_STATUS_FULL

                                val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
                                val ringerStr = when (audioManager.ringerMode) {
                                    AudioManager.RINGER_MODE_SILENT -> "silent"
                                    AudioManager.RINGER_MODE_VIBRATE -> "vibrate"
                                    else -> "normal"
                                }
                                result.success(mapOf(
                                    "battery" to batteryPct,
                                    "isCharging" to isCharging,
                                    "ringerMode" to ringerStr,
                                    "flashlightOn" to flashlightOn
                                ))
                            } catch (e: Exception) {
                                result.success(mapOf("error" to (e.message ?: "Status error")))
                            }
                        }

                        // --- Call Controls ---
                        "answerIncomingCall" -> {
                            try {
                                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                    val hasPerm = ContextCompat.checkSelfPermission(context, Manifest.permission.ANSWER_PHONE_CALLS) == PackageManager.PERMISSION_GRANTED
                                    if (!hasPerm) {
                                        result.success(mapOf("success" to false, "error" to "ANSWER_PHONE_CALLS permission not granted"))
                                    } else {
                                        val telecomManager = context.getSystemService(Context.TELECOM_SERVICE) as TelecomManager
                                        @Suppress("DEPRECATION")
                                        telecomManager.acceptRingingCall()
                                        val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
                                        audioManager.mode = AudioManager.MODE_IN_COMMUNICATION
                                        audioManager.isSpeakerphoneOn = true
                                        result.success(mapOf("success" to true))
                                    }
                                } else {
                                    result.success(mapOf("success" to false, "error" to "Requires Android 8+"))
                                }
                            } catch (e: Exception) {
                                result.success(mapOf("success" to false, "error" to (e.message ?: "Answer call failed")))
                            }
                        }

                        "endCall" -> {
                            try {
                                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                                    val telecomManager = context.getSystemService(Context.TELECOM_SERVICE) as TelecomManager
                                    @Suppress("DEPRECATION")
                                    val ended = telecomManager.endCall()
                                    result.success(ended)
                                } else {
                                    result.success(false)
                                }
                            } catch (_: Exception) {
                                result.success(false)
                            }
                        }

                        "setSpeakerphone" -> {
                            val on = call.argument<Boolean>("on") ?: true
                            try {
                                val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
                                audioManager.isSpeakerphoneOn = on
                                result.success(true)
                            } catch (_: Exception) {
                                result.success(false)
                            }
                        }

                        // --- Notification Listener & WhatsApp Audio Share ---
                        "isNotificationListenerEnabled" -> {
                            val flat = Settings.Secure.getString(context.contentResolver, "enabled_notification_listeners") ?: ""
                            val cn = ComponentName(context, AiraNotificationListenerService::class.java).flattenToString()
                            result.success(flat.contains(cn) || flat.contains("AiraNotificationListenerService"))
                        }

                        "openNotificationListenerSettings" -> {
                            val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
                            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            context.startActivity(intent)
                            result.success(true)
                        }

                        "shareAudioToWhatsApp" -> {
                            val filePath = call.argument<String>("filePath") ?: ""
                            val senderName = call.argument<String>("senderName") ?: ""
                            val packageName = call.argument<String>("packageName") ?: "com.whatsapp"
                            try {
                                val file = File(filePath)
                                if (!file.exists()) {
                                    result.success(mapOf("success" to false, "error" to "Audio file not found"))
                                } else {
                                    val uri = FileProvider.getUriForFile(
                                        context,
                                        "${context.packageName}.fileprovider",
                                        file
                                    )
                                    AgentAccessibilityService.pendingWhatsAppTarget = senderName.ifEmpty { null }
                                    AgentAccessibilityService.pendingWhatsAppTimestamp = System.currentTimeMillis()

                                    val shareIntent = Intent(Intent.ACTION_SEND).apply {
                                        type = "audio/*"
                                        putExtra(Intent.EXTRA_STREAM, uri)
                                        setPackage(packageName)
                                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                    }
                                    context.startActivity(shareIntent)
                                    result.success(mapOf("success" to true))
                                }
                            } catch (e: Exception) {
                                result.success(mapOf("success" to false, "error" to (e.message ?: "Share failed")))
                            }
                        }

                        else -> result.notImplemented()
                    }
                }
        }

        fun registerAccessibilityChannel(flutterEngine: FlutterEngine, context: android.content.Context) {
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.privateagent/accessibility")
                .setMethodCallHandler { call, result ->
                    android.util.Log.d("PrivateAgentKotlin", "Received method call: ${call.method}")
                    when (call.method) {
                        "ping" -> result.success(true)

                        "logToNative" -> {
                            val msg = call.argument<String>("message") ?: ""
                            android.util.Log.d("PrivateAgentDart", msg)
                            result.success(true)
                        }

                        "isServiceRunning" -> {
                            result.success(AgentAccessibilityService.isRunning())
                        }

                        "checkOverlayPermission" -> {
                            result.success(Settings.canDrawOverlays(context))
                        }

                        "requestOverlayPermission" -> {
                            val intent = Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:${context.packageName}"))
                            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            context.startActivity(intent)
                            result.success(true)
                        }

                        "showMacroOverlay" -> {
                            result.error("NOT_SUPPORTED", "Macro overlay not supported from background", null)
                        }

                        "hideMacroOverlay" -> {
                            result.success(true)
                        }

                        "openAccessibilitySettings" -> {
                            val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
                            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            context.startActivity(intent)
                            result.success(true)
                        }

                        "dumpScreen" -> {
                            val service = AgentAccessibilityService.instance
                            if (service == null) {
                                result.error("SERVICE_NOT_RUNNING", "Accessibility service is not running", null)
                            } else {
                                val nodes = service.dumpScreen()
                                result.success(nodes)
                            }
                        }

                        "takeScreenshot" -> {
                            val service = AgentAccessibilityService.instance
                            if (service == null) {
                                result.error("SERVICE_NOT_RUNNING", "Accessibility service is not running", null)
                            } else {
                                if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.R) {
                                    service.takeScreenshot { base64 ->
                                        if (base64 != null) {
                                            result.success(base64)
                                        } else {
                                            result.error("SCREENSHOT_FAILED", "Failed to capture screenshot", null)
                                        }
                                    }
                                } else {
                                    result.error("UNSUPPORTED_VERSION", "Screenshot requires Android 11 (API 30) or higher", null)
                                }
                            }
                        }

                        "clickByText" -> {
                            val text = call.argument<String>("text") ?: ""
                            val service = AgentAccessibilityService.instance
                            if (service == null) {
                                result.error("SERVICE_NOT_RUNNING", "Accessibility service is not running", null)
                            } else {
                                result.success(service.clickByText(text))
                            }
                        }

                        "clickAt" -> {
                            val x = call.argument<Double>("x")?.toFloat() ?: 0f
                            val y = call.argument<Double>("y")?.toFloat() ?: 0f
                            val service = AgentAccessibilityService.instance
                            if (service == null) {
                                result.error("SERVICE_NOT_RUNNING", "Accessibility service is not running", null)
                            } else {
                                result.success(service.clickAtCoordinates(x, y))
                            }
                        }

                        "typeText" -> {
                            val text = call.argument<String>("text") ?: ""
                            val hint = call.argument<String>("fieldHint")
                            val service = AgentAccessibilityService.instance
                            if (service == null) {
                                result.error("SERVICE_NOT_RUNNING", "Accessibility service is not running", null)
                            } else {
                                result.success(service.typeText(text, hint))
                            }
                        }

                        "pressEnter" -> {
                            val service = AgentAccessibilityService.instance
                            if (service == null) {
                                result.error("SERVICE_NOT_RUNNING", "Accessibility service is not running", null)
                            } else {
                                result.success(service.pressEnter())
                            }
                        }

                        "scroll" -> {
                            val direction = call.argument<String>("direction") ?: "down"
                            val target = call.argument<String>("target")
                            val service = AgentAccessibilityService.instance
                            if (service == null) {
                                result.error("SERVICE_NOT_RUNNING", "Accessibility service is not running", null)
                            } else {
                                result.success(service.scroll(direction, target))
                            }
                        }

                        "showToast" -> {
                            val message = call.argument<String>("message") ?: ""
                            android.widget.Toast.makeText(context, message, android.widget.Toast.LENGTH_SHORT).show()
                            result.success(true)
                        }

                        "swipe" -> {
                            val startX = call.argument<Double>("startX")?.toFloat() ?: 0f
                            val startY = call.argument<Double>("startY")?.toFloat() ?: 0f
                            val endX = call.argument<Double>("endX")?.toFloat() ?: 0f
                            val endY = call.argument<Double>("endY")?.toFloat() ?: 0f
                            val service = AgentAccessibilityService.instance
                            if (service == null) {
                                result.error("SERVICE_NOT_RUNNING", "Accessibility service is not running", null)
                            } else {
                                result.success(service.swipe(startX, startY, endX, endY))
                            }
                        }

                        "pressBack" -> {
                            val service = AgentAccessibilityService.instance
                            if (service == null) {
                                result.error("SERVICE_NOT_RUNNING", "Accessibility service is not running", null)
                            } else {
                                result.success(service.pressBack())
                            }
                        }

                        "pressHome" -> {
                            val service = AgentAccessibilityService.instance
                            if (service == null) {
                                result.error("SERVICE_NOT_RUNNING", "Accessibility service is not running", null)
                            } else {
                                result.success(service.pressHome())
                            }
                        }

                        "openNotifications" -> {
                            val service = AgentAccessibilityService.instance
                            if (service == null) {
                                result.error("SERVICE_NOT_RUNNING", "Accessibility service is not running", null)
                            } else {
                                result.success(service.openNotifications())
                            }
                        }

                        "getCurrentPackage" -> {
                            val service = AgentAccessibilityService.instance
                            if (service == null) {
                                result.error("SERVICE_NOT_RUNNING", "Accessibility service is not running", null)
                            } else {
                                result.success(service.getCurrentPackage())
                            }
                        }

                        else -> result.notImplemented()
                    }
                }
        }
    }
}

class BackgroundEngineReceiver : android.content.BroadcastReceiver() {
    override fun onReceive(context: android.content.Context, intent: android.content.Intent) {
        val engine = io.flutter.embedding.engine.FlutterEngineCache
            .getInstance()
            .get("myCachedEngine")
        if (engine == null) {
            android.util.Log.e("PrivateAgent", "Background engine myCachedEngine was not found")
            return
        }

        android.util.Log.d(
            "PrivateAgent",
            "Registering accessibility channel on myCachedEngine " +
                "(engine=${System.identityHashCode(engine)}, " +
                "dartExecuting=${engine.dartExecutor.isExecutingDart})"
        )
        MainActivity.registerAccessibilityChannel(engine, context.applicationContext)
        MainActivity.registerAiraNativeChannel(engine, context.applicationContext)
    }
}
