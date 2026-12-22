import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
void main(){
  test('unordered hierarchy, reparent preserves all model positions, move propagates',(){
    final rig=MeshArmature.empty().add(null,'Root',[0,0,0]).add(1,'Arm',[1,0,0]).add(2,'Hand',[1,1,0]).add(null,'Other',[0,-1,0]);
    final reversed=MeshArmature.parse(rig.toJson().reversed.toList());expect(reversed.world,rig.world);
    final next=rig.reparent(2,4);expect(next.world,rig.world);expect(next.joint(2).local,[1,1,0]);
    final moved=next.move(2,[2,0,0]);expect(moved.world[3],[2,1,0]);expect(rig.world[3],[1,1,0]);
    expect(()=>rig.reparent(1,3),throwsFormatException);expect(()=>rig.deleteLeaf(2),throwsFormatException);
  });
  test('mirror branch and AVSM round trip, geometry and render changes retain rest graph',(){
    final rig=MeshArmature.empty().add(null,'Root',[0,0,0]).add(1,'Arm',[1,0,0]).add(2,'Hand',[1,1,0]);final mirrored=rig.mirror(2,0);
    expect(mirrored.world[4],[-1,0,0]);expect(mirrored.world[5],[-1,1,0]);expect(mirrored.joint(5).parent,4);
    final d=MeshDocument.initial().withArmature(mirrored),rest=MeshDocument.parse(d.toJson());expect(rest.armature!.toJson(),mirrored.toJson());
    expect(rest.withRender(const MeshRenderSettings()).armature!.toJson(),mirrored.toJson());expect(rest.geometry(rest.vertices,rest.faces).armature!.toJson(),mirrored.toJson());
    expect(rest.withArmature(MeshArmature.empty()).toJson().containsKey('armature'),false);expect(d.vertices,MeshDocument.initial().vertices);
  });
  test('strict invalid metadata and limits',(){
    final j={'id':1,'parent':null,'name':'Root','local':[0,0,0]};
    for(final bad in [null,[],[j,j],[{...j,'parent':1}],[{...j,'parent':9}],[{...j,'name':' '}],[{...j,'local':[5,0,0]}],[{...j}..remove('parent')]]){expect(()=>MeshArmature.parse(bad),throwsFormatException);}
    var rig=MeshArmature.empty().add(null,'Root',[0,0,0]);for(var i=2;i<=32;i++){rig=rig.add(i-1,'Joint',[i*.01,0,0]);}expect(()=>rig.add(32,'Deep',[.33,0,0]),throwsFormatException);
  });
}
