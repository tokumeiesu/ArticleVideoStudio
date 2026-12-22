import 'dart:convert';
import 'dart:typed_data';
import 'package:avs_next/ai_production.dart';
import 'package:avs_next/comfy_porter_duff794.dart';
import 'package:avs_next/comfy_portable758.dart';
import 'package:avs_next/mesh_texture.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:avs_next/workflow_canvas435.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String,dynamic> n(String t,Map<String,dynamic> p)=>{'class_type':t,'inputs':p};
Map<String,dynamic> req(String mode,{int sourceWidth=1})=>{
  'op':'portable_graph758','images':{},'workflow':<String,dynamic>{
    's':n('EmptyImage',{'width':sourceWidth,'height':1,'batch_size':1,'color':0xff0000}),
    'd':n('EmptyImage',{'width':1,'height':1,'batch_size':1,'color':0x0000ff}),
    'a':n('SolidMask',{'width':1,'height':1,'value':.5}),
    'b':n('PorterDuffImageComposite',{'source':['s',0],'destination':['d',0],'source_alpha':['a',0],'destination_alpha':['a',0],'mode':mode}),
    'j':n('JoinImageWithAlpha',{'image':['b',0],'alpha':['b',1]}),
    'p':n('SaveImage',{'images':['j',0],'filename_prefix':'verified'}),
  },
};
Future<Uint8List> pixel(String mode)async{
  final out=(runPortableComfy758(req(mode))['outputs'] as List).single;
  final (_,_,bytes)=await MeshTexture.decodeStraightRgba789(base64Decode(out['png']));
  return bytes;
}
void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 test('all 18 modes execute, isolation modes and alpha match reference pixels',()async{
  final expected=<String,(int,int,int)>{
    'SRC_OVER':(170,85,191),'DST_OVER':(85,170,191),'SRC':(255,0,128),'DST':(0,255,128),
    'SRC_IN':(255,0,64),'DST_OUT':(0,255,64),'CLEAR':(0,0,0),'XOR':(128,128,128),
    'ADD':(128,128,255),'MULTIPLY':(85,85,191),'SCREEN':(170,170,191),
  };
  expect(porterDuffModes794.length,18);
  for(final mode in porterDuffModes794){
    final data=await pixel(mode);
    expect(data.length,4);
    if(expected[mode] case (final r,final b,final a)){
      expect(data[3],a,reason:mode);
      // The display decoder unpremultiplies after decoding. At 64–191 alpha
      // this can round reconstructed RGB by one code value.
      expect(data[0],closeTo(r,1),reason:mode);expect(data[2],closeTo(b,1),reason:mode);
      expect(data[1],0);
    }
  }
 });
 test('common production job writes transparent image and canvas knows mask output',()async{
  final p=AiProduction(),jobs=ProductionJobs();addTearDown(p.dispose);addTearDown(jobs.close);
  final r=req('SRC_OVER');final graph=r['workflow'] as Map<String,dynamic>;checkGraph435(graph);
  expect(graphOutputs450(graph,'b'),['IMAGE','MASK']);
  expect(socketOptions435(graph,'j','alpha'),contains(('b',1)));
  await p.executePrivateGraph(jobs,r);expect(p.error,isEmpty);
  final bytes=p.generatedImages.single.image.png;
  expect(bytes[25],6);final (_,_,rgba)=await MeshTexture.decodeStraightRgba789(bytes);
  expect(rgba[3],191);
 });
 test('shape mismatch, wrong input type and unsupported mode are not silently substituted',(){
  expect(()=>runPortableComfy758(req('DST',sourceWidth:2)),throwsFormatException);
  expect(portableComfyGraph758(req('not-a-mode')['workflow']),false);
  final r=req('DST');final g=r['workflow'] as Map<String,dynamic>;
  g['b']['inputs']['source_alpha']=['s',0];
  expect(()=>checkGraph435(g),throwsFormatException);
  expect(()=>runPortableComfy758(r),throwsFormatException);
 });
}
