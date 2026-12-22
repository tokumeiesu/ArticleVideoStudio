// Foundation AndroidSequentialVideoE9 / Next AvsMediaVideo: same MediaCodec
// flexible YUV decoding, kept alive across playback/export frame requests.
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaMetadataRetriever
import android.media.Image
import android.graphics.ImageFormat
import android.os.SystemClock
import androidx.annotation.Keep
import java.io.File
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.roundToLong

@Keep
internal class AvsDirectVideo246 private constructor(input:String, private val width:Int, private val height:Int,seekUs:Long=0):AutoCloseable {
    private val extractor=MediaExtractor()
    private var codec:MediaCodec?=null
    private var started=false
    private var closed=false
    private var inputEnd=false
    private var outputEnd=false
    private var lastPts=-1L
    private var standard=0
    private var range=0
    private val info=MediaCodec.BufferInfo()
    private fun value(f:MediaFormat,k:String)=if(f.containsKey(k))f.getInteger(k) else 0
    init {
        try {
            extractor.setDataSource(input)
            val i=(0 until extractor.trackCount).firstOrNull{extractor.getTrackFormat(it).getString(MediaFormat.KEY_MIME)?.startsWith("video/")==true}?:error("No video track")
            val f=extractor.getTrackFormat(i)
            require(width>0&&height>0&&width.toLong()*height<=8500000L&&value(f,"rotation-degrees")==0&&value(f,"color-transfer") !in listOf(6,7)&&value(f,"color-standard")!=6)
            standard=value(f,"color-standard");if(standard==0)standard=if(height>=720)1 else 2
            range=value(f,"color-range");require(standard in listOf(1,2,4))
            f.setInteger(MediaFormat.KEY_COLOR_FORMAT,MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible)
            extractor.selectTrack(i);if(seekUs>0)extractor.seekTo(seekUs,MediaExtractor.SEEK_TO_PREVIOUS_SYNC);val c=MediaCodec.createDecoderByType(f.getString(MediaFormat.KEY_MIME)?:error("Video MIME"));codec=c;c.configure(f,null,null,0);c.start();started=true
        }catch(t:Throwable){close();throw t}
    }
    // Null destination scans PTS without JPEG conversion or pixel copying.
    // A real destination is a bounded JNI direct ByteBuffer owned by Rust.
    @Keep fun read(dst:ByteBuffer?):Long {
        check(!closed);val c=codec?:error("Decoder closed");var progress=SystemClock.elapsedRealtime()
        while(!outputEnd){
            check(SystemClock.elapsedRealtime()-progress<15000){"Video decoder stalled"}
            if(!inputEnd){val id=c.dequeueInputBuffer(0);if(id>=0){val b=c.getInputBuffer(id)?:error("No video input");b.clear();val n=extractor.readSampleData(b,0);val pts=extractor.sampleTime;inputEnd=n<0;c.queueInputBuffer(id,0,if(inputEnd)0 else n,pts.coerceAtLeast(0),if(inputEnd)MediaCodec.BUFFER_FLAG_END_OF_STREAM else 0);if(!inputEnd)extractor.advance();progress=SystemClock.elapsedRealtime()}}
            val id=c.dequeueOutputBuffer(info,10000)
            if(id==MediaCodec.INFO_OUTPUT_FORMAT_CHANGED){val f=c.outputFormat;val s=value(f,"color-standard");val r=value(f,"color-range");if(s!=0)standard=s;if(r!=0)range=r;require(standard in listOf(1,2,4)&&value(f,"color-transfer") !in listOf(6,7));continue}
            if(id<0)continue
            try {
                progress=SystemClock.elapsedRealtime();outputEnd=info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM!=0
                if(info.size<=0||info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG!=0)continue
                require(info.presentationTimeUs>=0&&info.presentationTimeUs>=lastPts);lastPts=info.presentationTimeUs
                val image=c.getOutputImage(id)?:error("Flexible YUV output unavailable")
                try{convert(image,dst)}finally{image.close()}
                return lastPts
            } finally { c.releaseOutputBuffer(id,false) }
        }
        return -1L
    }
    private fun convert(image:Image,dst:ByteBuffer?){
        require(image.format==ImageFormat.YUV_420_888&&image.planes.size==3)
        val crop=image.cropRect;val w=crop.width();val h=crop.height()
        require(w==width&&h==height&&crop.left>=0&&crop.top>=0&&crop.right<=image.width&&crop.bottom<=image.height&&image.width.toLong()*image.height<=8500000L)
        val planes=image.planes;val buffers=planes.map{it.buffer.duplicate()};val bases=buffers.map{it.position()}
        for(i in 0..2){val div=if(i==0)1 else 2;require(planes[i].rowStride>0&&planes[i].pixelStride>0&&((crop.bottom-1)/div).toLong()*planes[i].rowStride+((crop.right-1)/div).toLong()*planes[i].pixelStride<buffers[i].remaining())}
        if(dst==null)return
        require(dst.capacity().toLong()==w.toLong()*h*4);dst.clear();dst.order(ByteOrder.BIG_ENDIAN)
        fun sample(i:Int,x:Int,y:Int):Int{val div=if(i==0)1 else 2;return buffers[i].get(bases[i]+y/div*planes[i].rowStride+x/div*planes[i].pixelStride).toInt() and 255}
        for(y in 0 until h)for(x in 0 until w){val sx=x+crop.left;val sy=y+crop.top
            dst.putInt(rgbaWord(AvsMediaVideo.sdrPixel(sample(0,sx,sy),sample(1,sx,sy)-128,sample(2,sx,sy)-128,range==1,standard==1)))
        }
    }
    @Keep override fun close(){if(closed)return;closed=true;try{if(started)codec?.stop()}finally{try{codec?.release()}finally{extractor.release()}}}
    companion object {
        // JNI receives actual UTF-8 rather than modified UTF-8 (emoji paths).
        @Keep @JvmStatic fun open(path:ByteArray,w:Int,h:Int)=AvsDirectVideo246(path.toString(Charsets.UTF_8),w,h)
        @Keep @JvmStatic fun openAt(path:ByteArray,w:Int,h:Int,seekUs:Long):AvsDirectVideo246 { require(seekUs in 0..3600000000000L);return AvsDirectVideo246(path.toString(Charsets.UTF_8),w,h,seekUs) }
        internal fun rgbaWord(argb:Int):Int=(argb shl 8) or 255
        internal fun header(w:Int,h:Int,fps:Int,scale:Int,count:Int,hasAudio:Boolean,duration:Long):ByteArray=ByteBuffer.allocate(40).order(ByteOrder.LITTLE_ENDIAN).apply{put("AVSI246\u0000".toByteArray(Charsets.US_ASCII));putInt(w);putInt(h);putInt(fps);putInt(scale);putInt(count);putInt(if(hasAudio)1 else 0);putLong(duration)}.array()
        fun index(input:String,output:String,audio:String):Boolean{
            val dest=File(output);require(dest.createNewFile());var success=false
            val extractor=MediaExtractor();val retriever=MediaMetadataRetriever()
            try{
                extractor.setDataSource(input);retriever.setDataSource(input)
                val formats=(0 until extractor.trackCount).map{extractor.getTrackFormat(it)}
                val video=formats.firstOrNull{it.getString(MediaFormat.KEY_MIME)?.startsWith("video/")==true}?:error("No video track")
                val hasAudio=formats.any{it.getString(MediaFormat.KEY_MIME)?.startsWith("audio/")==true}
                val w=video.getInteger(MediaFormat.KEY_WIDTH);val h=video.getInteger(MediaFormat.KEY_HEIGHT)
                val nominal=try{video.getInteger(MediaFormat.KEY_FRAME_RATE).toDouble()}catch(e:Exception){try{video.getFloat(MediaFormat.KEY_FRAME_RATE).toDouble()}catch(e:Exception){30.0}}
                val rate=if(nominal.isFinite()&&nominal in 1.0..480.0)nominal else 30.0
                val fractional=listOf(24,30,60,120).firstOrNull{kotlin.math.abs(rate-it*1000.0/1001)<0.015}
                val fps=if(fractional!=null)fractional*1000 else (rate*1000).roundToLong().toInt();val scale=if(fractional!=null)1001 else 1000
                var duration=maxOf(if(video.containsKey(MediaFormat.KEY_DURATION))video.getLong(MediaFormat.KEY_DURATION) else 0L,(retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull()?:0L)*1000L)
                RandomAccessFile(dest,"rw").use{out->
                    out.write(header(w,h,fps,scale,0,hasAudio,duration));var count=0;var last=-1L;var gap=1000000L*scale/fps
                    AvsDirectVideo246(input,w,h).use{decoder->
                        val bytes=ByteBuffer.allocate(8).order(ByteOrder.LITTLE_ENDIAN)
                        while(true){val t=decoder.read(null);if(t<0)break;require(t<3600000000000L&&count<Int.MAX_VALUE);if(last>=0&&t>last)gap=t-last;last=t;bytes.clear();bytes.putLong(t);out.write(bytes.array());count++}
                    }
                    require(count>0);duration=maxOf(duration,Math.addExact(last,1));if(duration<=last+1)duration=Math.addExact(last,maxOf(1L,gap));require(duration in 1..3600000000000L)
                    out.seek(0);out.write(header(w,h,fps,scale,count,hasAudio,duration));out.fd.sync()
                }
                if(hasAudio)AvsMediaAudio.normalize(input,audio)
                success=true;return hasAudio
            }finally{try{retriever.release()}finally{extractor.release();if(!success){dest.delete();File(audio).delete()}}}
        }
    }
}
