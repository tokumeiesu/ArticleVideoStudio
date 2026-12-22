import java.io.File
import java.io.RandomAccessFile
import kotlin.random.Random
fun main(args:Array<String>){
 if(args.isNotEmpty()){
  val file=File(args[1])
  if(args[0]=="crash"){
   val formats=listOf(AvsEncodedJournal359.Format("video/hevc",mapOf("width" to 768,"height" to 432),mapOf("csd-0" to byteArrayOf(1,2,3))),AvsEncodedJournal359.Format("audio/mp4a-latm",mapOf("sample-rate" to 48000,"channel-count" to 2),mapOf("csd-0" to byteArrayOf(0x11,0x90.toByte()))))
   val w=AvsEncodedJournal359.Writer(file,formats)
   w.append(AvsEncodedJournal359.Sample(0,0,1,byteArrayOf(1,2,3)))
   w.append(AvsEncodedJournal359.Sample(1,0,1,byteArrayOf(4,5)))
   Thread.sleep(1100)
   w.append(AvsEncodedJournal359.Sample(0,33333,0,byteArrayOf(6,7))) // triggers fsync
   w.append(AvsEncodedJournal359.Sample(1,21333,1,byteArrayOf(8,9))) // buffered only
   Runtime.getRuntime().halt(73) // no close, no shutdown hook
  }else{
   val samples=mutableListOf<AvsEncodedJournal359.Sample>();val result=AvsEncodedJournal359.read(file,{},samples::add)
   check(result.video==2L&&result.audio==1L&&samples.size==3&&!result.incompleteTail)
   check(samples[0].bytes.contentEquals(byteArrayOf(1,2,3))&&samples[1].bytes.contentEquals(byteArrayOf(4,5))&&samples[2].bytes.contentEquals(byteArrayOf(6,7)))
   println("PASS: abrupt JVM halt, three fsynced packets recovered, unsynced packet not fabricated")
  }
  return
 }

 val folder=kotlin.io.path.createTempDirectory("avs-journal359").toFile()
 try{
  val rand=Random(359);var tested=0
  for(mime in listOf("video/hevc","video/av01")){
   val f=File(folder,mime.replace('/','-')+".mp4.avsrec")
   val formats=listOf(AvsEncodedJournal359.Format(mime,mapOf("width" to 768,"height" to 432,"color-range" to 2),mapOf("csd-0" to byteArrayOf(1,2,3))),AvsEncodedJournal359.Format("audio/mp4a-latm",mapOf("sample-rate" to 48000,"channel-count" to 2),mapOf("csd-0" to byteArrayOf(0x11,0x90.toByte()))))
   val samples=(0 until 500).flatMap{i->listOf(AvsEncodedJournal359.Sample(0,i*33333L,if(i%30==0)1 else 0,rand.nextBytes(rand.nextInt(1,4096))),AvsEncodedJournal359.Sample(1,i*21333L,1,rand.nextBytes(rand.nextInt(1,256))))}
   AvsEncodedJournal359.Writer(f,formats).use{w->samples.forEach(w::append)}
   var idx=0;val result=AvsEncodedJournal359.read(f,{fs->check(fs.map{it.mime}==formats.map{it.mime});fs.zip(formats).forEach{(a,b)->check(a.ints==b.ints&&a.csd.keys==b.csd.keys);a.csd.forEach{(k,v)->check(v.contentEquals(b.csd[k]!!))}}},{s->val want=samples[idx++];check(s.track==want.track&&s.pts==want.pts&&s.flags==want.flags&&s.bytes.contentEquals(want.bytes));tested++})
   check(result.video==500L&&result.audio==500L&&!result.incompleteTail&&idx==1000)
   check(runCatching{AvsEncodedJournal359.Writer(f,formats)}.isFailure)
   val lastLength=25+samples.last().bytes.size
   for(cut in listOf(1,2,7,8,9,lastLength-1,lastLength)){
    val t=File(folder,"cut.avsrec");f.copyTo(t,true);RandomAccessFile(t,"rw").use{it.setLength(it.length()-cut)}
    var n=0;val r=AvsEncodedJournal359.read(t,{}, {s->check(s.bytes.contentEquals(samples[n++].bytes))})
    check(n==999&&r.video==500L&&r.audio==499L&&r.incompleteTail==(cut<lastLength));t.delete()
   }
   val corrupt=File(folder,"corrupt.avsrec");f.copyTo(corrupt,true);RandomAccessFile(corrupt,"rw").use{it.seek(it.length()-1);val old=it.read();it.seek(it.length()-1);it.write(old xor 1)}
   check(runCatching{AvsEncodedJournal359.read(corrupt,{},{})}.isFailure);corrupt.delete()
   val bad=File(folder,"bad.avsrec");AvsEncodedJournal359.Writer(bad,formats).use{w->check(runCatching{w.append(samples.first().copy(flags=0))}.isFailure);w.append(samples.first());check(runCatching{w.append(samples.first().copy(pts=-1))}.isFailure)}
   check(runCatching{AvsEncodedJournal359.read(bad,{},{})}.isFailure);bad.delete()
  }
  println("PASS: $tested samples, 14 tail truncations, 2 CRC corruptions, 2 exclusive-create checks, 2 initial-keyframe checks, 2 invalid-PTS checks, 2 missing-track checks")
 }finally{folder.deleteRecursively()}
}
