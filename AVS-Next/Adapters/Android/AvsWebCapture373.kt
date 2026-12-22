// UI-thread-owned WebView; opt-in media PCM via bounded evaluateJavascript replies, no JS bridge.
import android.app.Activity
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.net.Uri
import android.net.http.SslError
import android.view.View
import android.webkit.*
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import androidx.webkit.WebViewCompat
import androidx.webkit.WebViewFeature

class AvsWebCapture373(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "avs.capture.web373")
    private var current: Session? = null
    private class Session(val id: String, val view: WebView, val transparent: Boolean, val audioScript: String?) {
        var generation = 0L
        var audioInstalled = false
        var audioBusy = false
        var audioInvalidated = false
        var ready = false
        var failed = false
        val bitmap = Bitmap.createBitmap(768, 432, Bitmap.Config.ARGB_8888)
    }
    private fun allowed(uri: Uri): Boolean = uri.scheme in listOf("http", "https") &&
        !uri.host.isNullOrEmpty() && uri.userInfo.isNullOrEmpty()
    init {
        channel.setMethodCallHandler { call, result ->
            try {
                val id = call.argument<String>("id") ?: error("Web source ID required")
                require(id.matches(Regex("[0-9a-f]{32}")))
                when (call.method) {
                    "start" -> {
                        val address = call.argument<String>("url") ?: error("URL required")
                        require(address.length <= 8192 && allowed(Uri.parse(address)))
                        val audio = call.argument<Boolean>("audio") == true
                        val script = if (audio) call.argument<String>("audioScript")?.also { require(it.length in 1..16384) } ?: error("Audio script missing") else null
                        start(id, address, call.argument<Boolean>("transparent") == true, script)
                        result.success(null)
                    }
                    "frame" -> result.success(frame(id))
                    "audio" -> audio(id, result)
                    "stop" -> { if (current?.id == id) close(); result.success(null) }
                    else -> result.notImplemented()
                }
            } catch (_: Exception) { result.error("WEB373", "Web source unavailable", null) }
        }
    }
    @Suppress("SetJavaScriptEnabled")
    private fun start(id: String, address: String, transparent: Boolean, audioScript: String?) {
        check(current == null) { "One mobile web source at a time" }
        val view = WebView(activity)
        val s = try { Session(id, view, transparent, audioScript) } catch (e: Exception) { view.destroy(); throw e }
        current = s
        try {
            view.setBackgroundColor(if (transparent) Color.TRANSPARENT else Color.BLACK)
            view.setLayerType(View.LAYER_TYPE_SOFTWARE, null)
            view.isFocusable = false
            view.settings.apply {
                javaScriptEnabled = true
                domStorageEnabled = true
                allowFileAccess = false
                allowContentAccess = false
                mixedContentMode = WebSettings.MIXED_CONTENT_NEVER_ALLOW
                mediaPlaybackRequiresUserGesture = true
                javaScriptCanOpenWindowsAutomatically = false
                setSupportMultipleWindows(false)
                setGeolocationEnabled(false)
                cacheMode = WebSettings.LOAD_NO_CACHE
            }
            if (audioScript != null) {
                check(WebViewFeature.isFeatureSupported(WebViewFeature.MUTE_AUDIO)) { "WebView mute unavailable" }
                WebViewCompat.setAudioMuted(view, true)
                check(WebViewCompat.isAudioMuted(view))
                view.settings.mediaPlaybackRequiresUserGesture = false
            }
            CookieManager.getInstance().setAcceptThirdPartyCookies(view, false)
            view.webChromeClient = object : WebChromeClient() {
                override fun onPermissionRequest(request: PermissionRequest) { request.deny() }
                override fun onGeolocationPermissionsShowPrompt(origin: String, callback: GeolocationPermissions.Callback) { callback.invoke(origin, false, false) }
                override fun onJsAlert(v: WebView, url: String, message: String, result: JsResult): Boolean { result.cancel(); return true }
                override fun onJsConfirm(v: WebView, url: String, message: String, result: JsResult): Boolean { result.cancel(); return true }
                override fun onJsPrompt(v: WebView, url: String, message: String, defaultValue: String?, result: JsPromptResult): Boolean { result.cancel(); return true }
            }
            view.webViewClient = object : WebViewClient() {
                override fun shouldOverrideUrlLoading(v: WebView, request: WebResourceRequest): Boolean = !allowed(request.url)
                override fun onPageStarted(v: WebView, url: String, favicon: Bitmap?) { s.ready = false; s.generation++; if (s.audioInstalled || s.audioBusy) s.audioInvalidated = true; if (!allowed(Uri.parse(url))) { s.failed = true; v.stopLoading() } }
                override fun onPageFinished(v: WebView, url: String) { if (!s.failed && allowed(Uri.parse(url)) && v.url == url) s.ready = true }
                override fun onReceivedError(v: WebView, request: WebResourceRequest, error: WebResourceError) { if (request.isForMainFrame) s.failed = true }
                override fun onReceivedHttpError(v: WebView, request: WebResourceRequest, errorResponse: WebResourceResponse) { if (request.isForMainFrame) s.failed = true }
                override fun onReceivedSslError(v: WebView, handler: SslErrorHandler, error: SslError) { handler.cancel(); s.failed = true }
                override fun onReceivedHttpAuthRequest(v: WebView, handler: HttpAuthHandler, host: String, realm: String) { handler.cancel(); s.failed = true }
                override fun onRenderProcessGone(v: WebView, detail: RenderProcessGoneDetail): Boolean { if (current === s) close(rendererGone = true); return true }
            }
            view.setDownloadListener { _, _, _, _, _ -> s.failed = true }
            view.measure(View.MeasureSpec.makeMeasureSpec(768, View.MeasureSpec.EXACTLY), View.MeasureSpec.makeMeasureSpec(432, View.MeasureSpec.EXACTLY))
            view.layout(0, 0, 768, 432)
            view.loadUrl(address)
        } catch (e: Exception) { close(); throw e }
    }
    // The page is untrusted: no JavaScript-to-native bridge, only bounded replies.
    private fun audio(id: String, result: MethodChannel.Result) {
        val s = current ?: error("Web source stopped")
        check(s.id == id && !s.failed && !s.audioInvalidated && s.audioScript != null && !s.audioBusy)
        val empty = "{\"blocks\":[],\"dropped\":0,\"active\":0}"
        if (!s.ready) { result.success(empty); return }
        val generation = s.generation
        val installing = !s.audioInstalled
        s.audioBusy = true
        try {
            s.view.evaluateJavascript(if (installing) s.audioScript else "globalThis.__avsAudio374?.poll() ?? null") { value ->
                s.audioBusy = false
                if (current !== s || s.failed || s.audioInvalidated || generation != s.generation) {
                    result.error("WEB375", "Web audio ended", null)
                } else if (installing) {
                    if (value == "true") { s.audioInstalled = true; result.success(empty) }
                    else { s.audioInvalidated = true; result.error("WEB375", "Web audio unsupported", null) }
                } else if (value == null || value.length !in 2..32768 || value == "null") {
                    s.audioInvalidated = true; result.error("WEB375", "Web audio reply invalid", null)
                } else result.success(value)
            }
        } catch (e: Exception) { s.audioBusy = false; s.audioInvalidated = true; throw e }
    }
    private fun frame(id: String): ByteArray? {
        val s = current ?: error("Web source stopped")
        check(s.id == id && !s.failed && !activity.isFinishing && !activity.isDestroyed)
        if (!s.ready) return null
        s.bitmap.eraseColor(if (s.transparent) Color.TRANSPARENT else Color.BLACK)
        s.view.draw(Canvas(s.bitmap))
        val output = ByteArrayOutputStream()
        check(s.bitmap.compress(Bitmap.CompressFormat.PNG, 100, output))
        check(output.size() in 1..(4*1024*1024))
        return output.toByteArray()
    }
    private fun close(rendererGone: Boolean = false) {
        val s = current ?: return
        current = null
        try { if (!rendererGone) s.view.stopLoading() } finally { try { s.view.destroy() } finally { s.bitmap.recycle() } }
    }
    fun dispose() { channel.setMethodCallHandler(null); close() }
}
