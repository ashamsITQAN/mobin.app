package app.mobin.mobin

import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.Executors

// The app's own sound files (channel "mobin.app/media"): a recitation session written as it is heard, from the same
// microphone the recitation listens to (16-bit PCM in, an m4a file with AAC out, as the web app's recorder writes);
// and the videos shared (the card as the picture, a recitation or the reader's voice as the sound: an ordinary MP4 with
// H.264 and AAC, as the web app's mp4Video makes). A video is made away from the app's own thread.
class MediaMaker : MethodChannel.MethodCallHandler {
    private val writers = HashMap<Int, AacWriter>()
    private val videos = HashMap<Int, Mp4Job>()
    private var next = 1
    private val main = Handler(Looper.getMainLooper())

    private fun later(result: MethodChannel.Result, job: Mp4Job, work: () -> Any?) {
        job.thread.execute {
            try {
                val r = work()
                main.post { result.success(r) }
            } catch (e: Throwable) {
                main.post { result.error("media", e.message ?: e.toString(), null) }
            }
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "aacOpen" -> {
                    val w = AacWriter(call.argument<String>("path")!!, call.argument<Int>("rate")!!, call.argument<Int>("bitRate") ?: 96000)
                    val id = next++
                    writers[id] = w
                    result.success(id)
                }
                "aacWrite" -> {
                    writers[call.argument<Int>("id")!!]?.write(call.argument<ByteArray>("pcm")!!)
                    result.success(null)
                }
                "aacClose" -> {
                    val w = writers.remove(call.argument<Int>("id")!!)
                    result.success(w?.close() ?: false)
                }
                "mp4Open" -> {
                    val job = Mp4Job(
                        call.argument<String>("path")!!, call.argument<Int>("w")!!, call.argument<Int>("h")!!,
                        call.argument<Int>("fps")!!, call.argument<Int>("bitRate")!!,
                        call.argument<String>("audio")!!, call.argument<Number>("from")!!.toLong(), call.argument<Number>("to")!!.toLong(),
                    )
                    val id = next++
                    videos[id] = job
                    later(result, job) { job.open(); id }
                }
                "mp4Frame" -> {
                    val job = videos[call.argument<Int>("id")!!] ?: return result.error("media", "no video", null)
                    val rgba = call.argument<ByteArray>("rgba")
                    later(result, job) { job.frame(rgba); null }
                }
                "mp4Close" -> {
                    val job = videos.remove(call.argument<Int>("id")!!) ?: return result.success(false)
                    val keep = call.argument<Boolean>("keep") ?: true
                    later(result, job) { val ok = job.close(keep); job.thread.shutdown(); ok }
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("media", e.message, null)
        }
    }
}

/** PCM (16-bit, one channel) encoded to AAC and kept in an MP4 file. */
class AacWriter(path: String, private val rate: Int, bitRate: Int) {
    private val codec: MediaCodec
    private val muxer = MediaMuxer(path, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
    private var track = -1
    private var samples = 0L
    private var wrote = false
    private val info = MediaCodec.BufferInfo()

    init {
        val f = MediaFormat.createAudioFormat(MediaFormat.MIMETYPE_AUDIO_AAC, rate, 1)
        f.setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
        // (an encoder takes no more than it can carry at this rate: 96 kbit/s is the web app's, lowered where too high)
        f.setInteger(MediaFormat.KEY_BIT_RATE, minOf(bitRate, rate * 6))
        f.setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, 16384)
        codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC)
        codec.configure(f, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        codec.start()
    }

    fun write(pcm: ByteArray) {
        var at = 0
        while (at < pcm.size) {
            val i = codec.dequeueInputBuffer(10000)
            if (i < 0) { drain(false); continue }
            val buf = codec.getInputBuffer(i)!!
            buf.clear()
            val n = minOf(buf.remaining(), pcm.size - at) and 1.inv()
            buf.put(pcm, at, n)
            codec.queueInputBuffer(i, 0, n, samples * 1_000_000L / rate, 0)
            samples += n / 2
            at += n
            drain(false)
        }
    }

    private fun drain(end: Boolean) {
        var waited = 0
        while (true) {
            val o = codec.dequeueOutputBuffer(info, if (end) 10000 else 0)
            if (o == MediaCodec.INFO_TRY_AGAIN_LATER) { if (!end || ++waited > 300) return else continue }
            if (o == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                track = muxer.addTrack(codec.outputFormat)
                muxer.start()
                continue
            }
            if (o < 0) continue
            val buf = codec.getOutputBuffer(o)!!
            if (info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0) info.size = 0
            if (info.size > 0 && track >= 0) {
                buf.position(info.offset); buf.limit(info.offset + info.size)
                muxer.writeSampleData(track, buf, info)
                wrote = true
            }
            codec.releaseOutputBuffer(o, false)
            if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) return
        }
    }

    fun close(): Boolean {
        try {
            val i = codec.dequeueInputBuffer(100000)
            if (i >= 0) codec.queueInputBuffer(i, 0, 0, samples * 1_000_000L / rate, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
            drain(true)
        } finally {
            codec.stop(); codec.release()
            try { if (track >= 0) muxer.stop() } catch (e: IllegalStateException) { wrote = false }
            muxer.release()
        }
        return wrote
    }
}

/** One encoded piece of a track, kept until both tracks are made and put together. */
class Piece(val data: ByteArray, val time: Long, val flags: Int)

/**
 * A video: pictures in (RGBA, [w] by [h], [fps] a second; none: the same picture as the one before), the sound of [audio]
 * (a file or an address) from [from] to [to] thousandths of a second; out an MP4 at [path]. The sound is cut and
 * encoded first; the pictures as they come; both are put in the file at the end.
 */
class Mp4Job(
    private val path: String, private val w: Int, private val h: Int, private val fps: Int, private val bitRate: Int,
    private val audio: String, private val from: Long, private val to: Long,
) {
    val thread = Executors.newSingleThreadExecutor()
    private lateinit var video: MediaCodec
    private var videoFormat: MediaFormat? = null
    private var audioFormat: MediaFormat? = null
    private val videoPieces = ArrayList<Piece>()
    private val audioPieces = ArrayList<Piece>()
    private val y = ByteArray(w * h)
    private val u = ByteArray((w / 2) * (h / 2))
    private val v = ByteArray((w / 2) * (h / 2))
    private var frames = 0L
    private var any = false

    /// The encoder and the mode it was given (for the self test's report).
    var modeSaid = ""
    private fun MediaFormat.getIntegerOr(k: String) = if (containsKey(k)) getInteger(k) else -1
    private val info = MediaCodec.BufferInfo()

    fun open() {
        cutAudio()
        fun plain(): MediaFormat {
            val f = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, w, h)
            f.setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible)
            f.setInteger(MediaFormat.KEY_BIT_RATE, bitRate)
            f.setInteger(MediaFormat.KEY_FRAME_RATE, fps)
            f.setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 2)
            return f
        }
        video = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
        // A phone's own encoder, left to itself, keeps the baseline profile and a rate that blurs the card's writing
        // (Ahmad, 19 Dec 2026: «جودة الفيديو ردئية جدا», the web's was sharp). So: the high profile where the encoder has
        // it, and a quality held constant where it can hold one (the picture barely moves: a still card costs little),
        // else a rate that varies. An encoder that refuses these is given the plain format.
        val best = plain()
        try {
            val caps = video.codecInfo.getCapabilitiesForType(MediaFormat.MIMETYPE_VIDEO_AVC)
            caps.videoCapabilities?.bitrateRange?.let { best.setInteger(MediaFormat.KEY_BIT_RATE, it.clamp(bitRate)) }
            caps.profileLevels.filter { it.profile == MediaCodecInfo.CodecProfileLevel.AVCProfileHigh }.maxByOrNull { it.level }?.let {
                best.setInteger(MediaFormat.KEY_PROFILE, it.profile)
                best.setInteger(MediaFormat.KEY_LEVEL, it.level)
            }
            val enc = caps.encoderCapabilities ?: throw IllegalStateException("no encoder capabilities")
            if (Build.VERSION.SDK_INT >= 28 && enc.isBitrateModeSupported(MediaCodecInfo.EncoderCapabilities.BITRATE_MODE_CQ)) {
                best.setInteger(MediaFormat.KEY_BITRATE_MODE, MediaCodecInfo.EncoderCapabilities.BITRATE_MODE_CQ)
                val q = enc.qualityRange
                best.setInteger(MediaFormat.KEY_QUALITY, q.lower + (q.upper - q.lower) * 9 / 10)
            } else if (enc.isBitrateModeSupported(MediaCodecInfo.EncoderCapabilities.BITRATE_MODE_VBR)) {
                best.setInteger(MediaFormat.KEY_BITRATE_MODE, MediaCodecInfo.EncoderCapabilities.BITRATE_MODE_VBR)
            }
        } catch (e: Exception) {}
        var used = best
        try {
            video.configure(best, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        } catch (e: Exception) {
            video.reset()
            used = plain()
            video.configure(used, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        }
        modeSaid = "${video.name} ${if (used.containsKey(MediaFormat.KEY_PROFILE)) "high" else "plain"} mode ${used.getIntegerOr(MediaFormat.KEY_BITRATE_MODE)}"
        video.start()
    }

    // RGBA to the encoder's YUV (BT.601, video range), kept for the frames that repeat it
    private fun convert(rgba: ByteArray) {
        val cw = w / 2
        for (row in 0 until h) {
            var p = row * w * 4
            var q = row * w
            for (col in 0 until w) {
                val r = rgba[p].toInt() and 255; val g = rgba[p + 1].toInt() and 255; val b = rgba[p + 2].toInt() and 255
                y[q++] = (((66 * r + 129 * g + 25 * b + 128) shr 8) + 16).toByte()
                p += 4
            }
        }
        for (row in 0 until h / 2) {
            for (col in 0 until cw) {
                var r = 0; var g = 0; var b = 0
                for (dy in 0..1) for (dx in 0..1) {
                    val p = ((row * 2 + dy) * w + col * 2 + dx) * 4
                    r += rgba[p].toInt() and 255; g += rgba[p + 1].toInt() and 255; b += rgba[p + 2].toInt() and 255
                }
                r = r shr 2; g = g shr 2; b = b shr 2
                u[row * cw + col] = (((-38 * r - 74 * g + 112 * b + 128) shr 8) + 128).toByte()
                v[row * cw + col] = (((112 * r - 94 * g - 18 * b + 128) shr 8) + 128).toByte()
            }
        }
    }

    fun frame(rgba: ByteArray?) {
        if (rgba != null) {
            require(rgba.size >= w * h * 4) { "frame size" }
            convert(rgba)
            any = true
        }
        require(any) { "no picture" }
        var i = video.dequeueInputBuffer(10000)
        while (i < 0) { drainVideo(false); i = video.dequeueInputBuffer(10000) }
        val im = video.getInputImage(i)!!
        val planes = im.planes
        val cw = w / 2
        // the brightness, row by row; then the two colours, each as the encoder lays it (side by side or apart)
        val yp = planes[0]
        for (row in 0 until h) {
            val buf = yp.buffer
            if (yp.pixelStride == 1) { buf.position(row * yp.rowStride); buf.put(y, row * w, w) }
            else for (col in 0 until w) buf.put(row * yp.rowStride + col * yp.pixelStride, y[row * w + col])
        }
        for ((n, src) in listOf(1 to u, 2 to v)) {
            val pl = planes[n]
            val buf = pl.buffer
            for (row in 0 until h / 2) {
                if (pl.pixelStride == 1) { buf.position(row * pl.rowStride); buf.put(src, row * cw, cw) }
                else for (col in 0 until cw) buf.put(row * pl.rowStride + col * pl.pixelStride, src[row * cw + col])
            }
        }
        video.queueInputBuffer(i, 0, w * h * 3 / 2, frames * 1_000_000L / fps, 0)
        frames++
        drainVideo(false)
    }

    private fun drainVideo(end: Boolean) {
        var waited = 0
        while (true) {
            val o = video.dequeueOutputBuffer(info, if (end) 10000 else 0)
            if (o == MediaCodec.INFO_TRY_AGAIN_LATER) { if (!end || ++waited > 500) return else continue }
            if (o == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) { videoFormat = video.outputFormat; continue }
            if (o < 0) continue
            keep(video.getOutputBuffer(o)!!, info, videoPieces)
            video.releaseOutputBuffer(o, false)
            if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) return
        }
    }

    private fun keep(buf: ByteBuffer, info: MediaCodec.BufferInfo, into: ArrayList<Piece>) {
        if (info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0 || info.size <= 0) return
        val b = ByteArray(info.size)
        buf.position(info.offset); buf.limit(info.offset + info.size); buf.get(b)
        into.add(Piece(b, info.presentationTimeUs, info.flags and MediaCodec.BUFFER_FLAG_KEY_FRAME))
    }

    // The sound from [from] to [to]: read, decoded, cut and encoded to AAC at its own rate and channels.
    private fun cutAudio() {
        val ex = MediaExtractor()
        ex.setDataSource(audio)
        var track = -1
        for (t in 0 until ex.trackCount) if (ex.getTrackFormat(t).getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true) { track = t; break }
        require(track >= 0) { "no sound" }
        ex.selectTrack(track)
        val inF = ex.getTrackFormat(track)
        val dec = MediaCodec.createDecoderByType(inF.getString(MediaFormat.KEY_MIME)!!)
        dec.configure(inF, null, null, 0)
        dec.start()
        // A start near the head is reached by decoding up to it: a jump lands only near the moment asked, and in a long MP3
        // seconds away (a reciter's stretch comes here already cut for that: lib/media/mp3_cut.dart).
        if (from > 1000) ex.seekTo(from * 1000, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)
        var rate = inF.getInteger(MediaFormat.KEY_SAMPLE_RATE)
        var chans = inF.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
        var enc: MediaCodec? = null
        var written = 0L // frames (one sample of each channel) given to the encoder
        val want = { (to - from) * rate / 1000 }
        val ai = MediaCodec.BufferInfo()
        fun drainEnc(end: Boolean) {
            val e = enc ?: return
            var waited = 0
            while (true) {
                val o = e.dequeueOutputBuffer(ai, if (end) 10000 else 0)
                if (o == MediaCodec.INFO_TRY_AGAIN_LATER) { if (!end || ++waited > 500) return else continue }
                if (o == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) { audioFormat = e.outputFormat; continue }
                if (o < 0) continue
                keep(e.getOutputBuffer(o)!!, ai, audioPieces)
                e.releaseOutputBuffer(o, false)
                if (ai.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) return
            }
        }
        fun feed(pcm: ByteArray, off0: Int, len0: Int) {
            val e = enc!!
            var off = off0
            var len = len0
            while (len > 0) {
                val i = e.dequeueInputBuffer(10000)
                if (i < 0) { drainEnc(false); continue }
                val b = e.getInputBuffer(i)!!
                b.clear()
                val n = minOf(b.remaining(), len) / (2 * chans) * (2 * chans)
                b.put(pcm, off, n)
                e.queueInputBuffer(i, 0, n, written * 1_000_000L / rate, 0)
                written += n / (2 * chans)
                off += n; len -= n
                drainEnc(false)
            }
        }
        var inDone = false
        var outDone = false
        val di = MediaCodec.BufferInfo()
        while (!outDone && (enc == null || written < want())) {
            if (!inDone) {
                val i = dec.dequeueInputBuffer(10000)
                if (i >= 0) {
                    val n = ex.readSampleData(dec.getInputBuffer(i)!!, 0)
                    if (n < 0 || ex.sampleTime > to * 1000 + 500_000) { dec.queueInputBuffer(i, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM); inDone = true }
                    else { dec.queueInputBuffer(i, 0, n, ex.sampleTime, 0); ex.advance() }
                }
            }
            val o = dec.dequeueOutputBuffer(di, 10000)
            if (o == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                rate = dec.outputFormat.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                chans = dec.outputFormat.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                continue
            }
            if (o < 0) continue
            if (di.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) outDone = true
            if (di.size > 0) {
                if (enc == null) {
                    val f = MediaFormat.createAudioFormat(MediaFormat.MIMETYPE_AUDIO_AAC, rate, chans)
                    f.setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
                    f.setInteger(MediaFormat.KEY_BIT_RATE, 128000)
                    f.setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, 65536)
                    enc = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC)
                    enc!!.configure(f, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
                    enc!!.start()
                }
                val buf = dec.getOutputBuffer(o)!!
                buf.position(di.offset); buf.limit(di.offset + di.size)
                val pcm = ByteArray(di.size); buf.get(pcm)
                val frameBytes = 2 * chans
                // where this piece begins, in frames from [from]: what lies before [from] is left out, what goes past [to] too
                val at = (di.presentationTimeUs - from * 1000) * rate / 1_000_000
                var skip = if (at < 0) (-at * frameBytes).toInt() else 0
                if (skip > pcm.size) skip = pcm.size
                val room = ((want() - written) * frameBytes).coerceAtLeast(0)
                val len = minOf((pcm.size - skip).toLong(), room).toInt() / frameBytes * frameBytes
                if (len > 0) feed(pcm, skip, len)
            }
            dec.releaseOutputBuffer(o, false)
        }
        dec.stop(); dec.release(); ex.release()
        val e = enc ?: throw IllegalStateException("no sound")
        val i = e.dequeueInputBuffer(100000)
        if (i >= 0) e.queueInputBuffer(i, 0, 0, written * 1_000_000L / rate, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
        drainEnc(true)
        e.stop(); e.release()
        require(audioFormat != null && audioPieces.isNotEmpty()) { "no sound" }
    }

    fun close(keep: Boolean): Boolean {
        try {
            val i = video.dequeueInputBuffer(100000)
            if (i >= 0) video.queueInputBuffer(i, 0, 0, frames * 1_000_000L / fps, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
            drainVideo(true)
        } finally {
            video.stop(); video.release()
        }
        if (!keep) return false
        val vf = videoFormat ?: return false
        val af = audioFormat ?: return false
        if (videoPieces.isEmpty()) return false
        val mux = MediaMuxer(path, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        try {
            val vt = mux.addTrack(vf)
            val at = mux.addTrack(af)
            mux.start()
            val bi = MediaCodec.BufferInfo()
            var a = 0
            var b = 0
            // the two tracks side by side in time
            while (a < audioPieces.size || b < videoPieces.size) {
                val takeVideo = a >= audioPieces.size || (b < videoPieces.size && videoPieces[b].time <= audioPieces[a].time)
                val p = if (takeVideo) videoPieces[b++] else audioPieces[a++]
                bi.set(0, p.data.size, p.time, p.flags)
                mux.writeSampleData(if (takeVideo) vt else at, ByteBuffer.wrap(p.data).order(ByteOrder.nativeOrder()), bi)
            }
            mux.stop()
        } finally {
            mux.release()
        }
        return true
    }
}
