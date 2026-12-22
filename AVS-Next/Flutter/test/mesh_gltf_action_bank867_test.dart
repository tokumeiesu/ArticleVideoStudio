
import 'dart:convert';
import 'dart:io';
import 'package:avs_next/gltf_action_bank867.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/mesh_gltf.dart';
import 'package:flutter_test/flutter_test.dart';
import 'mesh_gltf_morph865_test.dart' show clouds;

void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 test('switch named Blender Actions on a single mesh and retain old edits, rig/geometry and local key times',()async{
   final b=await File('test/fixtures/blender_actions866.glb').readAsBytes();
   final a=await MeshGltf.decode(b,binary:true,actionIndex866:0);
   final f=await MeshGltf.decode(b,binary:true,actionIndex866:1);
   final c=MeshDocument.parse({...a.toJson(),'shape_keys852':f.shapeKeys852.map((s)=>s.toJson()).toList()});
   final edited=a.edit(rgb:[169,45,195]);
   final origin=GltfActionBank867.create(a,0,[GltfActionBank867.snapshot(a,'Blender Bend'),GltfActionBank867.snapshot(f,'Expression'),GltfActionBank867.snapshot(c,'Combined')]);
   final doc=edited.withShapes852([for(final k in edited.shapeKeys852)k.edit(value:.16)]);
   Map raw(MeshDocument d,Map bank)=>jsonDecode(jsonEncode({...d.toJson(),actionBankKey867:bank})) as Map;
   final (face,first)=GltfActionBank867.change(raw(doc,origin),1);
   expect(face.rgb,edited.rgb);
   expect(face.vertices,edited.vertices);
   expect(face.skin!.rows,a.skin!.rows);
   expect(face.skin!.animation857,isEmpty);
   expect(clouds(face.evaluate855(541667).vertices,f.evaluate855(541667).vertices),lessThan(1e-10));
   final (combined,second)=GltfActionBank867.change(raw(face,first),2);
   expect(clouds(combined.evaluate855(541667).vertices,c.evaluate855(541667).vertices),lessThan(1e-10));
   final (back,third)=GltfActionBank867.change(raw(combined,second),0);
   expect(back.toJson(),doc.toJson());
   expect(third['active'],0);
   expect(()=>GltfActionBank867.change(raw(back.withoutShapes852(),third),1),throwsFormatException);
 });
}
