import java.io.File
fun main(args:Array<String>){
    val folder=File(args[0]);val mime=args[1];val journal=File(folder,"test.mp4.avsrec");val output=File(folder,"test.flv")
    val fs=listOf(AvsEncodedJournal359.Format(mime,mapOf("width" to 160,"height" to 96),mapOf("csd-0" to File(folder,"video.csd").readBytes())),AvsEncodedJournal359.Format("audio/mp4a-latm",mapOf("sample-rate" to 48000,"channel-count" to 2),mapOf("csd-0" to File(folder,"audio.csd").readBytes())))
    AvsEncodedJournal359.Writer(journal,fs).use{w->File(folder,"packets.txt").forEachLine{line->val a=line.split(' ');w.append(AvsEncodedJournal359.Sample(a[0].toInt(),a[1].toLong(),a[2].toInt(),File(folder,a[3]).readBytes()))}}
    val r=AvsEnhancedFlv360.export(journal,output);check(r.video==60L&&r.audio>0);check(runCatching{AvsEnhancedFlv360.export(journal,output)}.isFailure)
    val bad=File(folder,"bad.mp4.avsrec");journal.copyTo(bad);java.io.RandomAccessFile(bad,"rw").use{f->f.seek(f.length()-1);val x=f.read();f.seek(f.length()-1);f.write(x xor 1)}
    val failed=File(folder,"bad.flv");check(runCatching{AvsEnhancedFlv360.export(bad,failed)}.isFailure);check(!failed.exists());check(bad.exists());println("PASS: $mime ${r.video} video ${r.audio} audio packets; overwrite/CRC rejection")
}
