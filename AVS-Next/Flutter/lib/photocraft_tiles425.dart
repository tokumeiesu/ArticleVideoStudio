import 'dart:math' as math;
import 'dart:typed_data';

typedef PhotoTileRenderer425 = Uint8List Function(Uint8List raw,int width,int height,Uint8List selection);

/// Full-resolution output, bounded per-tile work buffers. Clip the halo at
/// the real image edge; internal tile edges are never copied into output.
Uint8List photoTiledPixels425(Uint8List raw,int w,int h,Uint8List selection,
    {required int halo,required PhotoTileRenderer425 render,int tileSide=1024}) {
  if(w<1||h<1||raw.length!=w*h*4||selection.length!=w*h||halo<0||tileSide<1) {
    throw const FormatException('タイル画像の寸法が不正です');
  }
  if(w<=tileSide&&h<=tileSide)return render(raw,w,h,selection);
  final out=Uint8List(raw.length);
  for(var y=0;y<h;y+=tileSide){
    final bottom=math.min(h,y+tileSide),top=math.max(0,y-halo),endY=math.min(h,bottom+halo);
    for(var x=0;x<w;x+=tileSide){
      final right=math.min(w,x+tileSide),left=math.max(0,x-halo),endX=math.min(w,right+halo);
      final tw=endX-left,th=endY-top,pixels=Uint8List(tw*th*4),mask=Uint8List(tw*th);
      for(var j=0;j<th;j++){
        final start=(top+j)*w+left;
        pixels.setRange(j*tw*4,(j+1)*tw*4,raw,start*4);
        mask.setRange(j*tw,(j+1)*tw,selection,start);
      }
      final result=render(pixels,tw,th,mask);
      if(result.length!=pixels.length)throw StateError('タイル処理の出力寸法が不正です');
      for(var j=y;j<bottom;j++){
        final dst=(j*w+x)*4,src=((j-top)*tw+x-left)*4;
        out.setRange(dst,dst+(right-x)*4,result,src);
      }
    }
  }
  return out;
}
