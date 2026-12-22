import 'dart:convert';
import 'package:avs_next/ai_production.dart';
import 'package:avs_next/comfy_portable758.dart';
import 'package:avs_next/mesh_texture.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String,dynamic> node(String type,Map<String,dynamic> input)=>{'class_type':type,'inputs':input};
Map<String,dynamic> scale(String id,int w,int h,String mode)=>node('ImageScale',{'image':[id,0],'width':w,'height':h,'crop':'disabled','upscale_method':mode});
Map<String,dynamic> request(String last,{bool geometry=false})=>{'op':'portable_graph758','workflow':{
 'source':node('AVSLoadImage',{}),
 'reduce':scale('source',2,1,'area'),
 'aPreview':node('PreviewImage',{'images':['reduce',0]}),
 if(geometry)...{
   'copy':node('ImageCrop',{'image':['reduce',0],'width':2,'height':1,'x':0,'y':0}),
   'rotate':node('ImageRotate',{'image':['copy',0],'rotation':'90 degrees'}),
   'flip':node('ImageFlip',{'image':['rotate',0],'flip_method':'x-axis: vertically'}),
 },
 'finish':scale(geometry?'flip':'reduce',1,1,last),
 'zSave':node('SaveImage',{'images':['finish',0],'filename_prefix':'precision'}),
},'images':{'source':{'width':4,'height':1,'rgb_hex':'000000010101010101020202'}}};

void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 for(final mode in ['area','bilinear']){
  test('area then $mode delays rounding despite earlier preview branch',()async{
   final r=request(mode);
   final output=(runPortableComfy758(r)['outputs'] as List).cast<Map>();
   final first=await MeshTexture.fromEncoded(base64Decode(output[0]['png'] as String));
   final last=await MeshTexture.fromEncoded(base64Decode(output[1]['png'] as String));
   expect(first.rgbHex,'010101020202'); // preview alone rounds 0.5 and 1.5
   expect(last.rgbHex,'010101'); // correct mean 1.0; old route rounded to 2
  });
 }
 test('shared production graph preserves area across crop, orientation and SaveImage',()async{
  final p=AiProduction(),jobs=ProductionJobs();
  addTearDown(p.dispose);addTearDown(jobs.close);
  await p.executePrivateGraph(jobs,request('area',geometry:true));
  expect(p.error,isEmpty);
  expect(p.workflowRecipe?['backend'],'avs_portable_rgb758');
  final png=p.generatedImages.singleWhere((i)=>i.sink558=='zSave').image.png;
  final image=await MeshTexture.fromEncoded(png);
  expect((image.width,image.height,image.rgbHex),(1,1,'010101'));
 });
}
