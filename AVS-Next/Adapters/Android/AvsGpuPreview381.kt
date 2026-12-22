import android.os.Build
import android.os.Handler
import android.os.Looper
import android.view.Surface
import androidx.annotation.Keep
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.view.TextureRegistry
import java.util.concurrent.Executors

@Keep internal object AvsGpuPreviewNative381 {
    val available: Boolean = try { System.loadLibrary("avs_gpu_preview381"); true } catch (_: LinkageError) { false }
    external fun open(request: ByteArray): Long
    external fun draw(owner: Long, surface: Surface, width: Int, height: Int): Boolean
    external fun drawEncoder(owner: Long, surface: Surface, width: Int, height: Int, pts: Long): Boolean
    external fun close(owner: Long)
}
internal class AvsGpuPreview381(engine: FlutterEngine) {
    private val renderer=engine.renderer
    private val channel=MethodChannel(engine.dartExecutor.binaryMessenger,"avs.gpu.preview381")
    private val main=Handler(Looper.getMainLooper())
    private val worker=Executors.newSingleThreadExecutor()
    private class Entry(val producer: TextureRegistry.SurfaceProducer) {
        var pending=0L;var width=0;var height=0;var busy=false;var closed=false
    }
    private val entries=mutableMapOf<Long,Entry>()
    private var disposed=false
    init { channel.setMethodCallHandler { call,result ->
        if(call.method=="create") {
            if(disposed||Build.VERSION.SDK_INT<26||!AvsGpuPreviewNative381.available||entries.size>=4) { result.error("unsupported","Native GPU texture unavailable",null);return@setMethodCallHandler }
            try { val p=renderer.createSurfaceProducer();entries[p.id()]=Entry(p);result.success(p.id()) } catch(e:Exception){result.error("surface",e.message,null)}
            return@setMethodCallHandler
        }
        val id=call.argument<Number>("id")?.toLong();val entry=id?.let { entries[it] }
        if(id==null||entry==null){if(call.method=="close")result.success(true) else result.error("closed","Preview closed",null);return@setMethodCallHandler}
        when(call.method){
            "close"->{entries.remove(id);closeEntry(entry);result.success(true)}
            "discard"->{val owner=entry.pending;entry.pending=0;if(owner!=0L)worker.execute{AvsGpuPreviewNative381.close(owner)};result.success(true)}
            "stage"->{
                val request=call.argument<String>("request")?.toByteArray(Charsets.UTF_8);val w=call.argument<Int>("width")?:0;val h=call.argument<Int>("height")?:0
                if(entry.busy||entry.pending!=0L||request==null||request.size>2*1024*1024||w !in 1..4096||h !in 1..4096||w.toLong()*h>4194304){result.success(false);return@setMethodCallHandler}
                entry.busy=true;entry.width=w;entry.height=h
                worker.execute {
                    val owner=try{AvsGpuPreviewNative381.open(request)}catch(_:Throwable){0L}
                    main.post {entry.busy=false;if(entry.closed){if(owner!=0L)AvsGpuPreviewNative381.close(owner);entry.producer.release();result.success(false)}else{entry.pending=owner;result.success(owner!=0L)}}
                }
            }
            "commit"->{
                val owner=entry.pending;if(owner==0L||entry.busy){result.success(false);return@setMethodCallHandler}
                entry.pending=0;val w=entry.width;val h=entry.height
                val surface=try{entry.producer.setSize(w,h);entry.producer.surface}catch(_:Exception){null}
                if(surface==null||!surface.isValid){worker.execute{AvsGpuPreviewNative381.close(owner)};result.success(false);return@setMethodCallHandler}
                entry.busy=true
                worker.execute {
                    val ok=try{AvsGpuPreviewNative381.draw(owner,surface,w,h)}catch(_:Throwable){false}finally{AvsGpuPreviewNative381.close(owner)}
                    main.post {entry.busy=false;if(entry.closed)entry.producer.release();result.success(ok&&!entry.closed)}
                }
            }
            else->result.notImplemented()
        }
    } }
    private fun closeEntry(entry:Entry){
        entry.closed=true;val owner=entry.pending;entry.pending=0
        if(owner!=0L)worker.execute{AvsGpuPreviewNative381.close(owner)}
        if(!entry.busy)entry.producer.release()
    }
    fun dispose(){if(disposed)return;disposed=true;channel.setMethodCallHandler(null);entries.values.forEach{closeEntry(it)};entries.clear();worker.shutdown()}
}
