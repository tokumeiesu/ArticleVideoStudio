import java.io.File
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
fun main(args:Array<String>){
    val file=File(args[0]);var session:AvsLivePublish363?=null
    val overflow=args.size==1
    val entered=CountDownLatch(1);val release=CountDownLatch(1)
    val result=AvsEncodedJournal359.read(file,{formats->
        session=if(overflow)AvsLivePublish363(formats,{_->entered.countDown();release.await(10,TimeUnit.SECONDS);error("mock failure")},maxPackets=2) else AvsLivePublish363(formats,{register->AvsRtmpPublisher362.open("127.0.0.1",args[1].toInt(),"live","test",if(formats[0].mime=="video/hevc")"hvc1" else "av01",false,register)},maxPackets=512)
        if(overflow)check(entered.await(2,TimeUnit.SECONDS))
    },{s->session!!.offer(s)})
    val pub=session!!
    if(overflow){check(pub.failed);release.countDown();check(!pub.finish());println("PASS bounded overflow, producer continued ${result.video}/${result.audio}")}
    else {check(pub.finish());println("PASS async delivery ${result.video}/${result.audio}")}
    pub.close()
}
