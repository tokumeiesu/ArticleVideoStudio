
import 'dart:convert';
import 'dart:io';
import 'package:avs_next/mesh_gltf.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'mesh_gltf_morph865_test.dart' show embedded,clouds;

void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  test('exports real Blender bone and morph plus edited active mixed take',()async{
    final raw=jsonDecode(await File('test/fixtures/blender_nla870.avsm').readAsString()) as Map;
    final bank=raw['gltf_actions867'] as Map;
    final entries=bank['actions'] as List;
    final card=(jsonDecode(jsonEncode(entries.first)) as Map)..['name']='Edited 混在';
    entries.add(card);
    bank['active']=2;
    // Real Blender expression data becomes a live-only unsaved edit on the mixed take.
    final live=raw['shape_keys852'] as List;
    final other=entries[1]['shapes'] as List;
    for(var i=0;i<live.length;i++) live[i].addAll(other[i]);
    final before=jsonEncode(raw);
    final lib=MeshActionLibrary871.fromAvsm(raw);
    expect(lib.names,['Blender Bend','Expression','Edited 混在']);
    final glb=MeshGltf.encode(lib.geometry,library871:lib);
    final gltf=MeshGltf.encode(lib.geometry,binary:false,library871:lib);
    expect(embedded(glb),jsonDecode(utf8.decode(gltf)));
    expect(jsonEncode(raw),before);
    final sculpted=<String,Map>{};
    for(var i=0;i<3;i++){
      final result=await MeshGltf.decode(glb,binary:true,actionIndex866:i);
      final refs=<String,List<List<double>>>{};
      final e=i==2?MeshDocument.parse(raw):_stored(raw,i);
      for(final t in [0,250000,500000,750000,1000000]){
        final expected=e.evaluate855(t).vertices;
        final actual=result.evaluate855(t).vertices;
        expect(clouds(actual,expected),lessThan(.006),reason:'take $i time $t');
        refs['$t']=expected;
      }
      sculpted[lib.names[i]]=refs;
    }
    expect(clouds((sculpted[lib.names[0]]!['500000'] as List).cast<List<double>>(),(sculpted[lib.names[2]]!['500000'] as List).cast<List<double>>()),greaterThan(.005));
    final dest=Platform.environment['AVS_LIBRARY_QA871'];
    if(dest!=null){
      await File('$dest/avs871.glb').writeAsBytes(glb);
      await File('$dest/avs871.gltf').writeAsBytes(gltf);
      await File('$dest/avs871.json').writeAsString(jsonEncode(sculpted));
    }
  });
  test('refuses missing or incompatible bank instead of silently exporting a single action',()async{
    final raw=jsonDecode(await File('test/fixtures/blender_nla870.avsm').readAsString()) as Map;
    expect(()=>MeshActionLibrary871.fromAvsm(raw,fps:25),throwsFormatException);
    raw['gltf_actions867']['binding']={};
    expect(()=>MeshActionLibrary871.fromAvsm(raw),throwsFormatException);
    raw.remove('gltf_actions867');
    expect(()=>MeshActionLibrary871.fromAvsm(raw),throwsFormatException);
  });
}

MeshDocument _stored(Map raw,int i){
  final r=jsonDecode(jsonEncode(raw)) as Map;
  final snapshot=r['gltf_actions867']['actions'][i] as Map;
  final skin=r['skin'] as Map;
  for(final key in ['pose','trs858','animation857','strip859','layers860']){skin.remove(key);}
  skin.addAll(snapshot['bone'] as Map);
  skin.remove('strip859');skin.remove('layers860');
  final shape=r['shape_keys852'] as List;
  for(var j=0;j<shape.length;j++){shape[j].remove('animation853');shape[j].addAll(snapshot['shapes'][j]);}
  return MeshDocument.parse(r);
}
