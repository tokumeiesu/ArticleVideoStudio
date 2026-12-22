import kotlin.math.*

/** Landmark pose from bundled nijitrack upstream/tracking.hpp (MIT, see source archive).
 * Output convention matches NijiEmbeddedFrame696, not MediaPipe matrix Euler angles. */
internal object AvsNijiPose703 {
    fun signals(points: List<DoubleArray>): Map<String,Double> {
        require(points.size >= 478 && points.take(478).all { it.size==3 && it.all(Double::isFinite) })
        fun sub(a:DoubleArray,b:DoubleArray)=DoubleArray(3){a[it]-b[it]}
        fun cross(a:DoubleArray,b:DoubleArray)=doubleArrayOf(a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
        fun unit(a:DoubleArray):DoubleArray { val n=sqrt(a.sumOf{it*it});require(n>=1e-9&&n.isFinite());return DoubleArray(3){a[it]/n} }
        var x=unit(sub(points[263],points[33]));val z=unit(cross(x,sub(points[152],points[33])));val y=unit(cross(z,x));x=unit(cross(y,z))
        val m=Array(3){i->doubleArrayOf(x[i],y[i],z[i])}
        val t=m[0][0]+m[1][1]+m[2][2]
        val q=when {
            t>0 -> {val s=sqrt(1+t)*2;doubleArrayOf((m[2][1]-m[1][2])/s,(m[0][2]-m[2][0])/s,(m[1][0]-m[0][1])/s,s/4)}
            m[0][0]>m[1][1]&&m[0][0]>m[2][2] -> {val s=sqrt(1+m[0][0]-m[1][1]-m[2][2])*2;doubleArrayOf(s/4,(m[0][1]+m[1][0])/s,(m[0][2]+m[2][0])/s,(m[2][1]-m[1][2])/s)}
            m[1][1]>m[2][2] -> {val s=sqrt(1+m[1][1]-m[0][0]-m[2][2])*2;doubleArrayOf((m[0][1]+m[1][0])/s,s/4,(m[1][2]+m[2][1])/s,(m[0][2]-m[2][0])/s)}
            else -> {val s=sqrt(1+m[2][2]-m[0][0]-m[1][1])*2;doubleArrayOf((m[0][2]+m[2][0])/s,(m[1][2]+m[2][1])/s,s/4,(m[1][0]-m[0][1])/s)}
        }
        val n=sqrt(q.sumOf{it*it});require(n>1e-8&&n.isFinite())
        val qw=q[3]/n;val qx=-q[2]/n;val qy=q[0]/n;val qz=-q[1]/n;val k=180/PI
        val p=points[1];val out=linkedMapOf("BonePosX:Head" to p[0],"BonePosY:Head" to p[1],"BonePosZ:Head" to p[2],
            "BoneRotRoll:Head" to k*atan2(2*(qw*qx+qy*qz),1-2*(qx*qx+qy*qy)),
            "BoneRotPitch:Head" to k*asin((2*(qw*qy-qz*qx)).coerceIn(-1.0,1.0)),
            "BoneRotYaw:Head" to k*atan2(2*(qw*qz+qx*qy),1-2*(qy*qy+qz*qz)))
        fun gaze(side:String,center:Int,outer:Int,inner:Int,top:Int,bottom:Int){
            val c=points[center];val o=points[outer];val i=points[inner];val a=points[top];val b=points[bottom]
            val dx=i[0]-o[0];val dy=(b[1]-a[1])/2
            out["Blendshape:Gaze${side}X"]=(if(abs(dx)>1e-6)(c[0]-o[0])/dx*2-1 else 0.0).coerceIn(-1.0,1.0)
            out["Blendshape:Gaze${side}Y"]=(if(abs(dy)>1e-6)(c[1]-(a[1]+b[1])/2)/dy else 0.0).coerceIn(-1.0,1.0)
        }
        gaze("Right",468,33,133,159,145);gaze("Left",473,362,263,386,374)
        return out
    }
    /** Limited range BT.601 conversion; support row/pixel strides at call site. */
    fun rgb(y:Int,u:Int,v:Int):Int {
        val c=max(0,y-16);val d=u-128;val e=v-128
        fun clip(x:Int)=((x+128) shr 8).coerceIn(0,255)
        return (255 shl 24) or (clip(298*c+409*e) shl 16) or (clip(298*c-100*d-208*e) shl 8) or clip(298*c+516*d)
    }
}
