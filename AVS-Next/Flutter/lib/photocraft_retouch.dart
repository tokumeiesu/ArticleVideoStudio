import 'dart:math' as math;
import 'dart:typed_data';

/// Sample from the immutable pre-stroke image. Coverage already includes the
/// native-resolution brush footprint and selection. Healing Normal solves a
/// bounded RGB gradient-domain problem; Replace and Clone sample directly.
Uint8List? photoRetouch(Map<String,Object?> a) {
  final src=a['pixels'] as Uint8List, cov=a['coverage'] as Uint8List;
  final w=a['width'] as int,h=a['height'] as int,dx=a['dx'] as int,dy=a['dy'] as int;
  final opacity=(a['opacity'] as double).clamp(0.0,1.0),heal=a['heal']==true,n=w*h;
  if(w<=0||h<=0||n>32*1024*1024||src.length!=n*4||cov.length!=n)throw ArgumentError('Invalid retouch input');
  if(opacity==0)return null;
  int sample(int x,int y){final sx=x+dx,sy=y+dy;return sx>=0&&sx<w&&sy>=0&&sy<h?(sy*w+sx)*4:-1;}
  var left=w,top=h,right=-1,bottom=-1;
  for(var y=0;y<h;y++){for(var x=0;x<w;x++){final i=y*w+x;if(cov[i]==0)continue;final j=sample(x,y);if(j<0||src[j+3]==0)continue;left=math.min(left,x);right=math.max(right,x);top=math.min(top,y);bottom=math.max(bottom,y);}}
  if(right<left)return null;
  final bw=right-left+1,bh=bottom-top+1;
  Float32List? solved;
  if(heal){
    // Explicitly refuse a huge solve rather than silently substituting clone.
    if(bw*bh>512*1024)throw StateError('修復範囲が広すぎます。短い筆跡に分けてください。');
    final domain=Uint8List(bw*bh),source=Float32List(bw*bh*3),correction=Float32List(bw*bh*3),next=Float32List(bw*bh*3);
    for(var y=top;y<=bottom;y++){for(var x=left;x<=right;x++){final k=(y-top)*bw+x-left,j=sample(x,y),i=(y*w+x)*4;if(cov[y*w+x]==0||j<0||src[j+3]==0)continue;domain[k]=1;for(var c=0;c<3;c++){source[k*3+c]=src[j+c].toDouble();correction[k*3+c]=(src[i+c]-src[j+c]).toDouble();}}}
    // Harmonic correction: source texture gradients plus the destination
    // boundary color. Outside-image/invalid-source neighbors use zero correction.
    for(var iter=0;iter<64;iter++){
      for(var y=top;y<=bottom;y++){for(var x=left;x<=right;x++){final k=(y-top)*bw+x-left;if(domain[k]==0)continue;
        for(var c=0;c<3;c++){var sum=0.0;
          for(final d in const [[-1,0],[1,0],[0,-1],[0,1]]){final nx=x+d[0],ny=y+d[1];if(nx<0||nx>=w||ny<0||ny>=h)continue;final sk=sample(nx,ny);if(sk<0||src[sk+3]==0)continue;
            if(nx>=left&&nx<=right&&ny>=top&&ny<=bottom){final q=(ny-top)*bw+nx-left;if(domain[q]!=0){sum+=correction[q*3+c];continue;}}
            sum+=src[(ny*w+nx)*4+c]-src[sk+c];
          }next[k*3+c]=sum/4;
        }
      }}correction.setAll(0,next);
    }
    solved=source;for(var k=0;k<source.length;k++){source[k]=(source[k]+correction[k]).clamp(0.0,255.0).toDouble();}
  }
  final out=Uint8List.fromList(src);var changed=false;
  for(var y=top;y<=bottom;y++){for(var x=left;x<=right;x++){final i=y*w+x,j=sample(x,y);if(cov[i]==0||j<0||src[j+3]==0)continue;final p=i*4,k=((y-top)*bw+x-left)*3;
    final alpha=src[j+3]/255*cov[i]/255*opacity,back=src[p+3]/255*(1-alpha),total=alpha+back;if(total<=0)continue;
    for(var c=0;c<3;c++){final v=(((solved==null?src[j+c]:solved[k+c])*alpha+src[p+c]*back)/total).round().clamp(0,255).toInt();out[p+c]=v;if(v!=src[p+c])changed=true;}
    out[p+3]=(total*255).round().clamp(0,255).toInt();if(out[p+3]!=src[p+3])changed=true;
  }}return changed?out:null;
}
