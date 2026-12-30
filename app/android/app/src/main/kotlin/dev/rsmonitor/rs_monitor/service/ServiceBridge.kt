package dev.rsmonitor.rs_monitor.service

import android.content.Context
import android.content.Intent
import androidx.core.content.ContextCompat
import dev.rsmonitor.rs_monitor.bridge.BridgeError
import dev.rsmonitor.rs_monitor.bridge.ServiceHostApi
import dev.rsmonitor.rs_monitor.bridge.ServiceNotice
import io.flutter.plugin.common.BinaryMessenger

class ServiceBridge private constructor(private val context: Context) : ServiceHostApi {

    companion object {
        fun install(context: Context, messenger: BinaryMessenger) {
            ServiceHostApi.setUp(messenger, ServiceBridge(context))
        }
    }

    override fun start(notice: ServiceNotice) {
        try {
            ContextCompat.startForegroundService(context, ObdForegroundService.intent(context, notice))
        } catch (e: Exception) {
            // Android 12+ não deixa iniciar a partir do segundo plano (ex.: aberto só pelo Android Auto).
            throw BridgeError("start_failed", e.message ?: e.javaClass.simpleName)
        }
    }

    override fun update(notice: ServiceNotice) {
        ObdForegroundService.update(context, notice)
    }

    override fun stop() {
        context.stopService(Intent(context, ObdForegroundService::class.java))
    }
}
