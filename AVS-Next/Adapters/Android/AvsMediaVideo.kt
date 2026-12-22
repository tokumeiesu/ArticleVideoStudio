// Native compatibility fallback. Same Android media APIs as Foundation; no external process.
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import android.graphics.Bitmap
import android.graphics.ImageFormat
import android.media.Image
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.os.SystemClock
import java.io.File
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.io.ByteArrayOutputStream
import kotlin.math.roundToLong

internal object AvsMediaVideo {
    // Foundation AndroidSequentialVideoE9: keep one extractor/codec open,
    // use decoded PTS, flexible YUV planes, crop and stride-aware SDR conversion.
    private fun value(format:MediaFormat,key:String)=if(format.containsKey(key))format.getInteger(key) else 0
    private data class Decoded(val pts:Long,val width:Int,val height:Int,val jpeg:ByteArray)
    internal fun sdrPixel(yy:Int,u:Int,v:Int,full:Boolean,hd:Boolean):Int{
            val l=if(full)256*yy else 298*maxOf(0,yy-16)
            val r=l+(if(full){if(hd)403 else 359}else{if(hd)459 else 409})*v
            val g=l-(if(full){if(hd)48 else 88}else{if(hd)55 else 100})*u-(if(full){if(hd)120 else 183}else{if(hd)136 else 208})*v
            val b=l+(if(full){if(hd)475 else 454}else{if(hd)541 else 516})*u
            return 0xff000000.toInt() or ((((r+128) shr 8).coerceIn(0,255)) shl 16) or ((((g+128) shr 8).coerceIn(0,255)) shl 8) or (((b+128) shr 8).coerceIn(0,255))
    }
    private fun convert(image:Image,pts:Long,standard:Int,range:Int):Decoded {
        require(image.format==ImageFormat.YUV_420_888 && image.planes.size==3)
        val crop=image.cropRect;val w=crop.width();val h=crop.height()
        require(w in 1..4096 && h in 1..4096 && crop.left>=0 && crop.top>=0 && crop.right<=image.width && crop.bottom<=image.height && image.width.toLong()*image.height<=8500000)
        val planes=image.planes;val buffers=planes.map{it.buffer.duplicate()};val bases=buffers.map{it.position()}
        for(i in 0..2){val div=if(i==0)1 else 2;require(planes[i].rowStride>0&&planes[i].pixelStride>0&&((crop.bottom-1)/div).toLong()*planes[i].rowStride+((crop.right-1)/div).toLong()*planes[i].pixelStride<buffers[i].remaining())}
        fun sample(i:Int,x:Int,y:Int):Int{val div=if(i==0)1 else 2;return buffers[i].get(bases[i]+y/div*planes[i].rowStride+x/div*planes[i].pixelStride).toInt() and 255}
        val pixels=IntArray(w*h);val full=range==1;val hd=standard==1
        for(y in 0 until h)for(x in 0 until w){val sx=x+crop.left;val sy=y+crop.top;val yy=sample(0,sx,sy);val u=sample(1,sx,sy)-128;val v=sample(2,sx,sy)-128
            pixels[y*w+x]=sdrPixel(yy,u,v,full,hd)
        }
        val bitmap=Bitmap.createBitmap(pixels,w,h,Bitmap.Config.ARGB_8888)
        try{val out=ByteArrayOutputStream();check(bitmap.compress(Bitmap.CompressFormat.JPEG,90,out));return Decoded(pts,w,h,out.toByteArray())}finally{bitmap.recycle()}
    }
    private fun sequential(input:String,out:RandomAccessFile,videoIndex:Int,duration:Long,fps:Long,scale:Long,count:Long,hasAudio:Boolean){
        val extractor=MediaExtractor();var codec:MediaCodec?=null;var started=false
        try{
            extractor.setDataSource(input);val fmt=extractor.getTrackFormat(videoIndex);val mime=fmt.getString(MediaFormat.KEY_MIME)?:error("Video MIME")
            val w=fmt.getInteger(MediaFormat.KEY_WIDTH);val h=fmt.getInteger(MediaFormat.KEY_HEIGHT)
            require(w>0&&h>0&&w.toLong()*h<=8500000&&value(fmt,"rotation-degrees")==0&&value(fmt,"color-transfer") !in listOf(6,7)&&value(fmt,"color-standard")!=6)
            var standard=value(fmt,"color-standard");if(standard==0)standard=if(h>=720)1 else 2;var range=value(fmt,"color-range");require(standard in listOf(1,2,4))
            fmt.setInteger(MediaFormat.KEY_COLOR_FORMAT,MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible)
            extractor.selectTrack(videoIndex);val c=MediaCodec.createDecoderByType(mime);codec=c;c.configure(fmt,null,null,0);c.start();started=true
            val info=MediaCodec.BufferInfo();var inputEnd=false;var outputEnd=false;var lastPts=-1L;var progress=SystemClock.elapsedRealtime()
            fun next():Decoded?{
                while(!outputEnd){check(SystemClock.elapsedRealtime()-progress<15000){"Video decoder stalled"}
                    if(!inputEnd){val id=c.dequeueInputBuffer(0);if(id>=0){val b=c.getInputBuffer(id)?:error("No video input");b.clear();val n=extractor.readSampleData(b,0);val pts=extractor.sampleTime;inputEnd=n<0;c.queueInputBuffer(id,0,if(inputEnd)0 else n,pts.coerceAtLeast(0),if(inputEnd)MediaCodec.BUFFER_FLAG_END_OF_STREAM else 0);if(!inputEnd)extractor.advance();progress=SystemClock.elapsedRealtime()}}
                    val id=c.dequeueOutputBuffer(info,10000)
                    if(id==MediaCodec.INFO_OUTPUT_FORMAT_CHANGED){val f=c.outputFormat;val s=value(f,"color-standard");val r=value(f,"color-range");if(s!=0)standard=s;if(r!=0)range=r;require(standard in listOf(1,2,4)&&value(f,"color-transfer") !in listOf(6,7));continue}
                    if(id<0)continue
                    try{progress=SystemClock.elapsedRealtime();outputEnd=info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM!=0;if(info.size<=0||info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG!=0)continue
                        require(info.presentationTimeUs>=lastPts);lastPts=info.presentationTimeUs;val image=c.getOutputImage(id)?:error("Flexible YUV output unavailable")
                        try{return convert(image,lastPts,standard,range)}finally{image.close()}
                    }finally{c.releaseOutputBuffer(id,false)}
                };return null
            }
            var current=next()?:error("No decoded video frames");val width=current.width;val height=current.height
            require(duration in 1..3600000000000L)
            out.setLength(0);out.seek(0)
            fun header(n:Int,end:Long)=ByteBuffer.allocate(40).order(ByteOrder.LITTLE_ENDIAN).apply{put("AVSJ242\u0000".toByteArray(Charsets.US_ASCII));putInt(width);putInt(height);putInt(fps.toInt());putInt(scale.toInt());putInt(n);putInt(if(hasAudio)1 else 0);putLong(end)}.array()
            out.write(header(0,duration));var written=0;var end=duration
            while(true){
                require(current.width==width&&current.height==height&&current.pts in 0 until 3600000000000L&&current.jpeg.size in 4..(128*1024*1024)&&written<Int.MAX_VALUE)
                out.write(ByteBuffer.allocate(12).order(ByteOrder.LITTLE_ENDIAN).putLong(current.pts).putInt(current.jpeg.size).array());out.write(current.jpeg);written++
                end=maxOf(end,Math.addExact(current.pts,1));current=next()?:break
            }
            out.seek(0);out.write(header(written,end));out.fd.sync()
        }finally{try{if(started)codec?.stop()}finally{try{codec?.release()}finally{extractor.release()}}}
    }
    fun normalize(input: String, output: String, audio: String): Boolean {
        val extractor=MediaExtractor(); val retriever=MediaMetadataRetriever(); val dest=File(output); val pcm=File(audio)
        require(dest.createNewFile()) { "Video output exists" }; var success=false
        try {
            extractor.setDataSource(input); retriever.setDataSource(input)
            val formats=(0 until extractor.trackCount).map { extractor.getTrackFormat(it) }
            val videoIndex=formats.indexOfFirst { it.getString(MediaFormat.KEY_MIME)?.startsWith("video/")==true };require(videoIndex>=0){"No video track"};val video=formats[videoIndex]
            val hasAudio=formats.any { it.getString(MediaFormat.KEY_MIME)?.startsWith("audio/")==true }
            val containerDuration=(retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull()?:0L)*1000L
            val duration=if(video.containsKey(MediaFormat.KEY_DURATION)) video.getLong(MediaFormat.KEY_DURATION) else containerDuration
            // Estimate from real sample timestamps if metadata is missing or rounded.
            extractor.selectTrack(videoIndex);val times=ArrayList<Long>();while(times.size<120 && extractor.sampleTime>=0){times.add(extractor.sampleTime);if(!extractor.advance())break};extractor.unselectTrack(videoIndex)
            val gaps=times.distinct().sorted().zipWithNext().map { it.second-it.first }.filter { it>0 }.sorted()
            val measured=if(gaps.isNotEmpty()) 1000000.0/gaps[gaps.size/2] else 0.0
            val declared=try{video.getInteger(MediaFormat.KEY_FRAME_RATE).toDouble()}catch(e:Exception){try{video.getFloat(MediaFormat.KEY_FRAME_RATE).toDouble()}catch(ignored:Exception){0.0}}
            val nominal=if(measured in 1.0..480.0 && (declared<=0 || kotlin.math.abs(measured-declared)<1.0)) measured else declared
            require(duration in 1..3600000000000L && nominal.isFinite() && nominal in 1.0..480.0)
            val standard=listOf(24,30,60,120).firstOrNull { kotlin.math.abs(nominal-it*1000.0/1001.0)<0.015 }
            val fps=if(standard!=null)standard*1000L else (nominal*1000).roundToLong(); val scale=if(standard!=null)1001L else 1000L; val count=kotlin.math.ceil(duration.toDouble()*fps/(1000000.0*scale)).toLong();require(count in 1..Int.MAX_VALUE.toLong())
            RandomAccessFile(dest,"rw").use { out ->
                // Rotated/HDR or unsupported decoder output retains the original fallback.
                val sequentialOk=try{sequential(input,out,videoIndex,maxOf(duration,containerDuration),fps,scale,count,hasAudio);true}catch(e:Exception){android.util.Log.w("AVS_MEDIA","Sequential decoder fallback",e);out.setLength(0);out.seek(0);false}
                if(!sequentialOk){
                var width=0;var height=0
                fun writeHeader(){out.seek(0);out.write(ByteBuffer.allocate(32).order(ByteOrder.LITTLE_ENDIAN).apply{put(byteArrayOf(65,86,83,74,50,51,56,0));putInt(width);putInt(height);putInt(fps.toInt());putInt(scale.toInt());putInt(count.toInt());putInt(if(hasAudio)1 else 0)}.array())}
                writeHeader()
                for(i in 0 until count){
                    val us=(i.toDouble()*1000000.0*scale/fps).roundToLong().coerceAtMost(duration-1)
                    val bitmap=retriever.getFrameAtTime(us,MediaMetadataRetriever.OPTION_CLOSEST) ?: error("Video frame decode failed at $us us")
                    try { if(i==0L){width=bitmap.width;height=bitmap.height;require(width in 1..4096 && height in 1..4096);writeHeader()};check(bitmap.width==width && bitmap.height==height)
                        val bytes=ByteArrayOutputStream();check(bitmap.compress(Bitmap.CompressFormat.JPEG,90,bytes));val jpeg=bytes.toByteArray();require(jpeg.size in 4..(128*1024*1024));out.write(ByteBuffer.allocate(4).order(ByteOrder.LITTLE_ENDIAN).putInt(jpeg.size).array());out.write(jpeg)
                    } finally { bitmap.recycle() }
                };out.fd.sync()
                }
            }
            if(hasAudio) AvsMediaAudio.normalize(input,audio)
            success=true;return hasAudio
        } finally { try { retriever.release() } finally { extractor.release();if(!success){dest.delete();pcm.delete()} } }
    }
}
