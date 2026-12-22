// Package declaration inserted by build_adapter.py.
/** Bounded 48 kHz stereo PCM16 little-endian transport (6 x 20 ms). */
class AvsCapturePcmQueue341 {
    private val blocks = java.util.ArrayDeque<ByteArray>()
    @Synchronized fun push(bytes: ByteArray) {
        require(bytes.isNotEmpty() && bytes.size <= 3840 && bytes.size % 4 == 0)
        if (blocks.size == 6) blocks.removeFirst()
        blocks.addLast(bytes.copyOf())
    }
    @Synchronized fun drain(): List<ByteArray> = ArrayList(blocks).also { blocks.clear() }
    @Synchronized fun clear() = blocks.clear()
    companion object {
        fun encode(samples: ShortArray, count: Int): ByteArray {
            require(count in 0..samples.size && count % 2 == 0)
            return ByteArray(count * 2).also { out ->
                for (i in 0 until count) { val v = samples[i].toInt(); out[i*2] = v.toByte(); out[i*2+1] = (v shr 8).toByte() }
            }
        }
    }
}
