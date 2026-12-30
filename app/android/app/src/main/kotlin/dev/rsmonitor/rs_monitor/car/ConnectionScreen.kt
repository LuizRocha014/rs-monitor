package dev.rsmonitor.rs_monitor.car

import androidx.car.app.CarContext
import androidx.car.app.Screen
import androidx.car.app.model.Action
import androidx.car.app.model.ItemList
import androidx.car.app.model.ListTemplate
import androidx.car.app.model.Row
import androidx.car.app.model.Template
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.LifecycleOwner
import dev.rsmonitor.rs_monitor.bridge.CarAction

/**
 * Conexão pelo carro: simulador, adaptador salvo no celular ou desconectar.
 * Trocar/parear adaptador e escolher sensores fica no celular (lista longa, só parado).
 */
class ConnectionScreen(carContext: CarContext) : Screen(carContext), DefaultLifecycleObserver {

    private var lastStatus: String? = null
    private val listener: () -> Unit = {
        val s = CarBridge.snapshot
        val status = "${s?.connected}|${s?.status}|${s?.running}|${s?.adapter}"
        if (status != lastStatus) invalidate()
    }

    init {
        lifecycle.addObserver(this)
    }

    override fun onStart(owner: LifecycleOwner) {
        CarBridge.addListener(listener)
    }

    override fun onStop(owner: LifecycleOwner) {
        CarBridge.removeListener(listener)
    }

    override fun onGetTemplate(): Template {
        val s = CarBridge.snapshot
        lastStatus = "${s?.connected}|${s?.status}|${s?.running}|${s?.adapter}"
        val list = ItemList.Builder()
        list.addItem(
            Row.Builder()
                .setTitle(
                    when {
                        s == null -> "Aguardando o app…"
                        s.connected -> "Conectado · ${s.hz} leituras/s"
                        s.running -> "Conectando…"
                        else -> "Desconectado"
                    },
                )
                .addText(if (s == null) "" else "${s.adapter} · ${s.protocol}")
                .build(),
        )
        list.addItem(
            Row.Builder()
                .setTitle("Usar o simulador")
                .addText("ELM327 falso: arrancada, cruzeiro e códigos de teste")
                .setOnClickListener { CarBridge.action(CarAction.CONNECT_SIMULATOR) }
                .build(),
        )
        list.addItem(
            Row.Builder()
                .setTitle("Usar o adaptador do carro")
                .addText("O ELM327 escolhido no celular")
                .setOnClickListener { CarBridge.action(CarAction.CONNECT_ADAPTER) }
                .build(),
        )
        if (s?.running == true) {
            list.addItem(
                Row.Builder()
                    .setTitle("Desconectar")
                    .setOnClickListener { CarBridge.action(CarAction.DISCONNECT) }
                    .build(),
            )
        }
        return ListTemplate.Builder()
            .setTitle("Conexão")
            .setHeaderAction(Action.BACK)
            .setSingleList(list.build())
            .build()
    }
}
