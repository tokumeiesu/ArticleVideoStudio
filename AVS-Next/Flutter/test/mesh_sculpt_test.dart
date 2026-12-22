import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';

MeshDocument sheet()=>MeshDocument.initial().edit(rotation:[0,0,0],scale:[1,1,1]).geometry([[-1,-1,0],[1,-1,0],[1,1,0],[-1,1,0],[0,0,0]],[[0,1,4],[1,2,4],[2,3,4],[3,0,4]]);
void main(){
  test('draw/subtract preserve topology and UV/seams, zero pressure is no-op',(){
    final d=sheet().withUv(sheet().defaultUv()).withUvSeams({(0,4)}),b=MeshSculpt(d);
    final up=b.dab(0,[0,0,0],mode:MeshSculptMode.draw,radius:1,strength:1),down=b.dab(0,[0,0,0],mode:MeshSculptMode.subtract,radius:1,strength:1);
    expect(up.vertices[4][2],closeTo(.12,1e-10));expect(down.vertices[4][2],closeTo(-.12,1e-10));expect(d.vertices[4][2],0);
    expect(up.faces,d.faces);expect(up.uv,d.uv);expect(up.uvSeams,d.uvSeams);expect(MeshDocument.parse(up.toJson()).vertices,up.vertices);
    expect(b.stroke(const MeshView(),const Size(960,540),[(const Offset(480,270),0.0)],mode:MeshSculptMode.draw),same(d));
  });
  test('smooth lowers bump, flatten and pinch move toward brush plane and center',(){
    final d=sheet().geometry([[-1,-1,0],[1,-1,0],[1,1,0],[-1,1,0],[0,0,.2]],sheet().faces);
    final b=MeshSculpt(d),s=b.dab(0,[0,0,.2],mode:MeshSculptMode.smooth,radius:1,strength:1);expect(s.vertices[4][2],closeTo(.13,1e-9));
    final flat=MeshSculpt(sheet()).dab(0,[0,0,.1],mode:MeshSculptMode.flatten,radius:1,strength:1);expect(flat.vertices[4][2],greaterThan(0));
    final pinch=MeshSculpt(sheet()).dab(0,[0,-.8,0],mode:MeshSculptMode.pinch,radius:1.2,strength:1);expect(pinch.vertices[4][1],lessThan(0));
  });
  test('symmetry uses reflected seeds and leaves disconnected rear sheet alone',(){
    final d=sheet().geometry([[-1,-1,0],[1,-1,0],[1,1,0],[-1,1,0],[0,0,0],[-1,-1,-.1],[1,-1,-.1],[1,1,-.1],[-1,1,-.1],[0,0,-.1]],[[0,1,4],[1,2,4],[2,3,4],[3,0,4],[5,6,9],[6,7,9],[7,8,9],[8,5,9]]);
    final next=MeshSculpt(d).stroke(const MeshView(),const Size(960,540),[(const Offset(480,270),1.0)],mode:MeshSculptMode.draw,radius:.5,strength:1);
    expect(next.vertices[4][2],closeTo(.06,1e-9));expect(next.vertices.skip(5),d.vertices.skip(5));
    final symmetric=MeshSculpt(sheet()).dab(0,[-1,-1,0],mode:MeshSculptMode.draw,radius:.5,strength:1,symmetry:1);
    expect(symmetric.vertices[0][2],closeTo(.06,1e-9));expect(symmetric.vertices[1][2],closeTo(.06,1e-9));expect(symmetric.vertices[4],sheet().vertices[4]);
  });
}
