import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.roundToInt

/** Reserve the first requested GPU texture before a recording output exists. */
internal object AvsAndroidGpuAdmission816 {
    data class Prepared(val request:String,val owner:Long)

    fun prepare(request:String?,open:(ByteArray)->Long):Prepared? {
        if(request==null||request.length>2*1024*1024)return null
        if(request.isEmpty())return Prepared("",0L) // intentional empty/black graph
        val bytes=request.toByteArray(Charsets.UTF_8)
        if(bytes.size>2*1024*1024)return null
        val owner=try { open(bytes) } catch (_:Exception) { 0L } catch (_:LinkageError) { 0L }
        return if(owner==0L)null else Prepared(request,owner)
    }
}


/** Pure conversions shared by the live encoder and host tests. Straight RGBA over black. */
internal object AvsLiveRecordPixels358 {
    fun rgbaToI420(rgba:ByteArray,w:Int,h:Int,out:ByteArray) {
        require(w in 2..1920 && h in 2..1920 && w%2==0 && h%2==0)
        val area=w*h;require(rgba.size==area*4 && out.size==area*3/2)
        fun clip(v:Int)=v.coerceIn(0,255).toByte()
        for(y in 0 until h step 2) for(x in 0 until w step 2) {
            var sr=0;var sg=0;var sb=0
            for(dy in 0..1) for(dx in 0..1) {
                val i=(y+dy)*w+x+dx;val p=i*4;val a=rgba[p+3].toInt() and 255
                val r=((rgba[p].toInt() and 255)*a+127)/255
                val g=((rgba[p+1].toInt() and 255)*a+127)/255
                val b=((rgba[p+2].toInt() and 255)*a+127)/255
                sr+=r;sg+=g;sb+=b;out[i]=clip(((66*r+129*g+25*b+128) shr 8)+16)
            }
            val r=(sr+2)/4;val g=(sg+2)/4;val b=(sb+2)/4;val i=y/2*(w/2)+x/2
            out[area+i]=clip(((-38*r-74*g+112*b+128) shr 8)+128)
            out[area+area/4+i]=clip(((112*r-94*g-18*b+128) shr 8)+128)
        }
    }
    fun pcm16(raw:ByteArray):ByteArray {
        require(raw.size in 8..8192 && raw.size%8==0)
        val src=ByteBuffer.wrap(raw).order(ByteOrder.LITTLE_ENDIAN)
        val dest=ByteBuffer.allocate(raw.size/2).order(ByteOrder.LITTLE_ENDIAN)
        while(src.hasRemaining()) {val x=src.float;dest.putShort(if(x.isFinite())(x.coerceIn(-1f,1f)*32768f).roundToInt().coerceIn(-32768,32767).toShort() else 0.toShort())}
        return dest.array()
    }
    fun pts(index:Long,rate:Int):Long {require(index>=0 && rate>0);return index/rate*1000000L+(index%rate)*1000000L/rate}
    fun copyPlane(src:ByteArray,offset:Int,w:Int,h:Int,dest:ByteBuffer,row:Int,pixel:Int){
        val base=dest.position();require(w>0&&h>0&&offset>=0&&offset.toLong()+w.toLong()*h<=src.size)
        require(row>0&&pixel>0&&(w-1L)*pixel+1<=row&& (h-1L)*row+(w-1L)*pixel<dest.remaining())
        if(pixel==1&&row==w){dest.put(src,offset,w*h);return}
        for(y in 0 until h){val at=base+y*row;val from=offset+y*w
            if(pixel==1){dest.position(at);dest.put(src,from,w)}else for(x in 0 until w)dest.put(at+x*pixel,src[from+x])
        }
    }
}

/** Container platform gate only. MediaCodec still verifies the exact device,
 * encoder mode, MIME type, surface/input format, resolution and frame rate. */
object AvsAndroidAv1Route784 {
    fun allowed(sdk: Int, hevc: Boolean, hasFile: Boolean, hybrid: Boolean): Boolean =
        hevc || sdk >= if (hasFile && !hybrid) 34 else 29
}
