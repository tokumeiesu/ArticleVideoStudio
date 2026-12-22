import java.io.*
import java.net.*
import java.security.SecureRandom
import javax.net.ssl.SSLSocket
import javax.net.ssl.SSLSocketFactory

/** Blocking RTMP publisher. Use a dedicated worker, never the codec/UI thread.
 * Plain RTMP is permitted only for loopback tests. No credentials in diagnostics.
 */
internal class AvsRtmpPublisher362 private constructor(private val socket:Socket):Closeable {
    private val input=DataInputStream(BufferedInputStream(socket.getInputStream()))
    private val output=DataOutputStream(BufferedOutputStream(socket.getOutputStream()))
    private var chunkOut=128;private var chunkIn=128;private var stream=0
    private var received=0L;private var acked=0L;private var ackWindow=0L
    @Volatile private var closed=false
    @Volatile private var failed=false
    private var reader:Thread?=null
    private data class Message(val type:Int,val stream:Int,val time:Long,val body:ByteArray)
    private class Chunk(var time:Long=0,var delta:Long=0,var length:Int=0,var type:Int=0,var stream:Int=0,var extended:Boolean=false,var fmt:Int=0,var data:ByteArray?=null,var used:Int=0)
    private val chunks=HashMap<Int,Chunk>()
    private fun byte():Int{val x=input.readUnsignedByte();received++;return x}
    private fun uint(n:Int):Long{var x=0L;repeat(n){x=(x shl 8) or byte().toLong()};return x}
    private fun int24(n:Int){output.writeByte(n ushr 16);output.writeByte(n ushr 8);output.writeByte(n)}
    @Synchronized private fun send(type:Int,id:Int,ms:Long,body:ByteArray,cs:Int=3){
        check(!closed&&!failed);require(cs in 2..63&&ms in 0..0xffffffffL&&body.size<=0xffffff)
        val ext=ms>=0xffffff;output.writeByte(cs);int24(if(ext)0xffffff else ms.toInt());int24(body.size);output.writeByte(type);output.writeInt(Integer.reverseBytes(id));if(ext)output.writeInt(ms.toInt())
        var p=0;while(p<body.size){if(p>0){output.writeByte(0xc0 or cs);if(ext)output.writeInt(ms.toInt())};val n=minOf(chunkOut,body.size-p);output.write(body,p,n);p+=n};output.flush()
    }
    private fun intBody(x:Long)=ByteArrayOutputStream().also{DataOutputStream(it).writeInt(x.toInt())}.toByteArray()
    private fun readMessage():Message{
        while(true){
            val b=byte();val f=b ushr 6;var id=b and 63
            if(id==0)id=64+byte() else if(id==1)id=64+byte()+256*byte()
            require(id in 2..65599)
            val c=chunks[id]?:Chunk().also{require(chunks.size<64&&f==0);chunks[id]=it}
            val continuing=c.data!=null
            require(!continuing||f==3){"Incomplete RTMP message"}
            if(f!=3){
                val t=uint(3);c.extended=t==0xffffffL
                if(f<=1){c.length=uint(3).toInt();c.type=byte();require(c.length<=1024*1024)}
                if(f==0)c.stream=Integer.reverseBytes(uint(4).toInt())
                val v=if(c.extended)uint(4) else t
                if(f==0){c.time=v;c.delta=0}else{c.delta=v;c.time=(c.time+v) and 0xffffffffL};c.fmt=f
            }else{if(c.extended)uint(4);if(!continuing&&c.fmt!=0)c.time=(c.time+c.delta) and 0xffffffffL}
            if(!continuing){require(chunks.values.sumOf{it.data?.size?:0}+c.length<=4*1024*1024);c.data=ByteArray(c.length);c.used=0}
            val a=c.data!!;val n=minOf(chunkIn,a.size-c.used);input.readFully(a,c.used,n);received+=n;c.used+=n
            if(ackWindow>0&&received-acked>=ackWindow){send(3,0,0,intBody(received),2);acked=received}
            if(c.used==a.size){c.data=null;return Message(c.type,c.stream,c.time,a)}
        }
    }
    private fun control(m:Message):Boolean{
        val d=DataInputStream(ByteArrayInputStream(m.body))
        when(m.type){
            1->{require(m.body.size==4);chunkIn=d.readInt();require(chunkIn in 1..1024*1024)}
            2->{require(m.body.size==4);chunks[d.readInt()]?.let{it.data=null;it.used=0}}
            3->{require(m.body.size==4)}
            5->{require(m.body.size==4);ackWindow=d.readInt().toLong() and 0xffffffffL;require(ackWindow>0)}
            6->{require(m.body.size==5);val w=d.readInt().toLong() and 0xffffffffL;d.readUnsignedByte();require(w>0);send(5,0,0,intBody(w),2)}
            4->{require(m.body.size>=2);val event=d.readUnsignedShort();if(event==6){require(m.body.size==6);send(4,0,0,byteArrayOf(0,7)+m.body.copyOfRange(2,6),2)}}
            else->return false
        };return true
    }
    private object Amf {
        fun encode(vararg args:Any?):ByteArray{val b=ByteArrayOutputStream();val d=DataOutputStream(b);args.forEach{write(d,it)};return b.toByteArray()}
        private fun text(d:DataOutputStream,s:String){val b=s.toByteArray(Charsets.UTF_8);require(b.size<=65535);d.writeShort(b.size);d.write(b)}
        private fun write(d:DataOutputStream,x:Any?){when(x){null->d.writeByte(5);is String->{d.writeByte(2);text(d,x)};is Boolean->{d.writeByte(1);d.writeBoolean(x)};is Number->{d.writeByte(0);d.writeDouble(x.toDouble())};is Map<*,*>->{d.writeByte(3);x.forEach{(k,v)->text(d,k as String);write(d,v)};d.writeShort(0);d.writeByte(9)};is List<*>->{d.writeByte(10);d.writeInt(x.size);x.forEach{write(d,it)}};else->error("Unsupported AMF")}}
        fun decode(a:ByteArray):List<Any?>{val d=DataInputStream(ByteArrayInputStream(a));val out=ArrayList<Any?>();while(d.available()>0){require(out.size<64);out.add(read(d,0))};return out}
        private fun string(d:DataInputStream,n:Int):String{require(n in 0..minOf(d.available(),65536));val b=ByteArray(n);d.readFully(b);return b.toString(Charsets.UTF_8)}
        private fun obj(d:DataInputStream,depth:Int):Map<String,Any?>{val m=LinkedHashMap<String,Any?>();repeat(256){val n=d.readUnsignedShort();if(n==0){require(d.readUnsignedByte()==9);return m};m[string(d,n)]=read(d,depth+1)};error("AMF object limit")}
        private fun read(d:DataInputStream,depth:Int):Any?{require(depth<12);return when(d.readUnsignedByte()){0->d.readDouble();1->d.readBoolean();2->string(d,d.readUnsignedShort());3->obj(d,depth);5,6->null;8->{d.readInt();obj(d,depth)};10->{val n=d.readInt();require(n in 0..256);List(n){read(d,depth+1)}};12->string(d,d.readInt());else->error("Unsupported AMF response")}}
    }
    private fun command(id:Int,vararg args:Any?)=send(20,id,0,Amf.encode(*args))
    private fun response():List<Any?>{while(true){val m=readMessage();if(control(m))continue;if(m.type==20)return Amf.decode(m.body);if(m.type==17){require(m.body.isNotEmpty()&&m.body[0]==0.toByte());return Amf.decode(m.body.copyOfRange(1,m.body.size))}}}
    private fun result(tx:Int):List<Any?>{repeat(128){val a=response();if((a.getOrNull(1) as? Number)?.toInt()==tx){check(a.firstOrNull()=="_result"){"RTMP command rejected"};return a}};error("RTMP response limit")}
    private fun code(a:List<Any?>):String?=a.mapNotNull{(it as? Map<*,*>)?.get("code") as? String}.lastOrNull()
    private fun start(app:String,key:String,tcUrl:String,codec:String){
        val c1=ByteArray(1536);SecureRandom().nextBytes(c1);java.util.Arrays.fill(c1,0,8,0.toByte());output.writeByte(3);output.write(c1);output.flush();require(input.readUnsignedByte()==3);val s1=ByteArray(1536);input.readFully(s1);output.write(s1);output.flush();val s2=ByteArray(1536);input.readFully(s2)
        require(s2.copyOfRange(8,1536).contentEquals(c1.copyOfRange(8,1536))){"RTMP handshake echo mismatch"}
        command(0,"connect",1,mapOf("app" to app,"type" to "nonprivate","flashVer" to "FMLE/3.0 (compatible; AVS)","tcUrl" to tcUrl,"objectEncoding" to 0,"fourCcList" to listOf(codec)))
        check(code(result(1))=="NetConnection.Connect.Success"){"RTMP connection rejected"}
        send(1,0,0,intBody(4096),2);chunkOut=4096
        command(0,"createStream",2,null);val r=result(2);stream=(r.getOrNull(3) as? Number)?.toInt()?:0;require(stream>0)
        command(stream,"publish",0,null,key,"live")
        var published=false
        repeat(128){if(!published){val a=response();if(a.firstOrNull()=="onStatus"){check(code(a)=="NetStream.Publish.Start"){"RTMP publish rejected"};published=true}else check(a.firstOrNull()!="_error"){"RTMP publish rejected"}}};check(published)
        socket.soTimeout=0
        reader=Thread({try{while(!closed){val m=readMessage();if(!control(m)&&m.type==20){val a=Amf.decode(m.body);if(a.firstOrNull()=="_error"||(a.firstOrNull()=="onStatus"&&code(a) !in setOf("NetStream.Publish.Start","NetStream.Data.Start")))error("RTMP server stopped publication")}}}catch(_:Exception){if(!closed){failed=true;runCatching{socket.close()}}}},"avs-rtmp-control").apply{isDaemon=true;start()}
    }
    fun tag(type:Int,ms:Long,body:ByteArray){require(type==8||type==9);try{send(type,stream,ms,body,if(type==8)4 else 6)}catch(_:Exception){close();throw IOException("RTMP output failed")}}
    override fun close(){closed=true;runCatching{socket.close()};if(Thread.currentThread()!=reader)runCatching{reader?.join(1000)}}
    companion object {
        fun open(host:String,port:Int,app:String,key:String,codec:String,tls:Boolean=true,onSocket:(Socket)->Unit={}):AvsRtmpPublisher362{
            require(codec in setOf("hvc1","av01")&&app.matches(Regex("[A-Za-z0-9_-]{1,64}"))&&key.length in 1..1024&&key.none{it.isWhitespace()||it.isISOControl()}&&port in 1..65535)
            require(host.matches(Regex("[A-Za-z0-9.-]{1,253}")));require(tls||host=="127.0.0.1")
            var s:Socket?=null
            try{val raw=Socket();s=raw;onSocket(raw);raw.connect(InetSocketAddress(host,port),5000);raw.soTimeout=5000;raw.tcpNoDelay=true
                if(tls){val ssl=(SSLSocketFactory.getDefault() as SSLSocketFactory).createSocket(raw,host,port,true) as SSLSocket;s=ssl;onSocket(ssl);ssl.sslParameters=ssl.sslParameters.apply{endpointIdentificationAlgorithm="HTTPS"};ssl.enabledProtocols=ssl.supportedProtocols.filter{it=="TLSv1.2"||it=="TLSv1.3"}.toTypedArray();ssl.startHandshake()}
                val client=AvsRtmpPublisher362(s);client.start(app,key,"${if(tls)"rtmps" else "rtmp"}://$host:$port/$app",codec);return client
            }catch(_:Exception){runCatching{s?.close()};throw IOException("RTMP connection or publish failed")}
        }
    }
}
