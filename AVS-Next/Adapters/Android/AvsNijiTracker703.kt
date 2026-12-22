import android.Manifest
import android.annotation.SuppressLint
import android.content.pm.PackageManager
import android.graphics.*
import android.hardware.camera2.*
import android.media.Image
import android.media.ImageReader
import android.os.*
import android.view.Surface
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import com.google.mediapipe.framework.image.BitmapImageBuilder
import com.google.mediapipe.tasks.core.BaseOptions
import com.google.mediapipe.tasks.core.Delegate
import com.google.mediapipe.tasks.vision.core.RunningMode
import com.google.mediapipe.tasks.vision.facelandmarker.FaceLandmarker
import java.nio.ByteBuffer
import java.security.MessageDigest
import java.util.concurrent.atomic.AtomicReference
import kotlin.math.*

/** Camera2 + packaged MediaPipe Tasks, one owner, no network or disk frames. */
internal class AvsNijiTracker703(private val activity:FlutterActivity,messenger:BinaryMessenger) {
    companion object { const val PERMISSION=7031;const val MODEL="avs_niji703/face_landmarker.task";const val SHA="64184e229b263107bc2b804c6625db1341ff2bb731874b0bcc2fe6544e0bc9ff" }
    private val channel=MethodChannel(messenger,"avs.niji.mobile703")
    private val main=Handler(Looper.getMainLooper())
    private val manager=activity.getSystemService(android.content.Context.CAMERA_SERVICE) as CameraManager
    private data class Device(val id:String,val name:String,val orientation:Int,val front:Boolean)
    private fun devices():List<Device> = manager.cameraIdList.sorted().take(64).map { id ->
        val c=manager.getCameraCharacteristics(id);val facing=c.get(CameraCharacteristics.LENS_FACING)
        val label=when(facing){CameraCharacteristics.LENS_FACING_FRONT->"Front";CameraCharacteristics.LENS_FACING_BACK->"Back";else->"External"}
        Device(id,"$label camera ($id)",c.get(CameraCharacteristics.SENSOR_ORIENTATION)?:0,facing==CameraCharacteristics.LENS_FACING_FRONT)
    }
    private var pending:Triple<Device,Boolean,MethodChannel.Result>?=null
    private var session:Session?=null
    private var disposed=false
    private var stopping=false
    private var endReason:String?=null
    private val stopWaiters=mutableListOf<MethodChannel.Result>()
    init {
        channel.setMethodCallHandler { call,result ->
            try { when(call.method){
                "list" -> {check(session==null&&pending==null&&!stopping);result.success(devices().mapIndexed{index,d->mapOf("index" to index,"name" to d.name)})}
                "start" -> {
                    check(!disposed&&session==null&&pending==null&&!stopping);endReason=null
                    val d=devices().getOrNull(call.argument<Int>("device")?:-1)?:error("Camera no longer available")
                    check(d.name==call.argument<String>("name")){"Camera list changed; refresh"}
                    val request=Triple(d,call.argument<Boolean>("flip")?:false,result)
                    if(activity.checkSelfPermission(Manifest.permission.CAMERA)!=PackageManager.PERMISSION_GRANTED){pending=request;activity.requestPermissions(arrayOf(Manifest.permission.CAMERA),PERMISSION)}else launch(request)
                }
                "poll" -> {
                    val mode=call.argument<Int>("mode")?:3;val revision=call.argument<Int>("revision")?:0
                    require(mode in 0..3 && revision>=0)
                    val s=session
                    val ticket=s?.updateOrientation707(screenDegrees707())
                    val value=s?.latest?.getAndSet(null)
                    result.success(if(s==null||stopping)mapOf("active" to false,"error" to endReason) else if(value!=null&&value.orientation===ticket)value.packet(mode,revision) else mapOf("active" to true,"orientation707" to checkNotNull(ticket).revision))
                }
                "stop" -> stop(result)
                else -> result.notImplemented()
            }}catch(e:Exception){result.error("NIJI",e.message,null)}catch(e:LinkageError){result.error("NIJI",e.message,null)}
        }
    }
    fun permissionResult(code:Int,grants:IntArray):Boolean {
        if(code!=PERMISSION)return false
        val request=pending;pending=null
        if(request!=null){if(!disposed&&grants.firstOrNull()==PackageManager.PERMISSION_GRANTED)launch(request)else request.third.error("PERMISSION","Camera permission denied",null)}
        return true
    }
    @Suppress("DEPRECATION") private fun screenDegrees707():Int = when(activity.windowManager.defaultDisplay.rotation){Surface.ROTATION_90->90;Surface.ROTATION_180->180;Surface.ROTATION_270->270;else->0}
    private fun launch(request:Triple<Device,Boolean,MethodChannel.Result>){
        val (device,flip,result)=request
        try {
            check(devices().any{it==device}){"Camera list changed; refresh"}
            val rotation=AvsNijiRotation707.angle(device.orientation,screenDegrees707(),device.front)
            val s=Session(device,flip,rotation,result);session=s;s.begin()
        }catch(e:Exception){result.error("NIJI",e.message,null)}
    }
    fun stop(result:MethodChannel.Result?=null){
        pending?.third?.error("CANCELLED","Camera start cancelled",null);pending=null
        val s=session
        if(s==null){result?.success(true);return}
        if(result!=null)stopWaiters.add(result)
        if(stopping)return
        stopping=true;s.cancelled=true;s.latest.set(null);s.rejectStart("Camera stopped")
        s.handler.post { s.release() }
    }
    private fun released(s:Session){main.post { if(session===s){session=null;stopping=false;val waiters=stopWaiters.toList();stopWaiters.clear();waiters.forEach{it.success(true)}} }}
    fun dispose(){disposed=true;channel.setMethodCallHandler(null);stop()}
    private fun failed(s:Session,e:Throwable){main.post{if(session===s&&!stopping){endReason=e.message?:"Camera error";s.rejectStart(endReason!!);stop()}}}
    private data class Preview704(val signals:Map<String,Double>,val width:Int,val height:Int,val video:ByteArray,val wire:ByteArray,val backend:String,val orientation:AvsNijiRotation707){
        fun packet(mode:Int,revision:Int):Map<String,Any> = mapOf("active" to true,"signals" to signals,"width" to width,"height" to height,
            "rgba" to AvsNijiPreview704.compose(width,height,video,wire,mode),"mode" to mode,"revision" to revision,"backend706" to backend,"orientation707" to orientation.revision)
    }
    private inner class Session(val device:Device,val flip:Boolean,rotation:Int,var startResult:MethodChannel.Result?) {
        val thread=HandlerThread("AVS-Niji703").apply{start()};val handler=Handler(thread.looper)
        @Volatile var cancelled=false
        val latest=AtomicReference<Preview704?>(null)
        private val orientation707=AtomicReference(AvsNijiRotation707(rotation))
        fun updateOrientation707(screen:Int):AvsNijiRotation707 {
            val old=orientation707.get();val next=old.next(AvsNijiRotation707.angle(device.orientation,screen,device.front))
            if(next!==old){orientation707.set(next);latest.set(null)}
            return next
        }
        private var opening=false
        private var released=false
        private var reader:ImageReader?=null;private var camera:CameraDevice?=null;private var capture:CameraCaptureSession?=null;private var landmarker:AvsNijiDelegate706<FaceLandmarker>?=null;private var modelBuffer:ByteBuffer?=null
        private var timestamp=-1L
        fun rejectStart(message:String){startResult?.error("NIJI",message,null);startResult=null}
        @SuppressLint("MissingPermission") @Suppress("DEPRECATION") fun begin(){handler.post {
            try {
                if(cancelled)return@post
                val bytes=activity.assets.open(MODEL).use{it.readBytes()};check(bytes.size==3758596)
                check(MessageDigest.getInstance("SHA-256").digest(bytes).joinToString(""){"%02x".format(it.toInt() and 255)}==SHA){"Face model checksum mismatch"}
                val model=ByteBuffer.allocateDirect(bytes.size);model.put(bytes);model.rewind();modelBuffer=model
                val runner=AvsNijiDelegate706<FaceLandmarker>({ gpu ->
                    val input=model.duplicate();input.rewind()
                    val base=BaseOptions.builder().setModelAssetBuffer(input).setDelegate(if(gpu)Delegate.GPU else Delegate.CPU).build()
                    val options=FaceLandmarker.FaceLandmarkerOptions.builder().setBaseOptions(base).setRunningMode(RunningMode.VIDEO).setNumFaces(1).setOutputFaceBlendshapes(true).build()
                    FaceLandmarker.createFromOptions(activity,options)
                },{it.close()})
                landmarker=runner;runner.start()
                if(cancelled)return@post
                val c=manager.getCameraCharacteristics(device.id)
                val sizes=c.get(CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP)?.getOutputSizes(ImageFormat.YUV_420_888)?:error("Camera YUV unavailable")
                val size=sizes.filter{it.width in 1..640&&it.height in 1..640}.maxByOrNull{it.width*it.height}?:error("No bounded YUV camera size")
                val r=ImageReader.newInstance(size.width,size.height,ImageFormat.YUV_420_888,2);reader=r
                r.setOnImageAvailableListener({source -> try{source.acquireLatestImage()?.use{image->if(!cancelled)process(image)}}catch(e:Exception){if(!cancelled)failed(this,e)}catch(e:LinkageError){if(!cancelled)failed(this,e)}},handler)
                opening=true
                try{manager.openCamera(device.id,object:CameraDevice.StateCallback(){
                    override fun onOpened(d:CameraDevice){
                        opening=false
                        if(cancelled){d.close();release();return};camera=d
                        try{d.createCaptureSession(listOf(r.surface),object:CameraCaptureSession.StateCallback(){
                            override fun onConfigured(s:CameraCaptureSession){if(cancelled){s.close();return};capture=s
                                try{val req=d.createCaptureRequest(CameraDevice.TEMPLATE_PREVIEW).apply{addTarget(r.surface)}.build();s.setRepeatingRequest(req,null,handler);main.post{if(session===this@Session&&!cancelled){startResult?.success(true);startResult=null}}}catch(e:Exception){failed(this@Session,e)}
                            }
                            override fun onConfigureFailed(s:CameraCaptureSession){s.close();failed(this@Session,IllegalStateException("Camera configure failed"))}
                        },handler)}catch(e:Exception){failed(this@Session,e)}
                    }
                    override fun onDisconnected(d:CameraDevice){opening=false;d.close();if(cancelled)release()else failed(this@Session,IllegalStateException("Camera disconnected"))}
                    override fun onError(d:CameraDevice,error:Int){opening=false;d.close();if(cancelled)release()else failed(this@Session,IllegalStateException("Camera error $error"))}
                },handler)}catch(e:Exception){opening=false;throw e}
            }catch(e:Exception){failed(this,e)}catch(e:LinkageError){failed(this,e)}
        }}
        private fun process(image:Image){
            val now=SystemClock.elapsedRealtime();if(timestamp>=0&&now-timestamp<100)return;timestamp=now
            val ticket=orientation707.get()
            val w=image.width;val h=image.height;val p=image.planes;val buffers=p.map{it.buffer};val bases=buffers.map{it.position()}
            fun at(plane:Int,x:Int,y:Int)=buffers[plane].get(bases[plane]+y*p[plane].rowStride+x*p[plane].pixelStride).toInt() and 255
            val colors=IntArray(w*h){i->val x=i%w;val y=i/w;AvsNijiPose703.rgb(at(0,x,y),at(1,x/2,y/2),at(2,x/2,y/2))}
            val raw=Bitmap.createBitmap(colors,w,h,Bitmap.Config.ARGB_8888)
            val transform=Matrix().apply{postRotate(ticket.angle.toFloat());if(flip)postScale(-1f,1f)}
            val bitmap=Bitmap.createBitmap(raw,0,0,w,h,transform,true)
            try {
                val mp=BitmapImageBuilder(bitmap).build()
                val runner=checkNotNull(landmarker)
                val result=try{runner.infer{it.detectForVideo(mp,now)}}finally{mp.close()}
                val points=result.faceLandmarks().firstOrNull()?.map{doubleArrayOf(it.x().toDouble(),it.y().toDouble(),it.z().toDouble())}
                val signals=linkedMapOf<String,Double>()
                if(points!=null){try{signals.putAll(AvsNijiPose703.signals(points))}catch(_:IllegalArgumentException){/* degenerate pose: no fabricated values */}
                    result.faceBlendshapes().orElse(emptyList()).firstOrNull()?.take(64)?.forEach { b->if(b.score().isFinite()&&b.categoryName().isNotBlank())signals["Blendshape:${b.categoryName()}"]=b.score().toDouble() }
                }
                val scale=min(320.0/bitmap.width,240.0/bitmap.height).coerceAtMost(1.0);val pw=max(1,(bitmap.width*scale).toInt());val ph=max(1,(bitmap.height*scale).toInt())
                val small=Bitmap.createScaledBitmap(bitmap,pw,ph,true)
                try {val pix=IntArray(pw*ph);small.getPixels(pix,0,pw,0,0,pw,ph);val rgba=ByteArray(pix.size*4);pix.forEachIndexed{i,v->rgba[i*4]=(v shr 16).toByte();rgba[i*4+1]=(v shr 8).toByte();rgba[i*4+2]=v.toByte();rgba[i*4+3]=255.toByte()}
                    if(!cancelled)latest.set(Preview704(signals,pw,ph,rgba,AvsNijiPreview704.wire(pw,ph,points),runner.backend,ticket))
                }finally{if(small!==bitmap)small.recycle()}
            }finally{if(bitmap!==raw)bitmap.recycle();raw.recycle()}
        }
        fun release(){
            if(released)return
            try{capture?.close()}catch(_:Exception){};capture=null
            try{camera?.close()}catch(_:Exception){};camera=null
            try{reader?.close()}catch(_:Exception){};reader=null
            try{landmarker?.close()}catch(_:Exception){};landmarker=null;modelBuffer=null
            // Never publish the owner free while an open callback can still arrive.
            if(opening)return
            released=true;thread.quitSafely();this@AvsNijiTracker703.released(this)
        }
    }
}
