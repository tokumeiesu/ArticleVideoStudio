// Package declaration inserted by the Android runner adapter.
import android.content.Context
import android.media.midi.MidiDevice
import android.media.midi.MidiManager
import android.media.midi.MidiOutputPort
import android.media.midi.MidiReceiver
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** AndroidDawMidi375: native MIDI device access only. Shared Flutter owns recording/SMF. */
@Suppress("DEPRECATION")
class AvsMidiInput(context: Context, messenger: BinaryMessenger) {
    private val manager = context.getSystemService(Context.MIDI_SERVICE) as? MidiManager
    private val channel = MethodChannel(messenger, "avs.daw.midi")
    private val handler = Handler(Looper.getMainLooper())
    private val gate = Any()
    private var serial = 0L
    private var active = false
    private var ready = false
    private var started = 0L
    private var requested = 0L
    private var failure: String? = null
    private var device: MidiDevice? = null
    private var port: MidiOutputPort? = null
    private var receiver: MidiReceiver? = null
    private val events = ArrayList<Map<String, Any>>()
    private var bytes = 0

    init {
        channel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "list" -> result.success(mapOf("devices" to listDevices()))
                    "start" -> { start(call.argument<String>("id") ?: error("MIDI device required")); result.success(emptyMap<String, Any>()) }
                    "poll" -> result.success(drain(false))
                    "stop" -> { try { result.success(drain(true)) } finally { close() } }
                    "cancel" -> { close(); result.success(emptyMap<String, Any>()) }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) { close(); result.error("MIDI", e.message ?: "MIDI input failed", null) }
        }
    }
    private fun listDevices(): List<Map<String, String>> {
        val m = manager ?: error("Android MIDI service unavailable")
        return m.devices.flatMap { d ->
            (0 until d.outputPortCount).map { n ->
                mapOf("id" to "${d.id}:$n", "name" to "${d.properties.getString("name") ?: "MIDI ${d.id}"} / ${n + 1}")
            }
        }
    }
    private fun start(id: String) {
        val m = manager ?: error("Android MIDI service unavailable")
        val a = id.split(':'); require(a.size == 2)
        val number = a[1].toInt(); val index = a[0].toInt()
        val info = m.devices.firstOrNull { it.id == index && number in 0 until it.outputPortCount } ?: error("MIDI device disconnected")
        val token = synchronized(gate) {
            check(!active) { "MIDI already open" }; serial += 1; active = true; ready = false
            failure = null; events.clear(); bytes = 0; requested = System.nanoTime(); serial
        }
        val read = object : MidiReceiver() {
            override fun onSend(msg: ByteArray, offset: Int, count: Int, timestamp: Long) {
                synchronized(gate) {
                    if (!active || serial != token || failure != null || !ready) return
                    if (offset < 0 || count < 0 || offset > msg.size - count || count > 65536 - bytes || events.size >= 4096) { failure = "MIDI input overflow"; return }
                    if (count == 0) return
                    val us = ((System.nanoTime() - started) / 1000).coerceIn(0L, 120000000L)
                    events.add(mapOf("us" to us, "bytes" to msg.copyOfRange(offset, offset + count)))
                    bytes += count
                }
            }
        }
        m.openDevice(info, { opened ->
            if (!synchronized(gate) { active && serial == token }) { opened?.close(); return@openDevice }
            if (opened == null) { synchronized(gate) { failure = "MIDI device unavailable" }; return@openDevice }
            device = opened
            try {
                val output = opened.openOutputPort(number) ?: error("MIDI output port unavailable")
                port = output; receiver = read
                synchronized(gate) { started = System.nanoTime(); ready = true }
                output.connect(read)
            } catch (e: Exception) { synchronized(gate) { failure = e.message ?: "MIDI connection failed"; ready = false } }
        }, handler)
    }
    private fun drain(finish: Boolean): Map<String, Any> = synchronized(gate) {
        check(active) { "MIDI not open" }
        failure?.let { error(it) }
        if (!ready && System.nanoTime() - requested > 5_000_000_000L) error("MIDI connection timeout")
        if (finish) check(ready) { "MIDI not ready" }
        val data = events.toList(); events.clear(); bytes = 0
        if (finish) active = false
        mapOf("ready" to ready, "us" to if (ready) ((System.nanoTime() - started) / 1000).coerceIn(0L, 120000000L) else 0L, "events" to data)
    }
    private fun close() {
        synchronized(gate) { active = false; ready = false; serial += 1; events.clear(); bytes = 0; failure = null }
        val p = port; val r = receiver; val d = device; port = null; receiver = null; device = null
        try { if (p != null && r != null) p.disconnect(r) } catch (_: Exception) {}
        try { p?.close() } catch (_: Exception) {}
        try { d?.close() } catch (_: Exception) {}
    }
    fun dispose() { channel.setMethodCallHandler(null); close() }
}
