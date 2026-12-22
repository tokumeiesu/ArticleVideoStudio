/** One owner thread: create, infer, fallback and release on that thread.
 * GPU is a preferred delegate, not a claim that every op runs on GPU. */
internal class AvsNijiDelegate706<T : Any>(private val create: (Boolean) -> T, private val release: (T) -> Unit) {
    private var engine: T? = null
    private var gpu = false
    private var fallback = false
    val backend: String get() = if (engine == null) "" else if (gpu) "GPU" else if (fallback) "CPU fallback" else "CPU"
    fun start() {
        check(engine == null)
        try { engine = create(true); gpu = true }
        catch (_: RuntimeException) { startCpu() }
        catch (_: LinkageError) { startCpu() }
    }
    private fun startCpu() { gpu = false; fallback = true; engine = create(false) }
    fun <R> infer(operation: (T) -> R): R {
        val active = checkNotNull(engine)
        try { return operation(active) }
        catch (e: RuntimeException) { if (!gpu) throw e }
        catch (e: LinkageError) { if (!gpu) throw e }
        engine = null; gpu = false
        release(active) // do not open a second engine unless the first was released
        startCpu()
        return operation(checkNotNull(engine)) // CPU failure propagates; no retry loop
    }
    fun close() { val active = engine; engine = null; gpu = false; fallback = false; if (active != null) release(active) }
}
