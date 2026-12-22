import java.nio.ByteBuffer
private fun pixels(red: Int): ByteArray =
    AvsCapturePixels340.rgba(ByteBuffer.wrap(byteArrayOf(red.toByte(), 0, 0, -1)),4,1,1,1,1)
fun main() {
    val frames = AvsCaptureFrames760()
    val portrait = frames.begin()
    val before = pixels(17)
    frames.publish(portrait, before)
    check(frames.take()!!.contentEquals(before))
    val landscape = frames.begin()
    check(frames.take() == null)
    frames.publish(portrait, pixels(44))
    check(frames.take() == null)
    val after = pixels(99)
    frames.publish(landscape, after)
    frames.publish(portrait, pixels(18))
    check(frames.take()!!.contentEquals(after))
    val stopped = frames.begin()
    val next = frames.begin()
    frames.publish(landscape, after)
    frames.publish(stopped, after)
    check(frames.take() == null)
    val fresh = pixels(88)
    frames.publish(next, fresh)
    check(frames.take()!!.contentEquals(fresh))
    println("PASS native pixel processing and old-reader exclusion before/after resize, stop/restart")
}

