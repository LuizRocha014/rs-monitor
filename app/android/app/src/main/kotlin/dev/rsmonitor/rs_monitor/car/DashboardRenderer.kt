package dev.rsmonitor.rs_monitor.car

import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.DashPathEffect
import android.graphics.Paint
import android.graphics.Path
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Typeface
import dev.rsmonitor.rs_monitor.bridge.CarCard
import dev.rsmonitor.rs_monitor.bridge.CarSnapshot
import dev.rsmonitor.rs_monitor.bridge.DtcItem
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

/** As telas do app que o carro mostra. */
enum class CarPage(val title: String) {
    DASHBOARD("PAINEL"),
    MAP("MAPA"),
    TELEMETRY("TELEMETRIA"),
    DTCS("DIAGNÓSTICO"),
    PERFORMANCE("PERFORMANCE"),
}

/**
 * Desenha as telas do app (mesmo visual da central) na superfície do Android Auto.
 * Os valores animam até a última leitura a cada quadro, como no celular.
 */
class DashboardRenderer(private val context: Context) {

    private val defaultCards = listOf(
        CarCard("coolant", "TEMP. MOTOR", "°C", 0, 40.0, 130.0),
        CarCard("intake", "ADMISSÃO", "°C", 0, 0.0, 80.0),
        CarCard("map", "MAP", "kPa", 0, 20.0, 105.0),
        CarCard("throttle", "BORBOLETA", "%", 0, 0.0, 100.0),
        CarCard("timing", "AVANÇO", "°", 1, -10.0, 45.0),
        CarCard("load", "CARGA", "%", 0, 0.0, 100.0),
    )

    private val shown = HashMap<String, Float>()
    private var lastFrame = 0L

    // Histórico dos gráficos da Telemetria (30 s), alimentado pelos snapshots de 10 Hz.
    private class Point(val t: Long, val rpm: Float?, val map: Float?, val tps: Float?)

    private val history = ArrayDeque<Point>()
    private var lastSnapshotAt = 0L

    private fun font(name: String, fallback: Typeface): Typeface = try {
        Typeface.createFromAsset(context.assets, "flutter_assets/assets/fonts/$name")
    } catch (_: Exception) {
        fallback
    }

    private val chakra = font("ChakraPetch-Medium.ttf", Typeface.DEFAULT)
    private val chakraBold = font("ChakraPetch-SemiBold.ttf", Typeface.DEFAULT_BOLD)
    private val numbers = font("BarlowSemiCondensed-Bold.ttf", Typeface.DEFAULT_BOLD)
    private val numbersItalic = font("BarlowSemiCondensed-BoldItalic.ttf", Typeface.create(Typeface.DEFAULT, Typeface.BOLD_ITALIC))
    private val body = font("Barlow-Medium.ttf", Typeface.DEFAULT)

    private val surface = Color.parseColor("#0A0F15")
    private val border = Color.parseColor("#18222E")
    private val divider = Color.parseColor("#141C26")
    private val chipBorder = Color.parseColor("#1E2A38")
    private val chipFill = Color.parseColor("#0C1117")
    private val track = Color.parseColor("#111821")
    private val redZone = Color.parseColor("#3A1512")
    private val ledOff = Color.parseColor("#10161E")
    private val text = Color.parseColor("#E8EEF5")
    private val textStrong = Color.parseColor("#F4F8FC")
    private val text2 = Color.parseColor("#C9D3DF")
    private val muted = Color.parseColor("#8A97A8")
    private val ok = Color.parseColor("#3DDC97")
    private val warn = Color.parseColor("#FFB020")
    private val warnText = Color.parseColor("#FFC85C")
    private val warnBorder = Color.parseColor("#3A2E10")
    private val danger = Color.parseColor("#FF4D3D")
    private val dangerText = Color.parseColor("#FF8A7D")

    private val fill = Paint(Paint.ANTI_ALIAS_FLAG)
    private val stroke = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE }
    private val label = Paint(Paint.ANTI_ALIAS_FLAG)

    fun draw(canvas: Canvas, area: Rect, page: CarPage, snapshot: CarSnapshot?, dtcs: List<DtcItem>?) {
        val now = System.nanoTime()
        val dt = if (lastFrame == 0L) 0.033f else ((now - lastFrame) / 1e9f).coerceIn(0f, 0.2f)
        lastFrame = now
        record(snapshot)

        canvas.drawColor(Color.BLACK)
        val s = min(area.width() / 1168f, area.height() / 720f)
        val box = RectF(area.left + 24f * s, area.top + 20f * s, area.right - 24f * s, area.bottom - 24f * s)
        when (page) {
            CarPage.DASHBOARD -> drawDashboard(canvas, box, s, snapshot, dt)
            // O mapa é desenhado pelo CarMapPresenter (MapLibre); este quadro só aparece na troca.
            CarPage.MAP -> Unit
            CarPage.TELEMETRY -> drawTelemetry(canvas, box, s, snapshot)
            CarPage.DTCS -> drawDtcs(canvas, box, s, snapshot, dtcs)
            CarPage.PERFORMANCE -> drawPerformance(canvas, box, s, snapshot)
        }
    }

    // ------------------------------------------------------------------ comum

    private fun accentOf(snapshot: CarSnapshot?) = snapshot?.accent?.toInt() ?: Color.parseColor("#2E8BFF")

    /** Aproxima o valor mostrado do alvo (~150 ms para chegar), quadro a quadro. */
    private fun ease(key: String, target: Float?, dt: Float): Float? {
        if (target == null) {
            shown.remove(key)
            return null
        }
        val current = shown[key] ?: target
        val next = current + (target - current) * min(1f, dt / 0.15f)
        shown[key] = next
        return next
    }

    private fun record(snapshot: CarSnapshot?) {
        if (snapshot == null || CarBridge.snapshotAt == lastSnapshotAt) return
        lastSnapshotAt = CarBridge.snapshotAt
        val v = snapshot.values
        history.addLast(Point(lastSnapshotAt, v["rpm"]?.toFloat(), v["map"]?.toFloat(), v["throttle"]?.toFloat()))
        while (history.isNotEmpty() && history.first().t < lastSnapshotAt - 30_000) history.removeFirst()
    }

    private fun setText(typeface: Typeface, size: Float, color: Int, spacing: Float = 0f, align: Paint.Align = Paint.Align.LEFT) {
        label.typeface = typeface
        label.textSize = size
        label.color = color
        label.letterSpacing = spacing
        label.textAlign = align
    }

    private fun box(canvas: Canvas, r: RectF, radius: Float, color: Int = surface, borderColor: Int = border) {
        fill.color = color
        canvas.drawRoundRect(r, radius, radius, fill)
        stroke.strokeWidth = 1.5f
        stroke.color = borderColor
        canvas.drawRoundRect(r, radius, radius, stroke)
    }

    private fun pill(canvas: Canvas, r: RectF, color: Int, borderColor: Int) = box(canvas, r, r.height() / 2, color, borderColor)

    /** Chip "ELM327 · 4,8 Hz" alinhado à direita em [right]; devolve a borda esquerda. */
    private fun chip(canvas: Canvas, right: Float, top: Float, h: Float, s: Float, snapshot: CarSnapshot?): Float {
        val connected = snapshot?.connected == true
        val chipText = when {
            snapshot == null -> "Aguardando o app…"
            connected -> "ELM327 · ${snapshot.hz} Hz"
            !snapshot.running -> "Desconectado"
            else -> snapshot.status
        }
        setText(chakra, 14f * s, text2, 0.04f)
        val w = label.measureText(chipText) + 50f * s
        val left = right - w
        pill(canvas, RectF(left, top, right, top + h), chipFill, chipBorder)
        fill.color = when {
            connected -> ok
            snapshot?.running == true -> warn
            else -> danger
        }
        canvas.drawCircle(left + 22f * s, top + h / 2, 5f * s, fill)
        canvas.drawText(chipText, left + 36f * s, top + h / 2 + 5f * s, label)
        var x = left
        if (snapshot?.recording == true) {
            val recW = 130f * s
            x = left - 12f * s - recW
            pill(canvas, RectF(x, top, x + recW, top + h), Color.parseColor("#1A0A08"), Color.parseColor("#5A1D18"))
            fill.color = danger
            canvas.drawCircle(x + 22f * s, top + h / 2, 5f * s, fill)
            setText(chakra, 14f * s, dangerText, 0.04f)
            canvas.drawText("GRAVANDO", x + 36f * s, top + h / 2 + 5f * s, label)
        }
        return x
    }

    /** Título da página à esquerda + chip à direita. Devolve onde começa o conteúdo. */
    private fun header(canvas: Canvas, b: RectF, s: Float, title: String, snapshot: CarSnapshot?): Float {
        val h = 44f * s
        chip(canvas, b.right, b.top, h, s, snapshot)
        setText(chakraBold, 22f * s, text, 0.08f)
        canvas.drawText(title, b.left, b.top + h / 2 + 8f * s, label)
        return b.top + h + 18f * s
    }

    private fun sectionTitle(canvas: Canvas, x: Float, y: Float, s: Float, title: String) {
        setText(chakra, 13f * s, muted, 0.12f)
        canvas.drawText(title, x, y, label)
    }

    // ------------------------------------------------------------------ Painel

    private fun drawDashboard(canvas: Canvas, b: RectF, s: Float, snapshot: CarSnapshot?, dt: Float) {
        val accent = accentOf(snapshot)
        val values = snapshot?.values ?: emptyMap()
        val stale = snapshot?.stale?.toSet() ?: emptySet()
        val connected = snapshot?.connected == true
        val rpm = ease("rpm", values["rpm"]?.toFloat(), dt) ?: 0f
        val speed = ease("speed", values["speed"]?.toFloat(), dt)
        val redline = snapshot?.redline?.toInt() ?: 6500
        val span = snapshot?.shiftSpan?.toInt() ?: 2500

        val barH = 44f * s
        val chipLeft = chip(canvas, b.right, b.top, barH, s, snapshot)
        drawShiftLights(canvas, b.left, b.top + (barH - 16f * s) / 2, chipLeft - 20f * s, 16f * s, 6f * s, rpm, redline, span, accent)

        val mainTop = b.top + barH + 16f * s
        val mainH = b.bottom - mainTop
        val tach = min(mainH, b.width() * 0.5f)
        drawTachometer(canvas, b.left + (tach + 20f * s) / 2, mainTop + mainH / 2, tach, rpm, redline, accent, speed, connected)

        val cards = snapshot?.cards?.takeIf { it.isNotEmpty() } ?: defaultCards
        val gridLeft = b.left + tach + 20f * s + 24f * s
        val gap = 12f * s
        val rows = (cards.size + 1) / 2
        val cellW = (b.right - gridLeft - gap) / 2
        val cellH = (mainH - (rows - 1) * gap) / max(rows, 1)
        cards.forEachIndexed { i, card ->
            val col = i % 2
            val row = i / 2
            val r = RectF(
                gridLeft + col * (cellW + gap), mainTop + row * (cellH + gap),
                gridLeft + col * (cellW + gap) + cellW, mainTop + row * (cellH + gap) + cellH,
            )
            drawCard(canvas, r, s, card, ease(card.key, values[card.key]?.toFloat(), dt), card.key in stale, accent)
        }
    }

    private fun drawShiftLights(
        canvas: Canvas, left: Float, top: Float, right: Float, height: Float, gap: Float,
        rpm: Float, redline: Int, span: Int, accent: Int,
    ) {
        val start = redline - span
        val lit = if (rpm <= start) 0 else kotlin.math.ceil((rpm - start) / span * 10).toInt().coerceIn(0, 10)
        val w = (right - left - gap * 9) / 10
        for (i in 0 until 10) {
            fill.color = if (i >= lit) ledOff else if (i < 4) accent else if (i < 7) warn else danger
            val l = left + i * (w + gap)
            canvas.drawRoundRect(RectF(l, top, l + w, top + height), 3f, 3f, fill)
        }
    }

    private fun drawTachometer(
        canvas: Canvas, cx: Float, cy: Float, size: Float, rpm: Float, redline: Int, accent: Int,
        speed: Float?, connected: Boolean,
    ) {
        val sc = size / 540f
        val sw = 22f * sc
        val radius = size / 2 - sw / 2 - 4f
        val oval = RectF(cx - radius, cy - radius, cx + radius, cy + radius)
        val maxRpm = 8000f
        val redFraction = (redline / maxRpm).coerceIn(0f, 1f)
        val fraction = (rpm / maxRpm).coerceIn(0f, 1f)

        stroke.strokeWidth = sw
        stroke.strokeCap = Paint.Cap.BUTT
        stroke.color = track
        canvas.drawArc(oval, 135f, 270f, false, stroke)
        stroke.color = redZone
        canvas.drawArc(oval, 135f + 270f * redFraction, 270f * (1 - redFraction), false, stroke)
        if (fraction > 0f) {
            stroke.color = if (rpm >= redline) danger else accent
            canvas.drawArc(oval, 135f, 270f * fraction, false, stroke)
        }

        for (i in 0..16) {
            val v = i * 500
            val a = Math.toRadians(135.0 + 270.0 * v / maxRpm)
            val major = i % 2 == 0
            val r1 = radius - sw / 2 - 8f * sc
            val r2 = r1 - (if (major) 22f else 11f) * sc
            stroke.strokeWidth = (if (major) 4f else 2.5f) * sc
            stroke.strokeCap = Paint.Cap.ROUND
            stroke.color = if (v >= redline) danger else if (major) text2 else Color.parseColor("#3A4756")
            canvas.drawLine(
                cx + r1 * cos(a).toFloat(), cy + r1 * sin(a).toFloat(),
                cx + r2 * cos(a).toFloat(), cy + r2 * sin(a).toFloat(), stroke,
            )
            if (major) {
                val r3 = r2 - 24f * sc
                setText(numbers, 26f * sc, if (v >= redline) Color.parseColor("#FF6B5C") else text2, align = Paint.Align.CENTER)
                canvas.drawText("${i / 2}", cx + r3 * cos(a).toFloat(), cy + r3 * sin(a).toFloat() + 9f * sc, label)
            }
        }
        stroke.strokeCap = Paint.Cap.BUTT

        setText(numbersItalic, 136f * sc, textStrong, align = Paint.Align.CENTER)
        canvas.drawText(if (connected && speed != null) "${speed.toInt()}" else "--", cx, cy + 30f * sc, label)
        setText(chakra, 18f * sc, accent, 0.25f, Paint.Align.CENTER)
        canvas.drawText("KM/H", cx, cy + 66f * sc, label)

        val baseY = cy + size / 2 - 22f * sc
        setText(numbers, 44f * sc, text, align = Paint.Align.RIGHT)
        val rpmText = if (connected) "%,d".format((rpm / 10).toInt() * 10).replace(',', '.') else "0"
        canvas.drawText(rpmText, cx + 6f * sc, baseY, label)
        setText(chakra, 14f * sc, muted, 0.15f)
        canvas.drawText("RPM", cx + 14f * sc, baseY, label)
    }

    private fun formatValue(value: Float, decimals: Int): String =
        if (decimals == 0) "${Math.round(value)}" else "%.${decimals}f".format(value).replace('.', ',')

    private fun drawCard(canvas: Canvas, r: RectF, s: Float, card: CarCard, value: Float?, isStale: Boolean, accent: Int) {
        box(canvas, r, 18f * s, borderColor = if (isStale) warnBorder else border)
        val px = r.left + 18f * s
        setText(chakra, 14f * s, muted, 0.14f)
        val title = card.label
        canvas.drawText(title, px, r.top + 30f * s, label)
        if (isStale) {
            setText(chakra, 14f * s, warn, 0.03f, Paint.Align.RIGHT)
            canvas.drawText("atrasado", r.right - 18f * s, r.top + 30f * s, label)
        }

        val valueSize = min(64f * s, r.height() * 0.42f)
        val valueY = r.top + r.height() * 0.68f
        setText(numbers, valueSize, if (isStale) muted else text)
        val valueText = if (value == null) "—" else formatValue(value, card.decimals.toInt())
        canvas.drawText(valueText, px, valueY, label)
        val w = label.measureText(valueText)
        setText(body, valueSize * 0.34f, muted)
        canvas.drawText(" ${card.unit}", px + w, valueY, label)

        val barTop = r.bottom - 22f * s
        val barH = 6f * s
        val barRect = RectF(px, barTop, r.right - 18f * s, barTop + barH)
        fill.color = border
        canvas.drawRoundRect(barRect, barH / 2, barH / 2, fill)
        if (value != null) {
            val f = ((value - card.min.toFloat()) / (card.max - card.min).toFloat()).coerceIn(0f, 1f)
            fill.color = if (isStale) Color.parseColor("#5A4A20") else accent
            canvas.drawRoundRect(RectF(barRect.left, barTop, barRect.left + max(barH, barRect.width() * f), barTop + barH), barH / 2, barH / 2, fill)
        }
    }

    // ------------------------------------------------------------------ Telemetria

    private fun drawTelemetry(canvas: Canvas, b: RectF, s: Float, snapshot: CarSnapshot?) {
        val accent = accentOf(snapshot)
        val top = header(canvas, b, s, "TELEMETRIA", snapshot)
        val gap = 16f * s
        val chartsRight = b.left + b.width() * 0.6f
        val chartH = (b.bottom - top - gap) / 2
        val now = CarBridge.snapshotAt
        val from = now - 30_000

        val rpmBox = RectF(b.left, top, chartsRight, top + chartH)
        box(canvas, rpmBox, 14f * s)
        sectionTitle(canvas, rpmBox.left + 16f * s, rpmBox.top + 28f * s, s, "RPM · 30 S")
        setText(numbers, 26f * s, text, align = Paint.Align.RIGHT)
        canvas.drawText(snapshot?.rpm?.replace(" rpm", "") ?: "—", rpmBox.right - 16f * s, rpmBox.top + 30f * s, label)
        val rpmPlot = RectF(rpmBox.left + 16f * s, rpmBox.top + 44f * s, rpmBox.right - 16f * s, rpmBox.bottom - 14f * s)
        grid(canvas, rpmPlot, 3)
        val redline = snapshot?.redline?.toFloat() ?: 6500f
        val redY = rpmPlot.bottom - (redline / 8000f) * rpmPlot.height()
        stroke.color = danger
        stroke.strokeWidth = 1.5f
        stroke.pathEffect = DashPathEffect(floatArrayOf(8f * s, 6f * s), 0f)
        canvas.drawLine(rpmPlot.left, redY, rpmPlot.right, redY, stroke)
        stroke.pathEffect = null
        line(canvas, rpmPlot, from, now, 0f, 8000f, accent, 3f * s, false) { it.rpm }

        val mapBox = RectF(b.left, top + chartH + gap, chartsRight, b.bottom)
        box(canvas, mapBox, 14f * s)
        sectionTitle(canvas, mapBox.left + 16f * s, mapBox.top + 28f * s, s, "MAP × BORBOLETA")
        setText(body, 15f * s, muted, align = Paint.Align.RIGHT)
        canvas.drawText("MAP kPa   ·   Borb. %", mapBox.right - 16f * s, mapBox.top + 28f * s, label)
        val mapPlot = RectF(mapBox.left + 16f * s, mapBox.top + 44f * s, mapBox.right - 16f * s, mapBox.bottom - 14f * s)
        grid(canvas, mapPlot, 2)
        line(canvas, mapPlot, from, now, 20f, 105f, accent, 3f * s, false) { it.map }
        line(canvas, mapPlot, from, now, 0f, 100f, warn, 2.5f * s, true) { it.tps }

        val table = RectF(chartsRight + gap, top, b.right, b.bottom)
        box(canvas, table, 14f * s)
        sectionTitle(canvas, table.left + 16f * s, table.top + 28f * s, s, "TAXA DE LEITURA")
        val colReal = table.right - 16f * s
        val colTarget = colReal - 80f * s
        var y = table.top + 58f * s
        setText(chakra, 12f * s, muted, 0.1f)
        canvas.drawText("SENSOR", table.left + 16f * s, y, label)
        label.textAlign = Paint.Align.RIGHT
        canvas.drawText("ALVO", colTarget, y, label)
        canvas.drawText("REAL", colReal, y, label)
        val rates = snapshot?.rates ?: emptyList()
        val rowH = min(40f * s, (table.bottom - y - 12f * s) / max(rates.size, 1))
        for (rate in rates) {
            y += rowH
            if (y > table.bottom - 8f * s) break
            stroke.color = divider
            stroke.strokeWidth = 1f
            canvas.drawLine(table.left + 16f * s, y - rowH * 0.7f, table.right - 16f * s, y - rowH * 0.7f, stroke)
            setText(body, 17f * s, text)
            canvas.drawText(rate.label, table.left + 16f * s, y, label)
            setText(numbers, 20f * s, muted, align = Paint.Align.RIGHT)
            canvas.drawText(rate.target, colTarget, y, label)
            label.color = if (rate.real == "n/s") muted else if (rate.late) warn else ok
            canvas.drawText(rate.real, colReal, y, label)
        }
    }

    private fun grid(canvas: Canvas, r: RectF, lines: Int) {
        stroke.color = border
        stroke.strokeWidth = 1f
        for (i in 1..lines) {
            val y = r.top + r.height() * i / (lines + 1)
            canvas.drawLine(r.left, y, r.right, y, stroke)
        }
    }

    private fun line(
        canvas: Canvas, r: RectF, from: Long, to: Long, minV: Float, maxV: Float, color: Int, width: Float,
        dashed: Boolean, pick: (Point) -> Float?,
    ) {
        val path = Path()
        var first = true
        val span = max(1L, to - from).toFloat()
        for (p in history) {
            val v = pick(p) ?: continue
            if (p.t < from) continue
            val x = r.left + (p.t - from) / span * r.width()
            val y = r.bottom - ((v - minV) / (maxV - minV)).coerceIn(0f, 1f) * r.height()
            if (first) path.moveTo(x, y) else path.lineTo(x, y)
            first = false
        }
        if (first) return
        stroke.color = color
        stroke.strokeWidth = width
        stroke.strokeJoin = Paint.Join.ROUND
        stroke.pathEffect = if (dashed) DashPathEffect(floatArrayOf(12f, 6f), 0f) else null
        canvas.drawPath(path, stroke)
        stroke.pathEffect = null
    }

    // ------------------------------------------------------------------ Falhas

    private fun drawDtcs(canvas: Canvas, b: RectF, s: Float, snapshot: CarSnapshot?, dtcs: List<DtcItem>?) {
        val top = header(canvas, b, s, "DIAGNÓSTICO", snapshot)
        val gap = 16f * s

        // Coluna da esquerda: veículo e resumo.
        val leftW = b.width() * 0.36f
        val info = RectF(b.left, top, b.left + leftW, top + 200f * s)
        box(canvas, info, 14f * s)
        val rows = listOf(
            "ADAPTADOR" to (snapshot?.adapter ?: "—"),
            "PROTOCOLO" to (snapshot?.protocol ?: "—"),
            "PIDS SUPORTADOS" to (snapshot?.supported ?: "—"),
        )
        rows.forEachIndexed { i, (k, v) ->
            val y = info.top + 40f * s + i * 56f * s
            setText(chakra, 12f * s, muted, 0.12f)
            canvas.drawText(k, info.left + 18f * s, y, label)
            setText(body, 18f * s, text)
            canvas.drawText(ellipsize(v, info.width() - 36f * s), info.left + 18f * s, y + 24f * s, label)
        }

        val hasCodes = dtcs != null && dtcs.isNotEmpty() && dtcs.first().code != "Erro"
        val summary = RectF(b.left, info.bottom + gap, b.left + leftW, b.bottom)
        box(
            canvas, summary, 14f * s,
            if (hasCodes) Color.parseColor("#1A1405") else surface,
            if (hasCodes) Color.parseColor("#4A3A10") else border,
        )
        setText(numbers, 44f * s, text)
        canvas.drawText(snapshot?.dtcs ?: "Não lidas", summary.left + 20f * s, summary.top + 70f * s, label)
        setText(body, 16f * s, if (hasCodes) Color.parseColor("#D9C38A") else muted)
        val hint = when {
            dtcs == null -> "Toque em LER CÓDIGOS com a ignição ligada."
            dtcs.isEmpty() -> "Nenhum código ativo."
            dtcs.first().code == "Erro" -> dtcs.first().description
            else -> "Somente leitura: o app não apaga códigos."
        }
        wrap(canvas, hint, summary.left + 20f * s, summary.top + 108f * s, summary.width() - 40f * s, 22f * s)

        // Coluna da direita: códigos.
        val list = RectF(b.left + leftW + gap, top, b.right, b.bottom)
        sectionTitle(canvas, list.left, list.top + 14f * s, s, "CÓDIGOS ATIVOS")
        var y = list.top + 30f * s
        val items = dtcs?.filter { it.code != "Erro" } ?: emptyList()
        if (items.isEmpty()) {
            setText(body, 18f * s, muted)
            canvas.drawText(if (dtcs == null) "Ainda não lidos." else "Sem falhas.", list.left, y + 30f * s, label)
        }
        for (item in items.take(5)) {
            val r = RectF(list.left, y, list.right, y + 84f * s)
            box(canvas, r, 12f * s)
            fill.color = if (item.status == "PENDENTE") warn else danger
            canvas.drawRoundRect(RectF(r.left + 14f * s, r.top + 14f * s, r.left + 20f * s, r.bottom - 14f * s), 3f, 3f, fill)
            setText(chakraBold, 22f * s, text, 0.05f)
            canvas.drawText(item.code, r.left + 36f * s, r.top + 34f * s, label)
            setText(body, 15f * s, if (item.status == "PENDENTE") warnText else dangerText, align = Paint.Align.RIGHT)
            canvas.drawText(item.status, r.right - 18f * s, r.top + 34f * s, label)
            setText(body, 17f * s, text2)
            canvas.drawText(ellipsize(item.description, r.width() - 56f * s), r.left + 36f * s, r.top + 64f * s, label)
            y = r.bottom + 10f * s
        }
    }

    // ------------------------------------------------------------------ Performance

    private fun drawPerformance(canvas: Canvas, b: RectF, s: Float, snapshot: CarSnapshot?) {
        val accent = accentOf(snapshot)
        val top = header(canvas, b, s, "PERFORMANCE", snapshot)
        val perf = snapshot?.perf
        val gap = 16f * s
        val leftW = b.width() * 0.58f
        val busy = perf?.state == "armed" || perf?.state == "running"

        val main = RectF(b.left, top, b.left + leftW, b.bottom)
        box(canvas, main, 14f * s)
        val caption = when (perf?.state) {
            "armed" -> "ARMADO · ${perf.kind}"
            "running" -> "MEDINDO · ${perf.kind}"
            else -> "ÚLTIMA · ${perf?.kind ?: "0–100 KM/H"}"
        }
        setText(chakra, 15f * s, if (busy) accent else muted, 0.12f)
        canvas.drawText(caption, main.left + 24f * s, main.top + 40f * s, label)
        val time = perf?.time ?: "--"
        if (time == "--") {
            setText(numbers, 48f * s, muted)
            canvas.drawText("Sem medição", main.left + 24f * s, main.top + 190f * s, label)
        } else {
            setText(numbersItalic, 170f * s, textStrong)
            canvas.drawText(time, main.left + 24f * s, main.top + 210f * s, label)
            val tw = label.measureText(time)
            setText(chakra, 30f * s, muted)
            canvas.drawText(" s", main.left + 24f * s + tw, main.top + 210f * s, label)
        }
        if (perf?.speed?.isNotEmpty() == true) {
            setText(numbers, 40f * s, accent, align = Paint.Align.RIGHT)
            canvas.drawText(perf.speed, main.right - 24f * s, main.top + 210f * s, label)
        }
        setText(body, 17f * s, if (perf?.state == "invalid") warnText else muted)
        wrap(canvas, perf?.detail ?: "", main.left + 24f * s, main.top + 262f * s, main.width() - 48f * s, 24f * s)
        setText(body, 15f * s, muted)
        wrap(
            canvas,
            "Use ARMAR para começar e TIPO para trocar entre 0–100, 60–120 e 0–400 m.",
            main.left + 24f * s, main.bottom - 40f * s, main.width() - 48f * s, 20f * s,
        )

        val runs = RectF(b.left + leftW + gap, top, b.right, b.bottom)
        box(canvas, runs, 14f * s)
        sectionTitle(canvas, runs.left + 18f * s, runs.top + 30f * s, s, "SESSÕES")
        val ms = perf?.runMs ?: emptyList()
        val dates = perf?.runDates ?: emptyList()
        if (ms.isEmpty()) {
            setText(body, 17f * s, muted)
            canvas.drawText("Nenhuma medição ainda.", runs.left + 18f * s, runs.top + 70f * s, label)
            return
        }
        val best = ms.minOrNull() ?: 1L
        ms.forEachIndexed { i, run ->
            val y = runs.top + 70f * s + i * 52f * s
            if (y > runs.bottom - 10f * s) return
            setText(body, 17f * s, text2)
            canvas.drawText(dates.getOrElse(i) { "" }, runs.left + 18f * s, y, label)
            val barLeft = runs.left + 90f * s
            val barRight = runs.right - 90f * s
            fill.color = border
            canvas.drawRoundRect(RectF(barLeft, y - 12f * s, barRight, y - 2f * s), 4f, 4f, fill)
            fill.color = if (run == best) accent else Color.parseColor("#3A4C63")
            canvas.drawRoundRect(RectF(barLeft, y - 12f * s, barLeft + (barRight - barLeft) * best / run, y - 2f * s), 4f, 4f, fill)
            setText(numbers, 22f * s, text, align = Paint.Align.RIGHT)
            canvas.drawText("%.1f s".format(run / 1000.0).replace('.', ','), runs.right - 18f * s, y, label)
        }
    }

    // ------------------------------------------------------------------ texto

    private fun ellipsize(value: String, width: Float): String {
        if (label.measureText(value) <= width) return value
        var end = value.length
        while (end > 0 && label.measureText(value.substring(0, end) + "…") > width) end--
        return value.substring(0, end) + "…"
    }

    private fun wrap(canvas: Canvas, value: String, x: Float, y: Float, width: Float, lineH: Float) {
        var line = ""
        var cy = y
        for (word in value.split(' ')) {
            val candidate = if (line.isEmpty()) word else "$line $word"
            if (label.measureText(candidate) > width && line.isNotEmpty()) {
                canvas.drawText(line, x, cy, label)
                cy += lineH
                line = word
            } else {
                line = candidate
            }
        }
        if (line.isNotEmpty()) canvas.drawText(line, x, cy, label)
    }
}
