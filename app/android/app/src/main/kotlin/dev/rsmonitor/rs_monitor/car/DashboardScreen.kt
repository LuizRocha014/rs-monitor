package dev.rsmonitor.rs_monitor.car

import android.graphics.Rect
import android.os.Handler
import android.os.Looper
import android.view.Surface
import androidx.car.app.AppManager
import androidx.car.app.CarContext
import androidx.car.app.Screen
import androidx.car.app.SurfaceCallback
import androidx.car.app.SurfaceContainer
import androidx.car.app.model.Action
import androidx.car.app.model.ActionStrip
import androidx.car.app.model.CarIcon
import androidx.car.app.model.Template
import androidx.car.app.navigation.model.NavigationTemplate
import androidx.core.graphics.drawable.IconCompat
import dev.rsmonitor.rs_monitor.R
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.LifecycleOwner
import dev.rsmonitor.rs_monitor.bridge.CarAction

/**
 * Tela principal do app no Android Auto. Só apps de navegação ganham uma superfície livre;
 * por isso o app se declara de navegação (uso pessoal / DHU). Desenha a página escolhida no Menu
 * (Painel, Telemetria, Diagnóstico, Performance) a ~30 quadros por segundo; os botões ficam na faixa de ações.
 *
 * A página MAPA é diferente: a superfície passa para o [CarMapPresenter] (VirtualDisplay + MapLibre nativo) e o
 * laço de Canvas para. Arrastar e pinçar na central movem o mapa.
 */
class DashboardScreen(carContext: CarContext) : Screen(carContext), DefaultLifecycleObserver {

    private val renderer = DashboardRenderer(carContext)
    private val main = Handler(Looper.getMainLooper())
    private var surface: Surface? = null
    private var container: SurfaceContainer? = null
    private var mapPresenter: CarMapPresenter? = null
    private var visibleArea: Rect? = null
    private var width = 0
    private var height = 0
    private var running = false
    private var page = CarPage.DASHBOARD
    private var lastTemplateKey: String? = null

    private val frame = object : Runnable {
        override fun run() {
            if (!running) return
            drawFrame()
            main.postDelayed(this, 33)
        }
    }

    /** A faixa de ações só é refeita quando o que ela mostra muda (o host limita refresh de template). */
    private val listener: () -> Unit = {
        val key = templateKey()
        if (key != lastTemplateKey) invalidate()
        // Parâmetros do motor no mapa: redesenha só o HUD a cada leitura.
        mapPresenter?.let { p -> main.post { p.invalidateHud() } }
    }

    /** Posição/rota do Dart → mapa; a faixa de ações muda quando aparece ou some um destino. */
    private val navListener: () -> Unit = {
        main.post {
            mapPresenter?.let { p ->
                CarBridge.mapStyle?.let { p.setStyle(it) }
                CarBridge.nav?.let { p.update(it) }
            }
            if (templateKey() != lastTemplateKey) invalidate()
        }
    }

    private val surfaceCallback = object : SurfaceCallback {
        override fun onSurfaceAvailable(container: SurfaceContainer) {
            this@DashboardScreen.container = container
            surface = container.surface
            width = container.width
            height = container.height
            if (page == CarPage.MAP) openMap() else start()
        }

        override fun onVisibleAreaChanged(area: Rect) {
            visibleArea = area
            mapPresenter?.setVisibleArea(area)
        }

        override fun onStableAreaChanged(area: Rect) {
            if (visibleArea == null) visibleArea = area
        }

        override fun onSurfaceDestroyed(container: SurfaceContainer) {
            stop()
            closeMap()
            surface = null
            this@DashboardScreen.container = null
        }

        override fun onScroll(distanceX: Float, distanceY: Float) {
            mapPresenter?.scroll(distanceX, distanceY)
            if (templateKey() != lastTemplateKey) invalidate()
        }

        override fun onScale(focusX: Float, focusY: Float, scaleFactor: Float) {
            mapPresenter?.scale(focusX, focusY, scaleFactor)
            if (templateKey() != lastTemplateKey) invalidate()
        }
    }

    init {
        lifecycle.addObserver(this)
        carContext.getCarService(AppManager::class.java).setSurfaceCallback(surfaceCallback)
    }

    override fun onStart(owner: LifecycleOwner) {
        CarBridge.addListener(listener)
        CarBridge.screenVisible(true)
        if (page == CarPage.MAP) openMap() else start()
    }

    override fun onStop(owner: LifecycleOwner) {
        CarBridge.removeListener(listener)
        stop()
        closeMap()
    }

    override fun onDestroy(owner: LifecycleOwner) {
        CarBridge.screenVisible(false)
    }

    private fun start() {
        if (running || surface == null || page == CarPage.MAP) return
        running = true
        main.post(frame)
    }

    private fun stop() {
        running = false
        main.removeCallbacks(frame)
    }

    private fun openMap() {
        val c = container ?: return
        if (mapPresenter != null) return
        stop()
        val p = CarMapPresenter(carContext, c.surface ?: return, c.width, c.height, c.dpi)
        mapPresenter = p
        visibleArea?.let { p.setVisibleArea(it) }
        CarBridge.mapStyle?.let { p.setStyle(it) }
        CarBridge.nav?.let { p.update(it) }
        CarBridge.addNavListener(navListener)
        CarBridge.mapVisible(true)
    }

    private fun closeMap() {
        val p = mapPresenter ?: return
        mapPresenter = null
        CarBridge.removeNavListener(navListener)
        CarBridge.mapVisible(false)
        p.release()
    }

    private fun setPage(next: CarPage) {
        if (next == page) return
        val leavingMap = page == CarPage.MAP
        page = next
        if (leavingMap) {
            closeMap()
            start()
        }
        if (next == CarPage.MAP) openMap()
        if (next == CarPage.DTCS && CarBridge.dtcs == null) CarBridge.action(CarAction.READ_DTCS)
        invalidate()
    }

    private fun openSearch() {
        screenManager.pushForResult(SearchScreen(carContext)) { result ->
            if (result == SearchScreen.CHOSEN) setPage(CarPage.MAP)
        }
    }

    private fun icon(res: Int): CarIcon = CarIcon.Builder(IconCompat.createWithResource(carContext, res)).build()

    private fun iconButton(res: Int, onClick: () -> Unit): Action =
        Action.Builder().setIcon(icon(res)).setOnClickListener(onClick).build()

    private fun drawFrame() {
        val target = surface ?: return
        if (!target.isValid) return
        // Repete o "estou visível" enquanto o motor Dart ainda está subindo.
        if (System.currentTimeMillis() - CarBridge.snapshotAt > 3000) CarBridge.screenVisible(true)
        // Canvas por software, não lockHardwareCanvas: com a superfície do Android Auto recriada (app reinstalado
        // com a central ligada), o RenderThread do hwui abortava o processo ("getFrame() called on a context with no
        // surface!") num ponto que nenhum try/catch alcança, e o host reabria o app no mesmo estado, em loop.
        // Em 1280×720 a 30 Hz o desenho por CPU dá conta.
        val canvas = try {
            target.lockCanvas(null)
        } catch (_: Exception) {
            return
        }
        try {
            renderer.draw(canvas, visibleArea ?: Rect(0, 0, width, height), page, CarBridge.snapshot, CarBridge.dtcs)
        } finally {
            target.unlockCanvasAndPost(canvas)
        }
    }

    private fun templateKey(): String {
        val s = CarBridge.snapshot
        val n = CarBridge.nav
        return "$page|${s?.recording}|${s?.perf?.state}|${s?.perf?.kind}|${CarBridge.dtcs?.size}|" +
            "${n?.destLat != null}|${mapPresenter?.follow}"
    }

    private fun button(title: String, onClick: () -> Unit): Action =
        Action.Builder().setTitle(title).setOnClickListener(onClick).build()

    private fun openMenu() {
        screenManager.pushForResult(MenuScreen(carContext, page)) { result ->
            when (result) {
                is CarPage -> setPage(result)
                MenuScreen.CONNECTION -> screenManager.push(ConnectionScreen(carContext))
            }
        }
    }

    override fun onGetTemplate(): Template {
        lastTemplateKey = templateKey()
        val s = CarBridge.snapshot
        val recording = s?.recording == true
        val strip = ActionStrip.Builder().addAction(button("Menu") { openMenu() })
        when (page) {
            CarPage.MAP -> {
                strip.addAction(button("Buscar") { openSearch() })
                if (CarBridge.nav?.destLat != null) strip.addAction(button("Encerrar") { CarBridge.clearRoute() })
                val mapStrip = ActionStrip.Builder()
                    // PAN liga o modo de arrastar no host; os gestos chegam em onScroll/onScale.
                    .addAction(Action.PAN)
                    .addAction(iconButton(R.drawable.ic_car_recenter) {
                        mapPresenter?.recenter()
                        invalidate()
                    })
                    .addAction(iconButton(R.drawable.ic_car_zoom_in) { mapPresenter?.zoom(1.0) })
                    .addAction(iconButton(R.drawable.ic_car_zoom_out) { mapPresenter?.zoom(-1.0) })
                    .build()
                return NavigationTemplate.Builder().setActionStrip(strip.build()).setMapActionStrip(mapStrip).build()
            }
            CarPage.DASHBOARD, CarPage.TELEMETRY -> strip.addAction(
                button(if (recording) "Parar" else "Gravar") {
                    CarBridge.action(if (recording) CarAction.STOP_RECORDING else CarAction.START_RECORDING)
                },
            )
            CarPage.DTCS -> strip.addAction(button("Ler códigos") { CarBridge.action(CarAction.READ_DTCS) })
            CarPage.PERFORMANCE -> {
                val busy = s?.perf?.state == "armed" || s?.perf?.state == "running"
                strip.addAction(
                    button(if (busy) "Cancelar" else "Armar") {
                        CarBridge.action(if (busy) CarAction.CANCEL_PERFORMANCE else CarAction.ARM_PERFORMANCE)
                    },
                )
                if (!busy) strip.addAction(button("Tipo") { CarBridge.action(CarAction.NEXT_PERFORMANCE_KIND) })
            }
        }
        return NavigationTemplate.Builder().setActionStrip(strip.build()).build()
    }
}
