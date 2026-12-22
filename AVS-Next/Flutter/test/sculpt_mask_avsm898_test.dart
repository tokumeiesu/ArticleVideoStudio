import 'dart:convert';
import 'package:avs_next/mesh_editor.dart';
import 'package:flutter_test/flutter_test.dart';

void main(){
  test('AVSM masks round trip and stay on the same vertices only', (){
    final d=MeshDocument.createPrimitive842('sphere');
    final values=List<double>.generate(d.vertices.length,(i)=>i==0 ? 1.0 : i==2 ? .4 : 0.0);
    final masked=MeshDocument.parse(jsonDecode(jsonEncode(d.withSculptMask898(values).toJson())));
    expect(masked.sculptMask898,values);
    expect(masked.vertices,d.vertices);
    expect(masked.faces,d.faces);
    expect(masked.edit(rotation:[0,90,0]).sculptMask898,values);
    expect(masked.withRender(masked.renderSettings).sculptMask898,values);
    final v=d.vertices.map((p)=>List<double>.of(p)).toList();v[1][0]+=.001;
    expect(masked.geometry(v,d.faces).sculptMask898,values);
    expect(masked.replacePrimitive895('cylinder').sculptMask898,isEmpty);
    expect(masked.appendPrimitive('cube').sculptMask898,isEmpty);
    expect(masked.withSculptMask898(List<double>.filled(values.length,0)).toJson().containsKey('sculpt_mask898'),isFalse);
  });
  test('AVSM rejects malformed masks without mutating existing mesh', (){
    final d=MeshDocument.initial(), j=d.toJson();
    for(final bad in [null,[],'mask',[1.0],[...List<double>.filled(7,0),double.nan],
      [...List<double>.filled(7,0),1.01],[...List<double>.filled(7,0),-.01],[...List<double>.filled(7,0),'0']]){
      expect(()=>MeshDocument.parse({...j,'sculpt_mask898':bad}),throwsFormatException);
    }
    expect(d.sculptMask898,isEmpty);expect(d.editableMask898,hasLength(8));
  });
}
