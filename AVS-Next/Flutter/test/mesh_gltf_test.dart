import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Offset;
import 'package:avs_next/mesh_texture.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_gltf.dart';
import 'package:avs_next/mesh_editor.dart';

// Independent interleaved POSITION fixture, uint8 indices, nonzero accessor offset.
Map<String,dynamic> fixture(){
  final bytes=Uint8List(52),b=ByteData.sublistView(bytes);
  final p=[[0.0,0.0,0.0],[2.0,0.0,0.0],[0.0,1.0,0.0]];
  for(var i=0;i<3;i++){for(var j=0;j<3;j++){b.setFloat32(4+i*16+j*4,p[i][j],Endian.little);}}
  bytes.setRange(48,51,[0,1,2]);
  return jsonDecode(jsonEncode({'asset':{'version':'2.0'},'scenes':[{'nodes':[0]}],'nodes':[{'mesh':0}],'meshes':[{'primitives':[{'attributes':{'POSITION':0},'indices':1}]}],'buffers':[{'byteLength':52,'uri':'data:application/octet-stream;base64,${base64Encode(bytes)}'}],'bufferViews':[{'buffer':0,'byteLength':48,'byteStride':16},{'buffer':0,'byteOffset':48,'byteLength':3}],'accessors':[{'bufferView':0,'byteOffset':4,'componentType':5126,'count':3,'type':'VEC3'},{'bufferView':1,'componentType':5121,'count':3,'type':'SCALAR'}]})) as Map<String,dynamic>;
}
Future<MeshDocument> decode(Map<String,dynamic> x)=>MeshGltf.decode(Uint8List.fromList(utf8.encode(jsonEncode(x))),binary:false);
void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  test('interleaved embedded geometry, normalization, reflected TRS winding',() async {
    final x=fixture(),d=await decode(x);expect(d.vertices,[[-1,-.5,0],[1,-.5,0],[-1,.5,0]]);expect(d.faces,[[0,1,2]]);
    x['nodes'][0]['scale']=[-1,1,1];x['nodes'][0]['translation']=[4,5,6];final r=await decode(x);expect(r.faces,[[0,2,1]]);expect(r.vertices,[[1,-.5,0],[-1,-.5,0],[1,.5,0]]);
  });
  test('GLB round trip, baked transform, valid header and chunks',() async {
    final m=MeshDocument.initial().edit(rotation:[0,90,0],scale:[.5,1,1]);final bytes=MeshGltf.encode(m),b=ByteData.sublistView(bytes);
    expect(b.getUint32(0,Endian.little),0x46546c67);expect(b.getUint32(8,Endian.little),bytes.length);expect(b.getUint32(12,Endian.little)%4,0);
    final r=await MeshGltf.decode(bytes,binary:true);expect(r.faces,m.faces);for(var i=0;i<m.vertices.length;i++){for(var j=0;j<3;j++){expect(r.vertices[i][j],closeTo(m.transform(m.vertices[i])[j],1e-6));}}
    bytes[8]^=1;await expectLater(MeshGltf.decode(bytes,binary:true),throwsFormatException);
  });
  test('parent transforms, shared mesh instances and global normalization',() async {
    final x=fixture();
    x['nodes']=[{'children':[1,2],'scale':[-2,1,1],'translation':[4,0,0]},{'mesh':0},{'mesh':0,'translation':[3,0,0]}];
    final d=await decode(x);expect(d.faces,[[0,2,1],[3,5,4]]);
    final expected=[[1,-.1,0],[.2,-.1,0],[1,.1,0],[-.2,-.1,0],[-1,-.1,0],[-.2,.1,0]];
    for(var i=0;i<expected.length;i++){for(var j=0;j<3;j++){expect(d.vertices[i][j],closeTo(expected[i][j],1e-9));}}
    x['nodes'][2]['scale']=[-1,1,1];expect((await decode(x)).faces,[[0,2,1],[3,4,5]]);
  });
  test('parent rotation precedes global normalization and multiple primitives',() async {
    final x=fixture();x['nodes']=[{'children':[1],'rotation':[0,0,0.7071067811865476,0.7071067811865476]},{'mesh':0,'translation':[3,0,0]}];
    final primitives=x['meshes'][0]['primitives'] as List;primitives.add(primitives.first);
    final d=await decode(x);expect(d.faces,[[0,1,2],[0,1,2]]);
    final expected=[[.5,-1,0],[.5,1,0],[-.5,-1,0]];
    for(var i=0;i<3;i++){for(var j=0;j<3;j++){expect(d.vertices[i][j],closeTo(expected[i][j],1e-9));}}
  });
  test('reject duplicate parents, excessive depth, primitive count and invalid reference',() async {
    for(final nodes in [
      [{'children':[1,2]},{'mesh':0,'children':[2]},{'mesh':0}],
      List.generate(17,(i)=>i==16?{'mesh':0}:{'children':[i+1]}),
      [{'children':[9]}],
    ]){final x=fixture();x['nodes']=nodes;await expectLater(decode(x),throwsFormatException);}
    final x=fixture();final primitives=x['meshes'][0]['primitives'] as List;x['meshes'][0]['primitives']=List.filled(33,primitives.first);await expectLater(decode(x),throwsFormatException);
  });
  test('reject unsupported or invalid bounds and types',() async {
    for(final mutate in <void Function(Map<String,dynamic>)>[(x)=>x['buffers'][0]['uri']='model.bin',(x)=>x['accessors'][0]['count']=MeshDocument.maxVertices+1,(x)=>x['accessors'][0]['byteOffset']=8,(x)=>x['accessors'][0]['byteOffset']=5,(x)=>x['accessors'][0]['sparse']={},(x)=>x['bufferViews'][0]['byteLength']=47,(x)=>x['bufferViews'][1]['byteOffset']=51,(x)=>x['meshes'][0]['primitives'][0]['mode']=5,(x)=>x['nodes'][0]['children']=[0],(x)=>x['nodes'][0]['scale']=[0,1,1],(x)=>x['extensionsRequired']=['KHR_draco_mesh_compression']]){final x=fixture();mutate(x);await expectLater(decode(x),throwsFormatException);}
    await expectLater(MeshGltf.decode(Uint8List(MeshGltf.maxBytes+1),binary:true),throwsFormatException);
  });
  test('independent mixed material fixture: normalized UV, top-left PNG, shared POSITION and winding',() async {
    final raw=await File('test/fixtures/mesh_material.gltf').readAsBytes();
    final d=await MeshGltf.decode(raw,binary:false);
    expect(d.vertices.length,4);expect(d.faces,[[0,1,2],[0,2,3]]);
    expect(d.slotAt(0),1);expect(d.slotAt(1),0);expect(d.texture,isNull);
    final m=d.materialAt(0)!;expect(m.rgb,[128,255,0]);expect(m.roughness,.25);
    expect(m.texture!.rgbHex,'ff000000ff000000ffffffff');
    expect(d.uv,[const Offset(0,1),const Offset(1,1),const Offset(1,0),const Offset(0,1),const Offset(1,0),const Offset(0,0)]);
    expect(m.texture!.sample(const Offset(.25,.75)),[255,0,0]);
    final root=jsonDecode(utf8.decode(raw)) as Map<String,dynamic>;root['nodes'][0]['scale']=[-1,1,1];
    final reflected=await decode(root);expect(reflected.faces.first,[0,2,1]);expect(reflected.uv!.take(3),[const Offset(0,1),const Offset(1,0),const Offset(1,1)]);
    for(final binary in [true,false]){final out=await MeshGltf.decode(MeshGltf.encode(d,binary:binary),binary:binary);
      expect(out.faces,d.faces);expect(out.uv,d.uv);expect(out.faceSlots,d.faceSlots);expect(out.materialAt(0)!.texture!.same(m.texture),isTrue);expect(out.materialAt(0)!.rgb,m.rgb);expect(out.materialAt(0)!.roughness,.25);expect(out.materialAt(1),isNull);}
  });
  test('seam corner UV and inherited image roundtrip',() async {
    final t=MeshTexture.parse({'width':1,'height':1,'rgb_hex':'ab12cd'});
    final d=MeshDocument.initial().edit(rotation:[0,0,0]).addMaterial().withTexture(t).assignMaterial({0},1);
    final r=await MeshGltf.decode(MeshGltf.encode(d),binary:true);
    expect(r.faces.length,d.faces.length);expect(r.vertices.length,greaterThan(d.vertices.length));expect(r.texturePixels,1);
    for(var i=0;i<r.faces.length;i++){expect((r.materialAt(i)?.texture??r.texture)!.same(t),isTrue);}
    final root=jsonDecode(utf8.decode(MeshGltf.encode(d,binary:false))) as Map;
    expect((root['images'] as List).length,1);expect((root['textures'] as List).length,1);
  });
  test('reject external images, invalid image bounds, alpha and missing texture UV',() async {
    final raw=await File('test/fixtures/mesh_material.gltf').readAsString();
    for(final mutate in <void Function(Map<String,dynamic>)>[
      (x)=>x['images'][0]['uri']='outside.png',
      (x)=>x['images'][0]['uri']='data:image/png;base64,AAAA',
      (x)=>x['materials'][0]['alphaMode']='BLEND',
      (x)=>x['materials'][0]['normalTexture']={'index':0,'scale':2.1},
      (x)=>x['materials'][0]['pbrMetallicRoughness']['baseColorTexture']['texCoord']=1,
      (x)=>x['meshes'][0]['primitives'][0]['attributes'].remove('TEXCOORD_0'),
      (x)=>x['accessors'][1]['count']=3,
    ]){final x=jsonDecode(raw) as Map<String,dynamic>;mutate(x);await expectLater(decode(x),throwsFormatException);}
  });
  test('independent glTF PBR fixture packs separate AO/MR and converts tangent normals',() async {
    final raw=await File('test/fixtures/mesh_pbr_maps.gltf').readAsBytes();
    final d=await MeshGltf.decode(raw,binary:false),m=d.materialAt(0)!;
    expect(d.normalMap,isNull);expect(d.ormMap,isNull);
    expect(m.ormMap!.rgbHex,'8040c0c040c0808020c08020');
    expect(m.normalMap!.rgbHex,'ffbfc0');expect(m.normalStrength,.75);
    expect(d.normalAt(1),isNull);expect(d.ormAt(1),isNull);
    for(final binary in [true,false]){
      final bytes=MeshGltf.encode(d,binary:binary),r=await MeshGltf.decode(bytes,binary:binary);
      expect(r.ormAt(0)!.same(m.ormMap),isTrue);expect(r.normalStrengthAt(0),.75);
      expect(r.normalAt(0)!.rgbHex,m.normalMap!.rgbHex);expect(r.normalAt(1),isNull);expect(r.ormAt(1),isNull);
    }
    final root=jsonDecode(utf8.decode(MeshGltf.encode(d,binary:false))) as Map;
    final mat=(root['materials'] as List).firstWhere((m)=>m['normalTexture']!=null);
    expect(mat['occlusionTexture']['index'],mat['pbrMetallicRoughness']['metallicRoughnessTexture']['index']);
    expect(mat['occlusionTexture']['strength'],1.0);
  });
  test('normal inheritance is neutralized for originally unmapped material',() async {
    final raw=jsonDecode(await File('test/fixtures/mesh_pbr_maps.gltf').readAsString()) as Map<String,dynamic>;
    raw['materials'][1]['normalTexture']=raw['materials'][0].remove('normalTexture');
    final d=await decode(raw);expect(d.normalMap,isNotNull);expect(d.normalStrengthAt(0),0);expect(d.normalStrengthAt(1),.75);
    expect(d.normalAt(0)!.rgbHex,'8080ff');
  });
  test('scalar AO exported as a constant linear map, UV preserved',() async {
    final t=MeshTexture.parse({'width':1,'height':1,'rgb_hex':'4080c0'});
    final d=MeshDocument.initial().edit(rotation:[0,0,0]).withOrmMap(t).withRender(MeshDocument.initial().renderSettings.edit(pbr:true,occlusion:.5,metallic:.8,roughness:.6));
    final r=await MeshGltf.decode(MeshGltf.encode(d),binary:true);
    expect(r.ormMap!.rgbHex,'2080c0');expect(r.renderSettings.occlusion,1);expect(r.renderSettings.metallic,.8);expect(r.renderSettings.roughness,.6);
  });

}
