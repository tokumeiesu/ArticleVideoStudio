import 'dart:convert';
import 'package:avs_next/ai_production.dart';
import 'package:avs_next/comfy_portable758.dart';
import 'package:avs_next/mesh_texture.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:avs_next/workflow_canvas435.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String,dynamic> node(String type,Map<String,dynamic> inputs)=>{'class_type':type,'inputs':inputs};
Map<String,dynamic> fixture({bool resize=false,bool key=false,int x=1})=>{
  'op':'portable_graph758',
  'workflow':<String,dynamic>{
    'd':node('EmptyImage',{'width':4,'height':1,'batch_size':1,'color':0x0000ff}),
    's':node('EmptyImage',{'width':3,'height':1,'batch_size':1,'color':0xff0000}),
    'm':node('AVSLoadImage',{}),
    'a':node(key?'ImageColorToMask':'ImageToMask',{'image':['m',0],if(key)'color':0x00ff00 else 'channel':'red'}),
    if(key)'inv':node('InvertMask',{'mask':['a',0]}),
    'c':node('ImageCompositeMasked',{'destination':['d',0],'source':['s',0],'x':x,'y':0,'resize_source':resize,'mask':[key?'inv':'a',0]}),
    'o':node('PreviewImage',{'images':['c',0]}),
  },
  'images':{'m':{'width':2,'height':1,'rgb_hex':key?'00ff00000000':'000000ff0000'}},
};
Future<String> pixels(Map<String,dynamic> req)async{
  final out=(runPortableComfy758(req)['outputs'] as List).single;
  return (await MeshTexture.fromEncoded(base64Decode(out['png'] as String))).rgbHex;
}
void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  test('soft mask resizes independently and source is clipped to destination',()async{
    expect(await pixels(fixture()),'0000ff0000ff800080ff0000');
    expect(await pixels(fixture(resize:true)),'0000ff0000ff4000bfbf0040');
    expect(await pixels(fixture(x:9)),'0000ff0000ff0000ff0000ff');
  });
  test('normal production job applies inverted chroma key and emits the preview',()async{
    final prod=AiProduction(),jobs=ProductionJobs();
    addTearDown(prod.dispose);addTearDown(jobs.close);
    await prod.executePrivateGraph(jobs,fixture(key:true));
    expect(prod.error,isEmpty);
    expect(prod.workflowRecipe?['backend'],'avs_portable_rgb758');
    final img=await MeshTexture.fromEncoded(prod.generatedImages.single.image.png);
    expect([img.width,img.height,img.rgbHex],[4,1,'0000ff0000ff800080ff0000']);
  });
  test('mask thresholds are strict; mask to image exposes the exact grayscale',()async{
    final req={'op':'portable_graph758','images':{},'workflow':{
      's':node('SolidMask',{'width':2,'height':1,'value':0.5}),
      't':node('ThresholdMask',{'mask':['s',0],'value':0.5}),
      'i':node('MaskToImage',{'mask':['t',0]}),
      'p':node('PreviewImage',{'images':['i',0]}),
    }};
    expect(await pixels(req),'000000000000');
    final workflow=req['workflow'] as Map;
    workflow['t']['inputs']['value']=0.49;
    expect(await pixels(req),'ffffffffffff');
  });
  test('canvas keeps MASK separate from IMAGE and does not locally fake alpha',(){
    final req=fixture();final g=req['workflow'] as Map<String,dynamic>;
    checkGraph435(g);
    expect(graphOutputs450(g,'a'),['MASK']);
    expect(graphInputType450(g['c'],'mask'),'MASK');
    expect(socketOptions435(g,'c','mask'),[('a',0)]);
    g['a']['inputs']['channel']='alpha';
    expect(portableComfyGraph758(g),isTrue);
    expect(()=>runPortableComfy758(req),throwsFormatException);
    g['a']['inputs']['channel']='red';
    g['c']['inputs']['mask']=['m',0];
    expect(()=>checkGraph435(g),throwsFormatException);
    expect(()=>runPortableComfy758(req),throwsFormatException);
  });
}
