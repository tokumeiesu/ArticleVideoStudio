// Translation of Foundation AndroidTimelineEncoderFix29 and
// AndroidGeneratedVideoE11d2.Fill, using the shared PNG renderer and PCM mixer.
import android.graphics.BitmapFactory
import android.graphics.ImageFormat
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaCodecList
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import android.os.Build
import android.os.SystemClock
import java.io.File
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.Locale
import kotlin.math.roundToInt

internal object AvsMp4Export {
    private fun checkCancel(cancel:File) { check(!cancel.exists()){ "Export cancelled" } }
    private fun byte(v:Int)=v.coerceIn(0,255).toByte()
    // BT.601 limited-range YUV420, stride-safe copy, as in the legacy CPU fallback.
    private fun readRawRgba(f:File,w:Int,h:Int,rgba:IntArray,cancel:File){
        require(f.length()==w.toLong()*h*4&&rgba.size==w*h)
            f.inputStream().buffered(65536).use { input ->
                val row=ByteArray(w*4);for(y in 0 until h){checkCancel(cancel);var at=0;while(at<row.size){val n=input.read(row,at,row.size-at);check(n>0);at+=n};for(x in 0 until w){val i=x*4;rgba[y*w+x]=((row[i+3].toInt() and 255) shl 24) or ((row[i].toInt() and 255) shl 16) or ((row[i+1].toInt() and 255) shl 8) or (row[i+2].toInt() and 255)}}
            }
    }
    private fun frame(dir:File,index:Int,w:Int,h:Int,rgba:IntArray,yuv:ByteArray,cancel:File){
        if(File(dir,".raw-queue").isFile){
            val f=File(dir,String.format(Locale.ROOT,"frame-%06d.rgba",index));val started=SystemClock.elapsedRealtime()
            while(!f.isFile){checkCancel(cancel);check(!File(dir,"abort").exists()){ "RGBA producer aborted" };check(SystemClock.elapsedRealtime()-started<120000){"RGBA producer stalled"};Thread.sleep(5)}
            checkCancel(cancel);check(!File(dir,"abort").exists());require(f.length()==w.toLong()*h*4)
            // RGBA is straight alpha, the existing YUV loop composites over black.
            readRawRgba(f,w,h,rgba,cancel)
            if(index==0)check(File(dir,"consumed").createNewFile());check(f.delete()){ "RGBA queue acknowledgement failed" }
        }else{
            val f=File(dir,String.format(Locale.ROOT,"frame-%06d.png",index));val bitmap=BitmapFactory.decodeFile(f.path)?:error("PNG decode failed")
            try{require(bitmap.width==w&&bitmap.height==h);bitmap.getPixels(rgba,0,w,0,0,w,h)}finally{bitmap.recycle()}
        }
        val area=w*h
        for(y in 0 until h step 2){checkCancel(cancel);for(x in 0 until w step 2){var sr=0;var sg=0;var sb=0
            for(dy in 0..1)for(dx in 0..1){val i=(y+dy)*w+x+dx;val p=rgba[i];val alpha=p ushr 24;val r=(((p shr 16)and 255)*alpha+127)/255;val g=(((p shr 8)and 255)*alpha+127)/255;val b=((p and 255)*alpha+127)/255;sr+=r;sg+=g;sb+=b;yuv[i]=byte(((66*r+129*g+25*b+128) shr 8)+16)}
            val r=(sr+2)/4;val g=(sg+2)/4;val b=(sb+2)/4;val i=(y/2)*(w/2)+x/2
            yuv[area+i]=byte(((-38*r-74*g+112*b+128) shr 8)+128);yuv[area+area/4+i]=byte(((112*r-94*g-18*b+128) shr 8)+128)
        }}
    }
    private fun fill(c:MediaCodec,id:Int,yuv:ByteArray,w:Int,h:Int,cancel:File,pts:Long){
        val img=c.getInputImage(id)?:error("Flexible YUV input unavailable")
        try{check(img.format==ImageFormat.YUV_420_888&&img.width==w&&img.height==h&&img.planes.size==3)
            for(i in 0..2){val plane=img.planes[i];val pw=if(i==0)w else w/2;val ph=if(i==0)h else h/2;val offset=if(i==0)0 else w*h+(i-1)*w*h/4;val b=plane.buffer;val base=b.position();val row=plane.rowStride;val pixel=plane.pixelStride
                check(row>0&&pixel>0&&(ph-1L)*row+(pw-1L)*pixel<b.remaining())
                if(pixel==1&&row==pw){b.put(yuv,offset,pw*ph);continue}
                val span=(pw-1)*pixel+1;check(ph==1||span<=row);val scratch=ByteArray(span)
                for(y in 0 until ph){checkCancel(cancel);val to=base+y*row;val from=offset+y*pw;b.position(to);if(pixel==1)b.put(yuv,from,pw)else{b.get(scratch);for(x in 0 until pw)scratch[x*pixel]=yuv[from+x];b.position(to);b.put(scratch)}}
            }
            c.queueInputBuffer(id,0,yuv.size,pts,0)
        }finally{img.close()}
    }
    private fun encodeVideo(dir:File,out:File,cancel:File,w:Int,h:Int,fps:Int,count:Int,mime:String){
        val names=MediaCodecList(MediaCodecList.REGULAR_CODECS).codecInfos.filter{it.isEncoder&&it.supportedTypes.contains(mime)}.sortedByDescending{if(Build.VERSION.SDK_INT>=29)it.isHardwareAccelerated else false}.map{it.name}.distinct()
        var last:Exception?=null
        for(name in names){checkCancel(cancel);try{videoAttempt(dir,out,cancel,w,h,fps,count,mime,name);return}catch(e:Exception){last=e;out.delete();checkCancel(cancel);if(File(dir,"consumed").exists()||File(dir,"abort").exists())throw e}}
        throw IllegalStateException("Video encoder unavailable: $mime",last)
    }
    private fun videoAttempt(dir:File,out:File,cancel:File,w:Int,h:Int,fps:Int,count:Int,mime:String,name:String){
        val fmt=MediaFormat.createVideoFormat(mime,w,h);fmt.setInteger(MediaFormat.KEY_COLOR_FORMAT,MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible);fmt.setInteger(MediaFormat.KEY_BIT_RATE,(w.toLong()*h*fps/5).coerceIn(500000,100000000).toInt());fmt.setInteger(MediaFormat.KEY_FRAME_RATE,fps);fmt.setInteger(MediaFormat.KEY_I_FRAME_INTERVAL,1);fmt.setInteger(MediaFormat.KEY_COLOR_STANDARD,MediaFormat.COLOR_STANDARD_BT601_NTSC);fmt.setInteger(MediaFormat.KEY_COLOR_RANGE,MediaFormat.COLOR_RANGE_LIMITED);fmt.setInteger(MediaFormat.KEY_COLOR_TRANSFER,MediaFormat.COLOR_TRANSFER_SDR_VIDEO)
        if(Build.VERSION.SDK_INT>=29)fmt.setInteger(MediaFormat.KEY_MAX_B_FRAMES,0)
        val c=MediaCodec.createByCodecName(name);var started=false;var mux:MediaMuxer?=null;var muxStarted=false
        try{c.configure(fmt,null,null,MediaCodec.CONFIGURE_FLAG_ENCODE);c.start();started=true;val m=MediaMuxer(out.path,MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4);mux=m
            val pixels=IntArray(w*h);val yuv=ByteArray(w*h*3/2);val info=MediaCodec.BufferInfo();var next=0;var written=0;var track=-1;var inputEnd=false;var end=false;var last=SystemClock.elapsedRealtime()
            while(!end){checkCancel(cancel);check(SystemClock.elapsedRealtime()-last<30000){"Video encoder stalled"}
                if(!inputEnd){val id=c.dequeueInputBuffer(0);if(id>=0){if(next==count){c.queueInputBuffer(id,0,0,count*1000000L/fps,MediaCodec.BUFFER_FLAG_END_OF_STREAM);inputEnd=true}else{frame(dir,next,w,h,pixels,yuv,cancel);fill(c,id,yuv,w,h,cancel,next*1000000L/fps);next++};last=SystemClock.elapsedRealtime()}}
                val id=c.dequeueOutputBuffer(info,10000);if(id==MediaCodec.INFO_OUTPUT_FORMAT_CHANGED){check(!muxStarted);track=m.addTrack(c.outputFormat);m.start();muxStarted=true;last=SystemClock.elapsedRealtime();continue}
                if(id<0)continue;try{last=SystemClock.elapsedRealtime();end=info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM!=0;if(info.size>0&&info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG==0){check(muxStarted);val b=c.getOutputBuffer(id)?:error("No output buffer");b.position(info.offset);b.limit(info.offset+info.size);m.writeSampleData(track,b,info);written++}}finally{c.releaseOutputBuffer(id,false)}
            };check(inputEnd&&next==count&&written==count&&muxStarted){"MP4 frame count mismatch"};m.stop();muxStarted=false
        }finally{try{if(muxStarted)mux?.stop()}catch(_:Exception){};try{mux?.release()}catch(_:Exception){};try{if(started)c.stop()}finally{c.release()}}
    }
    // Core generates only stereo PCM16 or float32 WAV (including RF64). Read pages,
    // not the entire recording. Accept exact known sample format and data length.
    private class Wave(val f:RandomAccessFile){
        val format:Int;val data:Long;val frames:Long
        init{fun tag():String{val b=ByteArray(4);f.readFully(b);return String(b,Charsets.US_ASCII)}
            fun u32()=Integer.reverseBytes(f.readInt()).toLong() and 0xffffffffL
            fun u16()=java.lang.Short.reverseBytes(f.readShort()).toInt() and 65535
            val riff=tag();require(riff=="RIFF"||riff=="RF64");u32();require(tag()=="WAVE");var rf:Long?=null;var fmt=0;var length=-1L;var pos=0L
            while(f.filePointer+8<=f.length()){val id=tag();val n=u32();val at=f.filePointer;when(id){"ds64"->{require(n>=28);f.skipBytes(8);rf=java.lang.Long.reverseBytes(f.readLong())};"fmt "->{require(n>=16);fmt=u16();require(u16()==2&&u32()==48000L);u32();val align=u16();val bits=u16();require((fmt==1&&bits==16&&align==4)||(fmt==3&&bits==32&&align==8))};"data"->{pos=at;length=if(n==0xffffffffL)rf?:error("RF64 size missing")else n;break}}
                require(n<=f.length()-at);f.seek(at+n+(n and 1L))
            };require(fmt in listOf(1,3)&&length>0&&length<=f.length()-pos);val stride=if(fmt==1)4 else 8;require(length%stride==0L);format=fmt;data=pos;frames=length/stride;f.seek(data)
        }
        fun read(b:ByteBuffer,n:Int){if(format==1){val raw=ByteArray(n*4);f.readFully(raw);b.put(raw)}else{val raw=ByteArray(n*8);f.readFully(raw);val v=ByteBuffer.wrap(raw).order(ByteOrder.LITTLE_ENDIAN);b.order(ByteOrder.LITTLE_ENDIAN);repeat(n*2){val x=v.float;b.putShort(if(x.isFinite())(x.coerceIn(-1f,1f)*32768).roundToInt().coerceIn(-32768,32767).toShort()else 0.toShort())}}}
    }
    private fun audio(wav:File,out:File,cancel:File){
        RandomAccessFile(wav,"r").use{file->val src=Wave(file);val fmt=MediaFormat.createAudioFormat(MediaFormat.MIMETYPE_AUDIO_AAC,48000,2);fmt.setInteger(MediaFormat.KEY_AAC_PROFILE,MediaCodecInfo.CodecProfileLevel.AACObjectLC);fmt.setInteger(MediaFormat.KEY_BIT_RATE,192000);fmt.setInteger(MediaFormat.KEY_MAX_INPUT_SIZE,16384)
            val c=MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC);var started=false;var mux:MediaMuxer?=null;var muxStarted=false
            try{c.configure(fmt,null,null,MediaCodec.CONFIGURE_FLAG_ENCODE);c.start();started=true;val m=MediaMuxer(out.path,MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4);mux=m;val info=MediaCodec.BufferInfo();var cursor=0L;var sent=false;var end=false;var track=-1;var last=SystemClock.elapsedRealtime();var written=0
                while(!end){checkCancel(cancel);check(SystemClock.elapsedRealtime()-last<30000){"AAC encoder stalled"};if(!sent){val id=c.dequeueInputBuffer(0);if(id>=0){val b=c.getInputBuffer(id)?:error("No AAC input");b.clear();val n=minOf((src.frames-cursor), (b.remaining()/4).toLong(),4096L).toInt();if(cursor<src.frames)check(n>0);if(n>0)src.read(b,n);sent=cursor==src.frames;c.queueInputBuffer(id,0,n*4,cursor*1000000L/48000,if(sent)MediaCodec.BUFFER_FLAG_END_OF_STREAM else 0);cursor+=n;last=SystemClock.elapsedRealtime()}}
                    val id=c.dequeueOutputBuffer(info,10000);if(id==MediaCodec.INFO_OUTPUT_FORMAT_CHANGED){check(!muxStarted);track=m.addTrack(c.outputFormat);m.start();muxStarted=true;last=SystemClock.elapsedRealtime();continue};if(id<0)continue
                    try{last=SystemClock.elapsedRealtime();end=info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM!=0;if(info.size>0&&info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG==0){check(muxStarted);val b=c.getOutputBuffer(id)?:error("No AAC output");b.position(info.offset);b.limit(info.offset+info.size);m.writeSampleData(track,b,info);written++}}finally{c.releaseOutputBuffer(id,false)}
                };check(sent&&cursor==src.frames&&written>0&&muxStarted);m.stop();muxStarted=false
            }finally{try{if(muxStarted)mux?.stop()}catch(_:Exception){};try{mux?.release()}catch(_:Exception){};try{if(started)c.stop()}finally{c.release()}}
        }
    }
    // Reuse native encoded tracks without recompression; chronological interleave.
    private fun mux(video:File,audio:File,out:File,cancel:File,count:Int){val v=MediaExtractor();val a=MediaExtractor();var mux:MediaMuxer?=null;var started=false
        try{v.setDataSource(video.path);a.setDataSource(audio.path);require(v.trackCount==1&&a.trackCount==1);v.selectTrack(0);a.selectTrack(0);val m=MediaMuxer(out.path,MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4);mux=m;val vt=m.addTrack(v.getTrackFormat(0));val at=m.addTrack(a.getTrackFormat(0));m.start();started=true
            val b=ByteBuffer.allocateDirect(32*1024*1024);val info=MediaCodec.BufferInfo();var frames=0;var packets=0
            while(v.sampleTime>=0||a.sampleTime>=0){checkCancel(cancel);val useV=a.sampleTime<0||(v.sampleTime>=0&&v.sampleTime<=a.sampleTime);val src=if(useV)v else a;b.clear();val n=src.readSampleData(b,0);check(n>0&&n<=b.capacity());info.set(0,n,src.sampleTime,if(src.sampleFlags and MediaExtractor.SAMPLE_FLAG_SYNC!=0)MediaCodec.BUFFER_FLAG_KEY_FRAME else 0);b.position(0);b.limit(n);m.writeSampleData(if(useV)vt else at,b,info);if(useV)frames++ else packets++;src.advance()}
            check(frames==count&&packets>0);m.stop();started=false
        }finally{try{if(started)mux?.stop()}catch(_:Exception){};try{mux?.release()}finally{v.release();a.release()}}
    }
    fun encode(frames:String,wave:String,output:String,cancelPath:String,w:Int,h:Int,fps:Int,count:Int,hevc:Boolean){val dir=File(frames);val wav=File(wave);val out=File(output);val cancel=File(cancelPath);require(dir.isDirectory&&wav.isFile&&!out.exists()&&w in 16..4096&&h in 16..4096&&w%2==0&&h%2==0&&fps in listOf(24,25,30,48,50,60,120)&&count>0)
        val v=File(out.parentFile,"video-only.mp4");val a=File(out.parentFile,"audio-only.m4a");var success=false
        try{encodeVideo(dir,v,cancel,w,h,fps,count,if(hevc)MediaFormat.MIMETYPE_VIDEO_HEVC else MediaFormat.MIMETYPE_VIDEO_AVC);audio(wav,a,cancel);mux(v,a,out,cancel,count);checkCancel(cancel);success=true}finally{v.delete();a.delete();if(!success)out.delete()}
    }
}
