import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:flutter/material.dart';
void main(){
  MeshDocument bound(){final rig=MeshArmature.empty().add(null,'Left',[-1,0,0]).add(null,'Right',[1,0,0]);final doc=MeshDocument.initial().withArmature(rig);return doc.withSkin(MeshSkin.bind(doc));}
  test('brush normalization and rest/pose preservation',(){final d=bound();final posed=d.withSkin(d.skin!.rotate(1,[0,0,10]));final next=MeshWeightPaint.apply(posed,1,List.filled(d.vertices.length,.5),mode:MeshWeightBrush.draw,target:1);final saved=MeshDocument.parse(posed.withSkin(next).toJson());expect(saved.vertices,d.vertices);expect(saved.skin!.pose,posed.skin!.pose);for(final row in saved.skin!.rows){expect(row.length,lessThanOrEqualTo(4));expect(row.fold<double>(0,(s,w)=>s+w.$2),closeTo(1,1e-12));}});
  test('single weight subtraction uses fallback or leaves unchanged',(){final row=<(int,double)>[(1,1.0)];expect(MeshWeightPaint.distribute(row,1,.25,2),[(1,.25),(2,.75)]);expect(MeshWeightPaint.distribute(row,1,0,null),row);});
  test('reciprocal mirror and ambiguous duplicates',(){expect(MeshWeightPaint.mirrorPairs([[-1,0,0],[1,0,0],[0,1,0],[-2,0,0]]),[1,0,2,-1]);expect(MeshWeightPaint.mirrorPairs([[-1,0,0],[1,0,0],[1,0,0]]),[-1,-1,-1]);});
  test('visible stroke excludes rear vertices and through enables them',(){final d=bound().edit(rotation:[0,0,0]),view=const MeshView(),size=const Size(960,540);final p=view.project(view.transform(d.transform(d.vertices[0])),size);
    expect(d.vertices[0],[-1,-1,-1]);expect(d.vertices[3],[-1,-1,1]);expect(view.project(view.transform(d.transform(d.vertices[3])),size),p);
    final a=MeshWeightPaint.strokeCoverage(d,view,size,[(p,1.0)],diameter:24,strength:1,pressure:true),b=MeshWeightPaint.strokeCoverage(d,view,size,[(p,1.0)],diameter:24,strength:1,pressure:true,through:true);
    expect(a[0],0);expect(a[3],1);expect(b[0],1);expect(b[3],1);expect(a.reduce((x,y)=>x+y),1);expect(b.reduce((x,y)=>x+y),2);});
}
