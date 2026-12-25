package com.meshcentral.htcommander

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodChannel

/** Local file playback only; does not issue any radio commands or record audio. */
class RadioDiagnosticAudio(context: Context) {
    private val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private val handler = Handler(Looper.getMainLooper())
    private var pending: MethodChannel.Result? = null
    private var player: MediaPlayer? = null
    private var oldMode: Int? = null
    private val report = mutableListOf<String>()

    private fun describe(d: AudioDeviceInfo?): String =
        if (d == null) "none" else "${d.productName} (type ${d.type}, id ${d.id})"

    fun play(path: String?, handsFree: Boolean, result: MethodChannel.Result) {
        if (pending != null) {
            result.error("BUSY", "Audio test already running", null)
            return
        }
        if (Build.VERSION.SDK_INT < 31) {
            result.error("VERSION", "This test requires Android 12 or newer.", null)
            return
        }
        if (path.isNullOrBlank()) {
            result.error("FILE", "Choose a local audio file.", null)
            return
        }
        pending = result
        report.clear()
        report.add("Audio diagnostic: ${if (handsFree) "hands-free (SCO)" else "media (A2DP)"}")
        try {
            if (audio.mode != AudioManager.MODE_NORMAL) {
                finish("Audio already in use by another call or communication app.")
                return
            }
            val devices = if (handsFree) audio.availableCommunicationDevices
                else audio.getDevices(AudioManager.GET_DEVICES_OUTPUTS).toList()
            report.add("Available: ${devices.joinToString("; ") { describe(it) }}")
            val expectedType = if (handsFree) AudioDeviceInfo.TYPE_BLUETOOTH_SCO else AudioDeviceInfo.TYPE_BLUETOOTH_A2DP
            val matching = devices.filter {
                val name = it.productName.toString().lowercase()
                it.type == expectedType && (name.contains("td-h3") || name.contains("td-h9") || name.contains("tidradio"))
            }
            if (matching.size != 1) {
                finish("No unique matching TIDRADIO audio device. Pair the radio with Android first; no audio played.")
                return
            }
            val target = matching.single()
            report.add("Target: ${describe(target)}")
            if (handsFree) {
                oldMode = audio.mode
                audio.mode = AudioManager.MODE_IN_COMMUNICATION
                val selected = audio.setCommunicationDevice(target)
                report.add("Communication route requested: $selected")
                if (!selected) {
                    finish("Android rejected the requested route.")
                    return
                }
            }
            handler.postDelayed({ if (pending != null) finish("Audio test time limit reached.") }, 22000)
            handler.postDelayed({
                if (pending == null) return@postDelayed
                try {
                    if (handsFree) {
                        val actual = audio.communicationDevice
                        report.add("Active communication device: ${describe(actual)}")
                        if (actual?.id != target.id) {
                            finish("Requested hands-free route was not established; no playback.")
                            return@postDelayed
                        }
                    }
                    val p = MediaPlayer()
                    player = p
                    p.setAudioAttributes(AudioAttributes.Builder()
                        .setUsage(if (handsFree) AudioAttributes.USAGE_VOICE_COMMUNICATION else AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build())
                    p.setDataSource(path)
                    p.setOnErrorListener { _, what, extra ->
                        finish("Playback error $what / $extra"); true
                    }
                    p.setOnPreparedListener {
                        try {
                            if (!p.setPreferredDevice(target)) {
                                finish("Android rejected preferred output device.")
                            } else {
                                p.isLooping = true
                                p.start()
                                report.add("Playback started (15 seconds maximum).")
                                handler.postDelayed({
                                    if (player === p) {
                                        val routed = p.routedDevice
                                        report.add("Actual playback route: ${describe(routed)}")
                                        if (routed?.id != target.id) finish("Playback route not confirmed; stopped.")
                                    }
                                }, 1000)
                                handler.postDelayed({
                                    if (player === p) finish("Playback window complete.")
                                }, 15000)
                            }
                        } catch (e: Exception) { finish("Playback start failed: ${e.message}") }
                    }
                    p.prepareAsync()
                } catch (e: Exception) { finish("Playback setup failed: ${e.message}") }
            }, if (handsFree) 1800L else 100L)
        } catch (e: Exception) { finish("Audio route failed: ${e.message}") }
    }

    fun finish(reason: String) {
        val result = pending ?: return
        pending = null
        handler.removeCallbacksAndMessages(null)
        try { player?.release() } catch (_: Exception) {}
        player = null
        if (oldMode != null && Build.VERSION.SDK_INT >= 31) {
            try { audio.clearCommunicationDevice() } catch (_: Exception) {}
            try { audio.mode = oldMode!! } catch (_: Exception) {}
        }
        oldMode = null
        report.add(reason)
        result.success(report.joinToString("\n"))
    }
}
