import 'dart:convert';
import 'package:avs_next/ai_production.dart';
import 'package:avs_next/comfy_portable758.dart';
import 'package:avs_next/mesh_texture.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:avs_next/workflow_canvas435.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String,dynamic> n(String type,Map<String,dynamic> inputs)=>{'class_type':type,'inputs':inputs};
Map<String,dynamic> request({int feather=2,int left=2})=>{'op':'portable_graph758','workflow':{
 'original':n('LoadImage',{'image':'sample.png'}),
 'pad':n('ImagePadForOutpaint',{'image':['original',0],'left':left,'top':1,'right':1,'bottom':0,'feathering':feather}),
 'aColor':n('SaveImage',{'images':['pad',0],'filename_prefix':'canvas'}),
 'm':n('MaskToImage',{'mask':['pad',1]}),
 'zMask':n('PreviewImage',{'images':['m',0]}),
},'images':{'original':{'width':7,'height':5,'rgb_hex':List.filled(35,'aa5533').join()}}};
String rgb(MeshTexture p,int x,int y)=>p.rgbHex.substring((y*p.width+x)*6,(y*p.width+x)*6+6);
void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 test('shared canvas connects the native Comfy IMAGE and MASK sockets',(){
   final r=request();
   final g=(r['workflow'] as Map).cast<String,dynamic>();
   expect(workflowTemplates435['ImagePadForOutpaint']?['feathering'],40);
   expect(graphOutputs450(g,'pad'),['IMAGE','MASK']);
   expect(socketOptions435(g,'m','mask'),contains(('pad',1)));
   expect(socketOptions435(g,'aColor','images'),contains(('pad',0)));
   expect(portableComfyGraph758(g),isTrue);
 });
 test('ordinary workflow execution produces padded PNG and feathered mask PNG',()async{
   final p=AiProduction(),jobs=ProductionJobs();
   addTearDown(p.dispose);addTearDown(jobs.close);
   await p.executePrivateGraph(jobs,request());
   expect(p.error,isEmpty);
   expect(p.workflowRecipe?['backend'],'avs_portable_rgb758');
   Future<MeshTexture> load(String id)=>MeshTexture.fromEncoded(p.generatedImages.singleWhere((e)=>e.sink558==id).image.png);
   final image=await load('aColor'),mask=await load('zMask');
   expect((image.width,image.height,mask.width,mask.height),(10,6,10,6));
   expect(rgb(image,1,2),'808080');
   expect(rgb(image,2,1),'aa5533');
   expect(rgb(image,8,5),'aa5533');
   expect(rgb(mask,0,5),'ffffff');
   expect(rgb(mask,2,3),'ffffff');
   expect(rgb(mask,3,3),'404040');
   expect(rgb(mask,4,3),'000000');
   expect(rgb(mask,8,5),'404040'); // right side's upstream one-pixel asymmetry
   expect(rgb(mask,5,5),'000000'); // unpadded bottom
 });
 test('oversized feather leaves the original region clear; oversized canvas rejects',()async{
   final result=runPortableComfy758(request(feather:3));
   final png=(result['outputs'] as List).last['png'] as String;
   final mask=await MeshTexture.fromEncoded(base64Decode(png));
   expect(rgb(mask,2,1),'000000');
   expect(rgb(mask,1,1),'ffffff');
   expect(()=>runPortableComfy758(request(left:1024)),throwsFormatException);
 });
 test('preparation preserves subpixel RGB until a final PNG, even through Join and Split',()async{
   final req=request(feather:0),g=req['workflow'] as Map;
   g.remove('zMask');g.remove('m');
   g['mask']=n('SolidMask',{'width':7,'height':5,'value':0.0});
   g['rgba']=n('JoinImageWithAlpha',{'image':['original',0],'alpha':['mask',0]});
   g['pad']['inputs']['image']=['rgba',0];
   g['split']=n('SplitImageWithAlpha',{'image':['pad',0]});
   g['cut']=n('ImageCrop',{'image':['split',0],'x':1,'y':2,'width':2,'height':1});
   g['scaled']=n('ImageScale',{'image':['cut',0],'width':1,'height':1,'crop':'disabled','upscale_method':'area'});
   g['aColor']['inputs']['images']=['scaled',0];
   (req['images'] as Map)['original']['rgb_hex']=List.filled(35,'000000').join();
   final result=runPortableComfy758(req);
   final png=(result['outputs'] as List).single['png'] as String;
   expect((await MeshTexture.fromEncoded(base64Decode(png))).rgbHex,'404040');
 });
}
