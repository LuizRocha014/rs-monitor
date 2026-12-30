package dev.rsmonitor.rs_monitor.engine

import android.content.Context
import dev.rsmonitor.rs_monitor.bt.BtClassicBridge
import dev.rsmonitor.rs_monitor.car.CarBridge
import dev.rsmonitor.rs_monitor.routing.FileHashBridge
import dev.rsmonitor.rs_monitor.routing.ValhallaBridge
import dev.rsmonitor.rs_monitor.service.ServiceBridge
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor

/**
 * Motor Flutter único do app. O núcleo em Dart (conexão com o ELM327) roda nele,
 * e a Activity, o serviço e o Android Auto usam o mesmo — nunca há duas conexões.
 */
object EngineHolder {
    const val ENGINE_ID = "rs_monitor_main"

    @Volatile
    private var engine: FlutterEngine? = null

    /** Precisa ser chamado na thread principal. */
    fun get(context: Context): FlutterEngine {
        engine?.let { return it }
        synchronized(this) {
            engine?.let { return it }
            val app = context.applicationContext
            val created = FlutterEngine(app)
            val messenger = created.dartExecutor.binaryMessenger
            BtClassicBridge.install(app, messenger)
            ServiceBridge.install(app, messenger)
            CarBridge.install(messenger)
            ValhallaBridge.install(app, messenger)
            FileHashBridge.install(messenger)
            created.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint.createDefault())
            FlutterEngineCache.getInstance().put(ENGINE_ID, created)
            engine = created
            return created
        }
    }
}
