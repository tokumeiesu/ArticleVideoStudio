import java.io.Closeable
import java.net.Socket
import java.util.ArrayDeque

/** Bounded async publication. Only this worker calls TagWriter / RTMP. No retry
 * or dependency dropping: on overflow detach the network; retain local MP4. */
internal class AvsLivePublish363(
    formats:List<AvsEncodedJournal359.Format>,
    private val connect:((Socket)->Unit)->AvsRtmpPublisher362,
    private val maxPackets:Int=120,private val maxBytes:Long=16L*1024*1024
):Closeable {
    private val lock=java.lang.Object()
    private val queue=ArrayDeque<AvsEncodedJournal359.Sample>()
    private var bytes=0L;private var ending=false;private var cancelled=false
    private var socket:Socket?=null
    @Volatile var failed=false;private set
    private fun register(s:Socket){synchronized(lock){if(cancelled){s.close();error("Publication cancelled")};socket=s}}
    private fun detach(){val s=synchronized(lock){failed=true;cancelled=true;queue.clear();bytes=0;lock.notifyAll();socket};runCatching{s?.close()}}
    private val worker=Thread({
        try{
            connect(::register).use{p->
                AvsEnhancedFlv360.TagWriter(formats,p::tag).use{writer->
                    val merge=AvsEnhancedFlv360.Interleaver(writer::append)
                    while(true){
                        val sample=synchronized(lock){
                            while(queue.isEmpty()&&!ending&&!cancelled)lock.wait()
                            if(cancelled)null else queue.pollFirst()?.also{bytes-=it.bytes.size}
                        }?:break
                        merge.append(sample)
                    }
                    if(synchronized(lock){!cancelled})merge.finish()
                }
            }
        }catch(_:Exception){detach()}
        finally{synchronized(lock){socket=null;queue.clear();bytes=0;lock.notifyAll()}}
    },"avs-live-publish").apply{isDaemon=true;start()}
    fun offer(s:AvsEncodedJournal359.Sample){
        val overflow=synchronized(lock){
            if(ending||cancelled)return
            if(queue.size>=maxPackets||bytes+s.bytes.size>maxBytes)true else {queue.addLast(s);bytes+=s.bytes.size;lock.notifyAll();false}
        }
        if(overflow)detach()
    }
    /** Final drain bounded independently of socket write latency. */
    fun finish():Boolean{
        synchronized(lock){ending=true;lock.notifyAll()}
        worker.join(5000)
        if(worker.isAlive){detach();worker.join(1000)}
        return !failed&&!worker.isAlive
    }
    override fun close(){
        val s=synchronized(lock){cancelled=true;queue.clear();bytes=0;lock.notifyAll();socket}
        runCatching{s?.close()};worker.join(1000)
    }
    companion object {
        fun youtube(formats:List<AvsEncodedJournal359.Format>,key:String):AvsLivePublish363{
            require(key.matches(Regex("[A-Za-z0-9_-]{8,256}")))
            val codec=if(formats[0].mime=="video/hevc")"hvc1" else "av01"
            return AvsLivePublish363(formats,{register->AvsRtmpPublisher362.open("a.rtmps.youtube.com",443,"live2",key,codec,onSocket=register)})
        }
    }
}
