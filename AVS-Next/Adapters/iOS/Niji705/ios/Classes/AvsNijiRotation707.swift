// Clockwise quarter turns, then optional horizontal mirror in output coordinates.
// No UIKit dependency so the actual copy can be tested against a reference on Linux.
enum AvsNijiRotation707 {
    static func size(_ w:Int,_ h:Int,_ angle:Int)->(Int,Int) { angle == 90 || angle == 270 ? (h,w):(w,h) }
    static func copy(_ src:UnsafePointer<UInt32>,_ dst:UnsafeMutablePointer<UInt32>,width w:Int,height h:Int,sourceStride:Int,destinationStride:Int,angle:Int,flip:Bool)->Bool {
        guard (1...4096).contains(w),(1...4096).contains(h),[0,90,180,270].contains(angle),sourceStride>=w else{return false}
        let (dw,dh)=size(w,h,angle);guard destinationStride>=dw else{return false}
        for y in 0..<dh {for x in 0..<dw {
            let u=flip ? dw-1-x:x
            let sx:Int,sy:Int
            switch angle {case 90:sx=y;sy=h-1-u;case 180:sx=w-1-u;sy=h-1-y;case 270:sx=w-1-y;sy=u;default:sx=u;sy=y}
            dst[y*destinationStride+x]=src[sy*sourceStride+sx]
        }}
        return true
    }
}
