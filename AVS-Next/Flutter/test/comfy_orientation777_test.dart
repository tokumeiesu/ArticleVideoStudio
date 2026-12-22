import 'dart:convert';
import 'package:avs_next/ai_production.dart';
import 'package:avs_next/comfy_portable758.dart';
import 'package:avs_next/mesh_texture.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:avs_next/workflow_canvas435.dart';
import 'package:flutter_test/flutter_test.dart';
const pixels=['0aff10','14fe20','1efd30','28fc40','32fb50','3cfa60'];
Map<String,dynamic> request(String node,String key,String value)=>{'op':'portable_graph758','workflow':{
 'a':{'class_type':'AVSLoadImage','inputs':{}},
 'b':{'class_type':node,'inputs':{'image':['a',0],key:value}},
 'p':{'class_type':'PreviewImage','inputs':{'images':['b',0]}},
},'images':{'a':{'width':3,'height':2,'rgb_hex':pixels.join()}}};
void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 test('all upstream rotations and axes preserve exact distinct RGB pixels',() async {
  for(final (type,key,value,w,h,order) in [
    ('ImageRotate','rotation','none',3,2,[0,1,2,3,4,5]),
    ('ImageRotate','rotation','90 degrees',2,3,[3,0,4,1,5,2]),
    ('ImageRotate','rotation','180 degrees',3,2,[5,4,3,2,1,0]),
    ('ImageRotate','rotation','270 degrees',2,3,[2,5,1,4,0,3]),
    ('ImageFlip','flip_method','x-axis: vertically',3,2,[3,4,5,0,1,2]),
    ('ImageFlip','flip_method','y-axis: horizontally',3,2,[2,1,0,5,4,3]),
  ]){
   final req=request(type,key,value);
   expect(portableComfyText758(jsonEncode(req['workflow'])),isTrue);
   expect(defaults467(type,emptyCatalog467)[key],comfyOrientationChoices777[type]![key]!.first);
   final output=(runPortableComfy758(req)['outputs'] as List).single;
   final img=await MeshTexture.fromEncoded(base64Decode(output['png'] as String));
   expect([img.width,img.height,img.rgbHex],[w,h,order.map((i)=>pixels[i]).join()],reason:value);
  }
 });
 test('existing workspace path publishes the rotated PNG',() async {
  final production=AiProduction(),jobs=ProductionJobs();
  addTearDown(production.dispose);addTearDown(jobs.close);
  await production.executePrivateGraph(jobs,request('ImageRotate','rotation','90 degrees'));
  expect(production.error,isEmpty);
  expect(production.workflowRecipe?['backend'],'avs_portable_rgb758');
  final img=await MeshTexture.fromEncoded(production.generatedImages.single.image.png);
  expect([img.width,img.height,img.rgbHex],[2,3,[3,0,4,1,5,2].map((i)=>pixels[i]).join()]);
 });
 test('unsupported orientation and false input port are rejected',(){
  final invalid=request('ImageRotate','rotation','45 degrees');
  expect(portableComfyGraph758(invalid['workflow']),isFalse);
  final badPort=request('ImageFlip','flip_method','x-axis: vertically');
  badPort['workflow']['b']['inputs']['image']=['a',1];
  expect(()=>runPortableComfy758(badPort),throwsFormatException);
 });
}

