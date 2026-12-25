package com.meshcentral.htcommander

import android.app.Activity
import android.bluetooth.*
import android.bluetooth.le.*
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.os.ParcelUuid
import java.util.UUID
import java.util.concurrent.atomic.AtomicInteger

/** Diagnostic endpoint only. No radio commands, audio, or accessory emulation claims. */
class AccessoryDiagnostic(private val activity: Activity) {
    private val manager = activity.getSystemService(Context.BLUETOOTH_SERVICE) as BluetoothManager
    private val handler = Handler(Looper.getMainLooper())
    private val lines = mutableListOf<String>()
    private val generation = AtomicInteger(0)
    private val testService = UUID.fromString("9e85211b-8400-46a3-a8b9-e1198e9f7001")
    private val testCharacteristic = UUID.fromString("9e85211b-8400-46a3-a8b9-e1198e9f7002")
    private val spp = UUID.fromString("00001101-0000-1000-8000-00805f9b34fb")
    @Volatile private var active = false
    @Volatile private var server: BluetoothServerSocket? = null
    @Volatile private var peerSocket: BluetoothSocket? = null
    private var gatt: BluetoothGattServer? = null
    private var advertiser: BluetoothLeAdvertiser? = null
    private var advertiseCallback: AdvertiseCallback? = null

    private fun log(message: String) {
        synchronized(lines) {
            if (lines.size < 160) lines.add(message)
        }
    }

    fun status(): Map<String, Any> = mapOf(
        "active" to active,
        "report" to synchronized(lines) { lines.joinToString("\n") }
    )

    private fun current(id: Int) = active && generation.get() == id
    private fun name(device: BluetoothDevice): String =
        try { device.name ?: "Unknown" } catch (_: Exception) { "Unknown" }
    private fun isRadio(device: BluetoothDevice): Boolean {
        val n = name(device).lowercase()
        return n.contains("td-h3") || n.contains("td-h9") || n.contains("tidradio")
    }

    fun start() {
        if (active) return
        synchronized(lines) { lines.clear() }
        val adapter = manager.adapter
        if (adapter == null || !adapter.isEnabled) {
            log("Bluetooth unavailable or switched off.")
            return
        }
        active = true
        val id = generation.incrementAndGet()
        log("Fox Beacon accessory discovery test 0.8.11")
        log("Phone name: ${adapter.name ?: "(unknown)"}")
        log("Test service UUID: $testService (not a verified TIDRADIO protocol)")
        log("No PTT, audio, or radio programming payloads will be sent.")

        try {
            val socket = adapter.listenUsingRfcommWithServiceRecord("Fox Beacon test SPP", spp)
            server = socket
            log("Classic SPP service listening (1101).")
            Thread {
                try {
                    while (current(id)) {
                        val incoming = socket.accept()
                        if (!current(id)) { incoming.close(); break }
                        val device = incoming.remoteDevice
                        log("Classic connection from ${name(device)}")
                        if (!isRadio(device)) {
                            log("Non-TIDRADIO or unnamed peer: closed without reading.")
                            incoming.close()
                            continue
                        }
                        peerSocket = incoming
                        if (!current(id)) { incoming.close(); if (peerSocket === incoming) peerSocket = null; break }
                        try {
                            val buf = ByteArray(128)
                            while (current(id)) {
                                val n = incoming.inputStream.read(buf)
                                if (n < 0) break
                                if (n > 0) log("Classic RX: " + buf.take(n).joinToString(" ") { "%02X".format(it.toInt() and 0xff) })
                            }
                        } finally {
                            try { incoming.close() } catch (_: Exception) {}
                            if (peerSocket === incoming) peerSocket = null
                            if (current(id)) log("Classic peer disconnected.")
                        }
                    }
                } catch (e: Exception) {
                    if (current(id)) log("Classic listener ended: ${e.message}")
                }
            }.apply { name = "FoxBeaconAccessoryTest"; isDaemon = true; start() }
        } catch (e: Exception) { log("Classic service could not start: ${e.message}") }

        try {
            advertiser = adapter.bluetoothLeAdvertiser
            if (advertiser == null) {
                log("This phone does not expose BLE advertising.")
            } else {
                gatt = manager.openGattServer(activity, object : BluetoothGattServerCallback() {
                    override fun onServiceAdded(status: Int, service: BluetoothGattService) {
                        handler.post {
                            if (!current(id)) return@post
                            if (status != BluetoothGatt.GATT_SUCCESS) {
                                log("GATT service registration failed: $status")
                                return@post
                            }
                            beginAdvertising(id)
                        }
                    }

                    override fun onConnectionStateChange(device: BluetoothDevice, status: Int, newState: Int) {
                        if (!current(id)) return
                        log("BLE connection event: ${name(device)} state=$newState status=$status")
                        if (newState == BluetoothProfile.STATE_CONNECTED && !isRadio(device)) {
                            log("Non-TIDRADIO or unnamed BLE peer: disconnected.")
                            try { gatt?.cancelConnection(device) } catch (_: Exception) {}
                        }
                    }

                    override fun onCharacteristicReadRequest(device: BluetoothDevice, requestId: Int, offset: Int, characteristic: BluetoothGattCharacteristic) {
                        if (!current(id)) return
                        log("BLE read requested: ${characteristic.uuid}")
                        try { gatt?.sendResponse(device, requestId, BluetoothGatt.GATT_REQUEST_NOT_SUPPORTED, offset, null) } catch (_: Exception) {}
                    }

                    override fun onCharacteristicWriteRequest(device: BluetoothDevice, requestId: Int, characteristic: BluetoothGattCharacteristic, preparedWrite: Boolean, responseNeeded: Boolean, offset: Int, value: ByteArray) {
                        if (!current(id)) return
                        if (isRadio(device)) log("BLE write request: ${characteristic.uuid}, ${value.size} bytes (not acted on)")
                        if (responseNeeded) try { gatt?.sendResponse(device, requestId, BluetoothGatt.GATT_REQUEST_NOT_SUPPORTED, offset, null) } catch (_: Exception) {}
                    }
                })
                val service = BluetoothGattService(testService, BluetoothGattService.SERVICE_TYPE_PRIMARY)
                service.addCharacteristic(BluetoothGattCharacteristic(testCharacteristic,
                    BluetoothGattCharacteristic.PROPERTY_READ or BluetoothGattCharacteristic.PROPERTY_WRITE,
                    BluetoothGattCharacteristic.PERMISSION_READ or BluetoothGattCharacteristic.PERMISSION_WRITE))
                if (gatt?.addService(service) != true) log("GATT service could not be registered.")
            }
        } catch (e: Exception) { log("BLE setup failed: ${e.message}") }
        handler.postDelayed({ if (current(id)) stop("120-second test ended.") }, 120000)
    }

    private fun beginAdvertising(id: Int) {
        try {
            val callback = object : AdvertiseCallback() {
                override fun onStartSuccess(settingsInEffect: AdvertiseSettings) {
                    if (current(id)) log("BLE test service advertising successfully.")
                }
                override fun onStartFailure(errorCode: Int) {
                    if (current(id)) log("BLE advertising failed: $errorCode")
                }
            }
            advertiseCallback = callback
            val settings = AdvertiseSettings.Builder().setConnectable(true)
                .setAdvertiseMode(AdvertiseSettings.ADVERTISE_MODE_LOW_LATENCY).build()
            val data = AdvertiseData.Builder().addServiceUuid(ParcelUuid(testService)).build()
            val scanResponse = AdvertiseData.Builder().setIncludeDeviceName(true).build()
            advertiser?.startAdvertising(settings, data, scanResponse, callback)
        } catch (e: Exception) { log("BLE advertising could not start: ${e.message}") }
    }

    fun discoverable() {
        if (!active) return
        // Android presents an explicit authorization dialog; do not change phone name.
        try {
            activity.startActivity(Intent(BluetoothAdapter.ACTION_REQUEST_DISCOVERABLE)
                .putExtra(BluetoothAdapter.EXTRA_DISCOVERABLE_DURATION, 60))
            log("Requested 60 seconds of Classic discoverability; approve on Android.")
        } catch (e: Exception) { log("Discoverability request failed: ${e.message}") }
    }

    fun stop(reason: String = "Test stopped.") {
        if (!active) return
        active = false
        generation.incrementAndGet()
        handler.removeCallbacksAndMessages(null)
        try { advertiseCallback?.let { advertiser?.stopAdvertising(it) } } catch (_: Exception) {}
        try { gatt?.close() } catch (_: Exception) {}
        try { peerSocket?.close() } catch (_: Exception) {}
        try { server?.close() } catch (_: Exception) {}
        advertiser = null; advertiseCallback = null; gatt = null; peerSocket = null; server = null
        log(reason)
    }
}
