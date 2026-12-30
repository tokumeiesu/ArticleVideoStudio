import android.app.Activity
import android.os.Build
import android.os.Process
import com.google.android.play.core.splitcompat.SplitCompat
import com.google.android.play.core.splitinstall.SplitInstallManagerFactory
import com.google.android.play.core.splitinstall.SplitInstallRequest
import com.google.android.play.core.splitinstall.SplitInstallSessionState
import com.google.android.play.core.splitinstall.SplitInstallStateUpdatedListener
import com.google.android.play.core.splitinstall.model.SplitInstallSessionStatus as Status
import dalvik.system.BaseDexClassLoader
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

// Staged in Play builds only; never retrieves executable code from a custom URL.
class AvsPlayDiffusion(private val activity: Activity, messenger: BinaryMessenger) {
    companion object {
        const val MODULE = "avs_diffusion"
        private const val CONFIRM = 7341
    }
    private val manager = SplitInstallManagerFactory.create(activity)
    private val channel = MethodChannel(messenger, "avs/play_diffusion")
    private var requesting = false
    private var failure: String? = null
    private var state: SplitInstallSessionState? = null
    private var confirmationSession: Int? = null
    private val listener = SplitInstallStateUpdatedListener { next ->
        if (MODULE in next.moduleNames()) state = next
    }

    init {
        manager.registerListener(listener)
        channel.setMethodCallHandler { call, result ->
            val backend = call.argument<String>("backend")
            if (backend != "cpu" && backend != "vulkan") {
                result.error("BACKEND", "Unsupported diffusion backend", null)
            } else if (!Process.is64Bit() || !Build.SUPPORTED_64_BIT_ABIS.contains("arm64-v8a") ||
                (backend == "vulkan" && Build.VERSION.SDK_INT < 29)) {
                result.error("ABI", "This diffusion backend is not supported by this device", null)
            } else when (call.method) {
                "status" -> snapshot(backend, result)
                "request" -> request(result)
                else -> result.notImplemented()
            }
        }
    }

    fun close() {
        channel.setMethodCallHandler(null)
        manager.unregisterListener(listener)
    }

    private fun request(result: MethodChannel.Result) {
        if (MODULE in manager.installedModules || requesting) {
            result.success(null)
            return
        }
        requesting = true
        failure = null
        manager.sessionStates.addOnSuccessListener { sessions ->
            val active = sessions.lastOrNull { MODULE in it.moduleNames() &&
                it.status() in listOf(Status.PENDING, Status.DOWNLOADING, Status.DOWNLOADED,
                    Status.INSTALLING, Status.REQUIRES_USER_CONFIRMATION, Status.CANCELING) }
            if (active != null) {
                requesting = false
                state = active
                result.success(null)
            } else {
                state = null
                confirmationSession = null
                manager.startInstall(SplitInstallRequest.newBuilder().addModule(MODULE).build())
                    .addOnSuccessListener {
                        requesting = false
                        result.success(null)
                    }
                    .addOnFailureListener {
                        requesting = false
                        failure = it.message ?: "Unable to request runtime from Play"
                        result.error("PLAY_INSTALL", failure, null)
                    }
            }
        }.addOnFailureListener {
            requesting = false
            result.error("PLAY_QUERY", it.message, null)
        }
    }

    private fun snapshot(backend: String, result: MethodChannel.Result) {
        if (MODULE in manager.installedModules || state?.status() == Status.INSTALLED) {
            try {
                check(SplitCompat.install(activity.applicationContext))
                SplitCompat.installActivity(activity)
                val library = if (backend == "cpu") "avs_diffusion_e11" else "avs_diffusion_vulkan291"
                val path = (activity.classLoader as? BaseDexClassLoader)?.findLibrary(library)
                check(path != null && path.startsWith("/"))
                result.success(mapOf("state" to "installed", "path" to path))
            } catch (e: Exception) {
                result.error("PLAY_LIBRARY", "Installed diffusion runtime is not available for this backend", null)
            }
            return
        }
        val current = state
        if (current?.status() == Status.REQUIRES_USER_CONFIRMATION &&
            confirmationSession != current.sessionId() && !activity.isFinishing) {
            confirmationSession = current.sessionId()
            try {
                if (!manager.startConfirmationDialogForResult(current, activity, CONFIRM)) {
                    failure = "Google Play download confirmation did not open"
                }
            } catch (e: Exception) {
                failure = "Google Play download confirmation did not open"
            }
        }
        val status = when {
            failure != null || current?.status() == Status.FAILED -> "failed"
            current?.status() == Status.CANCELED -> "canceled"
            current?.status() == Status.REQUIRES_USER_CONFIRMATION -> "confirmation"
            current?.status() == Status.DOWNLOADING -> "downloading"
            current?.status() == Status.INSTALLING || current?.status() == Status.DOWNLOADED -> "installing"
            else -> "pending"
        }
        result.success(mapOf("state" to status, "done" to (current?.bytesDownloaded() ?: 0L),
            "total" to (current?.totalBytesToDownload() ?: 0L),
            "error" to (failure ?: current?.errorCode()?.toString())))
    }
}
