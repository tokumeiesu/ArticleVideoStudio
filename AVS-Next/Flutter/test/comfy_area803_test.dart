import 'dart:convert';
import 'package:avs_next/ai_production.dart';
import 'package:avs_next/comfy_portable758.dart';
import 'package:avs_next/mesh_texture.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:flutter_test/flutter_test.dart';
const fixtures=r'''[{"name":"shrink-step","type":"ImageScale","settings":{"width":2,"height":1,"crop":"disabled","upscale_method":"area"},"image":{"width":3,"height":2,"rgb_hex":"0046a620e42a8a04c80e6ee8acf252cc90d6"},"expected":[2,1,"37a383899b87"]},{"name":"expand-step","type":"ImageScale","settings":{"width":5,"height":3,"crop":"disabled","upscale_method":"area"},"image":{"width":2,"height":2,"rgb_hex":"0046a620e42a8a04c80e6ee8"},"expected":[5,3,"0046a60046a610956820e42a20e42a4525b74525b72e67a017a98917a9898a04c88a04c84c39d80e6ee80e6ee8"]},{"name":"center-crop","type":"ImageScale","settings":{"width":2,"height":3,"crop":"center","upscale_method":"area"},"image":{"width":7,"height":3,"rgb_hex":"0046a620e42a8a04c80e6ee8acf252cc90d636b074ba1a94589efe783c82e25c2066c640044aaa24e82e8e08cc1272ecb0f656d094da3ab478be1e985ca202"},"expected":[2,3,"4c39d85db09dad4c51a49130c0c59885a4a9"]},{"name":"width-auto","type":"ImageScale","settings":{"width":0,"height":2,"crop":"disabled","upscale_method":"area"},"image":{"width":4,"height":3,"rgb_hex":"0046a620e42a8a04c80e6ee8acf252cc90d636b074ba1a94589efe783c82e25c2066c640"},"expected":[3,2,"66ab7e6b8a8f624fae9297aa97767b8e7b5a"]},{"name":"scale-by","type":"ImageScaleBy","settings":{"scale_by":0.5,"upscale_method":"area"},"image":{"width":5,"height":7,"rgb_hex":"0046a620e42a8a04c80e6ee8acf252cc90d636b074ba1a94589efe783c82e25c2066c640044aaa24e82e8e08cc1272ecb0f656d094da3ab478be1e985ca2027c4086e660246aca44084eae28ec32920cd01676f0b4fa5ad498de3eb87cc2229c60a60680448aea6428"},"expected":[2,4,"666c947864ae83878f7366a0758586878b935d7d83918e7b"]},{"name":"same","type":"ImageScale","settings":{"width":0,"height":0,"crop":"disabled","upscale_method":"area"},"image":{"width":3,"height":2,"rgb_hex":"0046a620e42a8a04c80e6ee8acf252cc90d6"},"expected":[3,2,"0046a620e42a8a04c80e6ee8acf252cc90d6"]}]''';
Map<String,dynamic> request(Map f)=>{'op':'portable_graph758','workflow':{
 'a':{'class_type':'AVSLoadImage','inputs':{}},
 'b':{'class_type':f['type'],'inputs':{'image':['a',0],...f['settings'] as Map}},
 'p':{'class_type':'PreviewImage','inputs':{'images':['b',0]}},
},'images':{'a':f['image']}};
void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 final rows=(jsonDecode(fixtures) as List).cast<Map>();
 for(final row in rows){
  test('area graph ${row['name']}',()async{
   final r=request(row);
   expect(portableComfyGraph758(r['workflow']),isTrue);
   final out=(runPortableComfy758(r)['outputs'] as List).single;
   final img=await MeshTexture.fromEncoded(base64Decode(out['png'] as String));
   expect([img.width,img.height,img.rgbHex],row['expected']);
  });
 }
 test('production preview runs the area filter instead of requiring external Python',()async{
  final p=AiProduction(),jobs=ProductionJobs();
  addTearDown(p.dispose);addTearDown(jobs.close);
  await p.executePrivateGraph(jobs,request(rows.first));
  expect(p.error,isEmpty);
  expect(p.workflowRecipe?['backend'],'avs_portable_rgb758');
  final image=await MeshTexture.fromEncoded(p.generatedImages.single.image.png);
  expect([image.width,image.height,image.rgbHex],rows.first['expected']);
 });
}
