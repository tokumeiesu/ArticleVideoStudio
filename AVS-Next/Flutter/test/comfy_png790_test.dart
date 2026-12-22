import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:avs_next/ai_production.dart';
import 'package:avs_next/comfy_png_export790.dart';
import 'package:avs_next/comfy_portable758.dart';
import 'package:avs_next/mesh_texture.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:avs_next/workflow_canvas435.dart';
import 'package:flutter_test/flutter_test.dart';
Map<String,dynamic> node(String t,Map<String,dynamic> p)=>{'class_type':t,'inputs':p};
Map<String,dynamic> request({bool split=false,bool invert=false})=>{
 'op':'portable_graph758','images':{'a':{'width':3,'height':1,'rgb_hex':'123456ff0000dcbdfe','alpha_hex':'0080ff'}},
 'workflow':<String,dynamic>{
  'a':node('LoadImage',{'image':'fixture.png'}),
  'j':node('JoinImageWithAlpha',{'image':['a',0],'alpha':['a',1]}),
  if(split)'s':node('SplitImageWithAlpha',{'image':['j',0]}),
  if(split)'i':node('MaskToImage',{'mask':['s',1]}),
  if(invert)'inv':node('ImageInvert',{'image':['j',0]}),
  'o':node('SaveImage',{'images':[split?'i':invert?'inv':'j',0],'filename_prefix':'transparent'}),
 },
};
(Uint8List,int) png(Map<String,dynamic> req){
 final o=(runPortableComfy758(req)['outputs'] as List).single;
 final bytes=base64Decode(o['png'] as String);return (bytes,bytes[25]);
}
List<int> raw(Uint8List data){
 final z=BytesBuilder();final b=ByteData.sublistView(data);
 for(var i=8;i+12<=data.length;){
   final n=b.getUint32(i);final type=ascii.decode(data.sublist(i+4,i+8));
   if(type=='IDAT')z.add(data.sublist(i+8,i+8+n));
   i+=n+12;
 }
 return zlib.decode(z.takeBytes());
}
void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 test('straight RGBA bytes and alpha survive the normal SaveImage production job',()async{
  final p=AiProduction(),j=ProductionJobs();addTearDown(p.dispose);addTearDown(j.close);
  final req=request();
  final graph=req['workflow'] as Map<String,dynamic>;checkGraph435(graph);
  expect(socketOptions435(graph,'j','alpha'),[('a',1)]);
  await p.executePrivateGraph(j,req);
  expect(p.error,isEmpty);
  final bytes=p.generatedImages.single.image.png;
  expect(bytes,png(req).$1);
  expect(bytes[25],6);
  expect(raw(bytes),[0,0x12,0x34,0x56,0,255,0,0,128,0xdc,0xbd,0xfe,255]);
  final (w,h,rgba)=await MeshTexture.decodeStraightRgba789(bytes);
  expect([w,h,rgba[3],rgba[7],rgba[11]],[3,1,0,128,255]);
  final scratch=await Directory.systemTemp.createTemp('comfy-export-790-');
  addTearDown(()=>scratch.delete(recursive:true));
  final file=await writeComfyPng790(bytes,destination:File('${scratch.path}/public.png'));
  final private=await writeComfyPng790(bytes,privateRoot:Directory('${scratch.path}/exports'));
  expect(await file.readAsBytes(),bytes);expect(await private.readAsBytes(),bytes);
  await expectLater(writeComfyPng790(bytes,destination:file),throwsA(isA<FileSystemException>()));
  expect(await file.readAsBytes(),bytes);
 });
 test('explicit Split exposes the inverse alpha as a distinct typed mask',(){
  final req=request(split:true);checkGraph435(req['workflow'] as Map<String,dynamic>);
  final (bytes,format)=png(req);expect(format,2);
  expect(raw(bytes),[0,255,255,255,127,127,127,0,0,0]);
 });
 test('bilinear mask alignment uses edge clamp and preserves resized opacity',(){
  final req=request();final g=req['workflow'] as Map<String,dynamic>;
  g['sized']=node('EmptyImage',{'width':6,'height':1,'batch_size':1,'color':0x00ff00});
  g['j']['inputs']['image']=['sized',0];
  g['o2']=node('PreviewImage',{'images':['a',0]});
  final o=(runPortableComfy758(req)['outputs'] as List).first;
  final q=raw(base64Decode(o['png']));
  expect([for(var i=4;i<q.length;i+=4)q[i]],[0,32,96,160,223,255]);
 });
 test('opaque RGB behavior stays intact and RGB-only nodes refuse joined alpha',(){
  expect(()=>runPortableComfy758(request(invert:true)),throwsFormatException);
  final req=request();final g=req['workflow'] as Map<String,dynamic>;
  g.remove('j');g['o']['inputs']['images']=['a',0];expect(png(req).$2,2);
 });
}
