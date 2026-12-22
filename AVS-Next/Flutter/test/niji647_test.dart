import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:avs_next/puppet_raster651.dart';
import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_frame647.dart';
import 'package:avs_next/gpu_frame.dart';
import 'package:avs_next/preview_geometry.dart';
import 'niji641_test.dart' show grid641;

class TestRaster651 implements PuppetRasterStore651 {
 final frames=<int,Uint8List>{};int next=0;
 @override int insert(Uint8List rgba,{int width=768,int height=432}){expect(rgba.length,width*height*4);frames[++next]=Uint8List.fromList(rgba);return next;}
 @override void release(int token){frames.remove(token);}
 Uint8List read(String path)=>frames[int.parse(path.substring(puppetRasterPrefix651.length))]!;
}
void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 test('rational source clock and default animation policy',(){
  expect(PuppetFrameCache647.seconds([250,1000]),.25);
  expect(()=>PuppetFrameCache647.seconds([1,0]),throwsFormatException);
  expect(()=>PuppetFrameCache647.seconds([-1,1000]),throwsFormatException);
  expect(PuppetFrameCache647.defaultAnimation(['Idle']),'Idle');
  expect(PuppetFrameCache647.defaultAnimation(['A','B']),isNull);
 });
 test('common preview carries puppet identity, clock and geometry',(){
  final v=<String,dynamic>{'id':'p','kind':'puppet','path':'model.inx','transform':{'x':0,'y':0,'scale':1,'rotation':0,'opacity':1},'source_size':[768,432],'puppet_time647':[25,1000]};
  final spec=GpuFrameSpec.from([v],const ui.Size(768,432))!;
  expect(spec.puppetRaster647,isTrue);expect(PreviewGeometry.sourceSize(v),const ui.Size(768,432));
  final layer=(jsonDecode(spec.request)['layers'] as List).single;
  expect(layer['puppet_time647'],[25,1000]);expect(layer['puppet_id647'],'p');expect(layer['source_time'],isNull);
  final next=GpuFrameSpec.from([{...v,'puppet_time647':[26,1000]}],const ui.Size(768,432))!;
  expect(next.scene,spec.scene);expect(next.request,isNot(spec.request));
 });
 test('transparent RGBA lease keeps other layers and cleans up',()async{
  final dir=await Directory.systemTemp.createTemp('test647-');final store=TestRaster651();final cache=PuppetFrameCache647(rasterStore651:store);
  try{
   final model=File('${dir.path}/model.inx');await model.writeAsBytes(grid641().encode());
   final source={'path':model.path,'puppet_time647':[0,1000],'puppet_id647':'p','transform':{'x':.1,'y':.2,'scale':1,'rotation':15,'opacity':.5}};
   final back={'path':'background.png','transform':{'opacity':1}},front={'path':'front.png','transform':{'opacity':1}};
   final request=jsonEncode({'width':768,'height':432,'layers':[back,source,front]});
   final value=await cache.withRasterLayers(request,(ready)async{
    final layers=jsonDecode(ready)['layers'] as List;expect(layers[0],back);expect(layers[2],front);
    expect(layers[1]['transform'],source['transform']);expect(layers[1].containsKey('puppet_time647'),isFalse);
    final rgba=store.read(layers[1]['path'] as String);expect(rgba.length,768*432*4);expect(rgba[3],0);
    return 1;
   });expect(value,1);expect(store.frames,isEmpty);expect(await model.exists(),isTrue);
  }finally{cache.clear();await dir.delete(recursive:true);}
 });
 test('non puppet request unchanged',()async{final cache=PuppetFrameCache647();const input='{"layers":[]}';expect(await cache.withRasterLayers(input,(v)async=>v),input);cache.clear();});
}
