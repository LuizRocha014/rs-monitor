package dev.rsmonitor.rs_monitor.routing

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.util.Log
import com.valhalla.valhalla.Valhalla
import com.valhalla.valhalla.ValhallaException
import dev.rsmonitor.rs_monitor.bridge.RoutingHostApi
import dev.rsmonitor.rs_monitor.bridge.RoutingReply
import io.flutter.plugin.common.BinaryMessenger
import org.json.JSONObject
import java.io.File
import java.util.concurrent.Executors

/**
 * Valhalla Mobile atrás da ponte Pigeon.
 *
 * Tudo roda numa thread só: o ator do Valhalla não é para uso concorrente, e uma rota nunca trava a UI.
 * O Kotlin não interpreta a rota — devolve o JSON cru, e o Dart (`ValhallaJson`) converte. Qualquer falha volta como
 * [RoutingReply] com código, nunca como exceção nativa solta.
 */
class ValhallaBridge private constructor(private val context: Context) : RoutingHostApi {

    companion object {
        private const val TAG = "RsValhalla"

        fun install(context: Context, messenger: BinaryMessenger) {
            RoutingHostApi.setUp(messenger, ValhallaBridge(context))
        }

        // ErrorResponse é data class: toString() = "ErrorResponse(code=171, message=...)".
        private val errorPattern = Regex("""code=(-?\d+), message=(.*)\)$""", RegexOption.DOT_MATCHES_ALL)
    }

    private val worker = Executors.newSingleThreadExecutor { r -> Thread(r, "valhalla").apply { isDaemon = true } }
    private val main = Handler(Looper.getMainLooper())
    private var engine: Valhalla? = null

    private fun <T> submit(callback: (Result<T>) -> Unit, block: () -> T) {
        worker.execute {
            val result = try {
                Result.success(block())
            } catch (t: Throwable) {
                Log.e(TAG, "falha inesperada", t)
                Result.failure(t)
            }
            main.post { callback(result) }
        }
    }

    private fun fail(code: String, message: String, json: String? = null) =
        RoutingReply(ok = false, code = code, message = message, json = json)

    override fun open(configJson: String, callback: (Result<RoutingReply>) -> Unit) = submit(callback) {
        closeEngine()
        val mjolnir = try {
            JSONObject(configJson).getJSONObject("mjolnir")
        } catch (e: Exception) {
            return@submit fail("CORRUPT_DATA", "Configuração inválida: ${e.message}")
        }
        val tar = File(mjolnir.optString("tile_extract"))
        if (!tar.isFile || tar.length() == 0L) return@submit fail("CORRUPT_DATA", "Pacote de rota não encontrado: $tar")
        mjolnir.optString("tile_dir").takeIf { it.isNotEmpty() }?.let { File(it).mkdirs() }

        val configFile = File(context.filesDir, "valhalla/config.json")
        configFile.parentFile?.mkdirs()
        configFile.writeText(configJson)
        try {
            engine = Valhalla(configFile.absolutePath)
            RoutingReply(ok = true)
        } catch (t: Throwable) {
            // UnsatisfiedLinkError (ABI sem .so), configuração recusada pelo motor…
            Log.e(TAG, "não abriu", t)
            fail("ENGINE_INIT", t.message ?: t.javaClass.simpleName)
        }
    }

    override fun route(requestJson: String, callback: (Result<RoutingReply>) -> Unit) = submit(callback) {
        val e = engine ?: return@submit fail("ENGINE_INIT", "Motor de rotas não aberto")
        try {
            RoutingReply(ok = true, json = e.routeRaw(requestJson))
        } catch (ex: ValhallaException.Internal) {
            // Erro do próprio Valhalla (sem via perto, sem caminho…): devolve no formato dele para o Dart classificar.
            val match = errorPattern.find(ex.message.orEmpty())
            val json = JSONObject()
                .put("error_code", match?.groupValues?.get(1)?.toIntOrNull() ?: -1)
                .put("error", match?.groupValues?.get(2) ?: ex.message.orEmpty())
            fail("VALHALLA", ex.message.orEmpty(), json.toString())
        } catch (ex: ValhallaException) {
            fail("INTERNAL", ex.message ?: ex.javaClass.simpleName)
        } catch (t: Throwable) {
            Log.e(TAG, "rota", t)
            fail("INTERNAL", t.message ?: t.javaClass.simpleName)
        }
    }

    override fun close(callback: (Result<Unit>) -> Unit) = submit(callback) { closeEngine() }

    private fun closeEngine() {
        try {
            engine?.close()
        } catch (t: Throwable) {
            Log.w(TAG, "close", t)
        }
        engine = null
    }
}
