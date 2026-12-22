import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.random.Random
import kotlin.math.roundToInt

fun main(){
    for (sdk in 24..36) {
        check(AvsAndroidAv1Route784.allowed(sdk, true, true, false))
        check(AvsAndroidAv1Route784.allowed(sdk, false, true, false)==(sdk>=34))
        check(AvsAndroidAv1Route784.allowed(sdk, false, true, true)==(sdk>=29))
        check(AvsAndroidAv1Route784.allowed(sdk, false, false, false)==(sdk>=29))
    }
    println("[PASS] Android v29-v33 custom AV1 mux routes admitted, stock MP4 remains v34+")
    val rng=Random(358)
    fun byte(n:Int)=n.coerceIn(0,255).toByte()
    fun rgb(raw:ByteArray,p:Int):IntArray {val a=raw[p+3].toInt() and 255;return IntArray(3){((raw[p+it].toInt() and 255)*a+127)/255}}
    repeat(1000){
        val w=rng.nextInt(1,18)*2;val h=rng.nextInt(1,18)*2;val raw=rng.nextBytes(w*h*4);val out=ByteArray(w*h*3/2)
        AvsLiveRecordPixels358.rgbaToI420(raw,w,h,out)
        for(i in 0 until w*h){val (r,g,b)=rgb(raw,i*4);check(out[i]==byte(16+Math.floorDiv(66*r+129*g+25*b+128,256)))}
        for(y in 0 until h/2)for(x in 0 until w/2){val pixels=(0..3).map{rgb(raw,((2*y+it/2)*w+2*x+it%2)*4)};val (r,g,b)=IntArray(3){j->(pixels.sumOf{it[j]}+2)/4};val i=y*w/2+x
            check(out[w*h+i]==byte(128+Math.floorDiv(-38*r-74*g+112*b+128,256)));check(out[w*h*5/4+i]==byte(128+Math.floorDiv(112*r-94*g-18*b+128,256)))}
    }
    repeat(1000){val w=rng.nextInt(1,40);val h=rng.nextInt(1,40);val pixel=rng.nextInt(1,4);val row=w*pixel+rng.nextInt(0,5);val base=rng.nextInt(0,8);val src=rng.nextBytes(w*h);val raw=ByteArray(base+(h-1)*row+(w-1)*pixel+1){85};val b=ByteBuffer.wrap(raw);b.position(base);AvsLiveRecordPixels358.copyPlane(src,0,w,h,b,row,pixel);for(i in raw.indices){val dy=(i-base)/row;val dx=(i-base)%row;val expect=if(i>=base&&dy<h&&dx%pixel==0&&dx/pixel<w)src[dy*w+dx/pixel]else 85.toByte();check(raw[i]==expect)}}
    repeat(10000){val n=rng.nextLong(0,10000000000L);val rate=listOf(24,25,30,50,60,48000).random(rng);check(AvsLiveRecordPixels358.pts(n,rate)==n*1000000L/rate)}
    val floats=floatArrayOf(-2f,-1f,-.5f,0f,.5f,1f,Float.NaN,Float.POSITIVE_INFINITY,Float.NEGATIVE_INFINITY,2f)
    val raw=ByteBuffer.allocate(floats.size*4).order(ByteOrder.LITTLE_ENDIAN);floats.forEach{raw.putFloat(it)};val out=ByteBuffer.wrap(AvsLiveRecordPixels358.pcm16(raw.array())).order(ByteOrder.LITTLE_ENDIAN);val expect=shortArrayOf(-32768,-32768,-16384,0,16384,32767,0,0,0,32767);expect.forEach{check(out.short==it)}
    repeat(1000){val f=FloatArray(64){rng.nextFloat()*4-2};val b=ByteBuffer.allocate(f.size*4).order(ByteOrder.LITTLE_ENDIAN);f.forEach{b.putFloat(it)};val d=ByteBuffer.wrap(AvsLiveRecordPixels358.pcm16(b.array())).order(ByteOrder.LITTLE_ENDIAN);f.forEach{check(d.short==(it.coerceIn(-1f,1f)*32768f).roundToInt().coerceIn(-32768,32767).toShort())}}
    check(runCatching{AvsLiveRecordPixels358.copyPlane(ByteArray(4),0,2,2,ByteBuffer.allocate(3),2,1)}.isFailure)
    check(runCatching{AvsLiveRecordPixels358.pcm16(ByteArray(7))}.isFailure)
    println("[PASS] Kotlin: 1000 RGBA, 1000 strided planes, 10000 PTS, 64010 PCM samples, invalid input")
}
