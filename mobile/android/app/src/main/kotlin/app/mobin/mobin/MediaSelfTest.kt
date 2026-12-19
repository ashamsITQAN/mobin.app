package app.mobin.mobin

import android.content.Context
import android.media.MediaExtractor
import android.media.MediaFormat
import android.util.Log
import java.io.File
import kotlin.math.PI
import kotlin.math.sin

// A check of the app's own sound and video files on a real Android (the emulator of the trial's workflow opens the
// app with the extra "selftest" = "mp4"): a voice written as AAC, then a video of pictures and a cut of that voice,
// read back. What it finds goes to the log as one line starting MP4SELFTEST. Nothing of the reader's is touched.
object MediaSelfTest {
    fun run(context: Context) {
        Thread {
            val line = try {
                val dir = File(context.cacheDir, "selftest").apply { mkdirs() }
                val m4a = File(dir, "voice.m4a").path
                val mp4 = File(dir, "video.mp4").path
                // three seconds of a tone, as the microphone would give it
                val rate = 16000
                val pcm = ByteArray(rate * 3 * 2)
                for (i in 0 until rate * 3) {
                    val v = (sin(2 * PI * 440 * i / rate) * 8000).toInt()
                    pcm[2 * i] = (v and 255).toByte()
                    pcm[2 * i + 1] = ((v shr 8) and 255).toByte()
                }
                val w = AacWriter(m4a, rate, 96000)
                w.write(pcm)
                require(w.close()) { "voice not written" }
                // a card of 1080 by 746, its colour moving every fifth picture; the voice from 0.5 s to 2.5 s
                val job = Mp4Job(mp4, 1080, 746, 15, 2500000, m4a, 500, 2500)
                job.open()
                for (k in 0 until 30) {
                    if (k % 5 == 0) {
                        val rgba = ByteArray(1080 * 746 * 4)
                        for (p in 0 until 1080 * 746) {
                            rgba[p * 4] = (k * 8).toByte(); rgba[p * 4 + 1] = ((p / 1080) % 256).toByte(); rgba[p * 4 + 2] = 200.toByte(); rgba[p * 4 + 3] = 255.toByte()
                        }
                        job.frame(rgba)
                    } else {
                        job.frame(null)
                    }
                }
                require(job.close(true)) { "video not written" }
                job.thread.shutdown()
                val ex = MediaExtractor()
                ex.setDataSource(mp4)
                val kinds = (0 until ex.trackCount).map { t ->
                    val f = ex.getTrackFormat(t)
                    "${f.getString(MediaFormat.KEY_MIME)} ${if (f.containsKey(MediaFormat.KEY_DURATION)) f.getLong(MediaFormat.KEY_DURATION) / 1000 else -1}ms"
                }
                ex.release()
                require(kinds.any { it.startsWith("video/avc") } && kinds.any { it.startsWith("audio/mp4a") }) { "tracks: $kinds" }
                "ok ${File(mp4).length()} bytes, $kinds"
            } catch (e: Throwable) {
                "failed: $e ${e.stackTrace.take(6).joinToString(" < ")}"
            }
            Log.i("MobinMedia", "MP4SELFTEST $line")
        }.start()
    }
}
