package dev.rsmonitor.rs_monitor.car

import androidx.car.app.CarContext
import androidx.car.app.Screen
import androidx.car.app.model.Action
import androidx.car.app.model.ItemList
import androidx.car.app.model.ListTemplate
import androidx.car.app.model.Row
import androidx.car.app.model.Template

/** As seções do app, como a barra de navegação do celular. Devolve a página escolhida (ou CONNECTION). */
class MenuScreen(carContext: CarContext, private val current: CarPage) : Screen(carContext) {

    companion object {
        const val CONNECTION = "connection"
    }

    override fun onGetTemplate(): Template {
        val s = CarBridge.snapshot
        val subtitles = mapOf(
            CarPage.DASHBOARD to (if (s?.connected == true) "${s.rpm} · ${s.speed} km/h" else "Conta-giros e sensores"),
            CarPage.MAP to (CarBridge.nav?.let { n ->
                if (n.destLat != null && n.distanceText != null) "${n.destLabel ?: "Destino"} · ${n.distanceText} · ${n.durationText}" else null
            } ?: "Mapa offline, rota e busca"),
            CarPage.TELEMETRY to "Gráficos e taxa de leitura${if (s?.recording == true) " · gravando" else ""}",
            CarPage.DTCS to "Códigos de falha · ${s?.dtcs ?: "Não lidas"}",
            CarPage.PERFORMANCE to "0–100, 60–120 e 0–400 m",
        )
        val list = ItemList.Builder()
        for (page in CarPage.entries) {
            list.addItem(
                Row.Builder()
                    .setTitle(if (page == current) "${page.title}  ·  aberta" else page.title)
                    .addText(subtitles[page] ?: "")
                    .setOnClickListener {
                        setResult(page)
                        screenManager.pop()
                    }
                    .build(),
            )
        }
        list.addItem(
            Row.Builder()
                .setTitle("CONEXÃO")
                .addText(
                    when {
                        s == null -> "Adaptador"
                        s.connected -> "${s.adapter} · ${s.hz} Hz"
                        else -> s.status
                    },
                )
                .setOnClickListener {
                    setResult(CONNECTION)
                    screenManager.pop()
                }
                .build(),
        )
        return ListTemplate.Builder()
            .setTitle("RS Monitor")
            .setHeaderAction(Action.BACK)
            .setSingleList(list.build())
            .build()
    }
}
