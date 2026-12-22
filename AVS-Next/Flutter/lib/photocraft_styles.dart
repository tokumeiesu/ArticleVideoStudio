import 'dart:math' as math;
import 'dart:typed_data';
import 'photocraft_tiles425.dart';

// PhotoCraft compose/effects.rs: exterior effects below the layer; interior
// effects recolor within its existing alpha. This is a bounded RGBA8, normal
// blend implementation on the source image rectangle, not a backdrop renderer.
const photoStyleModes=['stroke','innerGlow','outerGlow','dropShadow','colorOverlay','innerShadow','bevel'];
int _byte(double v)=>v.round().clamp(0,255).toInt();

// Zero outside the image, two box passes (tent) as in PhotoCraft's soft maps.
Float32List _box(Float32List src,int w,int h,int r,bool horizontal){
  if(r==0)return src;
  final out=Float32List(w*h),length=horizontal?w:h,lines=horizontal?h:w,den=(2*r+1).toDouble();
  for(var line=0;line<lines;line++){
    int idx(int x)=>horizontal?line*w+x:x*w+line;
    double sample(int x)=>x<0||x>=length?0.0:src[idx(x)];
    double sum=0;for(var k=-r;k<=r;k++){sum+=sample(k);}
    for(var x=0;x<length;x++){out[idx(x)]=sum/den;sum+=sample(x+r+1)-sample(x-r);}
  }return out;
}
Float32List _tent(Float32List src,int w,int h,int r){
  for(var i=0;i<2;i++){src=_box(_box(src,w,h,r,true),w,h,r,false);}return src;
}
// Exact squared Euclidean distance for a binary silhouette, separable lower
// envelope of parabolas. Fractional alpha is still retained in the output.
Float32List _distance(Float32List alpha,int w,int h,bool toInside,{double threshold=.5}){
  const inf=1e15;
  final tmp=Float32List(w*h),out=Float32List(w*h),n=math.max(w,h);
  final f=Float64List(n),d=Float64List(n),z=Float64List(n+1);final v=Int32List(n);
  void transform(int count){
    var k=0;v[0]=0;z[0]=-double.infinity;z[1]=double.infinity;
    for(var q=1;q<count;q++){
      double cross(int j)=>(f[q]+q*q-f[j]-j*j)/(2*(q-j));
      var s=cross(v[k]);while(k>0&&s<=z[k]){k--;s=cross(v[k]);}
      k++;v[k]=q;z[k]=s;z[k+1]=double.infinity;
    }
    k=0;for(var q=0;q<count;q++){while(z[k+1]<q){k++;}final delta=q-v[k];d[q]=delta*delta+f[v[k]];}
  }
  for(var y=0;y<h;y++){for(var x=0;x<w;x++){f[x]=((alpha[y*w+x]>=threshold)==toInside)?0.0:inf;}transform(w);for(var x=0;x<w;x++){tmp[y*w+x]=d[x];}}
  for(var x=0;x<w;x++){for(var y=0;y<h;y++){f[y]=tmp[y*w+x];}transform(h);for(var y=0;y<h;y++){var value=d[y];if(!toInside){final edge=math.min(math.min(x+1,w-x),math.min(y+1,h-y));value=math.min(value,(edge*edge).toDouble());}out[y*w+x]=math.sqrt(math.max(0.0,value));}}
  return out;
}

Uint8List photoStylePixels(Uint8List raw,int w,int h,Uint8List selection,{required String mode,required int color,required double size,required double distance,required double angle,required String position,required double strength}){
  if(w<1||h<1||raw.length!=w*h*4||selection.length!=w*h||(!photoStyleModes.contains(mode)||mode=='bevel')||color<0||color>0xffffff||!size.isFinite||size<0||size>64||!distance.isFinite||distance<0||distance>64||!angle.isFinite||angle<0||angle>360||!['inside','outside','center'].contains(position)||!strength.isFinite||strength<0||strength>1)throw const FormatException('レイヤースタイル値が不正です');
  if(strength==0)return Uint8List.fromList(raw);
  // Two box passes, shifted bilinear sampling and saturated distance bands.
  final halo=2*(size/2).ceil()+distance.ceil()+3;
  return photoTiledPixels425(raw,w,h,selection,halo:halo,render:(pixels,tw,th,coverage)=>
    _photoStyleTile425(pixels,tw,th,coverage,mode,color,size,distance,angle,position,strength));
}
Uint8List _photoStyleTile425(Uint8List raw,int w,int h,Uint8List selection,String mode,int color,double size,double distance,double angle,String position,double strength){
  final out=Uint8List.fromList(raw);
  final rgb=[(color>>16)&255,(color>>8)&255,color&255];
  final alpha=Float32List(w*h);for(var p=0;p<alpha.length;p++){alpha[p]=raw[p*4+3]/255;}
  Float32List? soft,inside,outside;
  if(mode=='dropShadow'||mode=='outerGlow'||mode=='innerGlow'||mode=='innerShadow'){soft=_tent(alpha,w,h,(size/2).ceil());}
  if(mode=='stroke'){
    if(position!='outside')inside=_distance(alpha,w,h,false);
    if(position!='inside')outside=_distance(alpha,w,h,true);
  }
  final radians=angle*math.pi/180,dx=-math.cos(radians)*distance,dy=math.sin(radians)*distance;
  double sample(double x,double y){
    final xx=x.floor(),yy=y.floor(),fx=x-xx,fy=y-yy;
    double get(int a,int b)=>a<0||b<0||a>=w||b>=h?0.0:soft![b*w+a];
    return get(xx,yy)*(1-fx)*(1-fy)+get(xx+1,yy)*fx*(1-fy)+get(xx,yy+1)*(1-fx)*fy+get(xx+1,yy+1)*fx*fy;
  }
  double edge(double d,double width)=>(width+0.5-d).clamp(0.0,1.0).toDouble();
  for(var p=0;p<alpha.length;p++){
    final i=p*4,a=alpha[p],s=strength*selection[p]/255;if(s==0)continue;
    double inner=0,outer=0;
    switch(mode){
      case 'colorOverlay':inner=s;break;
      case 'innerGlow':inner=s*(1-soft![p]);break;
      case 'innerShadow':inner=s*(1-sample(p%w+dx,p~/w+dy));break;
      case 'outerGlow':outer=s*soft![p];break;
      case 'dropShadow':outer=s*sample(p%w-dx,p~/w-dy);break;
      case 'stroke':final r=position=='center'?size/2:size;if(a>=.5&&inside!=null){inner=s*edge(inside[p],r);}if(a<.5&&outside!=null){outer=s*edge(outside[p],r);}break;
    }
    // Interior paint does not add alpha at partially transparent edges.
    // Exterior paint is behind original content, using straight RGBA output.
    final back=outer*(1-a),total=a+back;
    if(total<=0)continue;
    for(var c=0;c<3;c++){final front=raw[i+c]+(rgb[c]-raw[i+c])*inner;out[i+c]=_byte((front*a+rgb[c]*back)/total);}
    out[i+3]=_byte(total*255);
  }return out;
}


/// Bevel styles on the source rectangle; exterior paint is baked
/// behind the source, not evaluated against the document backdrop.
class PhotoBevelSettings {
  const PhotoBevelSettings({this.style='inner',this.technique='smooth',this.depth=1,this.altitude=30,this.soften=0,this.up=true,this.highlightColor=0xffffff,this.shadowColor=0,this.highlightOpacity=.75,this.shadowOpacity=.75});
  final String style,technique;
  final double depth,altitude,soften,highlightOpacity,shadowOpacity;
  final bool up;
  final int highlightColor,shadowColor;
  bool get valid=>const ['inner','outer','emboss','pillow'].contains(style)&&const ['smooth','chiselHard','chiselSoft'].contains(technique)&&depth.isFinite&&depth>=0&&depth<=10&&altitude.isFinite&&altitude>=0&&altitude<=90&&soften.isFinite&&soften>=0&&soften<=16&&highlightColor>=0&&highlightColor<=0xffffff&&shadowColor>=0&&shadowColor<=0xffffff&&highlightOpacity.isFinite&&highlightOpacity>=0&&highlightOpacity<=1&&shadowOpacity.isFinite&&shadowOpacity>=0&&shadowOpacity<=1;
  factory PhotoBevelSettings.fromJson(Map<String,dynamic> m)=>PhotoBevelSettings(style:m['style'] as String? ?? 'inner',technique:m['technique'] as String? ?? 'smooth',depth:(m['depth'] as num).toDouble(),altitude:(m['altitude'] as num).toDouble(),soften:(m['soften'] as num).toDouble(),up:m['up'] as bool,highlightColor:m['highlightColor'] as int,shadowColor:m['shadowColor'] as int,highlightOpacity:(m['highlightOpacity'] as num).toDouble(),shadowOpacity:(m['shadowOpacity'] as num).toDouble());
  Map<String,dynamic> toJson()=>{if(style!='inner')'style':style,if(technique!='smooth')'technique':technique,'depth':depth,'altitude':altitude,'soften':soften,'up':up,'highlightColor':highlightColor,'shadowColor':shadowColor,'highlightOpacity':highlightOpacity,'shadowOpacity':shadowOpacity};
  PhotoBevelSettings copyWith({String? style,String? technique,double? depth,double? altitude,double? soften,bool? up,int? highlightColor,int? shadowColor,double? highlightOpacity,double? shadowOpacity})=>PhotoBevelSettings(style:style??this.style,technique:technique??this.technique,depth:depth??this.depth,altitude:altitude??this.altitude,soften:soften??this.soften,up:up??this.up,highlightColor:highlightColor??this.highlightColor,shadowColor:shadowColor??this.shadowColor,highlightOpacity:highlightOpacity??this.highlightOpacity,shadowOpacity:shadowOpacity??this.shadowOpacity);
}

/// PhotoCraft blur.rs: two fractional-width box passes per axis, with
/// padded intermediate samples so zero-extended edges are not truncated
/// between passes. Sliding sums keep this O(pixels + perimeter * radius).
Float32List photoBevelTent(Float32List src,int w,int h,double width){
  if(w<1||h<1||src.length!=w*h||!width.isFinite||width<0||width>64)throw const FormatException('ベベルのぼかし値が不正です');
  if(width<=1)return Float32List.fromList(src);
  final half=width/2,r=(half-.5).ceil(),f=(half-r+.5).clamp(0.0,1.0).toDouble();
  Float32List axis(Float32List input,bool horizontal){
    final out=Float32List(w*h),n=horizontal?w:h,lines=horizontal?h:w,mid=Float64List(n+2*r);
    for(var line=0;line<lines;line++){
      int at(int x)=>horizontal?line*w+x:x*w+line;
      double a(int x)=>x<0||x>=n?0.0:input[at(x)];
      double b(int x)=>x<0||x>=mid.length?0.0:mid[x];
      // First pass centred at -r, then slide the full-weight interior.
      double sum=0;for(var k=-r+1;k<=r-1;k++){sum+=a(k-r);}
      for(var j=0;j<mid.length;j++){
        final x=j-r;mid[j]=(sum+f*(a(x-r)+a(x+r)))/width;
        sum+=a(x+r)-a(x-r+1);
      }
      sum=0;for(var k=1;k<2*r;k++){sum+=b(k);}
      for(var x=0;x<n;x++){
        final j=x+r;out[at(x)]=(sum+f*(b(j-r)+b(j+r)))/width;
        sum+=b(j+r)-b(j-r+1);
      }
    }return out;
  }
  return axis(axis(src,true),false);
}

/// Chisel facet profile (PhotoCraft bevel_chisel_h). The caller supplies
/// distances from the approximate alpha edge, positive on the relevant side.
double photoBevelChiselRamp(String style,double size,double din,double dout,bool soft){
  final ramp=size+1;
  double unit(double v)=>v.clamp(0.0,1.0).toDouble();
  if(style=='outer'){
    final top=(size+2)/ramp;
    if(dout<=0)return top;
    return soft?1-unit((dout+.5)/ramp):((size+1.5-dout)/ramp).clamp(0.0,top).toDouble();
  }
  if(style=='emboss'||style=='pillow'){
    final half=size/2+.5;
    return din > 0 ? 0.5 + 0.5 * unit(din/half) : 0.5 - 0.5 * unit(dout/half);
  }
  if(din<=0)return 0;
  return ((din+(soft?1.5:.5))/ramp).clamp(0.0,soft?(size+2)/ramp:1.0).toDouble();
}

/// Reuse the separable Euclidean distance field of the raster stroke effect.
/// The nonzero 8-bit silhouette and fractional edge samples approximate the reference's
/// refined subpixel edge distances; distant samples use centre distance - .5.
Float32List photoBevelChiselHeight(Float32List alpha,int w,int h,double size,String style,bool soft){
  if(w<1||h<1||alpha.length!=w*h||!size.isFinite||size<1||size>64||!const ['inner','outer','emboss','pillow'].contains(style))throw const FormatException('シゼルの設定値が不正です');
  final height=Float32List(w*h);
  if(!alpha.any((a)=>a>0))return height;
  final inside=_distance(alpha,w,h,false,threshold:.5/255),outside=_distance(alpha,w,h,true,threshold:.5/255);
  for(var p=0;p<height.length;p++){
    final a=alpha[p];
    final din=a>0&&a<1?a-.5:a>=.5?inside[p]-.5:-.5;
    final dout = a > 0 && a < 1 ? 0.5 - a : (a < 0.5 ? outside[p] - 0.5 : -0.5);
    height[p]=photoBevelChiselRamp(style,size,din,dout,soft);
  }
  // Only emboss/pillow use the extra tent in Chisel Soft, as in PhotoCraft.
  return soft&&(style=='emboss'||style=='pillow')?photoBevelTent(height,w,h,math.max(1.0,size/4)):height;
}

/// Bevel from a height map; flat surface is neutral. Screen
/// highlights and Multiply shadows preserve the original straight alpha.
Uint8List photoInnerBevelPixels(Uint8List raw,int w,int h,Uint8List selection,{required double size,required double angle,required double strength,required PhotoBevelSettings settings,double scale=1}){
  if(w<1||h<1||raw.length!=w*h*4||selection.length!=w*h||!settings.valid||!size.isFinite||size<1||size>64||!angle.isFinite||angle<0||angle>360||!strength.isFinite||strength<0||strength>1||!scale.isFinite||scale<=0||scale>1)throw const FormatException('ベベルの画像または設定値が不正です');
  if(strength==0||settings.depth==0||(settings.highlightOpacity==0&&settings.shadowOpacity==0))return Uint8List.fromList(raw);
  // Finite distance ramps, tent smoothing and central differences. Include
  // the extra Chisel Soft emboss pass and its lighting samples in the halo.
  final halo=2*size.ceil()+2*settings.soften.ceil()+8;
  return photoTiledPixels425(raw,w,h,selection,halo:halo,render:(pixels,tw,th,coverage)=>
    _photoBevelTile425(pixels,tw,th,coverage,size,angle,strength,settings,scale));
}
Uint8List _photoBevelTile425(Uint8List raw,int w,int h,Uint8List selection,double size,double angle,double strength,PhotoBevelSettings settings,double scale){
  final out=Uint8List.fromList(raw);
  final emboss=settings.style=='emboss'||settings.style=='pillow';
  final width=math.max(1.0,emboss?(size*scale/2).ceilToDouble():size*scale),alpha=Float32List(w*h);
  for(var p=0;p<alpha.length;p++){alpha[p]=raw[p*4+3]/255;}
  final smooth=settings.technique=='smooth',chiselSize=math.max(1.0,size*scale);
  var height=smooth?photoBevelTent(alpha,w,h,width):photoBevelChiselHeight(alpha,w,h,chiselSize,settings.style,settings.technique=='chiselSoft');
  if(settings.soften*scale>1)height=photoBevelTent(height,w,h,settings.soften*scale);
  final az=angle*math.pi/180,el=settings.altitude*math.pi/180,se=math.sin(el),ce=math.cos(el);
  final lx=math.cos(az)*ce,ly=-math.sin(az)*ce,depth=settings.depth*width*(settings.up?1:-1)*(smooth?1.0:chiselSize/(2*width));
  double sample(int x,int y)=>x<0||x>=w||y<0||y>=h?0.0:height[y*w+x];
  // Retain the 00.418 inner calculation, including its edge coverage.
  if(settings.style!='inner'){
    for(var p=0;p<alpha.length;p++){
      final a=alpha[p],s=strength*selection[p]/255;if(s==0)continue;
      final x=p%w,y=p~/w,raised=height[p]>1e-5;
      final exterior=raised||((emboss||!smooth)&&(sample(x+1,y)>1e-5||sample(x-1,y)>1e-5||sample(x,y+1)>1e-5||sample(x,y-1)>1e-5));
      final gx=(sample(x+1,y)-sample(x-1,y))*.5*depth,gy=(sample(x,y+1)-sample(x,y-1))*.5*depth;
      double lighting(double sign)=>(-sign*gx*lx-sign*gy*ly+se)/math.sqrt(gx*gx+gy*gy+1)-se;
      double weight(double k)=>(k>0?k/math.max(1e-3,1-se):-k/math.max(1e-3,se)).clamp(0.0,1.0)*(k>0?settings.highlightOpacity:settings.shadowOpacity)*s;
      final ki=lighting(1),ko=lighting(settings.style=='pillow'?-1:1);
      final wi=emboss&&a>0?weight(ki):0.0,wo=exterior&&a<1?weight(ko):0.0;
      final back=wo*(1-a),total=a+back;if(total<=0)continue;
      final innerColor=ki>0?settings.highlightColor:settings.shadowColor,outerColor=ko>0?settings.highlightColor:settings.shadowColor;
      for(var c=0;c<3;c++){
        final i=p*4+c,base=raw[i]/255,tint=((innerColor>>((2-c)*8))&255)/255;
        final blend=ki>0?1-(1-base)*(1-tint):base*tint;
        final front=base+(blend-base)*wi,ex=((outerColor>>((2-c)*8))&255)/255;
        out[i]=_byte((front*a+ex*back)/total*255);
      }
      out[p*4+3]=_byte(total*255);
    }
    return out;
  }
  for(var p=0;p<alpha.length;p++){
    if(alpha[p]==0||selection[p]==0)continue;
    final x=p%w,y=p~/w,gx=(sample(x+1,y)-sample(x-1,y))*.5*depth,gy=(sample(x,y+1)-sample(x,y-1))*.5*depth;
    final shade=(-gx*lx-gy*ly+se)/math.sqrt(gx*gx+gy*gy+1),k=shade-se;
    final hi=k>0,opacity=hi?settings.highlightOpacity:settings.shadowOpacity,color=hi?settings.highlightColor:settings.shadowColor;
    final weight=(hi?k/math.max(1e-3,1-se):-k/math.max(1e-3,se)).clamp(0.0,1.0)*opacity*strength*selection[p]/255;
    for(var c=0;c<3;c++){
      final i=p*4+c,base=raw[i]/255,tint=((color>>((2-c)*8))&255)/255;
      final blend=hi?1-(1-base)*(1-tint):base*tint;
      out[i]=_byte((base+(blend-base)*weight)*255);
    }
  }return out;
}
