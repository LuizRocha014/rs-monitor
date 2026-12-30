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

class DtcListScreen(carContext: CarContext) : Screen(carContext), DefaultLifecycleObserver {

    private val listener: () -> Unit = { invalidate() }

    init {
        lifecycle.addObserver(this)
    }

    override fun onStart(owner: LifecycleOwner) {
        CarBridge.addDtcListener(listener)
    }

    override fun onStop(owner: LifecycleOwner) {
        CarBridge.removeDtcListener(listener)
    }

    override fun onGetTemplate(): Template {
        val template = ListTemplate.Builder()
            .setTitle("Falhas")
            .setHeaderAction(Action.BACK)
        val dtcs = CarBridge.dtcs
        if (dtcs == null) {
            template.setLoading(true)
        } else {
            val list = ItemList.Builder().setNoItemsMessage("Nenhum código de falha")
            dtcs.take(6).forEach {
                list.addItem(Row.Builder().setTitle("${it.code} · ${it.status}").addText(it.description).build())
            }
            template.setSingleList(list.build())
        }
        return template.build()
    }
}
