import java.io.*
fun main(args:Array<String>){
    val host=args[0];val port=args[1].toInt();val codec=args[2];val tls=args[3]=="tls"
    val file=File(args[4]);val client=AvsRtmpPublisher362.open(host,port,"live","test",codec,tls)
    client.use { p->
        var writer:AvsEnhancedFlv360.TagWriter?=null
        val merge=AvsEnhancedFlv360.Interleaver({s->writer!!.append(s)})
        val result=AvsEncodedJournal359.read(file,{writer=AvsEnhancedFlv360.TagWriter(it,p::tag)},merge::append)
        merge.finish();writer!!.close();check(result.video==60L);Thread.sleep(300)
        println("PASS: sent ${result.video} video / ${result.audio} audio")
    }
}
