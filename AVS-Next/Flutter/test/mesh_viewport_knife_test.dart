import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';

MeshDocument quad()=>MeshDocument.initial().edit(rotation:[0,0,0]).geometry([[0,0,0],[1,0,0],[1,1,0],[0,1,0]],[[0,1,2],[0,2,3]]).logicalTopology.freeze();
void main(){
  const size=Size(960,540);
  test('projected canonical snap and barycentric local point after transforms',(){
    final d=quad().edit(rotation:[13,22,17],scale:[1.4,.8,1.1]),k=MeshKnife(d,{0,1});
    final vp=MeshKnifeViewport(d,const MeshView(pitch:15,yaw:-12,zoom:2,pan:Offset(10,-5)),size);
    final p=vp.project([.37,0,0]);final hit=vp.snap(p,[(0,1)])!;expect(hit.$1,(0,1));expect(hit.$2,closeTo(.37,1e-9));
    expect(vp.snap(vp.project([.5,0,0]),[(0,1)],midpoint:true)!.$2,.5);
    expect(vp.snap(vp.project([0,0,0]),[(0,1)]),isNull);
    final mid=vp.interior(k,vp.project([.4,.6,0]))!;expect((mid-k.project([.4,.6,0])).distance,lessThan(1e-9));
    final a=MeshChainKnife.keys(k).indexOf((0,1)),b=MeshChainKnife.keys(k).indexOf((2,3));
    double local(int i,double t)=>k.loop[i]<k.loop[(i+1)%k.loop.length]?t:1-t;
    final cut=k.cut(a,local(a,hit.$2),b,local(b,.7),[mid]);expect(cut.vertices.length,7);expect(cut.logicalFaces!.length,2);expect(d.vertices.length,4);
  });
  test('occluded boundary and interior rejected; orbit restores access',(){
    final d=quad().geometry([[0,0,0],[1,0,0],[1,1,0],[0,1,0],[0,0,1],[1,0,1],[1,1,1],[0,1,1]],[[0,1,2],[0,2,3],[4,5,6],[4,6,7]],logicalMapping:[[0,1],[2,3]]);
    final k=MeshKnife(d,{0,1}),vp=MeshKnifeViewport(d,const MeshView(),size);
    final p=vp.project([.5,0,0]);expect(vp.snap(p,[(0,1)]),isNull);expect(vp.snap(p,[(4,5)])!.$2,.5);expect(vp.interior(k,vp.project([.5,.5,0])),isNull);
    final back=MeshKnifeViewport(d,const MeshView(yaw:180),size);expect(back.snap(back.project([.5,0,0]),[(0,1)])!.$2,closeTo(.5,1e-9));
    expect(back.interior(k,back.project([.5,.5,0])),isNotNull);
  });
  test('end-on edge cannot snap',(){final d=quad(),vp=MeshKnifeViewport(d,const MeshView(yaw:90),size);expect(vp.snap(vp.project([.5,0,0]),[(0,1)]),isNull);});
  test('chain projected crossings in reverse order preserve canonical fractions',(){
    final d=quad().geometry([[0,0,0],[0,1,0],[1,0,0],[1,1,0],[2,0,.4],[2,1,.4]],[[0,2,3],[0,3,1],[2,4,5],[2,5,3]],logicalMapping:[[0,1],[2,3]]);
    final chain=MeshChainKnife(d,{0,1,2,3}),vp=MeshKnifeViewport(d,const MeshView(zoom:2),size);
    final edges=[(4,5),(2,3),(0,1)],fractions=[.7,.4,.25];
    final hits=[for(var i=0;i<edges.length;i++)vp.snap(vp.project(vp.edgePosition(edges[i],fractions[i])),[edges[i]])!].reversed.toList();
    final r=chain.cut(hits.first.$1,hits.last.$1,hits.map((h)=>h.$2).toList());expect(r.vertices.length,9);expect(r.faces.length,8);expect(r.logicalFaces!.length,4);
  });
}
