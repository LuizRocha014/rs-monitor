package dev.rsmonitor.rs_monitor.bt

import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothSocket
import android.content.Context
import android.os.Handler
import android.os.Looper
import dev.rsmonitor.rs_monitor.bridge.BondedDevice
import dev.rsmonitor.rs_monitor.bridge.BridgeError
import dev.rsmonitor.rs_monitor.bridge.BtClassicFlutterApi
import dev.rsmonitor.rs_monitor.bridge.BtClassicHostApi
import io.flutter.plugin.common.BinaryMessenger
import java.io.IOException
import java.util.UUID
import java.util.concurrent.Executors

/**
 * Bluetooth Classic (SPP/RFCOMM) para ELM327 v1.5. Só move bytes:
 * toda a interpretação (framing pelo `>`, parser) fica no Dart.
 */
@SuppressLint("MissingPermission") // O Dart pede BLUETOOTH_CONNECT antes de chamar.
class BtClassicBridge private constructor(
    private val context: Context,
    messenger: BinaryMessenger,
) : BtClassicHostApi {

    companion object {
        private val SPP_UUID: UUID = UUID.fromString("00001101-0000-1000-8000-00805F9B34FB")

        fun install(context: Context, messenger: BinaryMessenger) {
            BtClassicHostApi.setUp(messenger, BtClassicBridge(context, messenger))
        }
    }

    private val flutterApi = BtClassicFlutterApi(messenger)
    private val main = Handler(Looper.getMainLooper())
    private val io = Executors.newSingleThreadExecutor()

    @Volatile
    private var socket: BluetoothSocket? = null

    private fun adapter(): BluetoothAdapter? =
        context.getSystemService(BluetoothManager::class.java)?.adapter

    override fun bondedDevices(): List<BondedDevice> {
        val adapter = adapter() ?: throw BridgeError("unavailable", "Este aparelho não tem Bluetooth")
        if (!adapter.isEnabled) throw BridgeError("disabled", "O Bluetooth está desligado")
        return adapter.bondedDevices
            .map { BondedDevice(name = it.name ?: it.address, address = it.address) }
            .sortedBy { it.name }
    }

    override fun connect(address: String, callback: (Result<Unit>) -> Unit) {
        io.execute {
            try {
                closeSocket()
                val adapter = adapter() ?: throw IOException("Bluetooth indisponível")
                // Busca em andamento deixa o RFCOMM lento, mas cancelar exige BLUETOOTH_SCAN no Android 12+;
                // sem essa permissão, conecta assim mesmo.
                try {
                    adapter.cancelDiscovery()
                } catch (_: SecurityException) {
                }
                val device = adapter.getRemoteDevice(address)
                val connected = try {
                    device.createRfcommSocketToServiceRecord(SPP_UUID).also { it.connect() }
                } catch (first: IOException) {
                    // Muitos clones só aceitam o canal 1 direto, sem SDP.
                    val method = device.javaClass.getMethod("createRfcommSocket", Int::class.javaPrimitiveType)
                    (method.invoke(device, 1) as BluetoothSocket).also { it.connect() }
                }
                socket = connected
                startReader(connected)
                main.post { callback(Result.success(Unit)) }
            } catch (e: Exception) {
                main.post { callback(Result.failure(BridgeError("connect_failed", e.message ?: e.javaClass.simpleName))) }
            }
        }
    }

    override fun write(bytes: ByteArray) {
        val current = socket ?: throw BridgeError("not_connected", "Sem conexão Bluetooth")
        io.execute {
            try {
                current.outputStream.write(bytes)
                current.outputStream.flush()
            } catch (e: IOException) {
                dropped(current, e.message)
            }
        }
    }

    override fun disconnect() {
        io.execute { closeSocket() }
    }

    private fun startReader(current: BluetoothSocket) {
        Thread({
            val buffer = ByteArray(1024)
            try {
                val input = current.inputStream
                while (true) {
                    val count = input.read(buffer)
                    if (count < 0) break
                    val chunk = buffer.copyOf(count)
                    main.post { flutterApi.onBytes(chunk) {} }
                }
            } catch (_: IOException) {
            }
            dropped(current, "Conexão Bluetooth encerrada")
        }, "elm327-reader").apply { isDaemon = true }.start()
    }

    private fun dropped(current: BluetoothSocket, reason: String?) {
        if (socket !== current) return
        closeSocket()
        main.post { flutterApi.onDisconnected(reason) {} }
    }

    private fun closeSocket() {
        val current = socket ?: return
        socket = null
        try {
            current.close()
        } catch (_: IOException) {
        }
    }
}
