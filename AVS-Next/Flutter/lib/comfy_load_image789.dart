import 'dart:typed_data';
import 'mesh_texture.dart';

/// Input for the standard two-output ComfyUI LoadImage node. No file paths or
/// format guesses enter the worker. RGB and alpha are bytes from the decoder.
Future<Map<String,dynamic>> loadPortableComfyImage789(Uint8List bytes,{int dimensionLimit=MeshTexture.maxDimension}) async{
  final (w,h,rgba)=await MeshTexture.decodeStraightRgba789(bytes,dimensionLimit:dimensionLimit);
  final rgb=Uint8List(w*h*6),alpha=Uint8List(w*h*2);
  const digits='0123456789abcdef';
  const png=[137,80,78,71,13,10,26,10];
  // Fully opaque RGBA PNGs still have an explicit alpha plane.
  var hasAlpha=bytes.length>=26&&List.generate(8,(i)=>bytes[i]==png[i]).every((v)=>v)&&(bytes[25]==4||bytes[25]==6);
  void put(Uint8List out,int at,int value){
    out[at]=digits.codeUnitAt(value>>4);out[at+1]=digits.codeUnitAt(value&15);
  }
  for(var i=0;i<w*h;i++){
    for(var c=0;c<3;c++){put(rgb,i*6+c*2,rgba[i*4+c]);}
    final a=rgba[i*4+3];hasAlpha=hasAlpha||a!=255;put(alpha,i*2,a);
  }
  return {'width':w,'height':h,'rgb_hex':String.fromCharCodes(rgb),if(hasAlpha)'alpha_hex':String.fromCharCodes(alpha)};
}
