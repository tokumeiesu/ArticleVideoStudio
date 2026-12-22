import java.io.*
import java.nio.ByteBuffer
import java.util.zip.CRC32

/** A bounded-record, streaming recovery journal; NOT an MP4 container. */
internal object AvsEncodedJournal359 {
    private const val MAGIC=0x41565339
    private const val VERSION=1
    const val MAX_SAMPLE=8*1024*1024
    private const val MAX_FORMAT=1024*1024
    private const val MAX_RECORD=MAX_SAMPLE+17
    data class Format(val mime:String,val ints:Map<String,Int>,val csd:Map<String,ByteArray>)
    data class Sample(val track:Int,val pts:Long,val flags:Int,val bytes:ByteArray)
    data class Result(val video:Long,val audio:Long,val incompleteTail:Boolean)
    private val keys=setOf("width","height","sample-rate","channel-count","profile","level","bitrate","frame-rate","color-standard","color-range","color-transfer","aac-profile","max-input-size")
    private fun validate(f:Format,i:Int){
        require(if(i==0) f.mime in setOf("video/hevc","video/av01") else f.mime=="audio/mp4a-latm")
        require(f.ints.keys.all{it in keys}&&f.csd.keys.all{it in setOf("csd-0","csd-1","csd-2")}&&f.csd.values.sumOf{it.size}<=MAX_FORMAT/2)
        if(i==0)require((f.ints["width"]?:0) in 64..1920&&(f.ints["height"]?:0) in 64..1920)
        else require(f.ints["sample-rate"]==48000&&f.ints["channel-count"]==2)
    }
    private fun formatBytes(fs:List<Format>):ByteArray{
        require(fs.size==2);val b=ByteArrayOutputStream();DataOutputStream(b).use{o->
            fs.forEachIndexed{i,f->validate(f,i);o.writeUTF(f.mime);o.writeInt(f.ints.size);f.ints.toSortedMap().forEach{(k,v)->o.writeUTF(k);o.writeInt(v)};o.writeInt(f.csd.size);f.csd.toSortedMap().forEach{(k,v)->o.writeUTF(k);o.writeInt(v.size);o.write(v)}}
        };return b.toByteArray()
    }
    private fun formats(raw:ByteArray):List<Format>{
        val d=DataInputStream(ByteArrayInputStream(raw));val fs=(0..1).map{i->
            val mime=d.readUTF();val n=d.readInt();require(n in 0..keys.size);val ints=linkedMapOf<String,Int>();repeat(n){val k=d.readUTF();require(k in keys&&!ints.containsKey(k));ints[k]=d.readInt()}
            val count=d.readInt();require(count in 0..3);val csd=linkedMapOf<String,ByteArray>();repeat(count){val k=d.readUTF();val size=d.readInt();require(size in 1..MAX_FORMAT/2&&size<=d.available()&&!csd.containsKey(k));csd[k]=ByteArray(size).also{d.readFully(it)}}
            Format(mime,ints,csd).also{validate(it,i)}
        };require(d.available()==0);return fs
    }
    private fun crc(bytes:ByteArray)=CRC32().apply{update(bytes)}.value.toInt()
    class Writer(file:File,fs:List<Format>):Closeable{
        private val raw:FileOutputStream
        private val out:DataOutputStream
        private var lastSync=System.nanoTime()
        private var closed=false
        private val last=longArrayOf(-1,-1)
        private val counts=longArrayOf(0,0)
        init{
            val header=formatBytes(fs);require(header.size<=MAX_FORMAT)
            check(file.createNewFile()){"Recovery journal already exists"}
            raw=FileOutputStream(file);out=DataOutputStream(BufferedOutputStream(raw,64*1024))
            try{out.writeInt(MAGIC);out.writeInt(VERSION);out.writeInt(header.size);out.writeInt(crc(header));out.write(header);sync()}catch(e:Exception){runCatching{out.close()};throw e}
        }
        private fun sync(){out.flush();raw.fd.sync();lastSync=System.nanoTime()}
        fun append(s:Sample){
            check(!closed);require(s.track in 0..1&&s.pts>=0&&s.pts>=last[s.track]&&s.flags in 0..1&&s.bytes.size in 1..MAX_SAMPLE)
            require(s.track!=0||counts[0]>0||s.flags and 1!=0){"First video sample is not a keyframe"}
            val header=ByteBuffer.allocate(17).put(s.track.toByte()).putLong(s.pts).putInt(s.flags).putInt(s.bytes.size).array()
            val checksum=CRC32().apply{update(header);update(s.bytes)}.value.toInt()
            out.writeInt(header.size+s.bytes.size);out.writeInt(checksum);out.write(header);out.write(s.bytes)
            last[s.track]=s.pts;counts[s.track]++
            if(System.nanoTime()-lastSync>=1_000_000_000L)sync()
        }
        override fun close(){if(!closed){closed=true;try{sync()}finally{out.close()}}}
    }
    /** Ignore only a physically truncated final record; fail closed on CRC/schema corruption. */
    fun read(file:File,onFormats:(List<Format>)->Unit,onSample:(Sample)->Unit):Result{
        RandomAccessFile(file,"r").use{d->
            val end=d.length();require(end>=16&&d.readInt()==MAGIC&&d.readInt()==VERSION){"Invalid recovery journal"}
            val size=d.readInt();val checksum=d.readInt();require(size in 1..MAX_FORMAT&&size.toLong()<=end-d.filePointer){"Incomplete recovery header"}
            val header=ByteArray(size);d.readFully(header);require(crc(header)==checksum){"Recovery header CRC mismatch"};onFormats(formats(header))
            val last=longArrayOf(-1,-1);val counts=longArrayOf(0,0);var truncated=false
            while(d.filePointer<end){
                if(end-d.filePointer<8){truncated=true;break}
                val n=d.readInt();val expected=d.readInt();require(n in 18..MAX_RECORD){"Invalid recovery record length"}
                if(n.toLong()>end-d.filePointer){truncated=true;break}
                val h=ByteArray(17);d.readFully(h);val b=ByteBuffer.wrap(h);val track=b.get().toInt();val pts=b.long;val flags=b.int;val length=b.int
                require(track in 0..1&&pts>=0&&pts>=last[track]&&flags in 0..1&&length==n-17){"Invalid recovery packet"}
                val data=ByteArray(length);d.readFully(data);require(CRC32().apply{update(h);update(data)}.value.toInt()==expected){"Recovery packet CRC mismatch"}
                require(track!=0||counts[0]>0||flags and 1!=0){"Recovery has no initial keyframe"}
                onSample(Sample(track,pts,flags,data));last[track]=pts;counts[track]++
            }
            require(counts.all{it>0}){"Both audio and video are required for recovery"}
            return Result(counts[0],counts[1],truncated)
        }
    }
}
