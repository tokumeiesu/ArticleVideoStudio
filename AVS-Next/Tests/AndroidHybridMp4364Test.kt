import java.io.File
fun main(args:Array<String>){
 val d=File(args[0]);val mime=args[1];val file=File(d,"test.mp4")
 val fs=listOf(AvsEncodedJournal359.Format(mime,mapOf("width" to 160,"height" to 96),mapOf("csd-0" to File(d,"video.csd").readBytes())),AvsEncodedJournal359.Format("audio/mp4a-latm",mapOf("sample-rate" to 48000,"channel-count" to 2),mapOf("csd-0" to File(d,"audio.csd").readBytes())))
 val writer=AvsHybridMp4364(file,fs,30);val counts=longArrayOf(0,0)
 File(d,"packets.txt").forEachLine{line->val a=line.split(' ');val i=a[0].toInt();val pts=counts[i]++*(if(i==0)1 else 1024)*1000000/(if(i==0)30 else 48000);writer.append(AvsEncodedJournal359.Sample(i,pts,a[2].toInt(),File(d,a[3]).readBytes()))}
 if(args.size>2&&args[2]=="crash") {java.io.RandomAccessFile(file,"rw").use{it.fd.sync()};Runtime.getRuntime().halt(0)}
 file.copyTo(File(d,"fragmented.mp4"));writer.finish();writer.close();check(runCatching{AvsHybridMp4364(file,fs,30)}.isFailure)
 println("PASS: $mime ${counts.contentToString()}")
}
