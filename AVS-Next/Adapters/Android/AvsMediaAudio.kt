// Translation of Foundation AndroidTimelineAudioFix32.Sequence402.
import android.media.AudioFormat
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import java.io.File
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.ByteOrder
import android.os.SystemClock

internal object AvsMediaAudio {
    // Android positional CHANNEL_OUT_* bits are shifted by two relative to
    // WAVE speaker bits. Do not infer layouts for unlabelled surround PCM.
    private fun speakerMask(channels: Int, androidMask: Int): Int {
        if(channels == 1) return 4
        if(channels == 2) return 3
        require(androidMask and 3 == 0) { "Non-positional audio mask" }
        val mask = androidMask ushr 2
        require(mask in setOf(0x7,0xb,0x33,0x107,0x37,0x607,0x3f,0x60f,0x70f,0x63f) && Integer.bitCount(mask)==channels) { "Unsupported PCM channel layout" }
        return mask
    }
    // RF64 extensible header has a fixed length even if MediaCodec changes
    // its output channel count before the first buffer. No PCM relocation.
    private fun header(rate: Int, channels: Int, frames: Long, mask: Int): ByteArray {
        require(rate in 8000..192000 && channels in 1..8 && frames >= 0 && frames <= (Long.MAX_VALUE-96)/(channels*2L))
        require(Integer.bitCount(mask)==channels)
        val bytes = frames * channels * 2L
        return ByteBuffer.allocate(104).order(ByteOrder.LITTLE_ENDIAN).apply {
            put("RF64".toByteArray()); putInt(-1); put("WAVEds64".toByteArray()); putInt(28)
            putLong(bytes + 96); putLong(bytes); putLong(frames); putInt(0)
            put("fmt ".toByteArray()); putInt(40); putShort(0xfffe.toShort()); putShort(channels.toShort()); putInt(rate)
            putInt(rate * channels * 2); putShort((channels * 2).toShort()); putShort(16.toShort())
            putShort(22.toShort()); putShort(16.toShort()); putInt(mask)
            put(byteArrayOf(1,0,0,0,0,0,0x10,0,0x80.toByte(),0,0,0xaa.toByte(),0,0x38,0x9b.toByte(),0x71))
            put("data".toByteArray()); putInt(-1)
        }.array()
    }
    fun normalize(input: String, output: String) {
        val target = File(output)
        require(target.createNewFile()) { "PCM output already exists" }
        val extractor = MediaExtractor(); var codec: MediaCodec? = null; var started = false; var success = false
        try {
            extractor.setDataSource(input)
            val track = (0 until extractor.trackCount).firstOrNull { extractor.getTrackFormat(it).getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true } ?: error("No audio track")
            val format = extractor.getTrackFormat(track); val mime = format.getString(MediaFormat.KEY_MIME) ?: error("Missing MIME")
            var rate = format.getInteger(MediaFormat.KEY_SAMPLE_RATE); var channels = format.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
            fun validate() { require(rate in 8000..192000 && channels in 1..8) { "Unsupported PCM format" } }
            validate(); extractor.selectTrack(track); format.setInteger(MediaFormat.KEY_PCM_ENCODING, AudioFormat.ENCODING_PCM_16BIT)
            val c = MediaCodec.createDecoderByType(mime); codec = c; c.configure(format, null, null, 0); c.start(); started = true
            RandomAccessFile(target,"rw").use { out ->
                out.write(ByteArray(104)); var mask=0; var frames = 0L; var inputEnded = false; var outputEnded = false; var seen = false
                val info = MediaCodec.BufferInfo(); var lastProgress = SystemClock.elapsedRealtime(); val zero = ByteArray(65536)
                while (!outputEnded) {
                    check(SystemClock.elapsedRealtime() - lastProgress < 15000) { "Audio decoder stalled" }
                    if (!inputEnded) {
                        val id = c.dequeueInputBuffer(0)
                        if (id >= 0) {
                            val buffer = c.getInputBuffer(id) ?: error("No codec input"); buffer.clear()
                            val n = extractor.readSampleData(buffer,0); val pts = extractor.sampleTime
                            inputEnded = n < 0; c.queueInputBuffer(id,0,if(inputEnded) 0 else n,pts.coerceAtLeast(0),if(inputEnded) MediaCodec.BUFFER_FLAG_END_OF_STREAM else 0)
                            if(!inputEnded) extractor.advance(); lastProgress = SystemClock.elapsedRealtime()
                        }
                    }
                    val id = c.dequeueOutputBuffer(info,10000)
                    if(id == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                        val decoded = c.outputFormat; val rr = decoded.getInteger(MediaFormat.KEY_SAMPLE_RATE); val cc = decoded.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                        val mm=speakerMask(cc,if(decoded.containsKey(MediaFormat.KEY_CHANNEL_MASK))decoded.getInteger(MediaFormat.KEY_CHANNEL_MASK) else 0)
                        check(!seen || (rr == rate && cc == channels && mm == mask)) { "PCM format changed" }
                        rate=rr; channels=cc; mask=mm; validate(); check(!decoded.containsKey(MediaFormat.KEY_PCM_ENCODING) || decoded.getInteger(MediaFormat.KEY_PCM_ENCODING)==AudioFormat.ENCODING_PCM_16BIT)
                        lastProgress=SystemClock.elapsedRealtime(); continue
                    }
                    if(id < 0) continue
                    try {
                        lastProgress=SystemClock.elapsedRealtime(); outputEnded=info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0
                        if(info.size == 0 || info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0) continue
                        if(mask==0){val decoded=c.outputFormat;rate=decoded.getInteger(MediaFormat.KEY_SAMPLE_RATE);channels=decoded.getInteger(MediaFormat.KEY_CHANNEL_COUNT);validate();mask=speakerMask(channels,if(decoded.containsKey(MediaFormat.KEY_CHANNEL_MASK))decoded.getInteger(MediaFormat.KEY_CHANNEL_MASK) else 0);check(!decoded.containsKey(MediaFormat.KEY_PCM_ENCODING) || decoded.getInteger(MediaFormat.KEY_PCM_ENCODING)==AudioFormat.ENCODING_PCM_16BIT)}
                        val stride=channels*2; check(info.size>0 && info.size%stride==0 && info.presentationTimeUs>=0)
                        val first=(info.presentationTimeUs*rate+500000)/1000000; val count=info.size/stride
                        // Fill timestamp gaps, discard overlapped priming samples. Keep sequential file writes.
                        if(first>frames){var gap=(first-frames)*stride;while(gap>0){val n=minOf(gap,zero.size.toLong()).toInt();out.write(zero,0,n);gap-=n};frames=first}
                        val skip=(frames-first).coerceIn(0,count.toLong()).toInt();val b=c.getOutputBuffer(id) ?: error("No PCM output")
                        b.position(info.offset+skip*stride);b.limit(info.offset+info.size);val page=ByteArray(minOf(65536,b.remaining()))
                        while(b.hasRemaining()){val n=minOf(page.size,b.remaining());b.get(page,0,n);out.write(page,0,n)}
                        frames+=count-skip;seen=true
                    } finally { c.releaseOutputBuffer(id,false) }
                }
                check(seen && frames>0) { "No PCM samples" };out.seek(0);out.write(header(rate,channels,frames,mask));out.fd.sync()
            }
            success=true
        } finally { try { if(started) codec?.stop() } finally { try { codec?.release() } finally { extractor.release(); if(!success) target.delete() } } }
    }
}
