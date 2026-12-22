
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/mesh_gltf.dart';
import 'mesh_gltf_morph865_test.dart' show embedded, bytes, clouds;
void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 test('Blender NLA export offers named Actions; selected channels stay independent and saved',()async{
   final glb=await File('test/fixtures/blender_actions866.glb').readAsBytes();
   var offered=<String>[];
   final bone=await MeshGltf.decode(glb,binary:true,selectAction866:(names)async{offered=names;return 0;});
   expect(offered,['Blender Bend','Expression']);
   final face=await MeshGltf.decode(bytes(embedded(glb)),binary:false,actionIndex866:1);
   expect(bone.skin!.animation857,isNotEmpty);
   expect(bone.shapeKeys852.every((s)=>s.animation.isEmpty),isTrue);
   expect(face.skin!.animation857,isEmpty);
   expect(face.shapeKeys852.first.animation,isNotEmpty);
   for(final d in [bone,face]){
     expect(clouds(d.evaluate855(0).vertices,d.evaluate855(541667).vertices),greaterThan(.01));
     final reload=MeshDocument.parse(d.toJson());
     expect(reload.toJson(),d.toJson());
     expect(clouds(reload.evaluate855(541667).vertices,d.evaluate855(541667).vertices),lessThan(1e-12));
   }
   final src=embedded(glb);
   final actions=src['animations'] as List;
   final motor=actions[0] as Map, expression=actions[1] as Map;
   final base=(motor['samplers'] as List).length;
   actions.add({'name':'Combined','samplers':[...motor['samplers'],...expression['samplers']],
     'channels':[...motor['channels'],for(final row in expression['channels']) {...row,'sampler':row['sampler']+base}]});
   final both=await MeshGltf.decode(bytes(src),binary:false,actionIndex866:2);
   expect(both.skin!.animation857,isNotEmpty);
   expect(both.shapeKeys852.first.animation,isNotEmpty);
   expect(clouds(both.evaluate855(541667).vertices,bone.evaluate855(541667).vertices),greaterThan(.01));
   expect(clouds(both.evaluate855(541667).vertices,face.evaluate855(541667).vertices),greaterThan(.01));
   final saved=MeshGltf.encode(both,motion:const MeshMotionGltf863(0,1041667,24,name:'Combined only'));
   expect((embedded(saved)['animations'] as List).single['name'],'Combined only');
   expect(clouds((await MeshGltf.decode(saved,binary:true)).evaluate855(541667).vertices,both.evaluate855(541667).vertices),lessThan(.002));
   await expectLater(MeshGltf.decode(glb,binary:true,actionIndex866:2),throwsFormatException);
 });
}
