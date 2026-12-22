import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/mesh_gltf.dart';

const dir='test/fixtures/';
Future<Uint8List> fixture()=>File('${dir}blender_morph865.glb').readAsBytes();
Map embedded(Uint8List glb){
  final len=ByteData.sublistView(glb).getUint32(12,Endian.little);
  final root=jsonDecode(utf8.decode(glb.sublist(20,20+len))) as Map;
  final b=root['buffers'][0];
  b['uri']='data:application/octet-stream;base64,${base64Encode(glb.sublist(28+len,28+len+(b['byteLength'] as int)))}';
  return root;
}
Uint8List bytes(Map value)=>Uint8List.fromList(utf8.encode(jsonEncode(value)));
double dist(List<double> a,List<double>b)=>math.sqrt(List.generate(3,(i)=>math.pow(a[i]-b[i],2).toDouble()).reduce((a,b)=>a+b));
double clouds(List<List<double>> a,List<List<double>> b)=>math.max(
 a.map((p)=>b.map((q)=>dist(p,q)).reduce(math.min)).reduce(math.max),
 b.map((p)=>a.map((q)=>dist(p,q)).reduce(math.min)).reduce(math.max));

void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 test('real Blender dense and sparse morphs share skin action time and editable shape keys',()async{
   final glb=await fixture();
   final root=embedded(glb);
   expect((root['accessors'] as List).any((a)=>(a as Map).containsKey('sparse')),isTrue);
   final raw=await MeshGltf.decode(glb,binary:true);
   final same=await MeshGltf.decode(bytes(root),binary:false);
   expect(same.toJson(),raw.toJson());
   final d=MeshDocument.parse(raw.toJson());
   expect(d.shapeKeys852.map((k)=>k.name),['Smile','Puff']);
   expect(d.shapeKeys852.first.valueAt853(541667),closeTo(.65,.0001));
   expect(d.shapeKeys852.last.valueAt853(541667),closeTo(.25,.0001));
   expect(d.skin!.animation857,isNotEmpty);
   final truth=jsonDecode(await File('${dir}blender_morph865.json').readAsString()) as Map;
   for(final e in truth.entries){
     final pts=(e.value as List).map((v)=>[(v[0] as num)/.7,((v[1] as num)-.7)/.7,(v[2] as num)/.7]).toList();
     expect(clouds(d.evaluate855(int.parse(e.key as String)+41667).vertices,pts),lessThan(.001),reason:'Blender shape + bone at ${e.key}');
   }
   expect(clouds(d.evaluate855(541667).vertices,d.withoutShapes852().evaluate855(541667).vertices),greaterThan(.08));
   final preserved=jsonEncode(d.toJson());
   const motion=MeshMotionGltf863(0,1041667,24,name:'Bone + Morph 865');
   final binary=MeshGltf.encode(d,motion:motion);
   final meta=embedded(binary),channels=meta['animations'][0]['channels'] as List;
   expect(channels.where((c)=>c['target']['path']=='weights').length,1);
   expect(channels.where((c)=>c['target']['path']=='rotation').length,2);
   final reloaded=await MeshGltf.decode(binary,binary:true);
   for(final time in [0,541667,1041667]){
     expect(clouds(reloaded.evaluate855(time).vertices,d.evaluate855(time).vertices),lessThan(.001));
   }
   final json=MeshGltf.encode(d,binary:false,motion:motion);
   expect((await MeshGltf.decode(json,binary:false)).toJson(),reloaded.toJson());
   expect(jsonEncode(d.toJson()),preserved);
 });
 test('static shapes remain editable and morph-only animation needs no skeleton',()async{
   final d=MeshDocument.initial().edit(rotation:[0,0,0]);
   final target=MeshShapeKey852('Lift',.25,false,[for(var i=0;i<d.vertices.length;i++)[i==0 ? .25 : 0.0,0.0,0.0]]);
   final still=d.withShapes852([target]);
   final f=MeshGltf.encode(still);
   final result=await MeshGltf.decode(f,binary:true);
   expect(result.skin,isNull);
   expect(result.shapeKeys852.single.value,.25);
   expect(result.shapeKeys852.single.animation,isEmpty);
   expect(clouds(result.evaluate855(0).vertices,still.evaluate855(0).vertices),lessThan(.001));
   final animated=d.withShapes852([target.edit(animation:const [ShapeFrame853(0,0,ShapeEase853.linear),ShapeFrame853(1000000,1,ShapeEase853.linear)])]);
   final g=MeshGltf.encode(animated,motion:const MeshMotionGltf863(0,1000000,24));
   final rr=await MeshGltf.decode(g,binary:true);
   expect(rr.skin,isNull);
   expect(rr.shapeKeys852.single.valueAt853(500000),closeTo(.5,1e-6));
   expect(clouds(rr.evaluate855(500000).vertices,animated.evaluate855(500000).vertices),lessThan(.001));
 });
 test('reject missing or corrupt morph data rather than flattening the result',()async{
   final glb=await fixture();
   for(final f in <void Function(Map)>[
     (g)=>g['meshes'][0]['weights']=[-.5,.25],
     (g)=>g['meshes'][0]['primitives'][0]['targets'].removeLast(),
     (g)=>g['animations'][0]['samplers'][(g['animations'][0]['channels'] as List).last['sampler']]['interpolation']='CUBICSPLINE',
     (g)=>(g['accessors'] as List).map((a)=>a['sparse']).whereType<Map>().first['count']=9999999,
   ]){final g=embedded(glb);f(g);await expectLater(MeshGltf.decode(bytes(g),binary:false),throwsFormatException);}
 });
}
