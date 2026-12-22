import java.io.File
fun main(args:Array<String>){
    val folder=File(args[0]);val mime=args[1];val journal=File(folder,"test.mp4.avsrec");val output=File(folder,"test.flv")
    val fs=listOf(AvsEncodedJournal359.Format(mime,mapOf("width" to 160,"height" to 96),mapOf("csd-0" to File(folder,"video.csd").readBytes())),AvsEncodedJournal359.Format("audio/mp4a-latm",mapOf("sample-rate" to 48000,"channel-count" to 2),mapOf("csd-0" to File(folder,"audio.csd").readBytes())))
    AvsEncodedJournal359.Writer(journal,fs).use{w->File(folder,"packets.txt").forEachLine{line->val a=line.split(' ');w.append(AvsEncodedJournal359.Sample(a[0].toInt(),a[1].toLong(),a[2].toInt(),File(folder,a[3]).readBytes()))}}
    val emitted=mutableListOf<Triple<Int,Long,ByteArray>>()
    val tag=AvsEnhancedFlv360.TagWriter(fs){type,ms,body->emitted.add(Triple(type,ms,body))}
    val merge=AvsEnhancedFlv360.Interleaver(tag::append)
    AvsEncodedJournal359.read(journal,{},merge::append);merge.finish();tag.close()
    check(emitted.size>60&&emitted.zipWithNext().all{(a,b)->a.second<=b.second})
    val bounded=AvsEnhancedFlv360.Interleaver({},2,1024)
    repeat(2){bounded.append(AvsEncodedJournal359.Sample(0,it.toLong(),1,byteArrayOf(1)))}
    check(runCatching{bounded.append(AvsEncodedJournal359.Sample(0,2,1,byteArrayOf(1)))}.isFailure)
    check(runCatching{bounded.finish()}.isFailure)
    if(mime=="video/av01"){
        val c=fs[0].csd.getValue("csd-0");val normalized=AvsEnhancedFlv360.av1Config(c)
        check(normalized[0]==0x81.toByte());check(runCatching{AvsEnhancedFlv360.av1Config(byteArrayOf(0x0a,0x7f,1))}.isFailure)
        if(c[0]!=0x81.toByte())check(runCatching{AvsEnhancedFlv360.av1Config(c+c)}.isFailure)
    }
    val r=AvsEnhancedFlv360.export(journal,output)
    java.io.DataInputStream(output.inputStream()).use{f->
        f.skipBytes(13)
        for((type,ms,body) in emitted){
            check(f.readUnsignedByte()==type)
            fun u24()=(f.readUnsignedByte() shl 16) or (f.readUnsignedByte() shl 8) or f.readUnsignedByte()
            check(u24()==body.size);val low=u24();check((low.toLong() or (f.readUnsignedByte().toLong() shl 24))==ms)
            check(u24()==0);val bytes=ByteArray(body.size);f.readFully(bytes);check(body.contentEquals(bytes));check(f.readInt()==body.size+11)
        };check(f.read()==-1)
    };check(r.video==60L&&r.audio>0);check(runCatching{AvsEnhancedFlv360.export(journal,output)}.isFailure)
    val bad=File(folder,"bad.mp4.avsrec");journal.copyTo(bad);java.io.RandomAccessFile(bad,"rw").use{f->f.seek(f.length()-1);val x=f.read();f.seek(f.length()-1);f.write(x xor 1)}
    val failed=File(folder,"bad.flv");check(runCatching{AvsEnhancedFlv360.export(bad,failed)}.isFailure);check(!failed.exists());check(bad.exists());println("PASS: $mime ${r.video} video ${r.audio} audio packets; overwrite/CRC rejection")
}
