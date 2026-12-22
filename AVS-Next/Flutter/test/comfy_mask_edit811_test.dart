import 'dart:convert';
import 'package:avs_next/ai_production.dart';
import 'package:avs_next/comfy_portable758.dart';
import 'package:avs_next/mesh_texture.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:avs_next/workflow_canvas435.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String,dynamic> n(String t,Map<String,dynamic> p)=>{'class_type':t,'inputs':p};
Map<String,dynamic> req(Map<String,dynamic> g,[Map<String,dynamic> images=const {}])=>{'op':'portable_graph758','workflow':g,'images':images};
Map<String,dynamic> grow(String id,int amount,bool tapered)=>n('GrowMask',{'mask':[id,0],'expand':amount,'tapered_corners':tapered});
Map<String,dynamic> padGraph()=> {
 'original':n('EmptyImage',{'width':7,'height':5,'batch_size':1,'color':0xaa5533}),
 'pad':n('ImagePadForOutpaint',{'image':['original',0],'left':2,'top':1,'right':1,'bottom':0,'feathering':0}),
 'grow':n('GrowMask',{'mask':['pad',1],'expand':1,'tapered_corners':true}),
 'fade':n('FeatherMask',{'mask':['grow',0],'left':2,'right':2,'top':2,'bottom':0}),
 'mask':n('MaskToImage',{'mask':['fade',0]}),
 'aCanvas':n('SaveImage',{'images':['pad',0],'filename_prefix':'Canvas'}),
 'zMask':n('PreviewImage',{'images':['mask',0]}),
};
String at(MeshTexture image,int x,int y)=>image.rgbHex.substring((y*image.width+x)*6,(y*image.width+x)*6+6);
void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  test('same workflow canvas exposes typed masks for both standard nodes',(){
    final g=padGraph();
    expect(workflowTemplates435['GrowMask']?['tapered_corners'],true);
    expect(graphOutputs450(g,'grow'),['MASK']);
    expect(graphOutputs450(g,'fade'),['MASK']);
    expect(socketOptions435(g,'grow','mask'),contains(('pad',1)));
    expect(socketOptions435(g,'fade','mask'),contains(('grow',0)));
    expect(portableComfyGraph758(g),true);
  });
  test('native AVS workflow exports padded image and expanded feathered mask',()async{
    final p=AiProduction(),jobs=ProductionJobs();
    addTearDown(p.dispose);addTearDown(jobs.close);
    await p.executePrivateGraph(jobs,req(padGraph()));
    expect(p.error,isEmpty);
    expect(p.workflowRecipe?['backend'],'avs_portable_rgb758');
    final result=await MeshTexture.fromEncoded(p.generatedImages.singleWhere((e)=>e.sink558=='zMask').image.png);
    expect((result.width,result.height),(10,6));
    expect(at(result,0,0),'404040'); // overlapping 1/2 fades
    expect(at(result,1,2),'ffffff'); // exterior
    expect(at(result,2,2),'ffffff'); // newly included by GrowMask
    expect(at(result,3,2),'000000'); // interior unchanged
    expect(at(result,9,4),'808080'); // right fade
    expect(p.generatedImages.length,2);
  });
  for(final amount in [-1,1]) {
    for(final tapered in [true,false]) {
      test('signed grayscale morphology $amount tapered=$tapered',()async{
        final hex=List.filled(25,amount>0?'202020':'e0e0e0');
        hex[12]=amount>0?'a0a0a0':'505050';
        final r=req({
          'a':n('AVSLoadImage',{}),'c':n('ImageToMask',{'image':['a',0],'channel':'red'}),
          'g':grow('c',amount,tapered),'m':n('MaskToImage',{'mask':['g',0]}),
          'z':n('PreviewImage',{'images':['m',0]}),
        },{'a':{'width':5,'height':5,'rgb_hex':hex.join()}});
        final output=(runPortableComfy758(r)['outputs'] as List).single;
        final png=await MeshTexture.fromEncoded(base64Decode(output['png'] as String));
        final old=amount>0?'202020':'e0e0e0',changed=hex[12];
        expect(at(png,1,2),changed);
        expect(at(png,1,1),tapered?old:changed);
        expect(at(png,0,0),old);
      });
    }
  }
  test('feather clamps sides to mask size and retains subpixel values through area',()async{
    final r=req({
      's':n('SolidMask',{'width':2,'height':1,'value':1.98/255}),
      'f':n('FeatherMask',{'mask':['s',0],'left':10,'right':0,'top':0,'bottom':0}),
      'm':n('MaskToImage',{'mask':['f',0]}),
      'a':n('ImageScale',{'image':['m',0],'width':1,'height':1,'crop':'disabled','upscale_method':'area'}),
      'z':n('PreviewImage',{'images':['a',0]}),
    });
    final output=(runPortableComfy758(r)['outputs'] as List).single;
    final image=await MeshTexture.fromEncoded(base64Decode(output['png'] as String));
    expect(at(image,0,0),'010101');
  });
  test('large-radius dense masks enforce the total work budget',(){
    final r=req({
      's':n('SolidMask',{'width':256,'height':256,'value':0.5}),
      'g':grow('s',512,false),'m':n('MaskToImage',{'mask':['g',0]}),
      'z':n('PreviewImage',{'images':['m',0]}),
    });
    expect(()=>runPortableComfy758(r),throwsFormatException);
  });
}
