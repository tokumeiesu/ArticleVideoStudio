import java.io.*
import java.util.PriorityQueue

/** Enhanced FLV framing for ordered, non-reordered encoded samples. No network. */
internal object AvsEnhancedFlv360 {
    private fun u(b:Byte)=b.toInt() and 255
    private fun prefix(a:ByteArray,i:Int):Int=when {
        i+4<=a.size&&a[i]==0.toByte()&&a[i+1]==0.toByte()&&a[i+2]==0.toByte()&&a[i+3]==1.toByte()->4
        i+3<=a.size&&a[i]==0.toByte()&&a[i+1]==0.toByte()&&a[i+2]==1.toByte()->3
        else->0
    }
    private fun annex(a:ByteArray):List<ByteArray>{
        var i=0;val ns=ArrayList<ByteArray>();require(prefix(a,0)>0){"HEVC Annex B start code required"}
        while(i<a.size){val p=prefix(a,i);require(p>0);val start=i+p;i=start
            while(i<a.size&&prefix(a,i)==0)i++
            var end=i;while(end>start&&a[end-1]==0.toByte())end--
            require(end-start>=2&&ns.size<4096);ns.add(a.copyOfRange(start,end))
        };return ns
    }
    private fun type(a:ByteArray):Int {require(a.size>=2&&(u(a[0]) and 128)==0&&(u(a[1]) and 7)!=0);return (u(a[0]) shr 1) and 63}
    private class Bits(private val a:ByteArray){var pos=0
        fun read(n:Int):Int{require(n in 0..31&&pos+n<=a.size*8);var x=0;repeat(n){x=(x shl 1) or ((u(a[pos/8]) shr (7-pos%8)) and 1);pos++};return x}
        fun skip(n:Int){require(n>=0&&pos+n<=a.size*8);pos+=n}
        fun ue():Int{var zeros=0;while(read(1)==0){zeros++;require(zeros<=24)};return (1 shl zeros)-1+read(zeros)}
    }
    private fun rbsp(n:ByteArray):ByteArray {val o=ByteArrayOutputStream();var z=0;for(i in 2 until n.size){val b=u(n[i]);if(z>=2&&b==3){require(i+1<n.size&&u(n[i+1])<=3);z=0;continue};o.write(b);z=if(b==0)z+1 else 0};return o.toByteArray()}
    private fun hvcc(ns:List<ByteArray>):ByteArray{
        val groups=listOf(32,33,34).map{t->ns.filter{type(it)==t}};require(groups.all{it.isNotEmpty()&&it.size<=64});require(groups[1].size==1){"Multiple HEVC SPS not supported"}
        val s=Bits(rbsp(groups[1].single()));s.skip(4);val layers=s.read(3);require(layers<=6);val nested=s.read(1);val ptl=ByteArray(12){s.read(8).toByte()}
        val sub=List(layers){s.read(1) to s.read(1)};if(layers>0)s.skip((8-layers)*2)
        sub.forEach{(p,l)->if(p==1)s.skip(88);if(l==1)s.skip(8)}
        s.ue();val chroma=s.ue();require(chroma in 0..3);if(chroma==3)s.skip(1);s.ue();s.ue();if(s.read(1)==1)repeat(4){s.ue()};val luma=s.ue();val chromaDepth=s.ue();require(luma in 0..7&&chromaDepth in 0..7)
        val b=ByteArrayOutputStream();DataOutputStream(b).use{o->o.writeByte(1);o.write(ptl);o.writeShort(0xf000);o.writeByte(0xfc);o.writeByte(0xfc or chroma);o.writeByte(0xf8 or luma);o.writeByte(0xf8 or chromaDepth);o.writeShort(0);o.writeByte(((layers+1) shl 3) or (nested shl 2) or 3);o.writeByte(3)
            groups.forEachIndexed{i,g->o.writeByte(0x80 or (32+i));o.writeShort(g.size);g.forEach{n->require(n.size<=65535);o.writeShort(n.size);o.write(n)}}};return b.toByteArray()
    }
    private fun checkHvcc(c:ByteArray):Int{
        require(c.size>=23&&u(c[0])==1);val len=(u(c[21]) and 3)+1;require(len!=3)
        val d=DataInputStream(ByteArrayInputStream(c,23,c.size-23));val types=mutableSetOf<Int>();repeat(u(c[22])){val t=d.readUnsignedByte() and 63;val n=d.readUnsignedShort();require(n in 1..4096);repeat(n){val sz=d.readUnsignedShort();require(sz in 2..d.available());val nal=ByteArray(sz);d.readFully(nal);require(type(nal)==t)};types.add(t)};require(d.available()==0&&types.containsAll(listOf(32,33,34)));return len
    }
    private fun lengthPrefixed(a:ByteArray,len:Int):ByteArray{
        val d=DataInputStream(ByteArrayInputStream(a));val b=ByteArrayOutputStream();DataOutputStream(b).use{o->var count=0;while(d.available()>0){require(d.available()>=len&&++count<=4096);var n=0L;repeat(len){n=(n shl 8) or d.readUnsignedByte().toLong()};require(n in 2L..d.available().toLong());val nal=ByteArray(n.toInt());d.readFully(nal);type(nal);o.writeInt(nal.size);o.write(nal)}};return b.toByteArray()
    }
    private fun annexSample(a:ByteArray):ByteArray{val b=ByteArrayOutputStream();DataOutputStream(b).use{o->annex(a).forEach{n->type(n);o.writeInt(n.size);o.write(n)}};return b.toByteArray()}
    /** AV1 low-overhead sized sequence OBUs -> AV1CodecConfigurationRecord. */
    internal fun av1Config(c:ByteArray):ByteArray {
        require(c.size in 1..512*1024)
        if(u(c[0])==0x81){require(c.size>=4);return c.copyOf()}
        var pos=0;var sequence:ByteArray?=null;var payload:ByteArray?=null
        val metadata=ByteArrayOutputStream();var count=0
        while(pos<c.size){
            require(++count<=4096);val start=pos;val header=u(c[pos++]);val kind=(header shr 3) and 15
            require(header and 0x81==0&&header and 2!=0){"AV1 requires sized low-overhead OBUs"}
            if(header and 4!=0){require(pos<c.size);require(u(c[pos++]) and 7==0)}
            var size=0L;var done=false
            for(i in 0..7){require(pos<c.size);val b=u(c[pos++]);size=size or ((b and 127).toLong() shl (7*i));if(b and 128==0){done=true;break}}
            require(done&&size<=c.size-pos);val end=pos+size.toInt()
            when(kind){
                1->{require(sequence==null&&size>0){"Exactly one AV1 sequence header required"};sequence=c.copyOfRange(start,end);payload=c.copyOfRange(pos,end)}
                5->{metadata.write(c,start,end-start)}
                2->{require(size==0L)}
                15->{}
                else->error("Unexpected AV1 configuration OBU type $kind")
            };pos=end
        }
        val raw=payload?:error("Missing AV1 sequence header");val b=Bits(raw);val profile=b.read(3);require(profile in 0..2)
        val still=b.read(1);val reduced=b.read(1)==1;require(!reduced||still==1)
        var level=0;var tier=0
        if(reduced)level=b.read(5) else {
            var delayBits=0
            if(b.read(1)==1){
                b.skip(64)
                if(b.read(1)==1){var zeros=0;while(b.read(1)==0){require(++zeros<32)};b.skip(zeros)}
                if(b.read(1)==1){delayBits=b.read(5)+1;b.skip(42)}
            }
            val initial=b.read(1)==1;val ops=b.read(5)+1
            repeat(ops){i->b.skip(12);val l=b.read(5);val t=if(l>7)b.read(1) else 0;if(i==0){level=l;tier=t}
                if(delayBits>0&&b.read(1)==1)b.skip(delayBits*2+1)
                if(initial&&b.read(1)==1)b.skip(4)
            }
        }
        val wb=b.read(4)+1;val hb=b.read(4)+1;b.skip(wb+hb)
        if(!reduced&&b.read(1)==1)b.skip(7)
        b.skip(3)
        if(!reduced){b.skip(4);val order=b.read(1)==1;if(order)b.skip(2)
            val screen=if(b.read(1)==1)2 else b.read(1);if(screen>0&&b.read(1)==0)b.skip(1)
            if(order)b.skip(3)
        }
        b.skip(3);val high=b.read(1);val twelve=if(profile==2&&high==1)b.read(1) else 0
        val mono=if(profile==1)0 else b.read(1);var cp=2;var tc=2;var mc=2
        if(b.read(1)==1){cp=b.read(8);tc=b.read(8);mc=b.read(8)}
        var x=0;var y=0;var chroma=0
        if(mono==1){b.skip(1);x=1;y=1}
        else {
            if(!(cp==1&&tc==13&&mc==0)){
                b.skip(1)
                when(profile){0->{x=1;y=1};1->{};2->{x=if(twelve==1)b.read(1) else 1;y=if(twelve==1&&x==1)b.read(1) else 0}}
                if(x==1&&y==1)chroma=b.read(2)
            };b.skip(1)
        }
        b.skip(1)
        require(b.read(1)==1){"Missing AV1 trailing bit"}
        while(b.pos<raw.size*8)require(b.read(1)==0){"Invalid AV1 trailing bits"}
        return byteArrayOf(0x81.toByte(),((profile shl 5) or level).toByte(),((tier shl 7) or (high shl 6) or (twelve shl 5) or (mono shl 4) or (x shl 3) or (y shl 2) or chroma).toByte(),0)+sequence!!+metadata.toByteArray()
    }
    private fun config(f:AvsEncodedJournal359.Format):Pair<ByteArray,Int>{
        val c=f.csd["csd-0"]?:error("Missing video configuration")
        if(f.mime=="video/av01")return av1Config(c) to 0
        if(prefix(c,0)>0)return hvcc(f.csd.toSortedMap().values.flatMap(::annex)) to 0
        val len=checkHvcc(c);return c.copyOf().also{it[21]=(u(it[21]) or 3).toByte()} to len
    }
    /** Emits RTMP audio/video message bodies; consumer owns transport and backpressure. */
    class TagWriter(formats:List<AvsEncodedJournal359.Format>,private val emit:(Int,Long,ByteArray)->Unit):Closeable {
        private val hevc=formats[0].mime=="video/hevc";private val fourcc=if(hevc)"hvc1" else "av01"
        private val cfg=config(formats[0]);private val last=longArrayOf(-1,-1);private var started=false;private var closed=false
        init {require(formats.size==2&&formats[0].mime in setOf("video/hevc","video/av01")&&formats[1].mime=="audio/mp4a-latm")
            val a=formats[1].csd["csd-0"]?:error("Missing AAC configuration");require(a.size in 2..64&&u(a[0])==0x11&&(u(a[1]) and 0xf8)==0x90){"AAC-LC 48 kHz stereo required"}
            tag(9,0,byteArrayOf(0x90.toByte())+fourcc.toByteArray(Charsets.US_ASCII)+cfg.first);tag(8,0,byteArrayOf(0xaf.toByte(),0)+a)
        }
        private fun tag(type:Int,ms:Long,body:ByteArray){require(ms in 0..0xffffffffL&&body.size in 1..0xffffff);emit(type,ms,body)}
        fun append(s:AvsEncodedJournal359.Sample){check(!closed);require(s.track in 0..1&&s.pts>=0&&s.pts>=last[s.track]&&s.flags in 0..1&&s.bytes.size in 1..AvsEncodedJournal359.MAX_SAMPLE)
            val t=s.pts/1000;val key=s.flags and 1!=0
            if(s.track==0){require(started||key);val data=if(!hevc)s.bytes else if(cfg.second==0)annexSample(s.bytes) else lengthPrefixed(s.bytes,cfg.second)
                tag(9,t,byteArrayOf(((if(key)0x90 else 0xa0) or (if(hevc)3 else 1)).toByte())+fourcc.toByteArray(Charsets.US_ASCII)+data);started=true
            }else tag(8,t,byteArrayOf(0xaf.toByte(),1)+s.bytes)
            last[s.track]=s.pts
        }
        override fun close(){closed=true}
    }
    class Writer(output:OutputStream,formats:List<AvsEncodedJournal359.Format>):Closeable {
        private val out=DataOutputStream(output)
        private val tags:TagWriter
        init{out.writeBytes("FLV");out.writeByte(1);out.writeByte(5);out.writeInt(9);out.writeInt(0);tags=TagWriter(formats,::tag)}
        private fun int24(n:Int){out.writeByte(n shr 16);out.writeByte(n shr 8);out.writeByte(n)}
        private fun tag(type:Int,ms:Long,body:ByteArray){require(ms in 0..0xffffffffL&&body.size in 1..0xffffff);out.writeByte(type);int24(body.size);int24(ms.toInt());out.writeByte((ms ushr 24).toInt());int24(0);out.write(body);out.writeInt(11+body.size)}
        fun append(s:AvsEncodedJournal359.Sample)=tags.append(s)
        override fun close(){tags.close();out.flush()}
    }
    /** Ordered sample merge; fail closed on overflow instead of dropping dependencies. */
    class Interleaver(private val emit:(AvsEncodedJournal359.Sample)->Unit,private val maxPackets:Int=512,private val maxBytes:Long=16L*1024*1024){
        private val latest=longArrayOf(-1,-1)
        private val queue=PriorityQueue<AvsEncodedJournal359.Sample>(compareBy<AvsEncodedJournal359.Sample>{it.pts}.thenBy{it.track})
        private var bytes=0L;private var done=false;private var failed=false
        private fun flush(limit:Long){while(queue.isNotEmpty()&&queue.peek().pts<=limit){val s=queue.remove();bytes-=s.bytes.size;emit(s)}}
        fun append(s:AvsEncodedJournal359.Sample){check(!done&&!failed);try{require(s.track in 0..1&&s.pts>=0&&s.pts>=latest[s.track]);require(s.bytes.size in 1..AvsEncodedJournal359.MAX_SAMPLE);latest[s.track]=s.pts;queue.add(s);bytes+=s.bytes.size;flush(minOf(latest[0],latest[1]));require(queue.size<=maxPackets&&bytes<=maxBytes){"Packet interleave buffer exceeded"}}catch(e:Exception){failed=true;queue.clear();bytes=0;throw e}}
        fun finish(){check(!done&&!failed);done=true;try{flush(Long.MAX_VALUE)}finally{queue.clear();bytes=0}}
    }
    /** Offline export only. Bounded timestamp merge, no re-encoding, no network. */
    fun export(source:File,destination:File):AvsEncodedJournal359.Result{
        require(source.isFile&&source.name.endsWith(".mp4.avsrec")&&destination.extension.equals("flv",true)&&source.canonicalFile.parentFile==destination.canonicalFile.parentFile)
        check(destination.createNewFile()){"FLV already exists"};var success=false
        try {FileOutputStream(destination).use{raw->BufferedOutputStream(raw,64*1024).use{out->
            var writer:Writer?=null;val merge=Interleaver({ s->writer!!.append(s) })
            val result=AvsEncodedJournal359.read(source,{writer=Writer(out,it)},merge::append)
            merge.finish();writer!!.close();out.flush();raw.fd.sync();success=true;return result
        }}}finally{if(!success)destination.delete()}
    }
}
