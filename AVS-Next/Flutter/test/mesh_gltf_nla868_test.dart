
import 'dart:io';
import 'package:avs_next/gltf_action_bank867.dart';
import 'package:avs_next/gltf_nla868.dart';
import 'package:avs_next/mesh_gltf.dart';
import 'package:flutter_test/flutter_test.dart';
void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 test('real Blender NLA: only present channels, independent clip source range and weight',()async{
   final b=await File('test/fixtures/blender_actions866.glb').readAsBytes();
   var masks=<String,int>{};
   final a=await MeshGltf.decode(b,binary:true,actionIndex866:0,onBoneChannels868:(m)=>masks=m);
   final f=await MeshGltf.decode(b,binary:true,actionIndex866:1);
   expect(masks,isNotEmpty);
   final bone={...GltfActionBank867.snapshot(a,'Blender Bend'),'bone_channels868':masks};
   final face=GltfActionBank867.snapshot(f,'Expression');
   final bank=GltfActionBank867.create(a,0,[bone,face]);
   final raw={...a.toJson(),actionBankKey867:bank};
   final range=ImportedNla868.span(face,raw['shape_keys852'] as List)!;
   final n=ImportedNla868.prepare(raw,1,range.$1,range.$2,100000,50);
   expect(n['bones'],isEmpty);
   expect((n['shapes'] as List).map((t)=>t['name']),['Smile','Puff']);
   expect(n['offset_us'],100000);
   expect(n['weight'],50);
   expect(raw.containsKey(overlayKey868),isFalse);
   expect(ImportedNla868.bones({...bone,'bone_channels868':{'1':1}}).map((t)=>t['mask']),[1]);
   final r=ImportedNla868.span(bone,raw['shape_keys852'] as List)!;
   final p=ImportedNla868.prepare(raw,0,r.$1,r.$2,200000,100);
   expect(p['shapes'],isEmpty);
   expect(p['bones'],isNotEmpty);
   expect(()=>ImportedNla868.prepare(raw,1,range.$1,range.$2+100,0,101),throwsFormatException);
 });
}
