package com.meshcentral.htcommander

import android.content.pm.ApplicationInfo
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var bluetoothClassicPlugin: BluetoothClassicPlugin? = null
    private var speechToTextPlugin: AndroidSpeechToTextPlugin? = null
    private var huntChannel: MethodChannel? = null
    private var diagnosticAudio: RadioDiagnosticAudio? = null
    private var radioDiagnosticChannel: MethodChannel? = null
    private var accessoryDiagnostic: AccessoryDiagnostic? = null
    private var accessoryChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val plugin = BluetoothClassicPlugin(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        plugin.activity = this
        bluetoothClassicPlugin = plugin
        speechToTextPlugin = AndroidSpeechToTextPlugin(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        AndroidAutoBridge.attach(flutterEngine.dartExecutor.binaryMessenger)

        // Never expose diagnostic native channels in non-debuggable APKs.
        if ((applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0) {
            val diagnostic = RadioDiagnosticAudio(this)
            diagnosticAudio = diagnostic
            radioDiagnosticChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "org.foxbeacon.app/radio_diagnostic")
            radioDiagnosticChannel?.setMethodCallHandler { call, result ->
                when (call.method) {
                    "play" -> diagnostic.play(call.argument<String>("path"), call.argument<Boolean>("handsFree") == true, result)
                    else -> result.notImplemented()
                }
            }
            val accessory = AccessoryDiagnostic(this)
            accessoryDiagnostic = accessory
            accessoryChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "org.foxbeacon.app/accessory_diagnostic")
            accessoryChannel?.setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "start" -> { accessory.start(); result.success(accessory.status()) }
                        "status" -> result.success(accessory.status())
                        "discoverable" -> { accessory.discoverable(); result.success(accessory.status()) }
                        "stop" -> { accessory.stop(); result.success(accessory.status()) }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) { result.error("ACCESSORY", e.message, null) }
            }
        }
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "org.foxbeacon.app/hunt")
        huntChannel = channel
        FoxHuntService.requestDartStop = { reason -> channel.invokeMethod("stopRequested", reason) }
        FoxHuntService.emergencyDisconnect = { plugin.emergencyDisconnect() }
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> FoxHuntService.start(this, result)
                "heartbeat" -> result.success(FoxHuntService.heartbeat(call.arguments as? String ?: "Hunt active"))
                "stop" -> { FoxHuntService.stop(); result.success(null) }
                else -> result.notImplemented()
            }
        }
    }

    override fun onPause() {
        diagnosticAudio?.finish("Activity paused; playback stopped.")
        super.onPause()
    }

    override fun onDestroy() {
        accessoryDiagnostic?.stop("Activity destroyed.")
        accessoryChannel?.setMethodCallHandler(null)
        diagnosticAudio?.finish("Activity destroyed; playback stopped.")
        radioDiagnosticChannel?.setMethodCallHandler(null)
        FoxHuntService.abort("Stopped - Android activity destroyed")
        huntChannel?.setMethodCallHandler(null)
        FoxHuntService.requestDartStop = null
        FoxHuntService.emergencyDisconnect = null
        super.onDestroy()
    }
}


