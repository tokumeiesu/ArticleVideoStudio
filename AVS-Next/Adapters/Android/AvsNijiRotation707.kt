/** Immutable per-frame orientation ticket; owner changes it only on the UI thread. */
internal class AvsNijiRotation707(val angle:Int,val revision:Int=0) {
    init { require(angle in listOf(0,90,180,270) && revision>=0) }
    fun next(angle:Int):AvsNijiRotation707 = if(this.angle==angle)this else AvsNijiRotation707(angle,revision+1)
    companion object {
        // Preserve the existing Camera2 unmirrored sensor convention. Flip is applied after rotation.
        fun angle(sensor:Int,screen:Int,front:Boolean):Int = (sensor+(if(front)screen else -screen)+360)%360
    }
}
