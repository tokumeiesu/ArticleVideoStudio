import kotlin.random.Random
fun main() {
    val rng = Random(341); val q = AvsCapturePcmQueue341()
    repeat(10000) {
        val count = rng.nextInt(1,961)*2
        val samples = ShortArray(count) { rng.nextInt(-32768,32768).toShort() }
        val bytes = AvsCapturePcmQueue341.encode(samples,count)
        for (i in samples.indices) check(((bytes[i*2].toInt() and 255) or (bytes[i*2+1].toInt() shl 8)).toShort() == samples[i])
        q.push(bytes); bytes.fill(0)
        if (it % 19 == 0) { val blocks=q.drain(); check(blocks.size <= 6); check(blocks.all { it.size % 4 == 0 }); check(q.drain().isEmpty()) }
    }
    q.clear(); repeat(8){q.push(byteArrayOf(it.toByte(),0,0,0))}; check(q.drain().map{it[0].toInt()}==(2..7).toList())
    println("[PASS] Kotlin PCM16 conversion and bounded queue: 10000 cases")
}
