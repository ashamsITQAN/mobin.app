package app.mobin.mobin

import android.content.Context
import android.media.MediaExtractor
import android.media.MediaMetadataRetriever
import android.media.MediaFormat
import android.util.Log
import java.io.File
import kotlin.math.PI
import kotlin.math.log10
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
                // a card of 1080 by 746 with fine dark strokes on paper, as writing is, moving every fifth picture; the voice
                // from 0.5 s to 2.5 s (the reciter's video is made at 6,000,000 a second)
                val job = Mp4Job(mp4, 1080, 746, 15, 6000000, m4a, 500, 2500)
                job.open()
                fun ink(k: Int, x: Int, y: Int) = ((x + k) / 3 + y / 4) % 7 == 0 || (x * 7 + y * 3 + k) % 23 == 0
                fun card(k: Int): ByteArray {
                    val rgba = ByteArray(1080 * 746 * 4)
                    for (y in 0 until 746) for (x in 0 until 1080) {
                        val p = (y * 1080 + x) * 4; val v = if (ink(k, x, y)) 30 else 245
                        rgba[p] = v.toByte(); rgba[p + 1] = v.toByte(); rgba[p + 2] = v.toByte(); rgba[p + 3] = 255.toByte()
                    }
                    return rgba
                }
                for (k in 0 until 30) job.frame(if (k % 5 == 0) card(k) else null)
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
                // how near the picture read back at 1.2 s is to the card it was made from (the one of k = 15)
                val mr = MediaMetadataRetriever()
                mr.setDataSource(mp4)
                val bm = mr.getFrameAtTime(1_200_000, MediaMetadataRetriever.OPTION_CLOSEST)
                mr.release()
                var err = 0.0
                var n = 0
                if (bm != null) for (y in 0 until minOf(746, bm.height)) for (x in 0 until minOf(1080, bm.width)) {
                    val c = bm.getPixel(x, y); val g = ((c shr 16 and 255) + (c shr 8 and 255) + (c and 255)) / 3.0
                    val d = g - (if (ink(15, x, y)) 30 else 245); err += d * d; n++
                }
                val psnr = if (n == 0) -1.0 else 10 * log10(255.0 * 255.0 / maxOf(1e-9, err / n))
                "ok ${File(mp4).length()} bytes, $kinds, ${job.modeSaid}, psnr ${"%.1f".format(psnr)} dB"
            } catch (e: Throwable) {
                "failed: $e ${e.stackTrace.take(6).joinToString(" < ")}"
            }
            Log.i("MobinMedia", "MP4SELFTEST $line")
        }.start()
    }
}
