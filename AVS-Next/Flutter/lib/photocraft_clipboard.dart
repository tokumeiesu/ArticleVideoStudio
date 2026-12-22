import 'dart:typed_data';
import 'dart:math' as math;

/// Straight RGBA8 clipboard, cropped to the selection bounds (not the opaque
/// bounds). Selection mask is in source pixels; transparent holes are retained.
Map<String,Object>? photoExtractPixels(Map<String,Object?> args){
  final src=args['pixels'] as Uint8List,w=args['width'] as int,h=args['height'] as int;
  final mask=args['mask'] as Uint8List?,cut=args['cut']==true;
  if(w<1||h<1||w*h>32*1024*1024||src.length!=w*h*4||(mask!=null&&mask.length!=w*h))throw ArgumentError('Invalid clipboard input');
  var l=w,t=h,r=0,b=0;
  if(mask==null){l=0;t=0;r=w;b=h;}else{for(var y=0;y<h;y++){for(var x=0;x<w;x++){if(mask[y*w+x]==0)continue;l=math.min(l,x);r=math.max(r,x+1);t=math.min(t,y);b=math.max(b,y+1);}}}
  if(r<=l||b<=t)return null;
  final cw=r-l,ch=b-t,out=Uint8List(cw*ch*4),remaining=cut?Uint8List.fromList(src):null;
  for(var y=t;y<b;y++){for(var x=l;x<r;x++){
    final i=y*w+x,j=i*4,k=((y-t)*cw+x-l)*4,m=mask?[i]??255;
    if(m==0)continue;
    final a=(src[j+3]*m/255).round();
    if(a>0){out.setRange(k,k+3,src,j);out[k+3]=a;}
    if(remaining!=null){remaining[j+3]=src[j+3]-a;if(remaining[j+3]==0)remaining.fillRange(j,j+3,0);}
  }}
  return {'pixels':out,'width':cw,'height':ch,if(remaining!=null)'remaining':remaining};
}

/// Center the clipboard in a document-sized transparent layer, preserving
/// pixel scale. Oversized content is rejected rather than silently cropped.
Uint8List photoPasteCentered(Map<String,Object?> args){
  final src=args['pixels'] as Uint8List,cw=args['clipWidth'] as int,ch=args['clipHeight'] as int,w=args['width'] as int,h=args['height'] as int;
  if(w<1||h<1||w*h>32*1024*1024||cw<1||ch<1||cw>w||ch>h||src.length!=cw*ch*4)throw ArgumentError('貼り付け画像がドキュメントのサイズを超えています');
  final out=Uint8List(w*h*4),x=(w-cw)~/2,y=(h-ch)~/2;
  for(var row=0;row<ch;row++){final d=((y+row)*w+x)*4;out.setRange(d,d+cw*4,src,row*cw*4);}
  return out;
}

/// Translate selected pixels on the same layer. Sample from the immutable
/// original, clear the selection first, then composite into the destination.
Uint8List photoMovePixels(Map<String,Object?> args){
  final src=args['pixels'] as Uint8List,w=args['width'] as int,h=args['height'] as int,mask=args['mask'] as Uint8List,dx=args['dx'] as int,dy=args['dy'] as int;
  if(w<1||h<1||w*h>32*1024*1024||src.length!=w*h*4||mask.length!=w*h)throw ArgumentError('Invalid pixel move input');
  final out=Uint8List.fromList(src);
  if(dx==0&&dy==0)return out;
  for(var i=0;i<w*h;i++){if(mask[i]==0)continue;final j=i*4;out[j+3]=src[j+3]-(src[j+3]*mask[i]/255).round();if(out[j+3]==0)out.fillRange(j,j+3,0);}
  for(var y=0;y<h;y++){for(var x=0;x<w;x++){
    final nx=x+dx,ny=y+dy,i=y*w+x;if(nx<0||nx>=w||ny<0||ny>=h||mask[i]==0)continue;
    final j=i*4,k=(ny*w+nx)*4,a=(src[j+3]*mask[i]/255).round()/255,back=out[k+3]/255*(1-a),total=a+back;
    if(a==0)continue;
    for(var c=0;c<3;c++){out[k+c]=((src[j+c]*a+out[k+c]*back)/total).round();}out[k+3]=(total*255).round();
  }}
  return out;
}
