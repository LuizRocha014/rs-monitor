package dev.rsmonitor.rs_monitor.car

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import kotlin.math.cos
import kotlin.math.sin

/**
 * Conta-giros desenhado como "capa do álbum" do app de mídia: é a única imagem
 * que o Android Auto deixa um app fora da loja mostrar. Mesma geometria do painel do celular.
 */
object GaugeArt {
    private const val SIZE = 320
    private const val MAX_RPM = 8000f

    private val background = Color.parseColor("#05070A")
    private val track = Color.parseColor("#111821")
    private val redZone = Color.parseColor("#3A1512")
    private val accent = Color.parseColor("#2E8BFF")
    private val danger = Color.parseColor("#FF4D3D")
    private val text = Color.parseColor("#F4F8FC")
    private val muted = Color.parseColor("#8A97A8")

    private val arc = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeWidth = 22f
    }
    private val tick = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        strokeWidth = 4f
        strokeCap = Paint.Cap.ROUND
    }
    private val big = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = text
        textAlign = Paint.Align.CENTER
        textSize = 74f
        typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD_ITALIC)
    }
    private val small = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = muted
        textAlign = Paint.Align.CENTER
        textSize = 22f
        letterSpacing = 0.25f
    }
    private val speed = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = accent
        textAlign = Paint.Align.CENTER
        textSize = 44f
        typeface = Typeface.DEFAULT_BOLD
    }

    /** RGB_565: metade do tamanho, cabe folgado no limite de 1 MB do Binder a cada atualização. */
    fun render(rpm: Double, redline: Int, speedKmh: Double, connected: Boolean): Bitmap {
        val bitmap = Bitmap.createBitmap(SIZE, SIZE, Bitmap.Config.RGB_565)
        val canvas = Canvas(bitmap)
        canvas.drawColor(background)

        val c = SIZE / 2f
        val radius = c - 24f
        val oval = RectF(c - radius, c - radius, c + radius, c + radius)
        val redFraction = (redline / MAX_RPM).coerceIn(0f, 1f)
        val fraction = (rpm.toFloat() / MAX_RPM).coerceIn(0f, 1f)

        arc.color = track
        canvas.drawArc(oval, 135f, 270f, false, arc)
        arc.color = redZone
        canvas.drawArc(oval, 135f + 270f * redFraction, 270f * (1 - redFraction), false, arc)
        if (fraction > 0f) {
            arc.color = if (rpm >= redline) danger else accent
            canvas.drawArc(oval, 135f, 270f * fraction, false, arc)
        }

        for (i in 0..8) {
            val angle = Math.toRadians((135.0 + 270.0 * i / 8))
            val r1 = radius - 20f
            val r2 = r1 - 14f
            tick.color = if (i * 1000 >= redline) danger else Color.parseColor("#C9D3DF")
            canvas.drawLine(
                c + r1 * cos(angle).toFloat(), c + r1 * sin(angle).toFloat(),
                c + r2 * cos(angle).toFloat(), c + r2 * sin(angle).toFloat(), tick,
            )
        }

        val rounded = (rpm / 10).toInt() * 10
        canvas.drawText(if (connected) "%,d".format(rounded).replace(',', '.') else "--", c, c + 18f, big)
        canvas.drawText("RPM", c, c + 52f, small)
        canvas.drawText(if (connected) "${speedKmh.toInt()} km/h" else "sem conexão", c, SIZE - 40f, speed)
        return bitmap
    }
}
