package dev.rsmonitor.rs_monitor

import android.content.Context
import dev.rsmonitor.rs_monitor.bridge.HostActivityFlutterApi
import dev.rsmonitor.rs_monitor.engine.EngineHolder
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

/** Não cria motor próprio: usa o motor único, que continua vivo quando a tela fecha. */
class MainActivity : FlutterActivity() {
    override fun provideFlutterEngine(context: Context): FlutterEngine = EngineHolder.get(context)

    override fun shouldDestroyEngineWithHost(): Boolean = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Na primeira abertura o Dart ainda não ouviu: o aviso se perde, e tudo bem (nada a refazer).
        HostActivityFlutterApi(flutterEngine.dartExecutor.binaryMessenger).onActivityAttached { }
    }
}
