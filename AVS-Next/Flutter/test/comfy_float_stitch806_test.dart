import 'dart:convert';
import 'package:avs_next/ai_production.dart';
import 'package:avs_next/comfy_portable758.dart';
import 'package:avs_next/mesh_texture.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String,dynamic> n(String type,Map<String,dynamic> inputs)=>{'class_type':type,'inputs':inputs};
Map<String,dynamic> scale(String id,int w,int h)=>n('ImageScale',{'image':[id,0],'width':w,'height':h,'crop':'disabled','upscale_method':'area'});
Map<String,dynamic> request(String mode,{int gap=0}) {
 final bridge=switch(mode){
  'blend'=>n('AVSBlendSolidImages',{'a':['area',0],'b':['byte',0],'weight':50}),
  _=>n('ImageStitch',{'image1':['area',0],'image2':[mode=='mixed'?'byte':'area',0],'direction':mode=='vertical'?'up':'right','match_image_size':false,'spacing_width':gap,'spacing_color':'red'}),
 };
 return {'op':'portable_graph758','workflow':{
  'a':n('AVSLoadImage',{}),'area':scale('a',2,1),
  if(mode=='blend'||mode=='mixed')'byte':n('EmptyImage',{'width':2,'height':1,'batch_size':1,'color':0x010101}),
  'aPreview':n('PreviewImage',{'images':['area',0]}),'bridge':bridge,
  'reduce':scale('bridge',1,1),'zSave':n('SaveImage',{'images':['reduce',0],'filename_prefix':'float'}),
 },'images':{'a':{'width':4,'height':1,'rgb_hex':'000000010101010101020202'}}};
}
void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 for(final mode in ['horizontal','vertical','mixed','blend']){
  test('$mode preserves fractional RGB despite earlier preview',()async{
   final result=runPortableComfy758(request(mode));
   final images=(result['outputs'] as List).cast<Map>();
   final first=await MeshTexture.fromEncoded(base64Decode(images.first['png'] as String));
   final last=await MeshTexture.fromEncoded(base64Decode(images.last['png'] as String));
   expect(first.rgbHex,'010101020202');
   expect((last.width,last.height,last.rgbHex),(1,1,'010101'));
  });
 }
 test('production PNG includes stitch gap without rounding either image branch',()async{
  final p=AiProduction(),jobs=ProductionJobs();
  addTearDown(p.dispose);addTearDown(jobs.close);
  await p.executePrivateGraph(jobs,request('horizontal',gap:1));
  expect(p.error,isEmpty);
  expect(p.workflowRecipe?['backend'],'avs_portable_rgb758');
  final png=p.generatedImages.singleWhere((i)=>i.sink558=='zSave').image.png;
  final out=await MeshTexture.fromEncoded(png);
  expect((out.width,out.height,out.rgbHex),(1,1,'560101'));
 });
}
