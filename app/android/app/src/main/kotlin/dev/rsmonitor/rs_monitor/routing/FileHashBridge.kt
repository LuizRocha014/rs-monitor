package dev.rsmonitor.rs_monitor.routing

import android.os.Handler
import android.os.Looper
import dev.rsmonitor.rs_monitor.bridge.BridgeError
import dev.rsmonitor.rs_monitor.bridge.FileHashHostApi
import io.flutter.plugin.common.BinaryMessenger
import java.io.File
import java.security.MessageDigest
import java.util.concurrent.Executors

/**
 * sha256 dos pacotes de região. O `MessageDigest` do Android usa as instruções SHA do ARMv8 (centenas de MB/s); o
 * pacote `crypto` do Dart é puro e levava minutos para os 1,16 GB do Estado de SP.
 */
class FileHashBridge private constructor() : FileHashHostApi {

    companion object {
        fun install(messenger: BinaryMessenger) = FileHashHostApi.setUp(messenger, FileHashBridge())
    }

    // Uma thread: dois hashes ao mesmo tempo só disputariam o disco.
    private val worker = Executors.newSingleThreadExecutor { r -> Thread(r, "sha256").apply { isDaemon = true } }
    private val main = Handler(Looper.getMainLooper())

    override fun sha256(path: String, callback: (Result<String>) -> Unit) {
        worker.execute {
            val result = try {
                val digest = MessageDigest.getInstance("SHA-256")
                File(path).inputStream().buffered(1 shl 20).use { input ->
                    val buffer = ByteArray(1 shl 20)
                    while (true) {
                        val n = input.read(buffer)
                        if (n < 0) break
                        digest.update(buffer, 0, n)
                    }
                }
                Result.success(digest.digest().joinToString("") { "%02x".format(it) })
            } catch (e: Exception) {
                Result.failure(BridgeError("hash_failed", e.message ?: e.javaClass.simpleName))
            }
            main.post { callback(result) }
        }
    }
}
