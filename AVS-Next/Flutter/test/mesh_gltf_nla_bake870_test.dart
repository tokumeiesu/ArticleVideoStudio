
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:avs_next/mesh_gltf.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'mesh_gltf_morph865_test.dart' show embedded,clouds;

void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 test('real NLA bake: both channels use one trimmed clock, with samples at strip edges and no source edits',()async{
   final serialized=await File('test/fixtures/blender_nla870.avsm').readAsString();
   final raw=jsonDecode(serialized) as Map;
   final canonical=jsonEncode(raw); final doc=MeshDocument.parse(raw),nla=MeshNlaBake870(MeshDocument.parse(raw),raw['action_nla868']);
   const motion=MeshMotionGltf863(200000,1200000,30,name:'Baked NLA 870');
   final glb=MeshGltf.encode(doc,motion:motion,nla870:nla);
   final text=MeshGltf.encode(doc,binary:false,motion:motion,nla870:nla);
   expect(embedded(glb),jsonDecode(utf8.decode(text)));
   final gltf=embedded(glb),action=gltf['animations'][0] as Map;
   expect(action['name'],'Baked NLA 870');
   final channels=action['channels'] as List;
   expect(channels.where((c)=>c['target']['path']=='weights').length,1);
   expect(channels.where((c)=>c['target']['path']=='rotation').length,2);
   final refs=(action['samplers'] as List).map((s)=>s['input']).toSet();
   expect(refs.length,1);
   final a=gltf['accessors'][refs.single] as Map,v=gltf['bufferViews'][a['bufferView']] as Map;
   final bin=base64Decode((gltf['buffers'][0]['uri'] as String).split(',').last);
   final dat=ByteData.sublistView(bin);
   final times=[for(var i=0;i<(a['count'] as int);i++)dat.getFloat32((v['byteOffset'] as int)+i*4,Endian.little)];
   expect(times.first,0);
   expect(times.last,closeTo(1,1e-6));
   expect(times.any((t)=>(t-.05).abs()<1e-7),isTrue);
   expect(times.any((t)=>(t-.15).abs()<1e-7),isTrue);
   expect(times.any((t)=>(t-.25).abs()<1e-7),isTrue);
   expect(times.any((t)=>(t-.85).abs()<1e-7),isTrue);
   final ref=<String,Object>{},assets=<int,Map>{};
   for(final offset in [0,50000,200000,400000,700000,900000,1000000]){
     final src=motion.startUs+offset;
     final (p,tr)=nla.pose(src);
     final original=doc.skin!.samplePose863(src).$2;
     expect(tr.map((k,v)=>MapEntry(k,v.toJson())),original.map((k,v)=>MapEntry(k,v.toJson())));
     final d=doc.withSkin(MeshSkin.parse({'weights':doc.skin!.toJson()['weights'],
       'pose':[for(final e in p.entries)[e.key,...e.value]],
       'trs858':[for(final e in tr.entries)[e.key,e.value.toJson()]]},doc.armature,doc.vertices.length))
       .withShapes852([for(final shape in doc.shapeKeys852)shape.edit(value:nla.shape(shape,src),animation:const [])]).evaluate855(null);
     ref['$offset']=d.vertices;assets[src]=d.toJson();
   }
   expect(clouds((ref['0'] as List).cast<List<double>>(),(ref['400000'] as List).cast<List<double>>()),greaterThan(.05));
   expect(jsonEncode(raw),canonical);
   final old=(raw['action_nla868'] as List).first;
   expect(MeshGltf.encode(doc,motion:motion,nla870:MeshNlaBake870(doc,old)),MeshGltf.encode(doc,motion:motion,nla870:MeshNlaBake870(doc,[old])));
   final output=Platform.environment['AVS_BAKE_QA870'];
   if(output!=null){
    final dir=Directory(output);await dir.create(recursive:true);
    await File('$output/avs870.glb').writeAsBytes(glb);
    await File('$output/avs870.gltf').writeAsBytes(text);
    await File('$output/avs870.json').writeAsString(jsonEncode(ref));
    for(final e in assets.entries){await File('$output/ref${e.key}.avsm').writeAsString(jsonEncode(e.value));}
   }
 });
}
