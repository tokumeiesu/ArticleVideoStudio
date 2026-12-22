
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File

/// The OS grants access only to the document location the user just selected.
class AvsExportDocuments946(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "avs.export.documents946")
    private val request = 9460
    private val valid = mapOf("mp4" to "video/mp4", "avi" to "video/x-msvideo", "srt" to "application/x-subrip", "vtt" to "text/vtt", "txt" to "text/plain")
    private var pending: Pair<File, MethodChannel.Result>? = null
    private var copying = false
    init {
        channel.setMethodCallHandler { call, result ->
            if(call.method!="save") { result.notImplemented(); return@setMethodCallHandler }
            if(pending!=null||copying) { result.error("BUSY", "A save dialog is already open", null); return@setMethodCallHandler }
            try {
                val root=File(activity.getDir("flutter",Context.MODE_PRIVATE),"AVSNext/exports").canonicalFile
                val path=call.argument<String>("path") ?: error("Missing export file")
                val src=File(path).canonicalFile
                val mime=valid[src.extension.lowercase()] ?: error("Invalid export file type")
                require(src.path.startsWith(root.path+File.separator)&&src.isFile&&src.length()>0) { "Not an AVS export file" }
                require(!src.name.startsWith(".")&&call.argument<String>("mime")==mime)
                val intent=Intent(Intent.ACTION_CREATE_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType(mime)
                    .putExtra(Intent.EXTRA_TITLE,src.name)
                pending=Pair(src,result)
                activity.startActivityForResult(intent,request)
            } catch(e:Exception){ pending=null;result.error("EXPORT_OPEN",e.message,null) }
        }
    }
    fun activityResult(code:Int, resultCode:Int, data:Intent?): Boolean {
        if(code!=request)return false
        val job=pending ?: return true
        pending=null
        val destination:Uri?=data?.data
        if(resultCode!=Activity.RESULT_OK||destination==null){job.second.success(false);return true}
        if(destination.scheme!="content"){job.second.error("EXPORT_URI","Unsupported document provider",null);return true}
        copying=true
        Thread {
            var failure:String?=null
            try {
                val expected=job.first.length()
                val copied=activity.contentResolver.openOutputStream(destination,"w")?.use { out ->
                    job.first.inputStream().use { input -> input.copyTo(out,128*1024) }
                } ?: error("Unable to open export destination")
                require(expected>0&&copied==expected) { "Incomplete export copy" }
            } catch(e:Exception) { failure=e.message ?: "Export copy failed" }
            activity.runOnUiThread {
                copying=false
                if(failure==null)job.second.success(true) else job.second.error("EXPORT_COPY",failure,null)
            }
        }.start()
        return true
    }
    fun detach() {
        channel.setMethodCallHandler(null)
        pending?.second?.success(false)
        pending=null
    }
}
