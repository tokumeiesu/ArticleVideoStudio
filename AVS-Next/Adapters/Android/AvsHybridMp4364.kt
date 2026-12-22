import java.io.*

/** Single-file fragmented recording, then classic sample tables in place.
 * The reserved 16-byte free box becomes an extended mdat at commit.
 * Supports non-reordered constant-rate HEVC/AV1 and AAC-LC only. */
internal class AvsHybridMp4364(file:File,formats:List<AvsEncodedJournal359.Format>,private val fps:Int):Closeable {
    private fun bytes(block:DataOutputStream.()->Unit):ByteArray=ByteArrayOutputStream().let{b->DataOutputStream(b).use(block);b.toByteArray()}
    private fun box(type:String,vararg data:ByteArray)=bytes{writeInt(8+data.sumOf{it.size});writeBytes(type);data.forEach{write(it)}}
    private fun full(type:String,version:Int=0,flags:Int=0,block:DataOutputStream.()->Unit)=box(type,bytes{writeInt((version shl 24) or flags);block()})
    private fun DataOutputStream.zeros(n:Int){write(ByteArray(n))}
    private fun DataOutputStream.matrix(){writeInt(65536);writeInt(0);writeInt(0);writeInt(0);writeInt(65536);writeInt(0);writeInt(0);writeInt(0);writeInt(0x40000000)}
    private val hevc=formats[0].mime=="video/hevc"
    private val w=formats[0].ints.getValue("width");private val h=formats[0].ints.getValue("height")
    private val times=intArrayOf(fps,48000);private val delta=intArrayOf(1,1024)
    private val entries=Array(2){ArrayList<Entry>()};private data class Entry(val offset:Long,val size:Int,val key:Boolean)
    private var videoConfig=ByteArray(0);private var audioConfig=ByteArray(0)
    private var media:ByteArray?=null
    private val tags=AvsEnhancedFlv360.TagWriter(formats){type,_,body->
        if(type==9&&body[0].toInt() and 15==0)videoConfig=body.copyOfRange(5,body.size)
        else if(type==8&&body[1].toInt()==0)audioConfig=body.copyOfRange(2,body.size)
        else media=body.copyOfRange(if(type==9)5 else 2,body.size)
    }
    private val raw:RandomAccessFile;private val reserve:Long
    private var sequence=1;private var closed=false;private var finished=false;private var synced=System.nanoTime()
    init {
        require(formats.size==2&&fps in listOf(24,25,30,50,60)&&w in 64..1920&&h in 64..1920)
        require(videoConfig.isNotEmpty()&&audioConfig.isNotEmpty())
        check(file.createNewFile()){"MP4 already exists"}
        raw=RandomAccessFile(file,"rw")
        try{raw.write(box("ftyp",bytes{writeBytes("iso6");writeInt(1);writeBytes("iso6isommp41");writeBytes(if(hevc)"hev1" else "av01")}));reserve=raw.filePointer
            raw.write(box("free",ByteArray(8)));raw.write(moov(true));raw.fd.sync()
        }catch(e:Exception){raw.close();throw e}
    }
    private fun descriptor(tag:Int,data:ByteArray):ByteArray{require(data.size<128);return byteArrayOf(tag.toByte(),data.size.toByte())+data}
    private fun sampleEntry(i:Int):ByteArray=if(i==0)box(if(hevc)"hev1" else "av01",bytes{
        zeros(6);writeShort(1);zeros(16);writeShort(w);writeShort(h);writeInt(0x480000);writeInt(0x480000);writeInt(0);writeShort(1);zeros(32);writeShort(24);writeShort(-1)
    },box(if(hevc)"hvcC" else "av1C",videoConfig)) else {
        val dec=descriptor(4,bytes{writeByte(0x40);writeByte(0x15);zeros(3);writeInt(192000);writeInt(192000);write(descriptor(5,audioConfig))})
        val es=descriptor(3,bytes{writeShort(2);writeByte(0);write(dec);write(descriptor(6,byteArrayOf(2)))})
        box("mp4a",bytes{zeros(6);writeShort(1);zeros(8);writeShort(2);writeShort(16);zeros(4);writeInt(48000 shl 16)},full("esds"){write(es)})
    }
    private fun duration(i:Int)=entries[i].size.toLong()*delta[i]
    private fun movieDuration(i:Int)=(duration(i)*1000+times[i]-1)/times[i]
    private fun track(i:Int,fragment:Boolean):ByteArray{
        val count=if(fragment)0 else entries[i].size;val dur=if(fragment)0L else duration(i);val movie=if(fragment)0L else movieDuration(i)
        val tkhd=full("tkhd",1,7){writeLong(0);writeLong(0);writeInt(i+1);writeInt(0);writeLong(movie);zeros(8);writeShort(0);writeShort(0);writeShort(if(i==1)256 else 0);writeShort(0);matrix();writeInt(if(i==0)w shl 16 else 0);writeInt(if(i==0)h shl 16 else 0)}
        val mdhd=full("mdhd",1){writeLong(0);writeLong(0);writeInt(times[i]);writeLong(dur);writeShort(0x55c4);writeShort(0)}
        val hdlr=full("hdlr"){writeInt(0);writeBytes(if(i==0)"vide" else "soun");zeros(12);writeBytes(if(i==0)"Video" else "Sound");writeByte(0)}
        val stsd=full("stsd"){writeInt(1);write(sampleEntry(i))}
        val stts=full("stts"){writeInt(if(count==0)0 else 1);if(count>0){writeInt(count);writeInt(delta[i])}}
        val stsc=full("stsc"){writeInt(if(count==0)0 else 1);if(count>0){writeInt(1);writeInt(1);writeInt(1)}}
        val stsz=full("stsz"){writeInt(0);writeInt(count);if(!fragment)entries[i].forEach{writeInt(it.size)}}
        val co64=full("co64"){writeInt(count);if(!fragment)entries[i].forEach{writeLong(it.offset)}}
        val stss=if(i==0&&!fragment)full("stss"){writeInt(entries[i].count{it.key});entries[i].forEachIndexed{j,e->if(e.key)writeInt(j+1)}} else ByteArray(0)
        val stbl=box("stbl",stsd,stts,stsc,stsz,co64,stss)
        val dinf=box("dinf",full("dref"){writeInt(1);write(full("url ",0,1){})})
        val header=if(i==0)full("vmhd",0,1){zeros(8)} else full("smhd"){zeros(4)}
        return box("trak",tkhd,box("mdia",mdhd,hdlr,box("minf",header,dinf,stbl)))
    }
    private fun moov(fragment:Boolean):ByteArray{
        val mvhd=full("mvhd",1){writeLong(0);writeLong(0);writeInt(1000);writeLong(if(fragment)0 else maxOf(movieDuration(0),movieDuration(1)));writeInt(65536);writeShort(256);zeros(10);matrix();zeros(24);writeInt(3)}
        val mvex=if(fragment)box("mvex",*Array(2){i->full("trex"){writeInt(i+1);writeInt(1);writeInt(delta[i]);writeInt(0);writeInt(0)}}) else ByteArray(0)
        return box("moov",mvhd,track(0,fragment),track(1,fragment),mvex)
    }
    private fun fragment(i:Int,t:Long,size:Int,key:Boolean,offset:Int):ByteArray=box("moof",full("mfhd"){writeInt(sequence)},box("traf",full("tfhd",0,0x020000){writeInt(i+1)},full("tfdt",1){writeLong(t)},full("trun",0,0x701){writeInt(1);writeInt(offset);writeInt(delta[i]);writeInt(size);writeInt(if(i==1||key)0x02000000 else 0x01010000)}))
    fun append(s:AvsEncodedJournal359.Sample){
        check(!closed&&!finished);val i=s.track;require(i in 0..1);val list=entries[i];require(list.size<2_000_000){"MP4 index limit"}
        val t=duration(i);val expected=(t*1_000_000+times[i]/2)/times[i]
        require(s.pts>=0&&kotlin.math.abs(s.pts-expected)<=2){"Non-CFR or reordered MP4 timestamps"}
        media=null;tags.append(s);val data=media?:error("No encoded sample");val key=s.flags and 1!=0
        val draft=fragment(i,t,data.size,key,0);val moof=fragment(i,t,data.size,key,draft.size+8)
        raw.write(moof);raw.writeInt(data.size+8);raw.writeBytes("mdat");val pos=raw.filePointer;raw.write(data)
        list.add(Entry(pos,data.size,key));sequence++
        if(System.nanoTime()-synced>=1_000_000_000L){raw.fd.sync();synced=System.nanoTime()}
    }
    /** Commit only after the complete classic moov is durable. The prior
     * fragments and headers remain physically inside the new mdat payload. */
    fun finish(){check(!closed&&!finished&&entries.all{it.isNotEmpty()});val end=raw.filePointer
        raw.write(moov(false));raw.fd.sync();raw.seek(reserve);raw.writeInt(1);raw.writeBytes("mdat");raw.writeLong(end-reserve);raw.fd.sync();finished=true
    }
    override fun close(){if(!closed){closed=true;try{tags.close();raw.fd.sync()}finally{raw.close()}}}
}
