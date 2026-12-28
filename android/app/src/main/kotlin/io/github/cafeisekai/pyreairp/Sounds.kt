package io.github.cafeisekai.pyreairp

import android.animation.ValueAnimator
import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.SoundPool
import io.flutter.FlutterInjector

/**
 * Suara latar (satu putaran) dan efek pendek. Diam saat HP mode senyap atau
 * getar; suara latar juga mengalah pada musik dari aplikasi lain.
 */
class Sounds(private val context: Context) {
    private val audio = context.getSystemService(AudioManager::class.java)
    private val pool = SoundPool.Builder()
        .setMaxStreams(3)
        .setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_GAME)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
        )
        .build()
    private val ids = HashMap<String, Int>()
    private val ready = HashSet<Int>()
    private val waiting = HashMap<Int, () -> Unit>()
    private var loop: String? = null
    private var stream = 0

    init {
        pool.setOnLoadCompleteListener { _, id, status ->
            if (status == 0) {
                ready += id
                waiting.remove(id)?.invoke()
            }
        }
    }

    private fun whenLoaded(name: String, play: (Int) -> Unit) {
        val id = ids.getOrPut(name) {
            val key = FlutterInjector.instance().flutterLoader()
                .getLookupKeyForAsset("assets/suara/$name.ogg")
            context.assets.openFd(key).use { pool.load(it, 1) }
        }
        if (id in ready) play(id) else waiting[id] = { play(id) }
    }

    private val audible get() = audio.ringerMode == AudioManager.RINGER_MODE_NORMAL

    fun effect(name: String, volume: Float) {
        if (audible) whenLoaded(name) { pool.play(it, volume, volume, 1, 0, 1f) }
    }

    /** null = hentikan suara latar. */
    fun background(name: String?, volume: Float) {
        if (name == loop && name != null) {
            pool.setVolume(stream, volume, volume)
            return
        }
        val playing = stream != 0
        if (playing) pool.stop(stream)
        stream = 0
        loop = null
        if (name == null || !audible || (!playing && audio.isMusicActive)) return
        loop = name
        whenLoaded(name) { id ->
            if (loop != name || stream != 0) return@whenLoaded
            val s = pool.play(id, 0f, 0f, 0, -1, 1f)
            stream = s
            ValueAnimator.ofFloat(0f, volume).setDuration(2000).apply {
                addUpdateListener {
                    val v = it.animatedValue as Float
                    if (stream == s) pool.setVolume(s, v, v)
                }
            }.start()
        }
    }

    fun release() = pool.release()
}
