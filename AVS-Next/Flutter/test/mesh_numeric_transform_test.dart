import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
void main(){
  test('numeric transform retains topology and UV; invalid input rejected',(){
    final base=MeshDocument.initial();final d=base.withUv(base.defaultUv());
    final ids={for(var i=0;i<d.vertices.length;i++)i};
    final moved=meshNumericTransform(d,ids,'move',0,.1);
    expect(moved.vertices[0][0],closeTo(d.vertices[0][0]+.1,1e-9));
    expect(moved.faces,d.faces);expect(moved.uv,d.uv);
    final rotated=meshNumericTransform(d,ids,'rotate',1,30,objectMode:true);
    expect(rotated.rotation[1],closeTo(((d.rotation[1]+30+180)%360)-180,1e-9));
    expect(rotated.vertices,d.vertices);
    expect(()=>meshNumericTransform(d,ids,'scale',0,0),throwsFormatException);
    expect(()=>meshNumericTransform(d,ids,'unknown',0,1,objectMode:true),throwsFormatException);
  });
}
