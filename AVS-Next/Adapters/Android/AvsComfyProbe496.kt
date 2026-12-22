import android.app.Service
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.Message
import android.os.Messenger
import android.os.Process
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

// Same app UID, separate disposable process. NOT a security sandbox.
class AvsComfyProbeService496 : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private var used = false
    private var separate = false
    private var sessionMode = false
    private val startupTimeout = Runnable { exit() }
    private external fun runNative(home: ByteArray, source: ByteArray, request: ByteArray): ByteArray?
    private fun exit() { if (separate) Process.killProcess(Process.myPid()) }
    private val endpoint = Messenger(Handler(Looper.getMainLooper()) { msg ->
        if (msg.what == 3 && separate) { exit(); return@Handler true }
        if (msg.what == 4 && separate && sessionMode) { handler.removeCallbacks(startupTimeout); return@Handler true }
        if (msg.what != 1 || used) return@Handler true
        val parent = msg.data.getInt("parent")
        if (parent <= 0 || parent == Process.myPid()) return@Handler true
        separate = true; used = true
        val reply = msg.replyTo ?: run { exit(); return@Handler true }
        val source = msg.data.getByteArray("source")
        val request = msg.data.getByteArray("request")
        sessionMode = msg.data.getBoolean("persistent")
        handler.postDelayed(startupTimeout, 120_000L)
        Thread {
            val result = try {
                require(source != null && source.size in 1..200000 && request != null && request.size in 1..150000)
                System.loadLibrary("avs_comfy_probe496")
                val home = AvsPythonAssets263.prepare(filesDir) { name -> assets.open(name) }
                val value = runNative(home.absolutePath.toByteArray(Charsets.UTF_8), source, request)
                require(value != null && value.size in 1..150000) { "CPython probe failed or oversized response" }
                Bundle().apply { putByteArray("result", value) }
            } catch (e: Throwable) { Bundle().apply { putString("error", (e.message ?: e.javaClass.simpleName).take(1000)) } }
            handler.post {
                try { reply.send(Message.obtain(null, 2).apply { data = result }) }
                catch (_: Exception) { }
                finally { handler.postDelayed({ exit() }, 3000L) }
            }
        }.start()
        true
    })
    override fun onBind(intent: Intent?): IBinder = endpoint.binder
    override fun onUnbind(intent: Intent?): Boolean { exit(); return false }
    override fun onDestroy() { super.onDestroy(); exit() }
}

class AvsComfyProbe496(private val context: Context, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "avs.comfy.probe496")
    private val handler = Handler(Looper.getMainLooper())
    private var active: MethodChannel.Result? = null
    private var connection: ServiceConnection? = null
    private var remote: Messenger? = null
    private var persistent = false
    private var stopping = false
    private val timeout = Runnable { finish(null, "ネイティブ検査がタイムアウトしました") }
    private fun finish(data: ByteArray?, error: String?) {
        val result = active ?: return
        active = null; remote = null; persistent = false; stopping = false; handler.removeCallbacks(timeout)
        val c = connection; connection = null
        if (c != null) try { context.unbindService(c) } catch (_: IllegalArgumentException) { }
        if (data != null) result.success(data) else result.error("COMFY_PROBE", error ?: "検査プロセス終了", null)
    }
    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method == "sessionReady") {
                val endpoint = remote
                if (active == null || !persistent || stopping || endpoint == null) { result.error("SESSION", "セッション未接続", null); return@setMethodCallHandler }
                try {
                    endpoint.send(Message.obtain(null, 4)); handler.removeCallbacks(timeout); result.success(null)
                } catch (e: Exception) { result.error("SESSION", e.message, null); finish(null, e.message) }
                return@setMethodCallHandler
            }
            if (call.method == "stopSession") {
                if (active != null && persistent && !stopping) {
                    stopping = true
                    val endpoint = remote
                    if (endpoint == null) finish(null, "セッション停止")
                    else try {
                        endpoint.send(Message.obtain(null, 3))
                        handler.removeCallbacks(timeout); handler.postDelayed(timeout, 5000L)
                    } catch (_: Exception) { finish(null, "セッション停止") }
                }
                result.success(null); return@setMethodCallHandler
            }
            if (call.method != "run" && call.method != "runSession") { result.notImplemented(); return@setMethodCallHandler }
            if (active != null) { result.error("BUSY", "検査中", null); return@setMethodCallHandler }
            val source = call.argument<ByteArray>("source"); val request = call.argument<ByteArray>("request")
            if (source == null || source.size !in 1..200000 || request == null || request.size !in 1..150000) { result.error("INPUT", "検査データ不正", null); return@setMethodCallHandler }
            active = result; persistent = call.method == "runSession"
            val reply = Messenger(Handler(Looper.getMainLooper()) { msg ->
                if (msg.what == 2 && active === result) finish(msg.data.getByteArray("result"), msg.data.getString("error"))
                true
            })
            val c = object : ServiceConnection {
                override fun onServiceConnected(name: ComponentName, binder: IBinder) {
                    if (connection !== this || active !== result) return
                    try { remote = Messenger(binder); remote!!.send(Message.obtain(null, 1).apply {
                        replyTo = reply; data = Bundle().apply { putInt("parent", Process.myPid()); putBoolean("persistent", persistent); putByteArray("source", source); putByteArray("request", request) }
                    }) } catch (e: Exception) { finish(null, e.message) }
                }
                override fun onServiceDisconnected(name: ComponentName) { if (connection === this) finish(null, "検査プロセスが異常終了しました") }
                override fun onBindingDied(name: ComponentName) { if (connection === this) finish(null, "検査プロセス接続が終了しました") }
                override fun onNullBinding(name: ComponentName) { if (connection === this) finish(null, "検査プロセス接続失敗") }
            }
            connection = c
            try {
                if (!context.bindService(Intent(context, AvsComfyProbeService496::class.java), c, Context.BIND_AUTO_CREATE)) finish(null, "検査プロセス起動失敗")
                else handler.postDelayed(timeout, 125_000L)
            } catch (e: Exception) { finish(null, e.message) }
        }
    }
    fun dispose() { channel.setMethodCallHandler(null); finish(null, "検査を終了しました") }
}
