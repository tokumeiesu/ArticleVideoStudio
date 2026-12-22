import java.nio.ByteBuffer
import kotlin.random.Random
fun main() {
    val rng=Random(340)
    repeat(10000) {
        val outW=rng.nextInt(1,65);val outH=rng.nextInt(1,65)
        val w=rng.nextInt(1,outW+1);val h=rng.nextInt(1,outH+1)
        val stride=w*4+rng.nextInt(0,12);val start=rng.nextInt(0,8)
        val raw=ByteArray(start+(h-1)*stride+w*4);rng.nextBytes(raw)
        val buf=ByteBuffer.wrap(raw);buf.position(start)
        val packed=AvsCapturePixels340.rgba(buf,stride,w,h,outW,outH)
        check(buf.position()==start)
        val x=(outW-w)/2;val y=(outH-h)/2
        for (row in 0 until outH) for (col in 0 until outW) for (c in 0..3) {
            val expected=if (row in y until y+h && col in x until x+w) raw[start+(row-y)*stride+(col-x)*4+c] else if(c==3) (-1).toByte() else 0.toByte()
            check(packed[(row*outW+col)*4+c]==expected)
        }
    }
    check(runCatching { AvsCapturePixels340.rgba(ByteBuffer.allocate(7),4,1,2,1,2) }.isFailure)
    check(runCatching { AvsCapturePixels340.rgba(ByteBuffer.allocate(8),3,1,2,1,2) }.isFailure)
    println("[PASS] Actual Kotlin pixel packing: 10,000 cases + truncated/stride rejection")
}
