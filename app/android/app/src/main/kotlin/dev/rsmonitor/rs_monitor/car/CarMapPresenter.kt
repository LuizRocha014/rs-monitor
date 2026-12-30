package dev.rsmonitor.rs_monitor.car

import android.annotation.SuppressLint
import android.app.Presentation
import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Typeface
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.location.Location
import android.util.Log
import android.view.Surface
import android.view.View
import android.widget.FrameLayout
import dev.rsmonitor.rs_monitor.bridge.CarMapStyle
import dev.rsmonitor.rs_monitor.bridge.CarNavState
import org.json.JSONObject
import org.maplibre.android.MapLibre
import org.maplibre.android.camera.CameraPosition
import org.maplibre.android.camera.CameraUpdateFactory
import org.maplibre.android.geometry.LatLng
import org.maplibre.android.geometry.LatLngBounds
import org.maplibre.android.location.LocationComponentActivationOptions
import org.maplibre.android.location.LocationComponentOptions
import org.maplibre.android.location.OnCameraTrackingChangedListener
import org.maplibre.android.location.OnLocationCameraTransitionListener
import org.maplibre.android.location.modes.CameraMode
import org.maplibre.android.location.modes.RenderMode
import org.maplibre.android.maps.MapLibreMap
import org.maplibre.android.maps.MapLibreMapOptions
import org.maplibre.android.maps.MapView
import org.maplibre.android.maps.Style
import org.maplibre.android.style.sources.GeoJsonSource
import org.maplibre.geojson.Feature
import org.maplibre.geojson.FeatureCollection
import org.maplibre.geojson.LineString
import org.maplibre.geojson.Point
import kotlin.math.ln
import kotlin.math.max
import kotlin.math.min

/**
 * Mapa offline na superfície do Android Auto.
 *
 * Padrão do Android for Cars para views que não sabem desenhar direto numa Surface: VirtualDisplay criado a partir
 * da superfície do host → Presentation nesse display → MapView do MapLibre (nativo, o mesmo motor do celular) e uma
 * camada por cima com GPS, região e a rota. Estilo, posição e rota vêm do Dart (CarBridge); aqui só desenha.
 *
 * O carro é o LocationComponent nativo do MapLibre: recebe poses a 5 Hz (GPS previsto e colado na rota, do Dart) e
 * anima posição, rumo e câmera a 30 fps entre elas. Visão de navegação: segue com rumo para cima, inclinada, com o
 * carro no terço de baixo e o zoom pela velocidade.
 */
class CarMapPresenter(
    context: Context,
    surface: Surface,
    width: Int,
    height: Int,
    dpi: Int,
) {
    companion object {
        private const val TAG = "RsCarMap"
        private const val ROUTE_SOURCE = "rs-route"
        private const val DESTINATION_SOURCE = "rs-destination"
        private const val ENGINE_WIDTH = 176f
        private const val FOLLOW_TILT = 45.0
    }

    private val display: VirtualDisplay = context.getSystemService(DisplayManager::class.java).createVirtualDisplay(
        "rs-monitor-map", width, height, dpi, surface, DisplayManager.VIRTUAL_DISPLAY_FLAG_OWN_CONTENT_ONLY,
    )
    private val presentation = Presentation(context, display.display)
    private val mapView: MapView
    private val hud: Overlay
    private var map: MapLibreMap? = null
    private var style: Style? = null
    private var styleJson: String? = null
    private var regionLabel: String? = null
    private var nav: CarNavState? = null
    private var routePoints: List<LatLng> = emptyList()
    private var routeVersion = -1L
    private var visibleArea: Rect? = null
    private var released = false
    private var accent = Color.parseColor("#2E8BFF")
    private val context: Context = presentation.context

    /** Último zoom pela velocidade e quando: muda devagar, sem o mapa "respirar". */
    private var autoZoom: Double? = null
    private var autoZoomAt = 0L

    /** Zoom escolhido no + / − enquanto segue: o automático espera até esse instante para não desfazê-lo. */
    private var manualZoomUntil = 0L

    /** A câmera está indo para o modo seguir: chamadas de zoom/inclinação seriam ignoradas. */
    private var cameraTransitioning = false

    /** Pediu para seguir antes da primeira posição: enquadra quando ela chegar. */
    private var followPending = false

    /** Segue o carro; um gesto na central solta, "centralizar" volta. */
    var follow = true
        private set

    init {
        MapLibre.getInstance(context.applicationContext)
        val ctx = presentation.context
        mapView = MapView(
            ctx,
            MapLibreMapOptions.createFromAttributes(ctx)
                .attributionEnabled(false)
                .logoEnabled(false)
                .compassEnabled(false)
                .tiltGesturesEnabled(false)
                .minZoomPreference(4.0)
                .maxZoomPreference(19.0),
        )
        hud = Overlay(ctx)
        val root = FrameLayout(ctx).apply {
            setBackgroundColor(Color.parseColor("#05070A"))
            addView(mapView, FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT))
            addView(hud, FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT))
        }
        presentation.setContentView(root)
        presentation.show()
        mapView.onCreate(null)
        mapView.onStart()
        mapView.onResume()
        mapView.getMapAsync { m ->
            map = m
            m.cameraPosition = CameraPosition.Builder().target(LatLng(-22.3147, -49.0606)).zoom(15.0).build()
            applyPadding()
            styleJson?.let { loadStyle(it) }
        }
    }

    fun setStyle(s: CarMapStyle) {
        regionLabel = s.regionLabel
        hud.invalidate()
        if (s.styleJson == styleJson) return
        styleJson = s.styleJson
        loadStyle(s.styleJson)
    }

    private fun loadStyle(json: String) {
        val m = map ?: return
        style = null
        accent = accentFrom(json)
        m.setStyle(Style.Builder().fromJson(json)) { loaded ->
            if (released) return@setStyle
            style = loaded
            activatePuck(m, loaded)
            routeVersion = -1 // redesenha a rota no estilo novo
            nav?.let { update(it) }
        }
    }

    /** O carro desenhado e animado pelo próprio MapLibre, sem motor de localização (as posições vêm do Dart). */
    @SuppressLint("MissingPermission") // não usa o GPS do SDK: só forceLocationUpdate com as poses do app
    private fun activatePuck(m: MapLibreMap, loaded: Style) {
        try {
            val options = LocationComponentOptions.builder(context)
                // Sem tingir: o tint pinta a imagem inteira do modo GPS e some a seta de direção (sobra um disco).
                .accuracyAlpha(0f)
                .compassAnimationEnabled(false)
                .trackingGesturesManagement(true)
                .build()
            val lc = m.locationComponent
            lc.activateLocationComponent(
                LocationComponentActivationOptions.builder(context, loaded)
                    .locationComponentOptions(options)
                    .useDefaultLocationEngine(false)
                    .build(),
            )
            lc.isLocationComponentEnabled = true
            lc.renderMode = RenderMode.GPS
            lc.setMaxAnimationFps(30)
            lc.addOnCameraTrackingChangedListener(object : OnCameraTrackingChangedListener {
                override fun onCameraTrackingDismissed() {
                    if (follow) {
                        follow = false
                        applyPadding()
                    }
                }

                override fun onCameraTrackingChanged(currentMode: Int) {}
            })
            if (follow) startFollowing()
        } catch (t: Throwable) {
            Log.e(TAG, "puck", t)
        }
    }

    /** Visão de navegação: segue o GPS com o rumo para cima, inclinada, carro no terço de baixo. */
    @SuppressLint("MissingPermission")
    private fun startFollowing() {
        val m = map ?: return
        val lc = m.locationComponent
        if (!lc.isLocationComponentActivated) return
        applyPadding()
        val zoom = autoZoomForSpeed(nav?.speedKmh ?: 0.0)
        autoZoomAt = System.currentTimeMillis()
        manualZoomUntil = 0L
        // Sem posição o MapLibre liga o modo mas pula a transição, e com ela o zoom e a inclinação; depois, pedir o
        // mesmo modo não faz nada. Espera a primeira pose (pushPose chama de novo).
        if (lc.lastKnownLocation == null) {
            followPending = true
            return
        }
        followPending = false
        if (lc.cameraMode == CameraMode.TRACKING_GPS) {
            // Já segue (ex.: "centralizar" sem ter saído): só reajusta zoom e inclinação.
            if (!cameraTransitioning) {
                lc.zoomWhileTracking(zoom, 750)
                lc.tiltWhileTracking(FOLLOW_TILT, 750)
                autoZoom = zoom
            }
            return
        }
        // Zoom e inclinação vão junto com a troca de modo: durante a transição o MapLibre ignora zoomWhileTracking e
        // tiltWhileTracking (vindo da visão da rota inteira, a câmera ficava longe e sem inclinar).
        cameraTransitioning = true
        lc.setCameraMode(
            CameraMode.TRACKING_GPS,
            750,
            zoom,
            null,
            FOLLOW_TILT,
            object : OnLocationCameraTransitionListener {
                override fun onLocationCameraTransitionFinished(cameraMode: Int) {
                    cameraTransitioning = false
                }

                override fun onLocationCameraTransitionCanceled(cameraMode: Int) {
                    cameraTransitioning = false
                    autoZoom = null // o zoom pode não ter chegado: o automático reaplica
                }
            },
        )
        autoZoom = zoom
    }

    fun setVisibleArea(area: Rect) {
        visibleArea = area
        applyPadding()
        hud.invalidate()
    }

    /** Escala do HUD pela área livre (a central pode ser 800×480 ou 1920×720). */
    private fun hudScale(a: Rect): Float = max(0.75f, min(a.width() / 760f, a.height() / 560f))

    /** Largura ocupada pela coluna do motor à esquerda (cartões + margem). */
    private fun engineInset(a: Rect): Int {
        val k = hudScale(a)
        return (ENGINE_WIDTH * k + 2 * 16f * k).toInt()
    }

    private fun applyPadding() {
        val m = map ?: return
        val a = visibleArea ?: Rect(0, 0, mapView.width, mapView.height)
        // Centro da área livre (fora da faixa de botões do Android Auto e da coluna do motor). Seguindo o carro, o
        // centro desce: o carro fica no terço de baixo e sobra mais estrada à frente.
        val extraTop = if (follow) (a.height() * 0.38f).toInt() else 0
        m.setPadding(a.left + engineInset(a), a.top + extraTop, mapView.width - a.right, mapView.height - a.bottom)
    }

    /** Leituras do motor mudaram (10 Hz): só o HUD redesenha, o mapa não. */
    fun invalidateHud() = hud.invalidate()

    fun update(n: CarNavState) {
        val previousVersion = routeVersion
        nav = n
        hud.invalidate()
        val s = style ?: return
        val m = map ?: return

        val lat = n.lat
        val lon = n.lon
        if (lat != null && lon != null) pushPose(m, lat, lon, n)

        // A linha mais recente fica no CarBridge: sobrevive a estilo recarregado e a mapa recriado.
        if (n.routeVersion != previousVersion) {
            routeVersion = n.routeVersion
            routePoints = decodePolyline6(CarBridge.routePolyline ?: "")
            s.getSourceAs<GeoJsonSource>(ROUTE_SOURCE)?.setGeoJson(
                if (routePoints.size < 2) {
                    FeatureCollection.fromFeatures(emptyList())
                } else {
                    FeatureCollection.fromFeature(
                        Feature.fromGeometry(LineString.fromLngLats(routePoints.map { Point.fromLngLat(it.longitude, it.latitude) })),
                    )
                },
            )
            val dLat = n.destLat
            val dLon = n.destLon
            s.getSourceAs<GeoJsonSource>(DESTINATION_SOURCE)?.setGeoJson(
                if (dLat == null || dLon == null) {
                    FeatureCollection.fromFeatures(emptyList())
                } else {
                    FeatureCollection.fromFeature(Feature.fromGeometry(Point.fromLngLat(dLon, dLat)))
                },
            )
            if (routePoints.size >= 2) {
                // Rota nova: mostra inteira, de cima; "centralizar" volta a seguir o carro.
                follow = false
                cameraTransitioning = false
                m.locationComponent.takeIf { it.isLocationComponentActivated }?.cameraMode = CameraMode.NONE
                applyPadding()
                val bounds = LatLngBounds.Builder().includes(routePoints).build()
                // newLatLngBounds ignora o padding do mapa: as margens vão explícitas, pela área livre do Android Auto
                // (sem a faixa de botões e o painel ao lado) e pelo painel da rota embaixo.
                val a = visibleArea ?: Rect(0, 0, mapView.width, mapView.height)
                val margin = 48
                val panel = 130
                m.animateCamera(
                    CameraUpdateFactory.newLatLngBounds(
                        bounds,
                        0.0, // norte para cima
                        0.0, // sem inclinação
                        a.left + engineInset(a) + margin,
                        a.top + margin + 90, // chips de GPS e região
                        (mapView.width - a.right) + margin + 70, // botões de zoom
                        (mapView.height - a.bottom) + margin + panel,
                    ),
                    700,
                )
                return
            }
        }

    }

    /** Pose nova → LocationComponent (ele anima até ela) e zoom pela velocidade. */
    private fun pushPose(m: MapLibreMap, lat: Double, lon: Double, n: CarNavState) {
        val lc = m.locationComponent
        if (!lc.isLocationComponentActivated) return
        val speedMps = (n.speedKmh ?: 0.0) / 3.6
        lc.forceLocationUpdate(
            Location("rs-monitor").apply {
                latitude = lat
                longitude = lon
                bearing = n.heading.toFloat()
                speed = speedMps.toFloat()
                accuracy = 5f
                time = System.currentTimeMillis()
            },
        )
        if (!follow) return
        if (followPending) {
            startFollowing()
            return
        }
        if (cameraTransitioning) return
        val now = System.currentTimeMillis()
        if (now < manualZoomUntil) return
        val target = autoZoomForSpeed(n.speedKmh ?: 0.0)
        val current = autoZoom ?: m.cameraPosition.zoom
        if (kotlin.math.abs(target - current) >= 0.25 && now - autoZoomAt >= 2000) {
            autoZoom = target
            autoZoomAt = now
            lc.zoomWhileTracking(target, 1500)
        }
    }

    fun recenter() {
        follow = true
        startFollowing()
    }

    fun zoom(delta: Double) {
        val m = map ?: return
        val lc = m.locationComponent
        if (follow && lc.isLocationComponentActivated && !cameraTransitioning) {
            // Seguindo, o zoom é da câmera de rastreio; o automático pela velocidade volta depois de 15 s.
            val z = m.cameraPosition.zoom + delta
            lc.zoomWhileTracking(z, 250)
            autoZoom = z
            manualZoomUntil = System.currentTimeMillis() + 15_000
        } else {
            m.animateCamera(CameraUpdateFactory.zoomBy(delta), 250)
        }
    }

    /** Arrastar na central (o host já manda a distância em pixels da superfície). */
    fun scroll(dx: Float, dy: Float) {
        val m = map ?: return
        stopFollowing(m)
        m.scrollBy(-dx, -dy, 0)
        hud.invalidate()
    }

    /** Pinçar ou toque duplo (fator 2 = aproximar um nível). */
    fun scale(focusX: Float, focusY: Float, factor: Float) {
        val m = map ?: return
        if (factor <= 0f) return
        stopFollowing(m)
        m.moveCamera(CameraUpdateFactory.zoomBy(ln(factor.toDouble()) / ln(2.0), android.graphics.Point(focusX.toInt(), focusY.toInt())))
    }

    private fun stopFollowing(m: MapLibreMap) {
        if (!follow) return
        follow = false
        cameraTransitioning = false
        m.locationComponent.takeIf { it.isLocationComponentActivated }?.cameraMode = CameraMode.NONE
        applyPadding()
    }

    fun release() {
        if (released) return
        released = true
        try {
            mapView.onPause()
            mapView.onStop()
            mapView.onDestroy()
        } catch (t: Throwable) {
            Log.w(TAG, "mapa", t)
        }
        try {
            presentation.dismiss()
        } catch (t: Throwable) {
            Log.w(TAG, "presentation", t)
        }
        // Solta a superfície antes de liberar: ela é do host e volta a ser usada pelas páginas de Canvas.
        display.surface = null
        display.release()
    }

    private fun accentFrom(json: String): Int = try {
        val layers = JSONObject(json).getJSONArray("layers")
        var color = Color.parseColor("#2E8BFF")
        for (i in 0 until layers.length()) {
            val l = layers.getJSONObject(i)
            if (l.optString("id") == "route-line") color = Color.parseColor(l.getJSONObject("paint").getString("line-color"))
        }
        color
    } catch (_: Exception) {
        Color.parseColor("#2E8BFF")
    }

    /** GPS, região e o resumo da rota, desenhados por cima do mapa dentro da área livre. */
    private inner class Overlay(context: Context) : View(context) {
        private fun font(name: String, fallback: Typeface): Typeface = try {
            Typeface.createFromAsset(context.assets, "flutter_assets/assets/fonts/$name")
        } catch (_: Exception) {
            fallback
        }

        private val label = font("ChakraPetch-Medium.ttf", Typeface.DEFAULT)
        private val numbers = font("BarlowSemiCondensed-Bold.ttf", Typeface.DEFAULT_BOLD)
        private val body = font("Barlow-Medium.ttf", Typeface.DEFAULT)
        private val fill = Paint(Paint.ANTI_ALIAS_FLAG)
        private val stroke = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 2f
            color = Color.parseColor("#1E2A38")
        }
        private val text = Paint(Paint.ANTI_ALIAS_FLAG)

        private val panel = Color.argb(240, 12, 17, 23)
        private val ok = Color.parseColor("#3DDC97")
        private val warn = Color.parseColor("#FFB020")
        private val warnText = Color.parseColor("#FFC85C")
        private val danger = Color.parseColor("#FF4D3D")
        private val text2 = Color.parseColor("#C9D3DF")
        private val muted = Color.parseColor("#8A97A8")

        override fun onDraw(canvas: Canvas) {
            val area = visibleArea ?: Rect(0, 0, width, height)
            val n = nav
            val k = hudScale(area)
            val pad = 16f * k

            if (n != null && !n.hasRegion) {
                message(canvas, area, k, "Nenhum mapa offline instalado", "Baixe uma região no celular: Mapa → Regiões offline.")
                return
            }

            // Chip de GPS + região, no alto da área livre.
            var y = area.top + pad
            val gpsColor = when {
                n == null -> warn
                n.gpsOk -> if (n.weak) warn else ok
                else -> danger
            }
            chip(canvas, area.left + pad, y, k, gpsColor, n?.gpsText ?: "GPS buscando…")
            regionLabel?.let { chip(canvas, area.left + pad, y + 44f * k, k, ok, "OFFLINE · $it") }

            // Velocidade do GPS (rotulada: não é a da ECU).
            n?.speedKmh?.let { kmh ->
                text.typeface = numbers
                text.textSize = 40f * k
                text.color = Color.WHITE
                text.textAlign = Paint.Align.RIGHT
                val right = area.right - pad
                canvas.drawText("${kmh.toInt()}", right, y + 36f * k, text)
                text.typeface = label
                text.textSize = 12f * k
                text.color = muted
                canvas.drawText("KM/H GPS", right, y + 54f * k, text)
                text.textAlign = Paint.Align.LEFT
            }

            engineColumn(canvas, area, k, pad)

            // Painel da rota, embaixo à esquerda.
            if (n == null || (n.destLat == null && !n.routing && n.routeError == null)) {
                y = area.bottom - pad - 40f * k
                chip(canvas, area.left + pad, y, k, muted, "Buscar: escolha o destino")
                return
            }
            val w = min(area.width() - 2 * pad, 520f * k)
            val h = 96f * k
            val box = RectF(area.left + pad, area.bottom - pad - h, area.left + pad + w, area.bottom - pad)
            fill.color = panel
            canvas.drawRoundRect(box, 16f * k, 16f * k, fill)
            canvas.drawRoundRect(box, 16f * k, 16f * k, stroke)
            val x = box.left + 18f * k
            when {
                n.routing -> {
                    text.typeface = body
                    text.textSize = 20f * k
                    text.color = text2
                    canvas.drawText("Calculando rota offline…", x, box.centerY() + 7f * k, text)
                }
                n.routeError != null -> {
                    text.typeface = body
                    text.textSize = 17f * k
                    text.color = warnText
                    wrap(canvas, n.routeError, x, box.top + 34f * k, box.width() - 36f * k, 22f * k, 3)
                }
                else -> {
                    text.typeface = numbers
                    text.textSize = 34f * k
                    text.color = Color.WHITE
                    val dist = n.distanceText ?: ""
                    canvas.drawText(dist, x, box.top + 44f * k, text)
                    val dw = text.measureText("$dist   ")
                    text.color = Color.parseColor("#2E8BFF")
                    canvas.drawText(n.durationText ?: "", x + dw, box.top + 44f * k, text)
                    text.typeface = body
                    text.textSize = 16f * k
                    text.color = text2
                    canvas.drawText(ellipsize(n.destLabel ?: "Ponto no mapa", box.width() - 36f * k), x, box.top + 72f * k, text)
                }
            }
        }

        /**
         * Parâmetros do motor ao lado do mapa: rotação, os sensores escolhidos para o Painel no celular e a
         * velocidade da ECU (separada da do GPS). Vêm do mesmo CarSnapshot do Painel do carro.
         */
        private fun engineColumn(canvas: Canvas, area: Rect, k: Float, pad: Float) {
            val snap = CarBridge.snapshot
            val w = ENGINE_WIDTH * k
            val left = area.left + pad
            val top = area.top + pad + 92f * k
            val bottomLimit = area.bottom - pad - 112f * k // painel da rota / dica embaixo
            if (bottomLimit - top < 120f * k) return
            val values = snap?.values ?: emptyMap()
            val stale = snap?.stale?.toSet() ?: emptySet()
            val connected = snap?.connected == true

            data class Item(val key: String, val label: String, val unit: String, val decimals: Long)
            val items = ArrayList<Item>()
            items.add(Item("rpm", "RPM", "", 0))
            for (c in snap?.cards ?: emptyList()) {
                if (c.key == "rpm" || c.key == "speed") continue
                items.add(Item(c.key, c.label.uppercase(), c.unit, c.decimals))
            }
            items.add(Item("speed", "VEL. ECU", "km/h", 0))

            val rowH = 52f * k
            val header = 30f * k
            val fit = ((bottomLimit - top - header) / rowH).toInt().coerceAtLeast(1)
            // Rotação e velocidade da ECU sempre aparecem; os sensores do meio cabem conforme a altura.
            val shown = if (items.size <= fit) items else items.take(fit - 1) + items.last()
            val h = header + shown.size * rowH + 8f * k
            val box = RectF(left, top, left + w, top + h)
            fill.color = panel
            canvas.drawRoundRect(box, 14f * k, 14f * k, fill)
            canvas.drawRoundRect(box, 14f * k, 14f * k, stroke)

            // Cabeçalho: estado do OBD.
            fill.color = if (connected) ok else warn
            canvas.drawCircle(left + 16f * k, top + 17f * k, 4.5f * k, fill)
            text.typeface = label
            text.textSize = 12f * k
            text.color = muted
            canvas.drawText(ellipsize(if (connected) "MOTOR · ${snap?.hz ?: ""} Hz" else (snap?.status ?: "OBD desconectado"), w - 34f * k), left + 28f * k, top + 21f * k, text)

            var y = top + header
            for (item in shown) {
                text.typeface = label
                text.textSize = 11f * k
                text.color = muted
                canvas.drawText(ellipsize(item.label, w - 28f * k), left + 14f * k, y + 16f * k, text)
                val v = values[item.key]
                val valueText = when {
                    v == null -> "—"
                    item.decimals <= 0 -> String.format(java.util.Locale.ROOT, "%.0f", v)
                    else -> String.format(java.util.Locale.ROOT, "%.${item.decimals}f", v).replace('.', ',')
                }
                text.typeface = numbers
                text.textSize = (if (item.key == "rpm") 30f else 25f) * k
                text.color = if (v == null || item.key in stale || !connected) muted else Color.WHITE
                canvas.drawText(valueText, left + 14f * k, y + 44f * k, text)
                if (item.unit.isNotEmpty()) {
                    val vw = text.measureText(valueText)
                    text.typeface = body
                    text.textSize = 13f * k
                    text.color = muted
                    canvas.drawText(item.unit, left + 14f * k + vw + 5f * k, y + 44f * k, text)
                }
                y += rowH
            }
        }

        private fun chip(canvas: Canvas, x: Float, y: Float, k: Float, dot: Int, value: String) {
            text.typeface = label
            text.textSize = 15f * k
            val w = text.measureText(value) + 46f * k
            val h = 36f * k
            val r = RectF(x, y, x + w, y + h)
            fill.color = panel
            canvas.drawRoundRect(r, h / 2, h / 2, fill)
            canvas.drawRoundRect(r, h / 2, h / 2, stroke)
            fill.color = dot
            canvas.drawCircle(x + 18f * k, y + h / 2, 5f * k, fill)
            text.color = text2
            canvas.drawText(value, x + 32f * k, y + h / 2 + 5.5f * k, text)
        }

        private fun message(canvas: Canvas, area: Rect, k: Float, title: String, detail: String) {
            text.textAlign = Paint.Align.CENTER
            text.typeface = label
            text.textSize = 24f * k
            text.color = Color.WHITE
            canvas.drawText(title, area.exactCenterX(), area.exactCenterY() - 10f * k, text)
            text.typeface = body
            text.textSize = 17f * k
            text.color = muted
            canvas.drawText(detail, area.exactCenterX(), area.exactCenterY() + 22f * k, text)
            text.textAlign = Paint.Align.LEFT
        }

        private fun ellipsize(s: String, maxWidth: Float): String {
            if (text.measureText(s) <= maxWidth) return s
            var end = s.length
            while (end > 1 && text.measureText(s.substring(0, end) + "…") > maxWidth) end--
            return s.substring(0, end) + "…"
        }

        private fun wrap(canvas: Canvas, s: String, x: Float, y0: Float, maxWidth: Float, lineHeight: Float, maxLines: Int) {
            var y = y0
            var line = ""
            var lines = 0
            for (word in s.split(" ")) {
                val next = if (line.isEmpty()) word else "$line $word"
                if (text.measureText(next) > maxWidth && line.isNotEmpty()) {
                    canvas.drawText(line, x, y, text)
                    y += lineHeight
                    line = word
                    if (++lines == maxLines - 1) break
                } else {
                    line = next
                }
            }
            if (line.isNotEmpty()) canvas.drawText(ellipsize(line, maxWidth), x, y, text)
        }
    }
}

/** Zoom de navegação pela velocidade (mesma tabela de autoZoomForSpeed no nav_core). */
fun autoZoomForSpeed(kmh: Double): Double {
    val stops = doubleArrayOf(0.0, 17.0, 30.0, 16.6, 50.0, 16.2, 80.0, 15.5, 110.0, 14.9, 140.0, 14.4)
    if (kmh <= stops[0]) return stops[1]
    var i = 2
    while (i < stops.size) {
        if (kmh <= stops[i]) {
            val s0 = stops[i - 2]
            val z0 = stops[i - 1]
            return z0 + (stops[i + 1] - z0) * (kmh - s0) / (stops[i] - s0)
        }
        i += 2
    }
    return stops[stops.size - 1]
}

/** polyline6 do Valhalla (mesmo algoritmo do nav_core). */
fun decodePolyline6(encoded: String): List<LatLng> {
    val out = ArrayList<LatLng>()
    var index = 0
    var lat = 0
    var lon = 0
    fun next(): Int {
        var result = 0
        var shift = 0
        var b: Int
        do {
            b = encoded[index++].code - 63
            result = result or ((b and 0x1f) shl shift)
            shift += 5
        } while (b >= 0x20 && index < encoded.length)
        return if (result and 1 != 0) (result shr 1).inv() else result shr 1
    }
    while (index < encoded.length) {
        lat += next()
        if (index >= encoded.length) break
        lon += next()
        out.add(LatLng(lat / 1e6, lon / 1e6))
    }
    return out
}
