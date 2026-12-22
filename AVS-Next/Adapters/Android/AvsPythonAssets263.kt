import java.io.File
import java.io.InputStream
import java.security.MessageDigest
import java.nio.file.Files
import java.util.UUID
import java.util.zip.ZipInputStream

// Adapted from AndroidEmbeddedPythonE10a.Prepare: APK-only, bounded unpack,
// no external code download. Per-file manifest also checks offline reuse.
object AvsPythonAssets263 {
    private const val asset = "avs-python-e10a.zip"
    private val dictNames=setOf("COPYING","char.bin","left-id.def","matrix.bin","pos-id.def","rewrite.def","right-id.def","sys.dic","unk.dic")
    private const val maxFile = 110L * 1024 * 1024
    private const val maxTotal = 256L * 1024 * 1024
    private val hex = Regex("[0-9a-f]{64}")
    private fun hash(bytes: ByteArray) = bytes.joinToString("") { "%02x".format(it.toInt() and 255) }
    private fun valid(name: String): Boolean = (name.startsWith("lib/python3.14/") || name.startsWith("licenses/")) && name.split('/').all { it.isNotEmpty() && it != "." && it != ".." && !it.contains('\\') && !it.contains(':') && !it.contains('\u0000') && !it.contains('\n') && !it.contains('\r') }
    private fun transfer(input: InputStream, target: File?, limit: Long): Pair<Long, String> {
        val md = MessageDigest.getInstance("SHA-256"); val buffer = ByteArray(65536); var total = 0L
        val out = target?.outputStream()
        try { while (true) { val n=input.read(buffer); if (n<0) break; total+=n; require(total<=limit) { "Python asset size limit" }; md.update(buffer,0,n); out?.write(buffer,0,n) } } finally { out?.close() }
        return Pair(total,hash(md.digest()))
    }
    private fun verify(dir: File, records: Map<String,String>, entryLimit: Long, totalLimit: Long): Boolean {
        return try {
            if (!dir.isDirectory || Files.isSymbolicLink(dir.toPath())) return false
            val seen=mutableSetOf<String>(); var total=0L
            fun visit(folder: File) {
                for (f in folder.listFiles() ?: error("Unreadable Python home")) {
                    require(!Files.isSymbolicLink(f.toPath()))
                    if(f.isDirectory) visit(f) else {
                        val name=f.relativeTo(dir).invariantSeparatorsPath
                        require(f.isFile && records.containsKey(name) && seen.add(name))
                        val (n,h)=f.inputStream().use { transfer(it,null,entryLimit) };total+=n;require(total<=totalLimit && h==records[name])
                    }
                }
            }
            visit(dir);seen==records.keys
        } catch(e: Exception) { false }
    }
    fun prepare(files: File, open: (String)->InputStream): File = prepareAsset(files,open,false)
    fun prepareVoice(files: File, open: (String)->InputStream): File = prepareAsset(files,open,true)
    @Synchronized private fun prepareAsset(files: File, open: (String)->InputStream, voice: Boolean): File {
        val asset=if(voice) "avs-voice-dict-e10d.zip" else AvsPythonAssets263.asset
        val lines=open(asset+".sha256").use { input ->
            val data=java.io.ByteArrayOutputStream();val buf=ByteArray(65536);var count=0
            while(true){val n=input.read(buf);if(n<0)break;count+=n;require(count<=4*1024*1024);data.write(buf,0,n)}
            data.toString("UTF-8").trimEnd('\n').split('\n')
        }
        require(lines.size in 2..30001 && hex.matches(lines.first()))
        val records=linkedMapOf<String,String>()
        for(line in lines.drop(1)) { require(line.length>66 && line.substring(64,66)=="  ");val h=line.substring(0,64);val name=line.substring(66);require(hex.matches(h)&&(if(voice) name in dictNames else valid(name))&&records.put(name,h)==null) }
        if(voice) require(records.keys==dictNames) else require(records.containsKey("lib/python3.14/encodings/__init__.py") && records.containsKey("lib/python3.14/avs_worker_e10a.py"))
        // Larger limits only for an explicitly build-bundled, manifest-covered torch site.
        val torchBundle=!voice && records.containsKey("lib/python3.14/avs_torch498/receipt.json")
        val entryLimit=if(voice) maxFile else if(torchBundle) 512L*1024*1024 else 32L*1024*1024
        val totalLimit=if(torchBundle) 2L*1024*1024*1024 else maxTotal
        val root=File(files,if(voice) "avs-voice-275" else "avs-python-263");require(root.isDirectory || root.mkdir());require(!Files.isSymbolicLink(root.toPath()))
        val dest=File(root,(if(voice) "dict111-" else "cp31410-")+lines.first())
        if(verify(dest,records,entryLimit,totalLimit))return dest
        val stage=File(root,"stage-"+UUID.randomUUID());require(stage.mkdir())
        try {
            val archive=File(stage,"asset.zip");val (_,h)=open(asset).use { transfer(it,archive,if(voice) 128L*1024*1024 else if(torchBundle) totalLimit else 64L*1024*1024) };require(h==lines.first()){"Python archive hash mismatch"}
            val home=File(stage,"home");require(home.mkdir());val seen=mutableSetOf<String>();var total=0L
            ZipInputStream(archive.inputStream().buffered()).use { zip ->
                while(true){val entry=zip.nextEntry?:break;val name=entry.name;require(!entry.isDirectory && (if(voice) name in dictNames else valid(name)) && records.containsKey(name) && seen.add(name));val out=File(home,name);require(out.parentFile!!.isDirectory || out.parentFile!!.mkdirs());val (n,d)=transfer(zip,out,entryLimit);total+=n;require(total<=totalLimit&&d==records[name]);zip.closeEntry()}
            }
            require(seen==records.keys && verify(home,records,entryLimit,totalLimit)){"Incomplete Python archive"}
            // Keep old damaged data until a complete replacement exists.
            val backup=File(root,"damaged-"+UUID.randomUUID())
            val existed=dest.exists() || Files.isSymbolicLink(dest.toPath())
            if(existed)require(dest.renameTo(backup)){"Cannot preserve damaged Python home"}
            if(!home.renameTo(dest)){if(existed)check(backup.renameTo(dest));error("Cannot publish Python home")}
            return dest
        } finally { stage.deleteRecursively() }
    }
}
