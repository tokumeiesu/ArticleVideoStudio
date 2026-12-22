import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/mesh_gltf.dart';

const root='test/fixtures/';
Future<Uint8List> fixture()=>File('${root}blender_motion864.glb').readAsBytes();
Map gltf(Uint8List glb){
  final len=ByteData.sublistView(glb).getUint32(12,Endian.little);
  final root=jsonDecode(utf8.decode(glb.sublist(20,20+len))) as Map;
  final b=root['buffers'][0];
  b['uri']='data:application/octet-stream;base64,${base64Encode(glb.sublist(28+len,28+len+(b['byteLength'] as int)))}';
  return root;
}
Uint8List bytes(Map value)=>Uint8List.fromList(utf8.encode(jsonEncode(value)));
double distance(List<double> a,List<double> b)=>math.sqrt(List.generate(3,(k)=>math.pow(a[k]-b[k],2).toDouble()).reduce((a,b)=>a+b));
double clouds(List<List<double>> a,List<List<double>> b)=>math.max(
  a.map((p)=>b.map((q)=>distance(p,q)).reduce(math.min)).reduce(math.max),
  b.map((p)=>a.map((q)=>distance(p,q)).reduce(math.min)).reduce(math.max));

void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 test('Blender GLB -> AVS pose: non-axis-aligned bind, bone hierarchy, mixed weights and evaluated coordinates',()async{
   final original=await fixture();
   final truth=jsonDecode(await File('${root}blender_motion864.json').readAsString()) as Map;
   final first=await MeshGltf.decode(original,binary:true);
   final embedded=await MeshGltf.decode(bytes(gltf(original)),binary:false);
   expect(embedded.toJson(),first.toJson());
   final model=MeshDocument.parse(first.toJson());
   final supports=model.armature!.joints;
   expect(supports.map((j)=>j.name),containsAll(['Root','Forearm']));
   final child=supports.singleWhere((j)=>j.name=='Forearm');
   expect(model.armature!.joint(child.parent!).name,'Root');
   expect(model.skin!.rows.any((v)=>v.length==2&&v.any((w)=>(w.$2-.75).abs()<.001)),isTrue);
   expect(model.skin!.strip859!.name,'Blender Bend');
   expect(model.skin!.strip859!.endUs,1041667);
   for(final e in truth.entries){
     final raw=(e.value as List).map((v)=>(v as List).cast<num>().map((x)=>x.toDouble()).toList()).toList();
     final normalized=raw.map((v)=>[v[0]/.7,(v[1]-.7)/.7,v[2]/.7]).toList();
     final rendered=model.evaluate855(int.parse(e.key as String)+41667).vertices;
     expect(clouds(rendered,normalized),lessThan(.001),reason:'Blender pose at ${e.key} µs');
   }
   final reexported=MeshGltf.encode(model,motion:const MeshMotionGltf863(0,1000000,24));
   final reopened=await MeshGltf.decode(reexported,binary:true);
   for(final t in [0,500000,1000000]){
     expect(clouds(reopened.evaluate855(t).vertices,model.evaluate855(t).vertices),lessThan(.001));
   }
 });
 test('malformed or unsupported skeletal data is rejected instead of silently dropping it',()async{
   final original=await fixture();
   for(final change in <void Function(Map)>[
     (g)=>g['animations'].add(g['animations'][0]),
     (g)=>g['animations'][0]['samplers'][0]['interpolation']='CUBICSPLINE',
     (g)=>g['animations'][0]['channels'][0]['target']['path']='weights',
     (g)=>g['skins'][0]['inverseBindMatrices']=9999,
     (g)=>g['meshes'][0]['primitives'][0]['attributes']['JOINTS_1']=0,
     (g)=>g['nodes'][g['scenes'][0]['nodes'][0]]['children']=[g['scenes'][0]['nodes'][0]],
   ]){
     final value=gltf(original);change(value);
     await expectLater(MeshGltf.decode(bytes(value),binary:false),throwsFormatException);
   }
 });
}
