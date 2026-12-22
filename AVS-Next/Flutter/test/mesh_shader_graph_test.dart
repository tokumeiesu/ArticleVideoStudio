import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_shader_graph.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/mesh_texture.dart';
import 'package:avs_next/mesh_gltf.dart';
import 'package:avs_next/mesh_obj.dart';

void main(){
  MeshShaderGraph sample()=>MeshShaderGraph([
    ShaderNode(ShaderKind.rgb,rgb:[0,0,0]),ShaderNode(ShaderKind.rgb,rgb:[255,255,255]),ShaderNode(ShaderKind.value,value:.5),
    ShaderNode(ShaderKind.mixRgb,inputs:[0,1,2]),ShaderNode(ShaderKind.multiply,inputs:[2,2]),ShaderNode(ShaderKind.invert,inputs:[2]),
    ShaderNode(ShaderKind.add,inputs:[2,2]),ShaderNode(ShaderKind.colorRamp,inputs:[0,1,2]),
  ],[3,4,5,6,2]);
  test('linear RGB mix, scalar math, immutable graph and layout roundtrip',(){
    final graph=sample(),s=graph.evaluate();expect(s.rgb,[188,188,188]);expect(s.metallic,.25);expect(s.roughness,.5);expect(s.emission,1);expect(s.opacity,.5);
    expect(graph.connect(-1,0,7).evaluate().rgb,[188,188,188]);
    final moved=graph.replace(0,graph.nodes[0].edit(x:99,y:101));expect(graph.nodes[0].x,20);expect(MeshShaderGraph.parse(moved.toJson()).toJson(),moved.toJson());
  });
  test('reject type mismatch, cycle, missing socket, out of range and malformed metadata',(){
    final g=sample();expect(()=>g.connect(4,0,3),throwsFormatException);expect(()=>g.connect(4,0,4),throwsFormatException);expect(()=>g.connect(4,0,99),throwsFormatException);
    expect(()=>g.connect(-1,0,-1).evaluate(),throwsFormatException);expect(()=>g.remove(0).evaluate(),throwsFormatException);
    expect(()=>MeshShaderGraph.parse({...g.toJson(),'version':2}),throwsFormatException);
    expect(()=>MeshShaderGraph.parse({...g.toJson(),'nodes':List.filled(33,g.nodes.first.toJson())}),throwsFormatException);
    expect(()=>MeshShaderGraph.parse({...g.toJson(),'nodes':[...g.nodes.map((n)=>n.toJson()),ShaderNode(ShaderKind.invert,inputs:[8]).toJson()]}),throwsFormatException);
  });
  test('AVSM standard and slot persistence, baked values, manual overrides and clear',(){
    final graph=sample(),base=MeshDocument.initial().addMaterial().assignMaterial({0},1);
    final d=base.withShaderGraph(0,graph).withShaderGraph(1,graph);final loaded=MeshDocument.parse(d.toJson());
    expect(loaded.rgb,[188,188,188]);expect(loaded.renderSettings.pbr,true);expect(loaded.renderSettings.metallic,.25);expect(loaded.slots.first.opacity,.5);
    expect(loaded.graphAtSlot(0)!.toJson(),graph.toJson());expect(loaded.graphAtSlot(1)!.toJson(),graph.toJson());
    expect(loaded.translate({0},0,.1).graphAtSlot(1)!.toJson(),graph.toJson());expect(loaded.edit(rotation:[0,0,0]).graphAtSlot(0)!.toJson(),graph.toJson());
    final changed=loaded.withRender(loaded.renderSettings.edit(metallic:.9));expect(changed.graphAtSlot(0)!.toJson(),graph.toJson());expect(changed.renderSettings.metallic,.9);
    final cleared=changed.withShaderGraph(0,null).withShaderGraph(1,null);expect(cleared.graphAtSlot(0),null);expect(cleared.graphAtSlot(1),null);expect(cleared.renderSettings.metallic,.9);expect(cleared.slots.first.opacity,.5);
    expect(base.graphAtSlot(0),null);
    final opaque=base.withShaderGraph(0,MeshShaderGraph.fromSurface(base.surfaceAtSlot(0)));
    expect(()=>MeshGltf.encode(opaque),throwsFormatException);expect(()=>MeshObj.encode(opaque),throwsFormatException);
    expect(opaque.withShaderGraph(0,null).hasShaderGraph,false);expect(base.slots.first.shaderGraph,null);
  });
  MeshShaderGraph spatial(ShaderKind kind,{double value=0})=>MeshShaderGraph([
    ShaderNode(ShaderKind.rgb,rgb:[0,0,0]),ShaderNode(ShaderKind.rgb),
    ShaderNode(kind,value:value),ShaderNode(ShaderKind.mixRgb,inputs:[0,1,2]),
    ShaderNode(ShaderKind.value,value:1),ShaderNode(ShaderKind.value,value:0),
  ],[3,5,4,5,4]);
  test('UV gradient, top-down image rows, and graph version validation',(){
    final g=spatial(ShaderKind.uvV);expect(g.version,2);expect(g.spatialColor,true);
    expect(g.evaluate(uv:Offset.zero).rgb,[0,0,0]);expect(g.evaluate(uv:const Offset(1,1)).rgb,[255,255,255]);
    final t=g.bakeBaseColor(size:4);expect(t.sample(const Offset(.125,.875)),List.filled(3,MeshShaderGraph.srgb(.875)));expect(t.sample(const Offset(.125,.125)),List.filled(3,MeshShaderGraph.srgb(.125)));
    expect(MeshShaderGraph.parse(g.toJson()).toJson(),g.toJson());expect(()=>MeshShaderGraph.parse({...g.toJson(),'version':1}),throwsFormatException);
    expect(g.connect(-1,1,2).version,3);expect(()=>g.connect(-1,3,2).evaluate(),throwsFormatException);
    expect(()=>g.bakeBaseColor(size:257),throwsFormatException);
  });
  test('noise deterministic and checker orientation',(){
    final n=spatial(ShaderKind.noise,value:.3),c=spatial(ShaderKind.checker);
    expect(n.bakeBaseColor(size:8).rgbHex,n.bakeBaseColor(size:8).rgbHex);
    expect(n.evaluate(uv:const Offset(.12,.25)).rgb,isNot(n.evaluate(uv:const Offset(.7,.8)).rgb));
    expect(c.evaluate(uv:const Offset(.25,.25)).rgb,[0,0,0]);expect(c.evaluate(uv:const Offset(.75,.25)).rgb,[255,255,255]);
  });
  test('spatial bake replaces only chosen slot, white tint, auto UV, metadata and clear',(){
    final g=spatial(ShaderKind.uvU),base=MeshDocument.initial().addMaterial().assignMaterial({0},1);
    final baked=base.withShaderGraph(1,g),loaded=MeshDocument.parse(baked.toJson());
    expect(base.uv,null);expect(loaded.uv,isNotNull);expect(loaded.texture,null);expect(loaded.slots.first.rgb,[255,255,255]);
    expect(loaded.ownTexture(1)!.width,256);expect(loaded.graphAtSlot(1)!.toJson(),g.toJson());
    expect(loaded.ownTexture(1)!.rgbHex,baked.ownTexture(1)!.rgbHex);
    expect(loaded.withShaderGraph(1,null).ownTexture(1)!.rgbHex,baked.ownTexture(1)!.rgbHex);
    final standard=loaded.withShaderGraph(0,g);expect(standard.rgb,[255,255,255]);expect(standard.uv,loaded.uv);expect(standard.ownTexture(1)!.rgbHex,loaded.ownTexture(1)!.rgbHex);
  });

  test('image nodes preserve source RGB, data values and versioned metadata',(){
    final t=MeshTexture.parse({'width':2,'height':2,'rgb_hex':'ff00008080800000ff00ff00'});
    final g=MeshShaderGraph([ShaderNode(ShaderKind.imageTexture,image:t),ShaderNode(ShaderKind.imageValue,image:t),ShaderNode(ShaderKind.value,value:1),ShaderNode(ShaderKind.uvV),ShaderNode(ShaderKind.value,value:0)],[0,1,3,4,2]);
    expect(g.version,3);expect(g.imagePixels,8);expect(g.evaluate(uv:const Offset(.25,.75)).rgb,[255,0,0]);
    expect(g.evaluate(uv:const Offset(.75,.75)).metallic,closeTo(128/255,1e-12));
    expect(g.bakeBaseColor(size:2).rgbHex,t.rgbHex);
    final loaded=MeshShaderGraph.parse(g.toJson());expect(loaded.toJson(),g.toJson());
    expect(()=>MeshShaderGraph.parse({...g.toJson(),'version':2}),throwsFormatException);
    expect(()=>g.connect(-1,4,1).evaluate(),throwsFormatException);
    expect(()=>g.replace(0,ShaderNode(ShaderKind.imageTexture)).evaluate(),throwsFormatException);
    expect(()=>g.replace(2,ShaderNode(ShaderKind.value,image:t)).evaluate(),throwsFormatException);
    expect(()=>MeshShaderGraph([...g.nodes,...List.generate(3,(_)=>ShaderNode(ShaderKind.imageTexture,image:t))],g.outputs).evaluate(),throwsFormatException);
    expect(()=>g.replace(0,ShaderNode(ShaderKind.imageTexture,image:MeshTexture.parse({'width':257,'height':1,'rgb_hex':List.filled(257,'ffffff').join()}))).evaluate(),throwsFormatException);
    final invalid=g.toJson();final nodes=invalid['nodes'] as List;nodes[0]['image']=null;
    expect(()=>MeshShaderGraph.parse(invalid),throwsFormatException);
  });
  test('ORM linear packing preserves AO and unmodified channels; no double factor',(){
    final g=spatial(ShaderKind.uvV).connect(-1,1,2);
    final prior=MeshTexture.parse({'width':2,'height':2,'rgb_hex':'116644226644336644446644'});
    final t=g.bakeOrm(prior,size:2);
    expect(t.sample(const Offset(.25,.75)),[17,102,191]);expect(t.sample(const Offset(.75,.25)),[68,102,64]);
    final base=MeshDocument.initial().addMaterial().withOrmMap(prior,slot:1);
    final baked=base.withShaderGraph(1,g),loaded=MeshDocument.parse(baked.toJson());
    expect(loaded.slots.first.metallic,1);expect(loaded.slots.first.roughness,1);expect(loaded.ownOrm(1)!.sample(const Offset(.25,.75))[0],17);
    expect(loaded.ownOrm(0),null);expect(loaded.ownOrm(1)!.sample(const Offset(.25,.75))[1],102);
    expect(loaded.graphAtSlot(1)!.version,3);expect(loaded.withShaderGraph(1,null).ownOrm(1)!.rgbHex,loaded.ownOrm(1)!.rgbHex);
    final worker=MeshDocument.parse(bakeShaderGraphWorker({'document':base.toJson(),'slot':1,'graph':g.toJson()}));expect(worker.toJson(),baked.toJson());
    final both=g.connect(-1,2,2),p=both.bakeOrm(null,size:2);expect(p.sample(const Offset(.25,.75)),[255,191,191]);
  });
  test('graph source image contributes to document pixel budget and survives re-bake',(){
    final t=MeshTexture.parse({'width':1,'height':1,'rgb_hex':'4080c0'});
    final g=MeshShaderGraph([ShaderNode(ShaderKind.imageTexture,image:t),ShaderNode(ShaderKind.value,value:1),ShaderNode(ShaderKind.value,value:0)],[0,2,1,2,1]);
    final d=MeshDocument.initial().withShaderGraph(0,g);
    expect(d.texturePixels,256*256+1);expect(d.graphAtSlot(0)!.nodes.first.image!.rgbHex,t.rgbHex);
    expect(d.withShaderGraph(0,g).texture!.rgbHex,d.texture!.rgbHex);
    final big=MeshTexture.parse({'width':1024,'height':1024,'rgb_hex':List.filled(1024*1024,'ffffff').join()});
    final full=MeshDocument.initial().withTexture(big).withOrmMap(big);
    expect(()=>MeshDocument.parse({...full.toJson(),'shader_graph':g.toJson()}),throwsFormatException);
  });
  test('live v4 UV graph preserves source textures and ORM and validates mode',(){
    final graph=MeshShaderGraph([ShaderNode(ShaderKind.rgb,rgb:[0,0,0]),ShaderNode(ShaderKind.rgb),ShaderNode(ShaderKind.uvU),ShaderNode(ShaderKind.mixRgb,inputs:[0,1,2]),ShaderNode(ShaderKind.value,value:.5)], [3,2,4,4,4]);
    final live=graph.withLive(true);expect(live.version,4);expect(live.needsBake,false);expect(live.spatialOutputs,true);
    final base=MeshDocument.initial().addMaterial().assignMaterial({0},1);final d=base.withShaderGraph(0,live).withShaderGraph(1,live);
    expect(d.uv,isNotNull);expect(d.ownTexture(0),isNull);expect(d.ownOrm(1),isNull);expect(d.texturePixels,0);expect(MeshDocument.parse(d.toJson()).graphAtSlot(1)!.live,true);
    expect(()=>d.withUv(null),throwsFormatException);expect(d.withShaderGraph(0,null).graphAtSlot(1)!.live,true);expect(d.edit(primitive:'cube').hasLiveGraph,false);
    expect(live.evaluate(uv:const Offset(.25,.5)).metallic,.25);expect(live.evaluate(uv:const Offset(.75,.5)).rgb,[225,225,225]);
    expect(graph.withLive(false).needsBake,true);expect(()=>sample().withLive(true),throwsFormatException);
  });
  test('live v6 optical outputs, optional AO, persistence and legacy guards',(){
    final draft=MeshShaderGraph([ShaderNode(ShaderKind.rgb),ShaderNode(ShaderKind.value,value:.5),ShaderNode(ShaderKind.uvU),ShaderNode(ShaderKind.uvV)],[0,1,1,2,3,2]);
    expect(()=>draft.toJson(),throwsFormatException);final g=draft.withLive(true);expect(g.version,6);expect(g.spatialOpacity,true);expect(g.spatialEmission,true);expect(g.spatialOcclusion,true);
    final s=g.evaluate(uv:const Offset(.25,.75));expect(s.emission,.25);expect(s.opacity,.75);expect(s.occlusion,.25);
    expect(g.evaluate(uv:Offset.zero).opacity,0);expect(g.evaluate(uv:const Offset(1,1)).opacity,1);
    expect(()=>g.withLive(false),throwsFormatException);expect(()=>MeshShaderGraph.parse({...g.toJson(),'version':5}),throwsFormatException);
    final d=MeshDocument.initial().addMaterial().withShaderGraph(1,g);expect(d.uv,isNotNull);expect(d.slots.first.occlusion,.5);expect(d.graphAtSlot(0),isNull);expect(MeshDocument.parse(d.toJson()).graphAtSlot(1)!.toJson(),g.toJson());
    final five=MeshShaderGraph(g.nodes,[0,1,1,2,1],live:true);expect(five.version,6);expect(five.spatialOcclusion,false);expect(five.spatialOpacity,false);
  });
  test('live image v5 preserves authored inputs, existing maps and legacy versions',(){
    final t=MeshTexture.parse({'width':2,'height':2,'rgb_hex':'ff00008080800000ff00ff00'});
    final g=MeshShaderGraph([ShaderNode(ShaderKind.imageTexture,image:t),ShaderNode(ShaderKind.imageValue,image:t),ShaderNode(ShaderKind.value,value:.5)],[0,1,2,2,2]);
    final live=g.withLive(true);expect(live.version,5);expect(live.canLive,true);expect(live.needsBake,false);
    final base=MeshDocument.initial().withTexture(t).withOrmMap(t).addMaterial();final doc=base.withShaderGraph(1,live);
    expect(doc.ownTexture(0)!.rgbHex,t.rgbHex);expect(doc.ownOrm(0)!.rgbHex,t.rgbHex);expect(doc.ownTexture(1),isNull);expect(doc.ownOrm(1),isNull);
    final saved=MeshDocument.parse(doc.toJson()).graphAtSlot(1)!;expect(saved.toJson(),live.toJson());
    expect(saved.evaluate(uv:const Offset(.25,.75)).rgb,[255,0,0]);expect(saved.evaluate(uv:const Offset(.75,.75)).metallic,closeTo(128/255,1e-12));
    expect(saved.withLive(false).version,3);expect(()=>MeshShaderGraph.parse({...saved.toJson(),'version':4}),throwsFormatException);
  });

}
