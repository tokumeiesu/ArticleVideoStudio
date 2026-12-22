import 'dart:convert';
import 'package:avs_next/ai_production.dart';
import 'package:avs_next/comfy_portable758.dart';
import 'package:avs_next/mesh_texture.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:avs_next/workflow_canvas435.dart';
import 'package:flutter_test/flutter_test.dart';
Map<String,dynamic> request(String dir,{bool match=false,bool second=true,int space=1})=>{
 'op':'portable_graph758','workflow':{
 'a':{'class_type':'AVSLoadImage','inputs':{}},
 if(second)'b':{'class_type':'AVSLoadImage','inputs':{}},
 's':{'class_type':'ImageStitch','inputs':{'image1':['a',0],'direction':dir,'match_image_size':match,'spacing_width':space,'spacing_color':'red',if(second)'image2':['b',0]}},
 'p':{'class_type':'PreviewImage','inputs':{'images':['s',0]}},
 },'images':{'a':{'width':2,'height':1,'rgb_hex':'101112202122'},if(second)'b':{'width':1,'height':2,'rgb_hex':'303132404142'}}};
Future<List<Object>> pixels(Map<String,dynamic> req) async {
 final out=(runPortableComfy758(req)['outputs'] as List).single;
 final img=await MeshTexture.fromEncoded(base64Decode(out['png'] as String));
 return [img.width,img.height,img.rgbHex];
}
void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 const a='101112202122',b='303132',c='404142',z='000000',r='ff0000ff0000';
 test('four directions, rounded red gap and centered black padding',()async{
  for(final (dir,w,h,hex) in [
  ('right',5,2,'$a$r$b$z$z$r$c'),('left',5,2,'$b$r$a$c$r$z$z'),
  ('down',2,5,'$a$r$r$b$z$c$z'),('up',2,5,'$b$z$c$z$r$r$a'),
  ]){
   final req=request(dir);
   expect(portableComfyGraph758(req['workflow']),isTrue);
   expect(await pixels(req),[w,h,hex],reason:dir);
  }
  expect(workflowTemplates435['ImageStitch']!['match_image_size'],false);
 });
 test('normal production job publishes both images in a single preview',()async{
  final prod=AiProduction(),jobs=ProductionJobs();
  addTearDown(prod.dispose);addTearDown(jobs.close);
  await prod.executePrivateGraph(jobs,request('down'));
  expect(prod.error,isEmpty);
  expect(prod.workflowRecipe?['backend'],'avs_portable_rgb758');
  final img=await MeshTexture.fromEncoded(prod.generatedImages.single.image.png);
  expect([img.width,img.height,img.rgbHex],[2,5,'$a$r$r$b$z$c$z']);
 });
 test('single-image passthrough; no fallback for Lanczos or oversized result',()async{
  expect(await pixels(request('left',match:true,second:false)),[2,1,a]);
  expect(portableComfyGraph758(request('left',match:true)['workflow']),isFalse);
  expect(portableComfyGraph758(request('diagonal')['workflow']),isFalse);
  expect(()=>runPortableComfy758(request('left',space:1024)),throwsFormatException);
 });
}

