// Package declaration inserted by build_adapter.py.
import android.Manifest
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioPlaybackCaptureConfiguration
import android.media.AudioRecord
import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.content.res.Configuration
import android.graphics.PixelFormat
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.ImageReader
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.IBinder
import android.os.Looper
import android.os.SystemClock
import android.util.DisplayMetrics
import android.view.WindowManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import kotlin.math.min
import kotlin.math.roundToInt

/** Only Android acquisition/consent. Flutter owns the shared source and timeline. */
@Suppress("DEPRECATION")
class AvsScreenCapture340(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "avs.capture.screen")
    private data class Request(val id: String, val audio: Boolean, var result: MethodChannel.Result?)
    private var pending: Request? = null
    private var owned: String? = null
    init {
        channel.setMethodCallHandler { call, result ->
            try {
                val id = call.argument<String>("id") ?: error("Capture ID required")
                require(id.matches(Regex("[0-9a-f]{32}")))
                when (call.method) {
                    "start" -> {
                        if (!AvsProjectionService340.busy()) owned = null
                        check(pending == null && owned == null && !AvsProjectionService340.busy()) { "Android supports one projection session" }
                        val audio = call.argument<Boolean>("audio") == true
                        require(!audio || Build.VERSION.SDK_INT >= 29) { "Playback audio requires Android 10+" }
                        val p = Request(id, audio, result); pending = p
                        try {
                            if (audio && activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED)
                                activity.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), AUDIO_REQUEST)
                            else requestProjection()
                        } catch (e: Exception) { pending = null; throw e }
                    }
                    "poll" -> {
                        val frame = AvsProjectionService340.take(id)
                        result.success(frame)
                    }
                    "pollAudio" -> result.success(AvsProjectionService340.takeAudio(id))
                    "stop" -> { stop(id); result.success(null) }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) { result.error("CAPTURE", e.message ?: "Screen capture failed", null) }
        }
    }
    private fun requestProjection() {
        val manager = activity.getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
        activity.startActivityForResult(manager.createScreenCaptureIntent(), REQUEST)
    }
    fun permissionResult(request: Int, grants: IntArray): Boolean {
        if (request != AUDIO_REQUEST) return false
        val p = pending ?: return true
        val result = p.result
        if (result == null) { pending = null; return true }
        if (grants.firstOrNull() != PackageManager.PERMISSION_GRANTED) {
            pending = null; result.error("DENIED", "Playback audio permission declined", null); return true
        }
        try { requestProjection() } catch (e: Exception) { pending = null; result.error("CAPTURE", e.message, null) }
        return true
    }
    fun activityResult(request: Int, code: Int, data: Intent?): Boolean {
        if (request != REQUEST) return false
        val p = pending ?: return true
        pending = null
        val result = p.result ?: return true // cancelled: never consume the returned grant
        if (code != Activity.RESULT_OK || data == null) { result.error("DENIED", "Screen sharing permission declined", null); return true }
        try {
            AvsProjectionService340.reserve(p.id)
            owned = p.id
            val intent = Intent(activity, AvsProjectionService340::class.java).putExtra("id", p.id).putExtra("grant", data).putExtra("code", code).putExtra("audio", p.audio)
            if (Build.VERSION.SDK_INT >= 26) activity.startForegroundService(intent) else activity.startService(intent)
            result.success(null)
        } catch (e: Exception) { stop(p.id); result.error("CAPTURE", e.message ?: "Cannot start projection", null) }
        return true
    }
    private fun stop(id: String) {
        pending?.takeIf { it.id == id }?.let { it.result?.error("CANCELLED", "Screen sharing cancelled", null); it.result = null }
        if (owned == id) { owned = null; if (AvsProjectionService340.clear(id)) activity.stopService(Intent(activity, AvsProjectionService340::class.java)) }
    }
    fun dispose() { pending?.let { stop(it.id) }; owned?.let { stop(it) }; channel.setMethodCallHandler(null) }
    companion object { const val REQUEST = 34021; const val AUDIO_REQUEST = 34121 }
}

@Suppress("DEPRECATION")
class AvsProjectionService340 : Service() {
    private val main = Handler(Looper.getMainLooper())
    private var owner: String? = null
    private var projection: MediaProjection? = null
    private var display: VirtualDisplay? = null
    @Volatile private var reader: ImageReader? = null
    private var worker: HandlerThread? = null
    private var callback: MediaProjection.Callback? = null
    private var lastNs = 0L // only image worker writes
    private var playback: AvsPlaybackCapture341? = null
    private var density = 160
    private var contentW = 0
    private var contentH = 0
    override fun onBind(intent: Intent?): IBinder? = null
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val id = intent?.getStringExtra("id")
        if (intent?.action == "avs.capture.STOP") {
            if (id != null && owner == id) finish(id)
            return START_NOT_STICKY
        }
        if (id == null || !matches(id)) { if (owner == null) stopSelf(startId); return START_NOT_STICKY }
        if (owner == id) return START_NOT_STICKY // a projection grant is single-use
        cleanup(); owner = id
        try {
            val channelId = "avs_projection340"
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= 26) manager.createNotificationChannel(NotificationChannel(channelId, "AVS screen sharing", NotificationManager.IMPORTANCE_LOW))
            val stop = PendingIntent.getService(this, 340, Intent(this, AvsProjectionService340::class.java).setAction("avs.capture.STOP").putExtra("id", id), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, channelId) else Notification.Builder(this)
            val notification = builder.setSmallIcon(android.R.drawable.ic_menu_camera).setContentTitle("AVS 画面キャプチャー").setContentText("画面共有中・停止ボタンで終了できます").setOngoing(true).addAction(android.R.drawable.ic_menu_close_clear_cancel, "停止", stop).build()
            if (Build.VERSION.SDK_INT >= 29) startForeground(340, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION) else startForeground(340, notification)
            val request = checkNotNull(intent)
            val grant = request.getParcelableExtra<Intent>("grant") ?: error("Missing permission grant")
            val p = (getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager).getMediaProjection(request.getIntExtra("code", Activity.RESULT_CANCELED), grant) ?: error("Projection unavailable")
            projection = p
            val cb = object : MediaProjection.Callback() {
                override fun onStop() { if (owner == id && projection === p) finish(id) }
                override fun onCapturedContentResize(width: Int, height: Int) { if (owner == id && projection === p) try { resize(id, width, height) } catch (_: Exception) { finish(id) } }
            }
            callback = cb; p.registerCallback(cb, main)
            val thread = HandlerThread("AVS projection frames"); thread.start(); worker = thread; lastNs = 0
            val metrics = metrics(); density = metrics.densityDpi.coerceAtLeast(1)
            val initial = makeReader(id, beginFrames(id), metrics.widthPixels, metrics.heightPixels)
            reader = initial
            display = p.createVirtualDisplay("AVS live source", initial.width, initial.height, density, DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR, initial.surface, null, main) ?: error("Virtual display unavailable")
            if (request.getBooleanExtra("audio", false) && Build.VERSION.SDK_INT >= 29) {
                setAudioState(id, "starting")
                try { playback = AvsPlaybackCapture341(p, id, applicationInfo.uid).also { it.start() } }
                catch (_: Exception) { setAudioState(id, "failed") }
            }
        } catch (_: Exception) { finish(id) }
        return START_NOT_STICKY
    }
    private fun metrics(): DisplayMetrics {
        val dm = DisplayMetrics(); (getSystemService(Context.WINDOW_SERVICE) as WindowManager).defaultDisplay.getRealMetrics(dm); return dm
    }
    private fun makeReader(id: String, generation: Long, width: Int, height: Int): ImageReader {
        require(width > 0 && height > 0)
        contentW = width; contentH = height
        val factor = min(W.toDouble()/width, H.toDouble()/height)
        val w = (width*factor).roundToInt().coerceIn(1,W); val h = (height*factor).roundToInt().coerceIn(1,H)
        val r = ImageReader.newInstance(w,h,PixelFormat.RGBA_8888,2)
        val handler = Handler(checkNotNull(worker).looper)
        r.setOnImageAvailableListener({ source ->
            try {
                source.acquireLatestImage()?.use { image ->
                    if (reader !== source || !matches(id)) return@use
                    val now = SystemClock.elapsedRealtimeNanos()
                    if (now-lastNs < 33_333_333L) return@use
                    lastNs = now
                    val plane = image.planes[0]; require(plane.pixelStride == 4)
                    val bytes = AvsCapturePixels340.rgba(plane.buffer,plane.rowStride,w,h,W,H)
                    publish(id, generation, bytes)
                }
            } catch (_: Exception) { if (reader === source) main.post { if (owner == id && reader === source) finish(id) } }
        },handler)
        return r
    }
    private fun resize(id: String, w: Int, h: Int) {
        val d = display ?: return
        if (w == contentW && h == contentH) return
        val old = reader; val new = makeReader(id,beginFrames(id),w,h)
        reader = new
        try { d.resize(new.width,new.height,density); d.surface = new.surface }
        finally { old?.close() }
    }
    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        // API 34+ supplies the selected app's true bounds via projection callback.
        if (Build.VERSION.SDK_INT < 34) owner?.let { id -> try { val m=metrics(); resize(id,m.widthPixels,m.heightPixels) } catch (_: Exception) { finish(id) } }
    }
    private fun finish(id: String) { clear(id); cleanup(); stopForeground(true); stopSelf() }
    private fun cleanup() {
        owner = null
        playback?.close(); playback = null
        val r = reader; reader = null
        try { display?.release() } catch (_: Exception) {}; display = null
        try { r?.close() } catch (_: Exception) {}
        val p = projection; projection = null
        try { callback?.let { p?.unregisterCallback(it) }; p?.stop() } catch (_: Exception) {}; callback = null
        worker?.quitSafely(); worker = null
    }
    override fun onDestroy() { owner?.let { clear(it) }; cleanup(); stopForeground(true); super.onDestroy() }
    companion object {
        const val W = 768; const val H = 432
        private var active: String? = null
        private val video = AvsCaptureFrames760()
        private val pcm = AvsCapturePcmQueue341()
        private var audioState = "off"
        @Synchronized fun setAudioState(id: String, state: String) { if (active == id) { audioState = state; if(state == "failed") pcm.clear() } }
        @Synchronized fun publishAudio(id: String, bytes: ByteArray) { if (active == id && audioState != "failed") { pcm.push(bytes); audioState = "receiving" } }
        @Synchronized fun takeAudio(id: String): Map<String, Any> { check(active == id) { "Projection stopped" }; return mapOf("state" to audioState, "blocks" to pcm.drain()) }
        @Synchronized fun busy() = active != null
        @Synchronized fun reserve(id: String) { check(active == null); active = id; video.begin(); pcm.clear(); audioState = "off" }
        @Synchronized fun matches(id: String) = active == id
        @Synchronized fun clear(id: String): Boolean { if (active != id) return false; active = null; video.begin(); pcm.clear(); audioState = "off"; return true }
        @Synchronized fun beginFrames(id: String): Long { check(active == id) { "Projection stopped" }; return video.begin() }
        @Synchronized fun publish(id: String, generation: Long, bytes: ByteArray) { if (active == id) video.publish(generation, bytes) }
        // Reuse a static frame only within its own capture surface generation.
        @Synchronized fun take(id: String): ByteArray? { check(active == id) { "Projection stopped" }; return video.take() }
    }
}

/** Android 10+ playback capture. Not microphone input; excludes AVS's own output. */
@android.annotation.TargetApi(29)
private class AvsPlaybackCapture341(private val projection: MediaProjection, private val id: String, private val ownUid: Int) {
    @Volatile private var running = false
    @Volatile private var record: AudioRecord? = null
    private var thread: Thread? = null
    fun start() {
        val config = AudioPlaybackCaptureConfiguration.Builder(projection)
            .addMatchingUsage(AudioAttributes.USAGE_MEDIA).addMatchingUsage(AudioAttributes.USAGE_GAME)
            .addMatchingUsage(AudioAttributes.USAGE_UNKNOWN).excludeUid(ownUid).build()
        val format = AudioFormat.Builder().setSampleRate(48000).setChannelMask(AudioFormat.CHANNEL_IN_STEREO).setEncoding(AudioFormat.ENCODING_PCM_16BIT).build()
        val min = AudioRecord.getMinBufferSize(48000, AudioFormat.CHANNEL_IN_STEREO, AudioFormat.ENCODING_PCM_16BIT)
        check(min > 0)
        val a = AudioRecord.Builder().setAudioFormat(format).setBufferSizeInBytes(maxOf(min, 7680)).setAudioPlaybackCaptureConfig(config).build()
        try { check(a.state == AudioRecord.STATE_INITIALIZED); a.startRecording(); check(a.recordingState == AudioRecord.RECORDSTATE_RECORDING) }
        catch (e: Exception) { a.release(); throw e }
        record = a; running = true
        thread = Thread({
            val samples = ShortArray(1920); var used = 0
            try {
                while (running && AvsProjectionService340.matches(id)) {
                    val n = a.read(samples, used, samples.size-used, AudioRecord.READ_BLOCKING)
                    if (n <= 0) error("Playback audio read failed: $n")
                    used += n
                    if (used == samples.size) { if (running) AvsProjectionService340.publishAudio(id, AvsCapturePcmQueue341.encode(samples, used)); used = 0 }
                }
            } catch (_: Exception) { if (running) AvsProjectionService340.setAudioState(id, "failed") }
            finally { running = false; try { a.stop() } catch (_: Exception) {}; a.release(); record = null }
        }, "AVS playback PCM").also { it.start() }
    }
    fun close() { running = false; try { record?.stop() } catch (_: Exception) {}; thread = null }
}
