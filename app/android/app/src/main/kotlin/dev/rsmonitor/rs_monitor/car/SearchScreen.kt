package dev.rsmonitor.rs_monitor.car

import android.os.Handler
import android.os.Looper
import androidx.car.app.CarContext
import androidx.car.app.Screen
import androidx.car.app.model.Action
import androidx.car.app.model.ItemList
import androidx.car.app.model.Row
import androidx.car.app.model.SearchTemplate
import androidx.car.app.model.Template
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.LifecycleOwner
import dev.rsmonitor.rs_monitor.bridge.CarPlace

/**
 * Busca de destino na central. Abre com os destinos recentes (offline); a busca de endereço só sai ao confirmar
 * (Nominatim proíbe autocompletar) e é feita pelo Dart, o mesmo do celular. Escolher devolve [CHOSEN].
 *
 * O teclado da central só aparece com o carro parado (regra do Android Auto); em movimento sobram os recentes.
 */
class SearchScreen(carContext: CarContext) : Screen(carContext), DefaultLifecycleObserver {

    companion object {
        const val CHOSEN = "place-chosen"
    }

    private val main = Handler(Looper.getMainLooper())
    private var query = ""
    private var loading = true

    private val listener: () -> Unit = {
        main.post {
            val p = CarBridge.places
            if (p != null && p.first == query) {
                loading = false
                invalidate()
            }
        }
    }

    init {
        lifecycle.addObserver(this)
    }

    override fun onStart(owner: LifecycleOwner) {
        CarBridge.addPlaceListener(listener)
        CarBridge.search("") // recentes
    }

    override fun onStop(owner: LifecycleOwner) {
        CarBridge.removePlaceListener(listener)
    }

    private fun submit(text: String) {
        query = text.trim()
        loading = true
        CarBridge.search(query)
        invalidate()
    }

    override fun onGetTemplate(): Template {
        val builder = SearchTemplate.Builder(
            object : SearchTemplate.SearchCallback {
                // Sem autocompletar: nada acontece enquanto digita.
                override fun onSearchTextChanged(searchText: String) {}

                override fun onSearchSubmitted(searchText: String) = submit(searchText)
            },
        )
            .setHeaderAction(Action.BACK)
            .setSearchHint("Endereço, lugar ou coordenada")
            .setShowKeyboardByDefault(false)
        if (query.isNotEmpty()) builder.setInitialSearchText(query)

        if (loading) return builder.setLoading(true).build()

        val (_, places, error) = CarBridge.places ?: Triple("", emptyList<CarPlace>(), null)
        val list = ItemList.Builder()
        when {
            error != null -> list.setNoItemsMessage(error)
            places.isEmpty() && query.isEmpty() -> list.setNoItemsMessage("Sem destinos recentes. Toque na busca e digite um endereço.")
            places.isEmpty() -> list.setNoItemsMessage("Nada encontrado. Tente com a cidade (ex.: \"Rua Araújo Leite, Bauru\").")
        }
        for (place in places.take(6)) {
            list.addItem(
                Row.Builder()
                    .setTitle(place.title)
                    .addText(if (place.source == "recent") "Recente · ${place.subtitle}" else place.subtitle)
                    .setOnClickListener {
                        CarBridge.choosePlace(place)
                        setResult(CHOSEN)
                        screenManager.pop()
                    }
                    .build(),
            )
        }
        return builder.setItemList(list.build()).build()
    }
}
