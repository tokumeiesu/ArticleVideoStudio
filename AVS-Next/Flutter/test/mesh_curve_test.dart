import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/mesh_uv.dart';

void main(){
  final straight=<List<double>>[[-1,0,0],[-1/3,0,0],[1/3,0,0],[1,0,0]];
  test('Bezier and unit rational weights coincide, endpoints retained',(){
    final a=MeshCurveTube.sample(straight,'bezier',16,[1,1,1,1]);
    final b=MeshCurveTube.sample(straight,'rational',16,[1,1,1,1]);
    expect(a,b);expect(a.first,straight.first);expect(a.last,straight.last);
    final c=MeshCurveTube.sample(straight,'rational',16,[1,4,1,1]);expect(c[8][0],lessThan(a[8][0]));
  });
  test('capped tube, shared rings, UV seam and persisted groups',(){
    final source=MeshDocument.initial().addMaterial();
    final d=MeshCurveTube.generate(source,straight,resolution:8,sides:8,material:1,radius:.2);
    expect(d.vertices.length,72);expect(d.faces.length,140);expect(d.uv!.length,420);expect(d.faceSlots,List.filled(140,1));expect(d.logicalFaces!.length,66);
    final edges=<(int,int),List<int>>{};for(final f in d.faces){for(var j=0;j<3;j++){final a=f[j],b=f[(j+1)%3];edges.putIfAbsent(a<b?(a,b):(b,a),()=>[]).add(a<b?1:-1);}}
    expect(edges.values.every((v)=>v.length==2&&v[0]+v[1]==0),isTrue);
    expect(d.vertices.length-edges.length+d.faces.length,2);expect(d.uv![0].dx,0);expect(d.uv![6*7+1].dx,1);
    expect(MeshDocument.parse(jsonDecode(jsonEncode(d.toJson()))).toJson(),d.toJson());
    final open=MeshCurveTube.generate(source,straight,resolution:8,sides:8,caps:false,append:true);expect(open.vertices.length,80);expect(open.faces.length,140);expect(open.faces.take(12).toList(),source.faces);
    expect(()=>MeshCurveTube.generate(source,List.filled(4,[0.0,0.0,0.0])),throwsFormatException);
  });
  test('bend keeps base, UV and triangle topology; applies and disables',(){
    final base=MeshCurveTube.generate(MeshDocument.initial(),straight,resolution:8,sides:8);
    const bend=MeshModifier('curve_bend',axis:0,count:1,offset:.2);final d=base.withModifiers([bend]);
    expect(d.vertices,base.vertices);expect(d.evaluated.vertices,isNot(base.vertices));expect(d.evaluated.faces,base.faces);expect(d.evaluated.uv,base.uv);expect(d.evaluated.logicalFaces,base.logicalFaces);
    expect(d.applyFirstModifier().toJson(),d.evaluated.toJson());expect(d.withModifiers([bend.edit(enabled:false)]).evaluated.toJson(),base.toJson());
    expect(()=>base.withModifiers([bend.edit(count:2)]),throwsFormatException);
    expect(()=>base.withModifiers([bend.edit(offset:1)]),throwsFormatException);
  });
  test('editable multiple spline recipe, roundtrip and conversion',(){
    final source=MeshDocument.initial().addMaterial();
    final first=MeshCurveSpec.initial(0).edit({'controls':straight,'resolution':8,'sides':8,'radii':[1,1,2,2],'tilts':[0,0,90,90]});
    final second=MeshCurveSpec.initial(1).edit({'controls':straight.map((p)=>[p[0],p[1],p[2]+1]).toList(),'resolution':8,'sides':8});
    final recipe=MeshCurveRecipe.parse([first.toJson(),second.toJson()]);final d=recipe.generate(source);
    expect(d.vertices.length,144);expect(d.faces.length,280);expect(d.faceSlots,[...List.filled(140,0),...List.filled(140,1)]);
    final restored=MeshDocument.parse(jsonDecode(jsonEncode(d.toJson())));expect(restored.curveRecipe!.toJson(),recipe.toJson());
    expect(restored.curveRecipe!.generate(restored).toJson(),d.toJson());expect(restored.edit(rotation:[0,0,0]).curveRecipe,isNotNull);
    expect(restored.translate({0},2,.01).curveRecipe,isNull);expect(restored.withoutCurveRecipe().vertices,d.vertices);
    expect(restored.assignMaterial({0},1).curveRecipe,isNull);expect(restored.withUv(restored.uv).curveRecipe,isNull);
    final bad=restored.toJson();bad['curve_recipe']=[first.toJson()];expect(()=>MeshDocument.parse(bad),throwsFormatException);
    expect(()=>MeshCurveRecipe.parse(List.filled(5,first.toJson())),throwsFormatException);
  });
  test('closed polyline has shared seam rings, torus Euler and no caps',(){
    final spec=MeshCurveSpec.initial(0).edit({'kind':'poly','closed':true,'caps':false,'controls':[[-1,-1,0],[1,-1,0],[1,1,.2],[-1,1,0]],'resolution':4,'sides':8,'radius':.035,'radii':[1,1.2,1.4,1],'tilts':[0,15,30,10]});
    final d=MeshCurveRecipe.parse([spec.toJson()]).generate(MeshDocument.initial());expect(d.vertices.length,128);expect(d.faces.length,256);
    final edges=<(int,int),List<int>>{};for(final f in d.faces){for(var j=0;j<3;j++){final a=f[j],b=f[(j+1)%3];edges.putIfAbsent(a<b?(a,b):(b,a),()=>[]).add(a<b?1:-1);}}
    expect(edges.values.every((e)=>e.length==2&&e[0]+e[1]==0),isTrue);expect(d.vertices.length-edges.length+d.faces.length,0);expect(d.uv!.last.dy,1);
    expect(()=>spec.edit({'caps':true}),throwsFormatException);
    expect(()=>spec.edit({'kind':'bezier'}),throwsFormatException);
  });
  test('arc-length trim retains interior rings and attributes in both directions',(){
    final controls=<List<double>>[[-2,0,0],[-1,0,0],[1,0,0],[2,0,0]];
    final a=MeshCurveTube.path(controls,'poly',2,[1,1,1,1],[1,2,2,1],[0,30,60,90],false,.25,.75,false);
    expect(a.points.first[0],closeTo(-1,1e-10));expect(a.points.last[0],closeTo(1,1e-10));expect(a.points.length,3);expect(a.radii.first,2);expect(a.tilts,[30,45,60]);
    final b=MeshCurveTube.path(controls,'poly',2,[1,1,1,1],[1,2,2,1],[0,30,60,90],false,.25,.75,true);
    expect(b.points,a.points.reversed.toList());expect(b.tilts,a.tilts.reversed.toList());
    final spec=MeshCurveSpec.initial(0).edit({'controls':controls,'kind':'poly','resolution':2,'sides':4,'section':[[1,0],[0,1],[-.8,0],[0,-1]],'trim_start':.25,'trim_end':.75,'reverse':true});
    final d=MeshCurveRecipe.parse([spec.toJson()]).generate(MeshDocument.initial());expect(d.vertices.length,12);expect(d.faces.length,20);expect(d.uv!.length,60);
    final restored=MeshDocument.parse(jsonDecode(jsonEncode(d.toJson())));expect(restored.curveRecipe!.toJson(),[spec.toJson()]);expect(restored.curveRecipe!.generate(restored).toJson(),d.toJson());
    expect(spec.edit({'section':null}).section,isNull);expect(()=>spec.edit({'trim_end':.1}),throwsFormatException);
    expect(()=>spec.edit({'section':[[1,0],[-1,0],[0,1],[0,-1]]}),throwsFormatException);
    expect(()=>spec.edit({'closed':true,'caps':false}),throwsFormatException);
  });
  test('concave cap, open ribbon, taper and recipe roundtrip',(){
    final p=<List<double>>[[0,0],[2,0],[2,2],[1,1],[0,2]];
    final tris=MeshCurveTube.capTriangles(p);expect(tris.length,3);
    expect(tris.fold<double>(0,(a,t)=>a+MeshCurveTube.cross2(p[t[0]],p[t[1]],p[t[2]])/2),closeTo(3,1e-10));
    final spec=MeshCurveSpec.initial(0).edit({'controls':straight,'resolution':4,'sides':5,'section':p,'taper_profile':[[0,1],[.5,2],[1,1]],'radius':.1});
    final d=MeshCurveRecipe.parse([spec.toJson()]).generate(MeshDocument.initial());expect(d.vertices.length,25);expect(d.faces.length,46);
    expect(d.logicalFaces!.length,26);expect(MeshDocument.parse(jsonDecode(jsonEncode(d.toJson()))).curveRecipe!.generate(d).toJson(),d.toJson());
    final open=spec.edit({'section_open':true,'section':[[-1,0],[1,0]],'sides':2,'caps':false});
    final ribbon=MeshCurveRecipe.parse([open.toJson()]).generate(MeshDocument.initial());expect(ribbon.vertices.length,10);expect(ribbon.faces.length,8);expect(ribbon.uv!.last.dx,0);
    expect(ribbon.vertices[0][1],closeTo(-.1,1e-10));expect(ribbon.vertices[4][1],closeTo(-.2,1e-10));
    expect(MeshDocument.parse(jsonDecode(jsonEncode(ribbon.toJson()))).curveRecipe!.toJson(),[open.toJson()]);
    expect(()=>open.edit({'caps':true}),throwsFormatException);expect(()=>open.edit({'section':null}),throwsFormatException);
    expect(()=>spec.edit({'taper_profile':[[0,1],[0,2],[1,1]]}),throwsFormatException);
    expect(()=>MeshCurveTube.validateSection([[0,0],[1,1],[0,1],[1,0]],4,open:true),throwsFormatException);
    expect(()=>MeshCurveTube.validateSection([[0,0],[1,0],[.5,0]],3,open:true),throwsFormatException);
    expect(()=>MeshCurveTube.validateTaper([[0,1],[1,2]],true),throwsFormatException);
  });
  test('hollow sweep retains bore, cap winding, UV partition and recipe',(){
    final spec=MeshCurveSpec.initial(0).edit({'controls':straight,'resolution':4,'sides':8,'radius':.2,'hole_scale':.5});
    final d=MeshCurveRecipe.parse([spec.toJson()]).generate(MeshDocument.initial());
    expect(d.vertices.length,80);expect(d.faces.length,160);
    final edges=<(int,int),List<int>>{};var volume=0.0;
    for(final f in d.faces){final a=d.vertices[f[0]],b=d.vertices[f[1]],c=d.vertices[f[2]];volume+=MeshUv.dot(a,MeshUv.cross(b,c))/6;
      for(var j=0;j<3;j++){final a=f[j],b=f[(j+1)%3];edges.putIfAbsent(a<b?(a,b):(b,a),()=>[]).add(a<b?1:-1);}}
    expect(edges.values.every((e)=>e.length==2&&e[0]+e[1]==0),isTrue);expect(d.vertices.length-edges.length+d.faces.length,0);
    expect(volume,closeTo(.06*2*1.4142135623730951,1e-9));
    expect(d.uv!.take(6).every((p)=>p.dx<=.5),isTrue);expect(d.uv!.skip(6).take(6).every((p)=>p.dx>=.5),isTrue);
    final restored=MeshDocument.parse(jsonDecode(jsonEncode(d.toJson())));expect(restored.curveRecipe!.generate(restored).toJson(),d.toJson());
    expect(spec.edit({'hole_scale':0}).vertexCount,40);expect(spec.edit({'caps':false}).faceCount,128);
    expect(()=>spec.edit({'hole_scale':1}),throwsFormatException);
    expect(()=>spec.edit({'hole_scale':.01}),throwsFormatException);
    expect(()=>spec.edit({'sides':4,'section':[[0,0],[1,0],[1,1],[0,1]]}),throwsFormatException);
    expect(()=>spec.edit({'section_open':true,'caps':false,'section':MeshCurveTube.openSection(8)}),throwsFormatException);
  });

  test('independent unequal holes: constrained caps, winding and roundtrip',(){
    final outer=<List<double>>[[-1,-1],[1,-1],[1,1],[-1,1]],holes=<List<List<double>>>[[[-.8,-.2],[-.2,-.2],[-.2,.2],[-.8,.2]],[[.2,-.2],[.8,-.2],[.5,.3]]];
    final cap=MeshCurveTube.multiHoleCap(outer,holes),flat=[...outer,...holes.expand((h)=>h)];expect(cap.length,13);
    expect(cap.fold<double>(0,(a,t)=>a+MeshCurveTube.cross2(flat[t[0]],flat[t[1]],flat[t[2]])/2),closeTo(3.61,1e-9));
    final spec=MeshCurveSpec.initial(0).edit({'controls':straight,'resolution':4,'sides':4,'section':outer,'section_holes':holes,'radius':.2});
    final d=MeshCurveRecipe.parse([spec.toJson()]).generate(MeshDocument.initial());expect(d.vertices.length,55);expect(d.faces.length,114);expect(d.uv!.length,342);
    final edges=<(int,int),List<int>>{};for(final f in d.faces){for(var j=0;j<3;j++){final a=f[j],b=f[(j+1)%3];edges.putIfAbsent(a<b?(a,b):(b,a),()=>[]).add(a<b?1:-1);}}
    expect(edges.values.every((e)=>e.length==2&&e[0]+e[1]==0),isTrue);expect(d.vertices.length-edges.length+d.faces.length,-2);
    final restored=MeshDocument.parse(jsonDecode(jsonEncode(d.toJson())));expect(restored.curveRecipe!.generate(restored).toJson(),d.toJson());
    expect(spec.edit({'caps':false}).faceCount,88);expect(spec.edit({'section_holes':null}).vertexCount,20);
    expect(()=>spec.edit({'hole_scale':.5}),throwsFormatException);expect(()=>spec.edit({'section_holes':[holes[0],holes[0]]}),throwsFormatException);
    expect(()=>spec.edit({'section_holes':[[[0,0],[1,0],[0,1]]]}),throwsFormatException);
  });

  test('hierarchical contours preserve islands, roots, winding and recipe',(){
    List<List<double>> sq(double x,double y,double r)=>[[x-r,y-r],[x+r,y-r],[x+r,y+r],[x-r,y+r]];
    final loops=[sq(-.9,0,.8),sq(-.9,0,.5),sq(-.9,0,.2),sq(1.1,0,.45)];
    expect(MeshCurveTube.sectionDepths(loops),[0,1,2,0]);
    expect(MeshCurveTube.sectionDepths([loops[2],loops[0],loops[3],loops[1]]),[2,0,0,1]);
    final cap=MeshCurveTube.hierarchyCap(loops),flat=loops.expand((q)=>q).toList();expect(cap.length,12);
    expect(cap.fold<double>(0,(n,t)=>n+MeshCurveTube.cross2(flat[t[0]],flat[t[1]],flat[t[2]])/2),closeTo(2.53,1e-9));
    final spec=MeshCurveSpec.initial(0).edit({'controls':straight,'resolution':4,'radius':.2,'sides':4,'section':loops.first,'section_holes':loops.skip(1).toList(),'section_hierarchy':true});
    final d=MeshCurveRecipe.parse([spec.toJson()]).generate(MeshDocument.initial());expect(d.vertices.length,80);expect(d.faces.length,152);
    final edges=<(int,int),List<int>>{};for(final f in d.faces){for(var j=0;j<3;j++){final a=f[j],b=f[(j+1)%3];edges.putIfAbsent(a<b?(a,b):(b,a),()=>[]).add(a<b?1:-1);}}
    expect(edges.values.every((q)=>q.length==2&&q[0]+q[1]==0),isTrue);expect(d.vertices.length-edges.length+d.faces.length,4);
    final restored=MeshDocument.parse(jsonDecode(jsonEncode(d.toJson())));expect(restored.curveRecipe!.generate(restored).toJson(),d.toJson());
    expect(spec.edit({'caps':false}).faceCount,128);expect(()=>spec.edit({'section_hierarchy':false}),throwsFormatException);
    expect(()=>MeshCurveTube.sectionDepths([loops.first,sq(.4,0,.5)]),throwsFormatException);
  });

  test('NURBS variable controls, nonuniform knots, trim and roundtrip',(){
    final points=<List<double>>[[-1,0,0],[-.5,0,0],[0,0,0],[.5,0,0],[1,0,0]];
    final spec=MeshCurveSpec.initial(0).edit({'controls':points,'kind':'nurbs','degree':2,'knots':[0,0,0,.25,.75,1,1,1],'resolution':4,'sides':4,'weights':[1,1,2,1,1],'radii':[1,1,1,1,1],'tilts':[0,0,0,0,0]});
    expect(spec.rings,13);expect(spec.vertexCount,52);expect(spec.faceCount,100);
    final sample=MeshCurveTube.sample(points,'nurbs',4,spec.weights,degree:2,knots:spec.knots);expect(sample.first,points.first);expect(sample.last,points.last);
    final d=MeshCurveRecipe.parse([spec.toJson()]).generate(MeshDocument.initial());expect(d.vertices.length,52);expect(d.faces.length,100);
    final restored=MeshDocument.parse(jsonDecode(jsonEncode(d.toJson())));expect(restored.curveRecipe!.generate(restored).toJson(),d.toJson());
    final trim=spec.edit({'trim_start':.15,'trim_end':.85,'reverse':true});final td=MeshCurveRecipe.parse([trim.toJson()]).generate(MeshDocument.initial());expect(td.vertices.length,trim.vertexCount);
    expect(()=>spec.edit({'knots':[0,0,0,.25,.25,1,1,1]}),throwsFormatException);
    expect(()=>spec.edit({'weights':[1,1,1,1]}),throwsFormatException);
    expect(()=>spec.edit({'degree':5}),throwsFormatException);
    final a=MeshCurveTube.sample(straight,'rational',16,[1,2,3,1]);final b=MeshCurveTube.sample(straight,'nurbs',16,[1,2,3,1]);for(var i=0;i<a.length;i++){expect(a[i][0],closeTo(b[i][0],1e-12));}
  });

  test('periodic NURBS shares the seam, preserves recipe and winding',(){
    final spec=MeshCurveSpec.initial(0).edit({'controls':[[-1,-1,0],[1,-1,0],[1,1,0],[-1,1,0]],'kind':'nurbs','degree':2,'knots':MeshCurveTube.periodicKnots(4,2),'closed':true,'caps':false,'radius':.04,'resolution':8,'sides':6});
    expect(spec.rings,32);final d=MeshCurveRecipe.parse([spec.toJson()]).generate(MeshDocument.initial());expect(d.vertices.length,192);expect(d.faces.length,384);
    final edges=<(int,int),List<int>>{};for(final f in d.faces){for(var j=0;j<3;j++){final a=f[j],b=f[(j+1)%3];edges.putIfAbsent(a<b?(a,b):(b,a),()=>[]).add(a<b?1:-1);}}
    expect(edges.values.every((e)=>e.length==2&&e[0]+e[1]==0),isTrue);expect(d.vertices.length-edges.length+d.faces.length,0);
    final restored=MeshDocument.parse(jsonDecode(jsonEncode(d.toJson())));expect(restored.curveRecipe!.generate(restored).toJson(),d.toJson());
    expect(()=>spec.edit({'knots':MeshCurveTube.uniformKnots(4,2)}),throwsFormatException);expect(()=>spec.insertKnot(.5),throwsFormatException);
  });
  test('distinct knot insertion preserves continuous rational attributes',(){
    final s=MeshCurveSpec.initial(0).edit({'kind':'nurbs','degree':3,'knots':MeshCurveTube.uniformKnots(4,3),'weights':[1,2,3,1],'radii':[.5,1.5,2,.2],'tilts':[0,30,-40,10]});
    final q=s.insertKnot(.37);expect(q.controls.length,5);expect(q.knots!.length,9);
    double eval(MeshCurveSpec x,List<double> v,double t){var span=x.degree;while(span<x.controls.length-1&&t>=x.knots![span+1]){span++;}return MeshCurveTube.deBoor(v,x.weights,x.degree,x.knots!,span,t);}
    for(var i=0;i<=100;i++){final t=i/100;for(var a=0;a<3;a++){expect(eval(s,s.controls.map((p)=>p[a]).toList(),t),closeTo(eval(q,q.controls.map((p)=>p[a]).toList(),t),1e-10));}expect(eval(s,s.radii,t),closeTo(eval(q,q.radii,t),1e-10));expect(eval(s,s.tilts,t),closeTo(eval(q,q.tilts,t),1e-10));}
    expect(()=>q.insertKnot(.37),throwsFormatException);
  });

}
