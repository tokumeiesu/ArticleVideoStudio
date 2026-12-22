import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/mesh_gltf.dart';
import 'package:avs_next/mesh_texture.dart';

(Map,ByteData) unpack(Uint8List bytes,bool binary){
  if(!binary){final root=jsonDecode(utf8.decode(bytes)) as Map;return (root,ByteData.sublistView(base64Decode((root['buffers'][0]['uri'] as String).split(',').last)));}
  final header=ByteData.sublistView(bytes),n=header.getUint32(12,Endian.little);
  expect(header.getUint32(0,Endian.little),0x46546c67);expect(header.getUint32(8,Endian.little),bytes.length);
  return (jsonDecode(utf8.decode(bytes.sublist(20,20+n))) as Map,ByteData.sublistView(bytes,28+n));
}
List<double> applyQuat(List q,List<double> v){
  final u=q.take(3).map((x)=>(x as num).toDouble()).toList(),w=(q[3] as num).toDouble();
  List<double> cross(List<double> a,List<double> b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]];
  final a=cross(u,v),b=cross(u,a);return List.generate(3,(i)=>v[i]+2*(w*a[i]+b[i]));
}
void main(){
  test('GLB and embedded glTF preserve rest, seam weights, noncontiguous joints and pose',(){
    final rig=MeshArmature.parse([
      {'id':41,'parent':9,'name':'Child','local':[.6,0,0]},
      {'id':9,'parent':null,'name':'Root','local':[-.3,0,0]},
      {'id':82,'parent':null,'name':'Other','local':[0,.7,0]},
    ]);
    final original=MeshDocument.initial().edit(rotation:[23,47,-15],scale:[.7,1.2,.8]).addMaterial().withTexture(MeshTexture.parse({'width':1,'height':1,'rgb_hex':'ab12cd'})).assignMaterial({0},1).withArmature(rig);
    final skin=MeshSkin.bind(original).rotate(9,[12,-13,21]).rotate(41,[-11,8,14]).rotate(82,[8,7,-10]);
    final doc=original.withSkin(skin),before=jsonEncode(doc.toJson());
    for(final binary in [true,false]){
      final (root,data)=unpack(MeshGltf.encode(doc,binary:binary),binary);
      final s=root['skins'][0] as Map,nodes=root['nodes'] as List,joints=s['joints'] as List;
      expect(joints,[2,3,4]);expect(nodes[0],{'mesh':0,'skin':0});expect(root['scenes'][0]['nodes'],[0,1]);expect(nodes[1]['children'],[3,4]);expect(nodes[3]['children'],[2]);
      final attrs=root['meshes'][0]['primitives'][0]['attributes'] as Map;
      for(final prim in root['meshes'][0]['primitives']){expect(prim['attributes'],attrs);}
      final accessors=root['accessors'] as List,views=root['bufferViews'] as List;
      int offset(int a)=>views[accessors[a]['bufferView']]['byteOffset'] as int;
      final pa=attrs['POSITION'] as int,ja=attrs['JOINTS_0'] as int,wa=attrs['WEIGHTS_0'] as int,ia=s['inverseBindMatrices'] as int;
      final count=accessors[pa]['count'] as int;
      expect(count,greaterThan(doc.vertices.length));expect(accessors[ja]['count'],count);expect(accessors[wa]['count'],count);expect(accessors[ia]['type'],'MAT4');expect(views[accessors[ia]['bufferView']].containsKey('target'),false);
      List<double> transformNode(int id,List<double> p){final n=nodes[id] as Map;final scale=(n['scale']??[1,1,1]) as List,t=(n['translation']??[0,0,0]) as List;final r=applyQuat(n['rotation'] as List,List.generate(3,(k)=>p[k]*(scale[k] as num)));return List.generate(3,(k)=>r[k]+(t[k] as num));}
      List<double> global(int id,List<double> p){final v=transformNode(id,p);final parent=nodes.indexWhere((n)=>(n['children'] as List?)?.contains(id)??false);return parent<0?v:global(parent,v);}
      for(var i=0;i<count;i++){
        final p=List.generate(3,(k)=>data.getFloat32(offset(pa)+i*12+k*4,Endian.little));
        final id=doc.vertices.indexWhere((v)=>List.generate(3,(k)=>(v[k]-p[k]).abs()).every((d)=>d<1e-6));expect(id,greaterThanOrEqualTo(0));
        final out=[0.0,0.0,0.0];var sum=0.0;
        for(var k=0;k<4;k++){
          final joint=data.getUint16(offset(ja)+i*8+k*2,Endian.little),w=data.getFloat32(offset(wa)+i*16+k*4,Endian.little);sum+=w;
          if(w==0){expect(joint,0);continue;}
          expect(w,closeTo(skin.rows[id].firstWhere((x)=>x.$1==rig.joints[joint].id).$2,1e-6));
          final q=List.generate(3,(k)=>p[k]+data.getFloat32(offset(ia)+joint*64+(12+k)*4,Endian.little));
          final v=global(joints[joint] as int,q);for(var k=0;k<3;k++){out[k]+=w*v[k];}
        }
        expect(sum,closeTo(1,1e-6));final expected=doc.transform(doc.evaluated.vertices[id]);for(var k=0;k<3;k++){expect(out[k],closeTo(expected[k],2e-6));}
      }
      expect(root['images'],isNotEmpty);expect(jsonEncode(doc.toJson()),before);
    }
  });
  test('unbound armature does not silently disappear; static export stays unskinned',(){
    final d=MeshDocument.initial();expect(()=>MeshGltf.encode(d.withArmature(MeshArmature.empty().add(null,'Root',[0,0,0]))),throwsFormatException);
    final (root,_)=unpack(MeshGltf.encode(d),true);expect(root.containsKey('skins'),false);expect(root['nodes'],[{'mesh':0}]);
  });
}
