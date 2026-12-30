package dev.rsmonitor.rs_monitor.car

import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.support.v4.media.MediaBrowserCompat.MediaItem
import android.support.v4.media.MediaDescriptionCompat
import android.support.v4.media.MediaMetadataCompat
import android.support.v4.media.session.MediaSessionCompat
import android.support.v4.media.session.PlaybackStateCompat
import androidx.media.MediaBrowserServiceCompat
import dev.rsmonitor.rs_monitor.R
import dev.rsmonitor.rs_monitor.bridge.CarAction
import dev.rsmonitor.rs_monitor.engine.EngineHolder

/**
 * O RS Monitor como "fonte de mídia" do Android Auto. O Android Auto 17.x só lista apps de template
 * vindos da Play Store, mas ainda aceita apps de mídia instalados à mão (com Fontes desconhecidas).
 * Tela "tocando agora": capa = conta-giros, título = rotação e velocidade, artista = temperatura e MAP.
 * Os dados vêm do núcleo em Dart pelo CarBridge, a 1 Hz.
 */
class RsMediaService : MediaBrowserServiceCompat() {

    companion object {
        private const val ROOT = "root"
        private const val LIVE = "live"
        private const val DTCS = "dtcs"
        private const val READ_DTCS = "read_dtcs"
        private const val RECORD = "record"
        private const val ACTION_RECORD = "rs.record"
        private const val ACTION_DTCS = "rs.dtcs"
    }

    private lateinit var session: MediaSessionCompat
    private val main = Handler(Looper.getMainLooper())
    private val listener: () -> Unit = { main.post { refresh() } }
    private var paused = false
    private var lastTreeRefresh = 0L
    private var lastDtcs: Any? = null

    /** Enquanto o Dart não manda snapshot (motor acabou de subir), repete o "estou visível". */
    private val keepAlive = object : Runnable {
        override fun run() {
            if (System.currentTimeMillis() - CarBridge.snapshotAt > 3000) CarBridge.screenVisible(true)
            main.postDelayed(this, 2000)
        }
    }

    override fun onCreate() {
        super.onCreate()
        EngineHolder.get(this)
        session = MediaSessionCompat(this, "RsMonitor").apply {
            setCallback(callback)
            isActive = true
        }
        sessionToken = session.sessionToken
        CarBridge.addListener(listener)
        CarBridge.screenVisible(true)
        main.post(keepAlive)
        refresh()
    }

    override fun onDestroy() {
        main.removeCallbacks(keepAlive)
        CarBridge.removeListener(listener)
        CarBridge.screenVisible(false)
        session.release()
        super.onDestroy()
    }

    override fun onGetRoot(clientPackageName: String, clientUid: Int, rootHints: Bundle?): BrowserRoot = BrowserRoot(ROOT, null)

    override fun onLoadChildren(parentId: String, result: Result<MutableList<MediaItem>>) {
        result.sendResult(children(parentId))
    }

    private fun children(parentId: String): MutableList<MediaItem> {
        val s = CarBridge.snapshot
        return when (parentId) {
            ROOT -> mutableListOf(
                item(LIVE, "Painel ao vivo", if (s != null && s.connected) "${s.rpm} · ${s.speed} km/h" else s?.status ?: "Conectando…"),
                item(RECORD, if (s?.recording == true) "Parar gravação" else "Gravar sessão", "Telemetria no celular"),
                item(READ_DTCS, "Ler códigos de falha", s?.dtcs ?: "Não lidas"),
                item(DTCS, "Falhas", s?.dtcs ?: "Não lidas", browsable = true),
            )
            DTCS -> {
                val dtcs = CarBridge.dtcs
                when {
                    dtcs == null -> mutableListOf(item(READ_DTCS, "Toque para ler os códigos", "A ignição precisa estar ligada"))
                    dtcs.isEmpty() -> mutableListOf(item("dtc:none", "Sem falhas", "Nenhum código ativo"))
                    else -> dtcs.map { item("dtc:${it.code}", "${it.code} · ${it.status}", it.description) }.toMutableList()
                }
            }
            else -> mutableListOf()
        }
    }

    private fun item(id: String, title: String, subtitle: String, browsable: Boolean = false): MediaItem {
        val description = MediaDescriptionCompat.Builder().setMediaId(id).setTitle(title).setSubtitle(subtitle).build()
        return MediaItem(description, if (browsable) MediaItem.FLAG_BROWSABLE else MediaItem.FLAG_PLAYABLE)
    }

    private fun refresh() {
        val s = CarBridge.snapshot
        val connected = s?.connected == true
        val metadata = MediaMetadataCompat.Builder()
            .putString(MediaMetadataCompat.METADATA_KEY_MEDIA_ID, LIVE)
            .putString(MediaMetadataCompat.METADATA_KEY_TITLE, if (connected) "${s!!.rpm} · ${s.speed} km/h" else "RS Monitor")
            .putString(
                MediaMetadataCompat.METADATA_KEY_ARTIST,
                if (connected) "Motor ${s!!.coolant} · MAP ${s.map}" else s?.status ?: "Conectando ao ELM327…",
            )
            .putString(
                MediaMetadataCompat.METADATA_KEY_ALBUM,
                if (s == null) "RS Monitor" else "Falhas: ${s.dtcs} · ${s.hz} Hz${if (s.recording) " · gravando" else ""}",
            )
            .putBitmap(
                MediaMetadataCompat.METADATA_KEY_ALBUM_ART,
                GaugeArt.render(s?.rpmValue ?: 0.0, s?.redline?.toInt() ?: 6500, s?.speedValue ?: 0.0, connected),
            )
            .putLong(MediaMetadataCompat.METADATA_KEY_DURATION, -1)
            .build()
        session.setMetadata(metadata)

        val recording = s?.recording == true
        session.setPlaybackState(
            PlaybackStateCompat.Builder()
                .setActions(
                    PlaybackStateCompat.ACTION_PLAY or PlaybackStateCompat.ACTION_PAUSE or
                        PlaybackStateCompat.ACTION_PLAY_PAUSE or PlaybackStateCompat.ACTION_STOP or
                        PlaybackStateCompat.ACTION_PLAY_FROM_MEDIA_ID,
                )
                .setState(
                    if (paused) PlaybackStateCompat.STATE_PAUSED else PlaybackStateCompat.STATE_PLAYING,
                    PlaybackStateCompat.PLAYBACK_POSITION_UNKNOWN,
                    0f,
                )
                .addCustomAction(
                    PlaybackStateCompat.CustomAction.Builder(
                        ACTION_RECORD,
                        if (recording) "Parar gravação" else "Gravar sessão",
                        if (recording) R.drawable.ic_media_stop else R.drawable.ic_media_rec,
                    ).build(),
                )
                .addCustomAction(PlaybackStateCompat.CustomAction.Builder(ACTION_DTCS, "Ler falhas", R.drawable.ic_media_dtc).build())
                .build(),
        )

        // A lista muda devagar; não precisa ser a 1 Hz.
        val now = System.currentTimeMillis()
        if (now - lastTreeRefresh > 3000) {
            lastTreeRefresh = now
            notifyChildrenChanged(ROOT)
        }
        val dtcs = CarBridge.dtcs
        if (dtcs !== lastDtcs) {
            lastDtcs = dtcs
            notifyChildrenChanged(DTCS)
        }
    }

    private fun toggleRecording() {
        CarBridge.action(if (CarBridge.snapshot?.recording == true) CarAction.STOP_RECORDING else CarAction.START_RECORDING)
    }

    private val callback = object : MediaSessionCompat.Callback() {
        override fun onPlay() {
            paused = false
            CarBridge.screenVisible(true)
            refresh()
        }

        override fun onPause() {
            paused = true
            refresh()
        }

        override fun onStop() {
            paused = true
            refresh()
        }

        override fun onPlayFromMediaId(mediaId: String?, extras: Bundle?) {
            when (mediaId) {
                RECORD -> toggleRecording()
                READ_DTCS -> CarBridge.action(CarAction.READ_DTCS)
            }
            onPlay()
        }

        override fun onCustomAction(action: String?, extras: Bundle?) {
            when (action) {
                ACTION_RECORD -> toggleRecording()
                ACTION_DTCS -> CarBridge.action(CarAction.READ_DTCS)
            }
            refresh()
        }
    }
}
