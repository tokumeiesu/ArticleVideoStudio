import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// Immutable embedded opaque RGB8, with row zero at the top of the image.
class MeshTexture {
  MeshTexture._(this.width,this.height,this.rgbHex);
  final int width,height;
  final String rgbHex;
  static const maxDimension=1024,maxInputBytes=16*1024*1024;
  factory MeshTexture.parse(Object? raw){
    if(raw is! Map||raw.length!=3||!['width','height','rgb_hex'].every(raw.containsKey))throw const FormatException('AVSM テクスチャ形式不正');
    final w=raw['width'],h=raw['height'],hex=raw['rgb_hex'];
    if(w is! int||h is! int||w<1||h<1||w>maxDimension||h>maxDimension||hex is! String||hex.length!=w*h*6||!validHex(hex))throw const FormatException('AVSM テクスチャ範囲不正');
    return MeshTexture._(w,h,hex);
  }
  static bool validHex(String hex){for(var i=0;i<hex.length;i++){final c=hex.codeUnitAt(i);if(!(c>=48&&c<=57||c>=97&&c<=102))return false;}return true;}
  Map<String,dynamic> toJson()=>{'width':width,'height':height,'rgb_hex':rgbHex};
  late final Uint8List _rgba=_decode();
  Uint8List _decode(){final out=Uint8List(width*height*4);for(var i=0;i<width*height;i++){for(var j=0;j<3;j++){final start=i*6+j*2;int digit(int c)=>c<=57?c-48:c-87;out[i*4+j]=digit(rgbHex.codeUnitAt(start))*16+digit(rgbHex.codeUnitAt(start+1));}out[i*4+3]=255;}return out;}
  List<int> sample(Offset uv){final x=(uv.dx*width).floor().clamp(0,width-1).toInt(),y=((1-uv.dy)*height).floor().clamp(0,height-1).toInt();final i=(y*width+x)*4;return [_rgba[i],_rgba[i+1],_rgba[i+2]];}
  factory MeshTexture.blank()=>MeshTexture._(256,256,List.filled(256*256,'ffffff').join());
  /// Port of StudioTexturePaintFix66's bounded stamp/segment algorithm.
  /// Points are normalized top-left image coordinates; white paint replaces alpha erase in RGB8.
  MeshTexture paintStroke(List<Offset> points,int diameter,Color color){
    if(points.isEmpty||points.length>2048||diameter<1||diameter>128||points.any((p)=>!p.dx.isFinite||!p.dy.isFinite))throw const FormatException('ブラシ入力不正');
    final pixels=Uint8List.fromList(_rgba),radius=diameter~/2;
    final argb=color.toARGB32(),r=(argb>>16)&255,g=(argb>>8)&255,b=argb&255;
    Offset pixel(Offset p)=>Offset((p.dx*width).clamp(0,width-1).toDouble(),(p.dy*height).clamp(0,height-1).toDouble());
    void stamp(Offset p){final cx=p.dx.round(),cy=p.dy.round();for(var y=math.max(0,cy-radius);y<=math.min(height-1,cy+radius);y++){for(var x=math.max(0,cx-radius);x<=math.min(width-1,cx+radius);x++){if((x-cx)*(x-cx)+(y-cy)*(y-cy)>radius*radius)continue;final i=(y*width+x)*4;pixels[i]=r;pixels[i+1]=g;pixels[i+2]=b;}}}
    var last=pixel(points.first);stamp(last);
    for(final point in points.skip(1)){final next=pixel(point),delta=next-last;final steps=math.max(1,(delta.distance/math.max(1,radius*.35)).ceil());for(var i=1;i<=steps;i++){stamp(last+delta*(i/steps));}last=next;}
    const digits='0123456789abcdef';final hex=Uint8List(width*height*6);var j=0;
    for(var i=0;i<pixels.length;i+=4){for(var k=0;k<3;k++){final n=pixels[i+k];hex[j++]=digits.codeUnitAt(n>>4);hex[j++]=digits.codeUnitAt(n&15);}}
    return MeshTexture._(width,height,String.fromCharCodes(hex));
  }
  Uint8List copyRgba()=>Uint8List.fromList(_rgba);
  static MeshTexture fromRgba(int width,int height,Uint8List rgba){
    if(width<1||height<1||width>maxDimension||height>maxDimension||rgba.length!=width*height*4)throw const FormatException('画像容量不正');
    const digits='0123456789abcdef';final hex=Uint8List(width*height*6);var j=0;
    for(var i=0;i<rgba.length;i+=4){if(rgba[i+3]!=255)throw const FormatException('不透明RGBのみ');for(var k=0;k<3;k++){final n=rgba[i+k];hex[j++]=digits.codeUnitAt(n>>4);hex[j++]=digits.codeUnitAt(n&15);}}
    return MeshTexture._(width,height,String.fromCharCodes(hex));
  }
  bool same(MeshTexture? other)=>other!=null&&width==other.width&&height==other.height&&rgbHex==other.rgbHex;
  /// Replace exactly one ORM channel with the luminance of an opaque data image.
  /// Preserve existing dimensions; resample the incoming channel with nearest neighbor.
  static MeshTexture packOrmChannel(MeshTexture? existing,MeshTexture input,int channel){
    if(channel<0||channel>2)throw const FormatException('ORMチャンネル不正');
    final w=existing?.width??input.width,h=existing?.height??input.height;
    final hex=StringBuffer();
    for(var y=0;y<h;y++){for(var x=0;x<w;x++){
      final uv=Offset((x+.5)/w,1-(y+.5)/h),q=input.sample(uv);
      final rgb=existing?.sample(uv)??[255,255,255];
      rgb[channel]=(q[0]*.2126+q[1]*.7152+q[2]*.0722).round().clamp(0,255).toInt();
      for(final n in rgb){hex.write(n.toRadixString(16).padLeft(2,'0'));}
    }}
    return MeshTexture._(w,h,hex.toString());
  }
  /// Convert scalar luminance heights to OpenGL-style tangent normals.
  /// Height amplitude is 0.02 in UV units; edge derivatives are one-sided.
  MeshTexture toNormalMap(){
    double heightAt(int x,int y){final i=(y*width+x)*4;return (_rgba[i]*.2126+_rgba[i+1]*.7152+_rgba[i+2]*.0722)/255;}
    final hex=StringBuffer();int encode(double v)=>(128+127*v).round().clamp(0,255).toInt();
    for(var y=0;y<height;y++){for(var x=0;x<width;x++){
      final left=math.max(0,x-1),right=math.min(width-1,x+1),top=math.max(0,y-1),bottom=math.min(height-1,y+1);
      final du=left==right?0.0:(heightAt(right,y)-heightAt(left,y))*width/(right-left)*.02;
      final dv=top==bottom?0.0:(heightAt(x,top)-heightAt(x,bottom))*height/(bottom-top)*.02;
      final l=math.sqrt(du*du+dv*dv+1);
      for(final v in [-du/l,-dv/l,1/l]){hex.write(encode(v).toRadixString(16).padLeft(2,'0'));}
    }}return MeshTexture._(width,height,hex.toString());
  }
  /// Convert selected image once. Bounded decode, preserve aspect ratio, flatten transparency onto white.
  static Future<MeshTexture> fromEncoded(Uint8List bytes,{bool dataMap=false,int dimensionLimit=maxDimension}) async {
    final (width,height,pixels)=await decodeStraightRgba789(bytes,dimensionLimit:dimensionLimit);
    const digits='0123456789abcdef';
    final hex=Uint8List(width*height*6);var offset=0;
    for(var i=0;i<pixels.length;i+=4){
      final a=pixels[i+3];
      if(dataMap&&a!=255)throw const FormatException('Data maps require opaque pixels');
      for(var j=0;j<3;j++){
        final value=(pixels[i+j]*a+255*(255-a)+127)~/255;
        hex[offset++]=digits.codeUnitAt(value>>4);hex[offset++]=digits.codeUnitAt(value&15);
      }
    }
    return MeshTexture._(width,height,String.fromCharCodes(hex));
  }

  /// Shared decoder with straight, not white-matted, RGBA.
  static Future<(int,int,Uint8List)> decodeStraightRgba789(Uint8List bytes,{int dimensionLimit=maxDimension}) async {
    if(dimensionLimit<1||dimensionLimit>maxDimension)throw const FormatException('画像解像度上限不正');
    if(bytes.isEmpty||bytes.length>maxInputBytes)throw const FormatException('画像は16 MiB以下');
    final buffer=await ui.ImmutableBuffer.fromUint8List(bytes);
    try{
      final descriptor=await ui.ImageDescriptor.encoded(buffer);
      try{
        final w=descriptor.width,h=descriptor.height;
        if(w<1||h<1||w>4096||h>4096)throw const FormatException('元画像は4096×4096以下');
        final scale=math.min(1.0,dimensionLimit/math.max(w,h));
        final codec=await descriptor.instantiateCodec(targetWidth:math.max(1,(w*scale).round()),targetHeight:math.max(1,(h*scale).round()));
        try{
          final frame=await codec.getNextFrame();final image=frame.image;
          try{
            final data=await image.toByteData(format:ui.ImageByteFormat.rawStraightRgba);
            if(data==null)throw const FormatException('画像を読み込めません');
            final pixels=data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes);
            if(image.width<1||image.height<1||image.width>dimensionLimit||image.height>dimensionLimit||pixels.length!=image.width*image.height*4)throw const FormatException('画像寸法・画素数不一致');
            return (image.width,image.height,pixels);
          }finally{image.dispose();}
        }finally{codec.dispose();}
      }finally{descriptor.dispose();}
    }finally{buffer.dispose();}
  }
}

/// Decode immutable raw pixels for editor previews only. The final render is Rust/wgpu.
class MeshTextureImage extends StatefulWidget {
  const MeshTextureImage({super.key,required this.texture,required this.builder});
  final MeshTexture? texture;
  final Widget Function(ui.Image?) builder;
  @override State<MeshTextureImage> createState()=>_MeshTextureImageState();
}
class _MeshTextureImageState extends State<MeshTextureImage>{
  ui.Image? image;int generation=0;
  @override void initState(){super.initState();refresh();}
  @override void didUpdateWidget(covariant MeshTextureImage old){super.didUpdateWidget(old);if(!identical(old.texture,widget.texture)&&!(widget.texture?.same(old.texture)??false))refresh();}
  void refresh(){final token=++generation;image?.dispose();image=null;final t=widget.texture;if(t==null)return;
    ui.decodeImageFromPixels(t._rgba,t.width,t.height,ui.PixelFormat.rgba8888,(next){if(!mounted||token!=generation){next.dispose();return;}setState(()=>image=next);});
  }
  @override void dispose(){generation++;image?.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>widget.builder(image);
}

/// Each immutable map is decoded independently; no atlas or resolution changes.
class MeshTextureImages extends StatelessWidget {
  const MeshTextureImages({super.key,required this.textures,required this.builder});
  final Map<int,MeshTexture> textures;
  final Widget Function(Map<int,ui.Image>) builder;
  @override Widget build(BuildContext context){
    final entries=textures.entries.toList();
    Widget walk(int i,Map<int,ui.Image> images){
      if(i==entries.length)return builder(images);
      final e=entries[i];
      return MeshTextureImage(key:ValueKey(e.key),texture:e.value,builder:(image)=>walk(i+1,{...images,if(image!=null)e.key:image}));
    }
    return walk(0,{});
  }
}
