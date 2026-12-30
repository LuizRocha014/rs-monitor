package dev.rsmonitor.rs_monitor.car

import dev.rsmonitor.rs_monitor.bridge.CarAction
import dev.rsmonitor.rs_monitor.bridge.CarFlutterApi
import dev.rsmonitor.rs_monitor.bridge.CarHostApi
import dev.rsmonitor.rs_monitor.bridge.CarMapStyle
import dev.rsmonitor.rs_monitor.bridge.CarNavState
import dev.rsmonitor.rs_monitor.bridge.CarPlace
import dev.rsmonitor.rs_monitor.bridge.CarSnapshot
import dev.rsmonitor.rs_monitor.bridge.DtcItem
import io.flutter.plugin.common.BinaryMessenger
import java.util.concurrent.CopyOnWriteArraySet

/** Guarda o último estado que o Dart publicou e avisa as telas do Android Auto. Sem regra de negócio. */
object CarBridge : CarHostApi {
    @Volatile
    var snapshot: CarSnapshot? = null
        private set

    @Volatile
    var dtcs: List<DtcItem>? = null
        private set

    /** Quando chegou o último snapshot (ms do relógio do sistema). Zero = nunca. */
    @Volatile
    var snapshotAt: Long = 0
        private set

    private val listeners = CopyOnWriteArraySet<() -> Unit>()
    private var flutterApi: CarFlutterApi? = null

    fun install(messenger: BinaryMessenger) {
        CarHostApi.setUp(messenger, this)
        flutterApi = CarFlutterApi(messenger)
    }

    override fun publishSnapshot(snapshot: CarSnapshot) {
        this.snapshot = snapshot
        snapshotAt = System.currentTimeMillis()
        listeners.forEach { it() }
    }

    override fun publishDtcs(dtcs: List<DtcItem>) {
        this.dtcs = dtcs
        listeners.forEach { it() }
        dtcListeners.forEach { it() }
    }

    /** Chamado a cada snapshot (10 Hz) e a cada leitura de falhas. */
    fun addListener(listener: () -> Unit) = listeners.add(listener)

    fun removeListener(listener: () -> Unit) = listeners.remove(listener)

    /** Só quando chega uma leitura de falhas (telas de template não aguentam refresh a 10 Hz). */
    private val dtcListeners = CopyOnWriteArraySet<() -> Unit>()

    fun addDtcListener(listener: () -> Unit) = dtcListeners.add(listener)

    fun removeDtcListener(listener: () -> Unit) = dtcListeners.remove(listener)

    fun screenVisible(visible: Boolean) {
        flutterApi?.onCarScreenVisible(visible) {}
    }

    fun action(action: CarAction) {
        flutterApi?.onAction(action) {}
    }

    // ---- Mapa, rota e busca ----

    @Volatile
    var mapStyle: CarMapStyle? = null
        private set

    @Volatile
    var nav: CarNavState? = null
        private set

    /** Última linha da rota (polyline6; vazia = sem rota). O Dart só manda quando a rota muda. */
    @Volatile
    var routePolyline: String? = null
        private set

    @Volatile
    var places: Triple<String, List<CarPlace>, String?>? = null
        private set

    private val navListeners = CopyOnWriteArraySet<() -> Unit>()
    private val placeListeners = CopyOnWriteArraySet<() -> Unit>()

    fun addNavListener(listener: () -> Unit) = navListeners.add(listener)

    fun removeNavListener(listener: () -> Unit) = navListeners.remove(listener)

    fun addPlaceListener(listener: () -> Unit) = placeListeners.add(listener)

    fun removePlaceListener(listener: () -> Unit) = placeListeners.remove(listener)

    override fun publishMapStyle(style: CarMapStyle) {
        mapStyle = style
        navListeners.forEach { it() }
    }

    override fun publishNav(nav: CarNavState) {
        nav.routePolyline6?.let { routePolyline = it }
        this.nav = nav
        navListeners.forEach { it() }
    }

    override fun publishPlaces(query: String, places: List<CarPlace>, error: String?) {
        this.places = Triple(query, places, error)
        placeListeners.forEach { it() }
    }

    fun mapVisible(visible: Boolean) {
        flutterApi?.onMapVisible(visible) {}
    }

    fun search(query: String) {
        flutterApi?.onSearch(query) {}
    }

    fun choosePlace(place: CarPlace) {
        flutterApi?.onPlaceChosen(place) {}
    }

    fun clearRoute() {
        flutterApi?.onClearRoute() {}
    }
}
