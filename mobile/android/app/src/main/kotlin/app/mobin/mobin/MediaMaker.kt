package app.mobin.mobin

import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

// The app's own sound files (channel "mobin.app/media"): a recitation session written as it is heard, from the same
// microphone the recitation listens to (16-bit PCM in, an m4a file with AAC out, as the web app's recorder writes).
class MediaMaker : MethodChannel.MethodCallHandler {
    private val writers = HashMap<Int, AacWriter>()
    private var next = 1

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
