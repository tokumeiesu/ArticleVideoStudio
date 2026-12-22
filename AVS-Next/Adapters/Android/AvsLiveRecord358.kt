import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaCodecList
import android.media.MediaFormat
import android.media.MediaMuxer
import android.graphics.ImageFormat
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.Surface
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.nio.ByteBuffer
import java.util.concurrent.Executors

/** Single worker owns codecs and selected MP4 writer. */
internal class AvsLiveRecord358(messenger:BinaryMessenger) {
    private val channel=MethodChannel(messenger,"avs.live.record.android")
    private val worker=Executors.newSingleThreadExecutor()
    private val main=Handler(Looper.getMainLooper())
    private var active:Session?=null
    private var serial=0L
    @Volatile private var disposed=false
    init {channel.setMethodCallHandler { call,result ->
        if(call.method !in setOf("begin","video","gpuVideo","audio","finish","abort","recover","exportFlv")){result.notImplemented();return@setMethodCallHandler}
        if(disposed){result.error("RECORD","Recorder disposed",null);return@setMethodCallHandler}
        worker.execute {
            try {
                check(!disposed)
                val value:Any?=if(call.method=="begin"){
                    check(active==null){"Recorder already active"}
                    val file=call.argument<String>("path")?.let(::File)
                    val key=call.argument<String>("streamKey")
                    val w=call.argument<Int>("width")?:error("Missing width");val h=call.argument<Int>("height")?:error("Missing height")
                    val fps=call.argument<Int>("fps")?:error("Missing fps");val bitrate=call.argument<Int>("bitrate")?:error("Missing bitrate")
                    val hevc=call.argument<Boolean>("hevc")?:error("Missing codec");val mode=call.argument<String>("mode")?:error("Missing mode")
                    val s=Session(++serial,file,w,h,fps,bitrate,hevc,mode,key,call.argument<Boolean>("hybrid")?:false,call.argument<Boolean>("gpuInput")==true,call.argument<String>("firstGpuRequest816"));active=s;mapOf("id" to s.id,"encoder" to s.encoderName,"gpuInput" to s.gpuInput)
                }else if(call.method=="exportFlv"){
                    check(active==null){"Recorder already active"}
                    val r=AvsEnhancedFlv360.export(File(call.argument<String>("source")?:error("Missing journal")),File(call.argument<String>("path")?:error("Missing path")))
                    mapOf("video" to r.video,"audio" to r.audio,"incompleteTail" to r.incompleteTail)
                }else if(call.method=="recover"){
                    check(active==null){"Recorder already active"}
                    recover(File(call.argument<String>("source")?:error("Missing journal")),File(call.argument<String>("path")?:error("Missing path")))
                }else{
                    val id=call.argument<Number>("id")?.toLong()?:error("Missing session")
                    val s=active
                    if(call.method=="abort"&&s?.id!=id)null else {
                        check(s!=null&&s.id==id){"Stale recording session"}
                        when(call.method){
                            "video"->{s.video(call.argument<ByteArray>("bytes")?:error("Missing RGBA"),call.argument<Number>("pts")?.toLong()?:error("Missing PTS"));s.networkDetached()}
                            "gpuVideo"->{s.gpuVideo(call.argument<String>("request"),call.argument<Number>("pts")?.toLong()?:error("Missing PTS"));s.networkDetached()}
                            "audio"->{s.audio(call.argument<ByteArray>("bytes")?:error("Missing PCM"),call.argument<Number>("pts")?.toLong()?:error("Missing PTS"));s.networkDetached()}
                            "finish"->{try{s.finish();s.networkDetached()}finally{s.close();active=null}}
                            else->{s.close();active=null;null}
                        }
                    }
                }
                main.post{result.success(value)}
            }catch(e:Exception){
                // A stale or duplicate request must not destroy a different session.
                val id=call.argument<Number>("id")?.toLong()
                if(id!=null&&active?.id==id){active?.close();active=null}
                main.post{result.error("RECORD",e.message?:"Native encoder failure",null)}
            }
        }
    }}
    fun dispose(){disposed=true;channel.setMethodCallHandler(null);worker.execute{active?.close();active=null};worker.shutdown()}

    private fun recover(source:File,destination:File):Map<String,Any>{
        require(source.isFile&&source.name.endsWith(".mp4.avsrec")&&destination.extension.equals("mp4",true)&&source.canonicalFile.parentFile==destination.canonicalFile.parentFile){"Invalid recovery paths"}
        check(destination.createNewFile()){"MP4 already exists"}
        var mux:MediaMuxer?=null;var started=false;val tracks=IntArray(2)
        try{
            val result=AvsEncodedJournal359.read(source,{formats->
                val m=MediaMuxer(destination.path,MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4);mux=m
                formats.forEachIndexed{i,f->
                    val fmt=MediaFormat().apply{setString(MediaFormat.KEY_MIME,f.mime);f.ints.forEach{(k,v)->setInteger(k,v)};f.csd.forEach{(k,v)->setByteBuffer(k,ByteBuffer.wrap(v))}}
                    require(f.mime!="video/av01"||Build.VERSION.SDK_INT>=34){"AV1 MP4 requires Android 14+"}
                    tracks[i]=m.addTrack(fmt)
                };m.start();started=true
            },{sample->
                val data=ByteBuffer.allocateDirect(sample.bytes.size);data.put(sample.bytes);data.flip()
                val info=MediaCodec.BufferInfo().apply{set(0,sample.bytes.size,sample.pts,sample.flags)}
                mux!!.writeSampleData(tracks[sample.track],data,info)
            })
            mux!!.stop();started=false
            return mapOf("video" to result.video,"audio" to result.audio,"incompleteTail" to result.incompleteTail)
        }finally{if(started)runCatching{mux?.stop()};runCatching{mux?.release()}}
    }
    private class Session(val id:Long,private val file:File?,private val w:Int,private val h:Int,private val fps:Int,bitrate:Int,hevc:Boolean,mode:String,private val streamKey:String?,private val hybrid:Boolean,preferGpu:Boolean,firstGpuRequest816:String?){
        private var v:MediaCodec?=null;private var a:MediaCodec?=null;private var mux:MediaMuxer?=null
        private var inputSurface:Surface?=null
        private var lastGpuOwner=0L;private var lastGpuValid=false
        private var firstGpu816:AvsAndroidGpuAdmission816.Prepared?=null
        val gpuInput:Boolean get()=inputSurface!=null
        private var started=false;private var finalized=false
        private var journal:AvsEncodedJournal359.Writer?=null
        private var hybridMux:AvsHybridMp4364?=null
        private var publisher:AvsLivePublish363?=null
        private var detached=false
        fun networkDetached():Boolean {
            if(publisher?.failed==true)detached=true
            check(!detached||file!=null){"Live publication failed"};return detached
        }
        private val formats=arrayOfNulls<AvsEncodedJournal359.Format>(2)
        private fun journalFormat(fmt:MediaFormat):AvsEncodedJournal359.Format{
            val ints=linkedMapOf<String,Int>();val csd=linkedMapOf<String,ByteArray>()
            for(k in listOf("width","height","sample-rate","channel-count","profile","level","bitrate","frame-rate","color-standard","color-range","color-transfer","aac-profile","max-input-size"))if(fmt.containsKey(k))runCatching{ints[k]=fmt.getInteger(k)}
            for(k in listOf("csd-0","csd-1","csd-2"))if(fmt.containsKey(k)){
                val b=fmt.getByteBuffer(k)?.duplicate()?:continue;require(b.remaining()<=512*1024);if(b.hasRemaining())csd[k]=ByteArray(b.remaining()).also{b.get(it)}
            }
            return AvsEncodedJournal359.Format(fmt.getString(MediaFormat.KEY_MIME)?:error("Missing MIME"),ints,csd)
        }
        private val tracks=intArrayOf(-1,-1);private val ended=booleanArrayOf(false,false)
        private val lastPts=longArrayOf(-1,-1);private val samples=longArrayOf(0,0)
        private data class Packet(val stream:Int,val bytes:ByteArray,val pts:Long,val flags:Int)
        private val pending=ArrayList<Packet>();private var pendingBytes=0
        private val yuv=ByteArray(run {require(w in 64..1920&&h in 64..1920&&w%2==0&&h%2==0);w*h*3/2})
        val encoderName:String
        private var nextVideo=0L;private var nextAudio=0L
        init {
            require(w in 64..1920&&h in 64..1920&&w%2==0&&h%2==0&&fps in listOf(24,25,30,50,60)&&bitrate in 400..50000)
            require(mode in listOf("automatic","hardware","software"));require(AvsAndroidAv1Route784.allowed(Build.VERSION.SDK_INT,hevc,file!=null,hybrid)){
                if(file!=null&&!hybrid)"AV1 MediaMuxer MP4 requires Android 14+; use Hybrid MP4 if an AV1 encoder is present"
                else "AV1 Hybrid MP4 or live output requires Android 10+ and an available encoder"
            }
            require(file!=null||streamKey!=null){"Output required"}
            if(file!=null)require(file.extension.equals("mp4",true)&&!file.exists()){"New MP4 required"}
            if(streamKey!=null)require(streamKey.matches(Regex("[A-Za-z0-9_-]{8,256}")))
            val mime=if(hevc)"video/hevc" else "video/av01"
            val fmt=MediaFormat.createVideoFormat(mime,w,h).apply{
                setInteger(MediaFormat.KEY_COLOR_FORMAT,MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible)
                setInteger(MediaFormat.KEY_BIT_RATE,bitrate*1000);setInteger(MediaFormat.KEY_FRAME_RATE,fps);setInteger(MediaFormat.KEY_I_FRAME_INTERVAL,1)
                setInteger(MediaFormat.KEY_COLOR_STANDARD,MediaFormat.COLOR_STANDARD_BT601_NTSC);setInteger(MediaFormat.KEY_COLOR_RANGE,MediaFormat.COLOR_RANGE_LIMITED);setInteger(MediaFormat.KEY_COLOR_TRANSFER,MediaFormat.COLOR_TRANSFER_SDR_VIDEO)
                if(Build.VERSION.SDK_INT>=29)setInteger(MediaFormat.KEY_MAX_B_FRAMES,0)
            }
            try {
                if(preferGpu&&mode=="hardware"&&Build.VERSION.SDK_INT>=29&&AvsGpuPreviewNative381.available){
                    firstGpu816=AvsAndroidGpuAdmission816.prepare(firstGpuRequest816,AvsGpuPreviewNative381::open)
                }
                val tryGpu=firstGpu816!=null
                var chosen:String?=null
                for(surfaceMode in if(tryGpu)listOf(true,false) else listOf(false)){
                    val color=if(surfaceMode)MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface else MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible
                    fmt.setInteger(MediaFormat.KEY_COLOR_FORMAT,color)
                    val names=MediaCodecList(MediaCodecList.REGULAR_CODECS).codecInfos.filter{info->
                        info.isEncoder&&info.supportedTypes.any{it.equals(mime,true)}&&
                        (mode=="automatic"||Build.VERSION.SDK_INT>=29&&(if(mode=="hardware")info.isHardwareAccelerated else info.isSoftwareOnly))&&
                        runCatching{info.getCapabilitiesForType(mime).let{cap->cap.colorFormats.contains(color)&&cap.videoCapabilities.areSizeAndRateSupported(w,h,fps.toDouble())}}.getOrDefault(false)
                    }.sortedByDescending{Build.VERSION.SDK_INT>=29&&it.isHardwareAccelerated}
                    for(info in names){var candidate:MediaCodec?=null;var surface:Surface?=null;try{
                        candidate=MediaCodec.createByCodecName(info.name);candidate.configure(fmt,null,null,MediaCodec.CONFIGURE_FLAG_ENCODE)
                        if(surfaceMode)surface=candidate.createInputSurface()
                        candidate.start();v=candidate;inputSurface=surface;chosen=info.name;break
                    }catch(_:Exception){runCatching{surface?.release()};runCatching{candidate?.release()}}}
                    if(chosen!=null)break
                }
                encoderName=(chosen?:error("No usable $mime encoder ($mode)"))+(if(gpuInput)" / GPU Surface（試験版）" else " / RGBA")
                if(!gpuInput)releaseFirstGpu816()
                val af=MediaFormat.createAudioFormat(MediaFormat.MIMETYPE_AUDIO_AAC,48000,2).apply{setInteger(MediaFormat.KEY_AAC_PROFILE,MediaCodecInfo.CodecProfileLevel.AACObjectLC);setInteger(MediaFormat.KEY_BIT_RATE,192000);setInteger(MediaFormat.KEY_MAX_INPUT_SIZE,16384)}
                a=MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC);a!!.configure(af,null,null,MediaCodec.CONFIGURE_FLAG_ENCODE);a!!.start()
                if(file!=null&&!hybrid){check(file.createNewFile()){"MP4 already exists"};mux=MediaMuxer(file.path,MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)}
            }catch(e:Exception){close();throw e}
        }
        private fun codec(i:Int)=if(i==0)v!! else a!!
        private fun write(i:Int,b:ByteBuffer,info:MediaCodec.BufferInfo){
            check(info.presentationTimeUs>=0&&info.presentationTimeUs>=lastPts[i]){"Encoder PTS reversal"};lastPts[i]=info.presentationTimeUs
            // Write compressed samples before muxing. No raw RGBA/PCM is journalled.
            val raw=ByteArray(info.size);val copy=b.duplicate();copy.position(info.offset);copy.limit(info.offset+info.size);copy.get(raw)
            val packet=AvsEncodedJournal359.Sample(i,info.presentationTimeUs,info.flags and MediaCodec.BUFFER_FLAG_KEY_FRAME,raw)
            journal?.append(packet);hybridMux?.append(packet)
            mux?.writeSampleData(tracks[i],b,info);samples[i]++
            publisher?.offer(packet);networkDetached()
        }
        private fun write(p:Packet){
            val info=MediaCodec.BufferInfo().apply{set(0,p.bytes.size,p.pts,p.flags)}
            val direct=ByteBuffer.allocateDirect(p.bytes.size);direct.put(p.bytes);direct.flip();write(p.stream,direct,info)
        }
        private fun drain(i:Int):Boolean{
            if(ended[i])return false
            val c=codec(i);val info=MediaCodec.BufferInfo();var progress=false
            // Bound work per call, even if a vendor driver continuously returns output.
            repeat(64){
                val n=c.dequeueOutputBuffer(info,0)
                if(n==MediaCodec.INFO_TRY_AGAIN_LATER)return progress
                if(n==MediaCodec.INFO_OUTPUT_FORMAT_CHANGED){
                    check(tracks[i]<0&&!started);val format=c.outputFormat;formats[i]=journalFormat(format);tracks[i]=mux?.addTrack(format)?:i;progress=true
                    if(tracks.all{it>=0}){
                        if(file!=null){if(hybrid)hybridMux=AvsHybridMp4364(file,formats.map{it!!},fps) else journal=AvsEncodedJournal359.Writer(File(file.path+".avsrec"),formats.map{it!!})}
                        mux?.start();started=true;
                        if(streamKey!=null)publisher=AvsLivePublish363.youtube(formats.map{it!!},streamKey);pending.forEach(::write);pending.clear();pendingBytes=0
                    }
                }else if(n>=0){
                    try{
                        val eos=info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM!=0
                        if(info.size>0&&info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG==0){
                            check(info.size<=8*1024*1024){"Encoded packet too large"}
                            val b=c.getOutputBuffer(n)?:error("Missing output");b.position(info.offset);b.limit(info.offset+info.size)
                            val flags=info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM.inv()
                            if(started){val sample=MediaCodec.BufferInfo().apply{set(info.offset,info.size,info.presentationTimeUs,flags)};write(i,b,sample)}
                            else {check(pending.size<256&&pendingBytes+info.size<=8*1024*1024){"Mux startup buffer exceeded"};val raw=ByteArray(info.size);b.get(raw);pending.add(Packet(i,raw,info.presentationTimeUs,flags));pendingBytes+=raw.size}
                        }
                        if(eos)ended[i]=true
                    }finally{c.releaseOutputBuffer(n,false)}
                    progress=true;if(ended[i])return true
                }
            };return progress
        }
        private fun pump(){drain(0);drain(1)}
        private fun input(i:Int):Int{
            val deadline=SystemClock.elapsedRealtime()+2000
            while(SystemClock.elapsedRealtime()<deadline){pump();val n=codec(i).dequeueInputBuffer(1000);if(n>=0)return n}
            error("Encoder input stalled")
        }
        fun video(raw:ByteArray,pts:Long){
            check(!gpuInput);check(pts==AvsLiveRecordPixels358.pts(nextVideo,fps));AvsLiveRecordPixels358.rgbaToI420(raw,w,h,yuv)
            val c=codec(0);val n=input(0);val img=c.getInputImage(n)?:error("Flexible YUV input unavailable")
            check(img.format==ImageFormat.YUV_420_888&&img.width==w&&img.height==h&&img.planes.size==3)
            for(i in 0..2){val p=img.planes[i];val pw=if(i==0)w else w/2;val ph=if(i==0)h else h/2;val off=if(i==0)0 else w*h+(i-1)*w*h/4;AvsLiveRecordPixels358.copyPlane(yuv,off,pw,ph,p.buffer,p.rowStride,p.pixelStride)}
            // queueInputBuffer invalidates the acquired Image; do not touch it afterwards.
            c.queueInputBuffer(n,0,yuv.size,pts,0);nextVideo++;pump()
        }
        fun gpuVideo(request:String?,pts:Long){
            val surface=inputSurface?:error("GPU encoder input unavailable")
            check(pts==AvsLiveRecordPixels358.pts(nextVideo,fps));pump()
            val repeat=request==null;check(!repeat||lastGpuValid)
            val prepared=firstGpu816
            val owner=if(prepared!=null){
                check(nextVideo==0L&&!repeat&&request==prepared.request){"First GPU frame changed after preparation"}
                firstGpu816=null
                prepared.owner
            }else if(repeat)lastGpuOwner else if(request!!.isEmpty())0L else {
                val bytes=requireNotNull(request).toByteArray(Charsets.UTF_8);check(bytes.size<=2*1024*1024)
                AvsGpuPreviewNative381.open(bytes).also{check(it!=0L){"GPU shared frame unavailable"}}
            }
            try{
                check(AvsGpuPreviewNative381.drawEncoder(owner,surface,w,h,pts)){"GPU encoder surface submission failed"}
                if(!repeat){if(lastGpuOwner!=0L)AvsGpuPreviewNative381.close(lastGpuOwner);lastGpuOwner=owner;lastGpuValid=true}
            }catch(e:Exception){if(!repeat&&owner!=0L&&lastGpuOwner!=owner)AvsGpuPreviewNative381.close(owner);throw e}
            nextVideo++;pump()
        }
        fun audio(raw:ByteArray,pts:Long){
            check(pts==AvsLiveRecordPixels358.pts(nextAudio,48000));val pcm=AvsLiveRecordPixels358.pcm16(raw);var offset=0
            while(offset<pcm.size){val c=codec(1);val n=input(1);val b=c.getInputBuffer(n)?:error("Missing audio input");b.clear();val size=minOf(b.remaining()/4*4,pcm.size-offset);check(size>0);b.put(pcm,offset,size);c.queueInputBuffer(n,0,size,AvsLiveRecordPixels358.pts(nextAudio,48000),0);nextAudio+=size/4;offset+=size;pump()}
        }
        fun finish(){
            check(nextVideo>0&&nextAudio>0&&nextVideo*48000L==nextAudio*fps){"Recording duration mismatch"}
            for(i in 0..1){if(i==0&&gpuInput){codec(0).signalEndOfInputStream()}else{val n=input(i);codec(i).queueInputBuffer(n,0,0,AvsLiveRecordPixels358.pts(if(i==0)nextVideo else nextAudio,if(i==0)fps else 48000),MediaCodec.BUFFER_FLAG_END_OF_STREAM)}}
            val deadline=SystemClock.elapsedRealtime()+15000
            while(!ended.all{it}){check(SystemClock.elapsedRealtime()<deadline){"Encoder drain timeout"};pump();if(!ended.all{it})Thread.sleep(2)}
            check(started&&samples[0]==nextVideo&&samples[1]>0){"Incomplete MP4"};journal?.close();journal=null;mux?.stop();hybridMux?.finish();started=false;finalized=true
            if(publisher?.finish()==false)detached=true;networkDetached()
        }
        private fun releaseFirstGpu816(){
            val prepared=firstGpu816
            firstGpu816=null
            if(prepared!=null&&prepared.owner!=0L)AvsGpuPreviewNative381.close(prepared.owner)
        }
        fun close(){
            releaseFirstGpu816()
            if(lastGpuOwner!=0L){AvsGpuPreviewNative381.close(lastGpuOwner);lastGpuOwner=0L};lastGpuValid=false
            runCatching{publisher?.close()};publisher=null
            runCatching{journal?.close()};journal=null
            runCatching{hybridMux?.close()};hybridMux=null
            if(started&&!finalized)runCatching{mux?.stop()};started=false;runCatching{mux?.release()};mux=null
            for(c in listOf(v,a)){runCatching{c?.stop()};runCatching{c?.release()}};v=null;a=null;runCatching{inputSurface?.release()};inputSurface=null;pending.clear();pendingBytes=0
        }
    }
}
