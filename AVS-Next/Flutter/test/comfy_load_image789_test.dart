import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:avs_next/ai_production.dart';
import 'package:avs_next/comfy_load_image789.dart';
import 'package:avs_next/comfy_portable758.dart';
import 'package:avs_next/mesh_texture.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:avs_next/workflow_canvas435.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List pixelsPng(List<int> pixels,{bool rgba=true}){
  Uint8List be(int i)=>(ByteData(4)..setUint32(0,i)).buffer.asUint8List();
  final out=BytesBuilder()..add([137,80,78,71,13,10,26,10]);
  void chunk(String name,List<int> data){
    final bytes=[...name.codeUnits,...data];var crc=0xffffffff;
    for(final b in bytes){crc^=b;for(var k=0;k<8;k++){crc=(crc>>>1)^((crc&1)==1?0xedb88320:0);}}
    out..add(be(data.length))..add(bytes)..add(be(crc^0xffffffff));
  }
  chunk('IHDR',[...be(pixels.length~/(rgba?4:3)),...be(1),8,rgba?6:2,0,0,0]);
  chunk('IDAT',zlib.encode([0,...pixels]));chunk('IEND',[]);return out.takeBytes();
}
Map<String,dynamic> n(String t,Map<String,dynamic> inputs)=>{'class_type':t,'inputs':inputs};
Map<String,dynamic> recipe(Map<String,dynamic> payload,{bool overlay=false}){
 final graph={
  'a':n('LoadImage',{'image':'selected.png'}),
  if(!overlay)'rgb':n('MaskToImage',{'mask':['a',1]}),
  if(overlay)'b':n('EmptyImage',{'width':3,'height':1,'batch_size':1,'color':0x0000ff}),
  if(overlay)'i':n('InvertMask',{'mask':['a',1]}),
  if(overlay)'c':n('ImageCompositeMasked',{'destination':['b',0],'source':['a',0],'x':0,'y':0,'resize_source':false,'mask':['i',0]}),
  'p':n('PreviewImage',{'images':[overlay?'c':'rgb',0]}),
 };
 return {'op':'portable_graph758','workflow':graph,'images':{'a':payload}};
}
Future<MeshTexture> render(Map<String,dynamic> req)async{
 final out=(runPortableComfy758(req)['outputs'] as List).single;
 return MeshTexture.fromEncoded(base64Decode(out['png'] as String));
}
void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 final source=pixelsPng([0,0,0,0,255,0,0,128,255,0,0,255]);
 test('real PNG decoder, inverse alpha mask and straight source color',()async{
  final loaded=await loadPortableComfyImage789(source);
  expect(loaded['alpha_hex'],'0080ff');
  expect(loaded['rgb_hex'],'000000ff0000ff0000');
  final mask=await render(recipe(loaded));
  expect([mask.width,mask.height,mask.rgbHex],[3,1,'ffffff7f7f7f000000']);
  expect((await MeshTexture.fromEncoded(source)).rgbHex,'ffffffff7f7fff0000');
 });
 test('real production job composites decoded original alpha over blue',()async{
  final prod=AiProduction(),jobs=ProductionJobs();
  addTearDown(prod.dispose);addTearDown(jobs.close);
  final graph=recipe(await loadPortableComfyImage789(source),overlay:true);
  checkGraph435(graph['workflow']);
  await prod.executePrivateGraph(jobs,graph);
  expect(prod.error,isEmpty);expect(prod.workflowRecipe?['backend'],'avs_portable_rgb758');
  final rgb=await MeshTexture.fromEncoded(prod.generatedImages.single.image.png);
  expect([rgb.width,rgb.height,rgb.rgbHex],[3,1,'0000ff80007fff0000']);
 });
 test('opaque RGB has Comfy 64x64 empty mask; explicit opaque RGBA keeps its size',()async{
  final rgb=await loadPortableComfyImage789(pixelsPng([12,70,40],rgba:false));
  final opaque=await loadPortableComfyImage789(pixelsPng([12,70,40,255]));
  expect(rgb.containsKey('alpha_hex'),isFalse);expect(opaque['alpha_hex'],'ff');
  final a=await render(recipe(rgb)),b=await render(recipe(opaque));
  expect([a.width,a.height,a.rgbHex.substring(0,6)],[64,64,'000000']);
  expect([b.width,b.height,b.rgbHex],[1,1,'000000']);
 });
 test('mask port is typed and cannot silently substitute image or invalid alpha',(){
  final req=recipe({'width':1,'height':1,'rgb_hex':'000000','alpha_hex':'x0'});
  final g=req['workflow'] as Map<String,dynamic>;
  expect(graphOutputs450(g,'a'),['IMAGE','MASK']);
  expect(socketOptions435(g,'rgb','mask'),[('a',1)]);
  expect(()=>runPortableComfy758(req),throwsFormatException);
  g['rgb']['inputs']['mask']=['a',0];
  expect(()=>checkGraph435(g),throwsFormatException);
 });
}
