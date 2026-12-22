import 'dart:convert';
import 'package:avs_next/ai_production.dart';
import 'package:avs_next/comfy_portable758.dart';
import 'package:avs_next/comfy_workspace557.dart';
import 'package:avs_next/mesh_texture.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:avs_next/workflow_canvas435.dart';
import 'package:flutter_test/flutter_test.dart';

const fixturePng='iVBORw0KGgoAAAANSUhEUgAAAAMAAAACCAIAAAASFvFNAAAAFElEQVR4nGP4z8DAAMH//zOA4X8ASskI+C0xXWQAAAAASUVORK5CYII=';
const sourceHex='ff000000ff000000ffffff00ff00ff00ffff';

Map<String,dynamic> graph({bool modern=true})=>{
  'source':{'class_type':'LoadImage','inputs':{'image':'a-file-not-opened.png'}},
  if(modern)'region':{'class_type':'PrimitiveBoundingBox','inputs':{'x':1,'y':0,'width':12,'height':1}},
  'crop':{'class_type':modern?'ImageCropV2':'ImageCrop','inputs':{'image':['source',0],
    if(modern)'crop_region':['region',0] else ...{'x':1,'y':0,'width':12,'height':1}}},
  'opposite':{'class_type':'ImageInvert','inputs':{'image':['crop',0]}},
  'preview':{'class_type':'PreviewImage','inputs':{'images':['crop',0]}},
  'save':{'class_type':'SaveImage','inputs':{'images':['opposite',0],'filename_prefix':'素材候補'}},
};
Map<String,dynamic> request(Map<String,dynamic> g,Map<String,dynamic> rgb)=>{'op':'portable_graph758','workflow':g,'images':{'source':rgb}};
const rgbSource={'width':3,'height':2,'rgb_hex':sourceHex};

void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  test('modern and legacy crop are byte-identical; upstream clips the right boundary',(){
    final a=runPortableComfy758(request(graph(),rgbSource));
    final b=runPortableComfy758(request(graph(modern:false),rgbSource));
    final rows=a['outputs'] as List;
    expect(rows,b['outputs']);
    expect(rows.map((x)=>(x['node'],x['width'],x['height'])),[('preview',2,1),('save',2,1)]);
    expect(a['backend'],'avs_portable_rgb758');
  });
  test('rejects mask port, loops, unsupported tensors and unprompted file input',(){
    final mask=graph();
    (mask['crop']['inputs'] as Map)['image']=['source',1];
    expect(()=>runPortableComfy758(request(mask,rgbSource)),throwsFormatException);
    final loop=graph();
    (loop['crop']['inputs'] as Map)['image']=['opposite',0];
    expect(()=>runPortableComfy758(request(loop,rgbSource)),throwsFormatException);
    final tensor=graph()..['custom']={'class_type':'KSampler','inputs':{}};
    expect(portableComfyGraph758(tensor),isFalse);
    expect(()=>runPortableComfy758({'op':'portable_graph758','workflow':graph(),'images':{}}),throwsFormatException);
  });
  test('canvas uses same native workspace route and typed crop region',(){
    final g=graph();
    expect(comfyRunRoute557(jsonEncode(g)),ComfyRunRoute557.compatible);
    expect(portableComfyText758(jsonEncode({'prompt':g})),isTrue);
    expect(outputs435['PrimitiveBoundingBox'],['BOUNDING_BOX']);
    expect(socketTypes435['crop_region'],'BOUNDING_BOX');
  });
  test('selected PNG enters real AVS production job and results decode to expected pixels',()async{
    final image=await MeshTexture.fromEncoded(base64Decode(fixturePng));
    expect(image.rgbHex,sourceHex);
    final p=AiProduction(),jobs=ProductionJobs();
    addTearDown(p.dispose);addTearDown(jobs.close);
    await p.executePrivateGraph(jobs,request(graph(),image.toJson()));
    expect(p.error,isEmpty);
    expect(p.workflowRecipe?['backend'],'avs_portable_rgb758');
    final images=p.generatedImages;
    expect(images.map((v)=>v.sink558),['preview','save']);
    expect((await MeshTexture.fromEncoded(images[0].image.png)).rgbHex,'00ff000000ff');
    expect((await MeshTexture.fromEncoded(images[1].image.png)).rgbHex,'ff00ffffff00');
    expect(images.every((v)=>v.workflow468),isTrue);
    print('COMFY PORTABLE VERIFIED: 3x2 PNG -> 2x1 crop/preview + exact inverted 2x1 result');
  });
}

