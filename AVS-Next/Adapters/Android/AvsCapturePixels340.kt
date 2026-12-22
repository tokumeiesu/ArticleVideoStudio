// Pure Kotlin pixel packing, shared with the host regression test.
import java.nio.ByteBuffer
object AvsCapturePixels340 {
    fun rgba(buffer: ByteBuffer, stride: Int, w: Int, h: Int, outW: Int, outH: Int): ByteArray {
        require(w in 1..outW && h in 1..outH && stride >= w*4)
        val source = buffer.duplicate(); val start = source.position()
        require((h-1L)*stride + w*4L <= source.remaining())
        val bytes = ByteArray(outW*outH*4)
        for (i in 3 until bytes.size step 4) bytes[i] = -1
        val x = (outW-w)/2; val y = (outH-h)/2
        for (row in 0 until h) {
            source.position(start + row*stride)
            source.get(bytes, ((y+row)*outW+x)*4, w*4)
        }
        return bytes
    }
}


// Accessed while holding the projection companion monitor. A pixel copy may
// finish after resize, stop or restart: it retains the generation of its reader.
internal class AvsCaptureFrames760 {
    private var generation = 0L
    private var latest: ByteArray? = null
    fun begin(): Long { latest = null; return ++generation }
    fun publish(token: Long, rgba: ByteArray) { if (token == generation) latest = rgba }
    fun take(): ByteArray? = latest
}
