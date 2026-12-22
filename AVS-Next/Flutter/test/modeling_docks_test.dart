import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/core.dart';
import 'package:avs_next/modeling_docks.dart';
import 'package:avs_next/dock_registry.dart';
import 'package:avs_next/mesh_editor.dart';
void main(){
 test('mixed folder projection ignores timeline time and preserves nested models',(){
   final nodes=<Json>[{'id':'a','asset':null},{'id':'nested','asset':null,'parent':'a'},{'id':'m','asset':'mesh','parent':'nested','start':9000},{'id':'i','asset':'image','parent':'a'},{'id':'other','asset':'mesh'},{'id':'unsupported','asset':'raw','parent':'a'}];
   final assets=<Json>[{'id':'mesh','kind':'model3d','path':'mesh.avsm','legacy':{'mesh_profile':true}},{'id':'image','kind':'image','path':'a.png'},{'id':'raw','kind':'model3d','path':'a.glb'}];
   expect(modelingFolderMeshes(nodes,assets,'a').map((n)=>n['id']),['m']);expect(modelingFolderMeshes(nodes,assets,'m'),isEmpty);expect(modelingFolderMeshes(nodes,assets,null),isEmpty);
 });
 test('each legacy modeling role has its own factory',(){for(final id in ['3Dプリミティブ','3Dプロパティ','PBRマテリアル','UV・テクスチャ','スカルプト','骨格・リグ']){expect(dockRegistration(id,[])?.role,DockRole.module);expect(dockRegistration(id,[])?.builder,isNotNull);expect(primaryDockCatalog([]),contains(id));}});
 test('material and UV changes preserve geometry and each other',(){final source=MeshDocument.initial();final mat=source.withRender(source.renderSettings.edit(pbr:true,metallic:.7,roughness:.2));final uv=mat.withUv(mat.defaultUv());final roundtrip=MeshDocument.parse(uv.toJson());expect(roundtrip.renderSettings.metallic,.7);expect(roundtrip.renderSettings.roughness,.2);expect(roundtrip.vertices,source.vertices);expect(roundtrip.faces,source.faces);expect(roundtrip.uv!.length,source.faces.length*3);expect(source.uv,isNull);});
}
