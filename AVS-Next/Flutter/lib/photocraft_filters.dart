import 'dart:math' as math;
import 'dart:typed_data';
import 'photocraft_tiles425.dart';

// RGB8 port of the algorithmic approach in PhotoCraft algo/blur.rs,
// sharpen.rs and noise.rs (Apache-2.0; see Docs/ThirdParty/PhotoCraft).
// This implementation uses bounded, edge-clamped separable convolution.
List<double> photoGaussianKernel(double sigma){
  if(sigma<.05)return [1];
  final r=(3*sigma).ceil();
  final k=List<double>.generate(2*r+1,(i)=>math.exp(-math.pow(i-r,2)/(2*sigma*sigma)));
  final sum=k.fold<double>(0,(a,b)=>a+b);return k.map((v)=>v/sum).toList();
}
// One float buffer per channel; use premultiplied samples to avoid hidden RGB bleeding.
Float32List _blurChannel(Uint8List raw,int w,int h,int c,List<double> k){
  final tmp=Float32List(w*h),out=Float32List(w*h),r=k.length~/2;
  for(var y=0;y<h;y++){for(var x=0;x<w;x++){
    double sum=0;for(var j=-r;j<=r;j++){final i=(y*w+(x+j).clamp(0,w-1).toInt())*4;sum+=k[j+r]*raw[i+c]*(c==3?1:raw[i+3]/255);}
    tmp[y*w+x]=sum;
  }}
  for(var y=0;y<h;y++){for(var x=0;x<w;x++){
    double sum=0;for(var j=-r;j<=r;j++){sum+=k[j+r]*tmp[(y+j).clamp(0,h-1).toInt()*w+x];}out[y*w+x]=sum;
  }}return out;
}
int _byte(double x)=>x.round().clamp(0,255).toInt();
// Coordinate-stable pseudo-random generator, independent of global RNG state.
double _hash(int x,int y,int c){
  int u(int n)=>n&0xffffffff;
  var v=u(x*0x8da6b343)^u(y*0xd8163841)^u(c*0xcb1ab31f)^0x9e3779b9;
  v=u((v^(v>>>16))*0x7feb352d);v=u((v^(v>>>15))*0x846ca68b);v^=v>>>16;
  return (v>>>8)/16777216;
}
Uint8List photoFilterPixels(Uint8List raw,int w,int h,Uint8List mask,{required String mode,required double radius,required double amount,required int threshold,required double strength,required bool mono,required bool gaussian,double angle=0}){
  if(w<1||h<1||raw.length!=w*h*4||mask.length!=w*h||!radius.isFinite||radius<0||radius>10||!amount.isFinite||amount<0||amount>100||threshold<0||threshold>255||!strength.isFinite||strength<0||strength>1||(!angle.isFinite||angle<0||angle>360)||!['blur','sharpen','noise','average','boxBlur','motionBlur','median','minimum','maximum'].contains(mode))throw const FormatException('フィルター値が不正です');
  if(strength==0)return Uint8List.fromList(raw);
  if(mode=='average')return _average929(raw,mask,strength);
  if(mode=='median'||mode=='minimum'||mode=='maximum'){
    final r=radius.round().clamp(0,10);
    return photoTiledPixels425(raw,w,h,mask,halo:r,render:(p,tw,th,m)=>_rank929(p,tw,th,m,r,mode,strength));
  }
  if(mode=='motionBlur'){
    final a=angle*math.pi/180,r=radius.round(),xs=<int>[],ys=<int>[];
    for(var k=-r;k<=r;k++){xs.add((k*math.cos(a)).round());ys.add((k*math.sin(a)).round());}
    return photoTiledPixels425(raw,w,h,mask,halo:r,render:(p,tw,th,m)=>_motion929(p,tw,th,m,xs,ys,strength));
  }
  if(mode=='noise'){
    final out=Uint8List.fromList(raw);
    double noise(int x,int y,int c)=>gaussian?math.sqrt(-2*math.log(math.max(1e-7,_hash(x,y,c*2+101))))*math.cos(2*math.pi*_hash(x,y,c*2+102))*amount/100*63.75:(_hash(x,y,c)-.5)*amount/100*255;
    for(var p=0;p<mask.length;p++){final i=p*4;if(raw[i+3]==0||mask[p]==0)continue;for(var c=0;c<3;c++){out[i+c]=_byte(raw[i+c]+noise(p%w,p~/w,mono?0:c)*strength*mask[p]/255);}}return out;
  }
  final r=radius.round();
  final box=mode=='boxBlur';
  final k=box?List<double>.filled(2*r+1,1/(2*r+1)):photoGaussianKernel(radius);
  return photoTiledPixels425(raw,w,h,mask,halo:k.length~/2,render:(pixels,tw,th,coverage)=>
    _photoConvolution425(pixels,tw,th,coverage,box?'blur':mode,k,amount,threshold,strength));
}
Uint8List _photoConvolution425(Uint8List raw,int w,int h,Uint8List mask,String mode,List<double> k,double amount,int threshold,double strength){
  final out=Uint8List.fromList(raw),alpha=_blurChannel(raw,w,h,3,k);
  for(var c=0;c<3;c++){
    final blurred=_blurChannel(raw,w,h,c,k);
    for(var p=0;p<mask.length;p++){
      final i=p*4,weight=mask[p]/255*strength;if(weight==0)continue;
      final a=raw[i+3].toDouble(),b=alpha[p],v=raw[i+c].toDouble();
      if(mode=='blur'){
        final mixedAlpha=a+(b-a)*weight;
        out[i+c]=mixedAlpha>1e-6?_byte((v*a*(1-weight)+blurred[p]*255*weight)/mixedAlpha):0;
        out[i+3]=_byte(mixedAlpha);
      }else if(a>0&&b>1e-6){final diff=v-blurred[p]*255/b;if(diff.abs()>=threshold)out[i+c]=_byte(v+diff*amount/100*weight);}
    }
  }return out;
}


// Average uses selection coverage, not alpha, to weight RGB. The pixel's
// original alpha is retained (including a partially transparent pixel).
Uint8List _average929(Uint8List raw,Uint8List mask,double strength){
 final out=Uint8List.fromList(raw),sums=[0,0,0];var total=0;
 for(var p=0;p<mask.length;p++){
   final weight=mask[p];total+=weight;
   for(var c=0;c<3;c++)sums[c]+=raw[p*4+c]*weight;
 }
 if(total==0)return out;
 for(var p=0;p<mask.length;p++){
   final weight=mask[p]/255*strength;if(weight==0)continue;
   for(var c=0;c<3;c++){final i=p*4+c;out[i]=_byte(raw[i]+(sums[c]/total-raw[i])*weight);}
 }
 return out;
}
// Rank filters operate independently on the unassociated colour channels,
// preserve alpha, disregard invisible neighbours, and never leak tile seams.
Uint8List _rank929(Uint8List raw,int w,int h,Uint8List mask,int r,String mode,double strength){
 final out=Uint8List.fromList(raw);if(r==0)return out;
 final hist=List.generate(3,(_)=>Int32List(256));
 void sample(int x,int y,int sign){
   final i=(y.clamp(0,h-1)*w+x.clamp(0,w-1))*4;
   if(raw[i+3]==0)return;
   for(var c=0;c<3;c++){hist[c][raw[i+c]]+=sign;}
 }
 for(var y=0;y<h;y++){
  for(final h in hist)h.fillRange(0,256,0);
  for(var yy=y-r;yy<=y+r;yy++){for(var xx=-r;xx<=r;xx++)sample(xx,yy,1);}
  for(var x=0;x<w;x++){
   if(x>0){for(var yy=y-r;yy<=y+r;yy++){sample(x-r-1,yy,-1);sample(x+r,yy,1);}}
   final i=(y*w+x)*4,weight=mask[y*w+x]/255*strength;
   if(weight==0||raw[i+3]==0)continue;
   for(var c=0;c<3;c++){
    final bins=hist[c];int v=0;
    if(mode=='minimum'){while(v<255&&bins[v]==0)v++;}
    else if(mode=='maximum'){v=255;while(v>0&&bins[v]==0)v--;}
    else {
      var n=0;for(final amount in bins)n+=amount;
      var cumulative=bins[0];
      while(v<255&&cumulative<=n~/2){v++;cumulative+=bins[v];}
    }
    out[i+c]=_byte(raw[i+c]+(v-raw[i+c])*weight);
   }
  }
 }
 return out;
}
Uint8List _motion929(Uint8List raw,int w,int h,Uint8List mask,List<int> dx,List<int> dy,double strength){
 final out=Uint8List.fromList(raw);
 for(var y=0;y<h;y++){for(var x=0;x<w;x++){
   final i=(y*w+x)*4,wt=mask[y*w+x]/255*strength;if(wt==0)continue;
   var a=0,rr=0,gg=0,bb=0;
   for(var p=0;p<dx.length;p++){
    final j=((y+dy[p]).clamp(0,h-1)*w+(x+dx[p]).clamp(0,w-1))*4,v=raw[j+3];
    a+=v;rr+=raw[j]*v;gg+=raw[j+1]*v;bb+=raw[j+2]*v;
   }
   final orig=raw[i+3]*(1-wt),mix=wt/dx.length,alpha=orig+a*mix;
   out[i+3]=_byte(alpha);
   if(alpha<=0){out[i]=0;out[i+1]=0;out[i+2]=0;}else{
    out[i]=_byte((raw[i]*orig+rr*mix)/alpha);
    out[i+1]=_byte((raw[i+1]*orig+gg*mix)/alpha);
    out[i+2]=_byte((raw[i+2]*orig+bb*mix)/alpha);
   }
 }}
 return out;
}
