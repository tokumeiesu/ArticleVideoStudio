import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/mesh_gltf.dart';

void main(){
 final cube=MeshDocument.initial();
 final arm=MeshArmature.empty().add(null,'Root',[0,0,0]).add(1,'Arm',[0,0,1]);
 final mesh=cube.withArmature(arm), base=MeshSkin.bind(mesh);
 final animated=base.putBoneKey857(1,0,[0,0,0],ease:ShapeEase853.linear)
    .putBoneKey857(1,1000000,[0,0,90],trs:const BoneTrs858([.4,0,0],[1.4,1,1]))
    .putBoneKey857(2,0,[0,0,0],ease:ShapeEase853.linear)
    .putBoneKey857(2,1000000,[90,0,0],trs:const BoneTrs858([0,0,.2],[1,1,1]));
 final doc=mesh.withSkin(animated);
 const motion=MeshMotionGltf863(250000,1000000,24,name:'Motion 863');
 test('binary and embedded JSON encode a true two-bone animation with rebased monotonically increasing times',(){
   final original=jsonEncode(doc.toJson());
   final glb=MeshGltf.encode(doc,motion:motion),gltf=MeshGltf.encode(doc,motion:motion,binary:false);
   final h=ByteData.sublistView(glb),len=h.getUint32(12,Endian.little);
   expect(h.getUint32(0,Endian.little),0x46546c67);
   final root=jsonDecode(utf8.decode(glb.sublist(20,20+len))) as Map;
   final plain=jsonDecode(utf8.decode(gltf)) as Map;
   expect(plain['nodes'],root['nodes']);
   expect(plain['animations'],root['animations']);
   final payload=base64Decode((plain['buffers'][0]['uri'] as String).split(',')[1]);
   expect(glb.sublist(28+len,28+len+payload.length),payload);
   final data=ByteData.sublistView(payload);
   final a=root['animations'][0] as Map;
   final nodes=root['nodes'] as List;
   expect((a['channels'] as List).length,6);
   expect(a['name'],'Motion 863');
   expect(root['skins'][0]['joints'],[2,3]);
   expect(nodes[2]['children'],[3]);
   List<double> floats(int index){
     final ac=root['accessors'][index] as Map;
     final view=root['bufferViews'][ac['bufferView']] as Map;
     final width={'SCALAR':1,'VEC3':3,'VEC4':4}[ac['type']]!;
     return List.generate((ac['count'] as int)*width,(i)=>data.getFloat32(view['byteOffset']+i*4,Endian.little));
   }
   List<double> track(int node,String kind){
     final ch=(a['channels'] as List).cast<Map>().singleWhere((m)=>m['target']['node']==node&&m['target']['path']==kind);
     return floats(a['samplers'][ch['sampler']]['output']);
   }
   final t=floats(a['samplers'][0]['input']);
   expect(t.first,0);expect(t.last,.75);
   expect(List.generate(t.length-1,(i)=>t[i+1]>t[i]).every((v)=>v),isTrue);
   final i=t.indexOf(.25);
   expect(track(2,'translation')[i*3],closeTo(.2,1e-6));
   expect(track(2,'scale')[i*3],closeTo(1.2,1e-6));
   expect(track(2,'rotation')[i*4+2],closeTo(math.sin(math.pi/8),1e-6));
   expect(track(3,'rotation')[i*4],closeTo(math.sin(math.pi/8),1e-6));
   expect(track(3,'translation')[i*3+2],closeTo(1.1,1e-6));
   expect(jsonEncode(doc.toJson()),original);
 });
 test('exports evaluated layered actions with reverse/repeat via the asset clock',(){
   final strip=BoneStrip859('Repeat',0,1000000,500000,2,200,true);
   final overlay=BoneLayer860(strip,animated.animation857,250000,250000,80);
   final d=mesh.withSkin(animated.withLayers860([overlay]));
   final raw=MeshGltf.encode(d,binary:false,motion:const MeshMotionGltf863(0,1500000,24));
   final r=jsonDecode(utf8.decode(raw)) as Map;
   final payload=ByteData.sublistView(base64Decode((r['buffers'][0]['uri'] as String).split(',')[1]));
   final a=r['animations'][0];
   final sampler=a['samplers'][0];
   final it=r['accessors'][sampler['input']],ot=r['accessors'][sampler['output']];
   final ti=r['bufferViews'][it['bufferView']]['byteOffset'] as int,oi=r['bufferViews'][ot['bufferView']]['byteOffset'] as int;
   final times=List.generate(it['count'],(i)=>payload.getFloat32(ti+4*i,Endian.little));
   expect(times,times.toSet().toList()..sort());
   for(final sec in [0.0,.75,1.0,1.25,1.5]){
     final i=times.indexOf(sec);
     expect(i,isNonNegative);
     final actual=payload.getFloat32(oi+12*i,Endian.little);
     final expected=d.skin!.at857((sec*1000000).round()).trs858[1]?.location[0]??0;
     expect(actual,closeTo(expected,1e-6));
   }
 });
 test('fails rather than silently dropping motion from static exports',(){
   expect(()=>MeshGltf.encode(doc),throwsFormatException);
   expect(()=>MeshGltf.encode(mesh,motion:motion),throwsFormatException);
   expect(()=>MeshGltf.encode(doc,motion:const MeshMotionGltf863(0,310000000,30)),throwsFormatException);
   expect(MeshMotionGltf863.sourceEnd(animated),1000000);
 });
}
