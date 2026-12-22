import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/mesh_uv.dart';

void main(){
  test('cube seams persist and harmonic charts merge on removal',(){
    final d=MeshDocument.initial(),v=d.vertices;
    final ids={for(var i=0;i<d.edges.length;i++)if(MeshUv.dot(MeshUv.sub(v[d.edges[i][0]],v[d.edges[i][1]]),MeshUv.sub(v[d.edges[i][0]],v[d.edges[i][1]]))==4)i};
    final marked=d.markUvSeams(ids,true);expect(marked.uvSeams.length,12);expect(marked.uv,isNull);
    final uv=marked.defaultUv();expect(MeshUv.islands(d.faces,uv,seams:marked.uvSeams).length,6);
    final saved=MeshDocument.parse(marked.withUv(uv).toJson());expect(saved.uvSeams,marked.uvSeams);expect(saved.uv,uv);
    expect(saved.edit(rotation:[0,0,0]).uvSeams,saved.uvSeams);expect(saved.withRender(const MeshRenderSettings()).uvSeams,saved.uvSeams);
    expect(saved.translate({0},0,.1).uvSeams,saved.uvSeams);
    expect(()=>saved.subdivideFaces({0}),throwsFormatException);
    expect(()=>saved.withModifiers([const MeshModifier('subdivide')]),throwsFormatException);
    final merged=saved.withUvSeams({...saved.uvSeams}..remove((0,1)));
    expect(MeshUv.islands(merged.faces,merged.defaultUv(),seams:merged.uvSeams).length,5);
    expect(()=>MeshUv.unwrapSeams(d.vertices,d.faces,{}),throwsFormatException);
    expect(saved.withUvSeams({}).toJson().containsKey('uv_seams'),isFalse);
    expect(saved.edit(primitive:'sphere').uvSeams,isEmpty);
  });
  test('harmonic interior and coincident UVs do not join across marked edge',(){
    final v=<List<double>>[[-1,-1,0],[1,-1,0],[1,1,0],[-1,1,0],[0,0,.3]],f=[[0,1,4],[1,2,4],[2,3,4],[3,0,4]];
    final uv=MeshUv.unwrapSeams(v,f,{});expect((uv[2]-const Offset(.5,.5)).distance,lessThan(1e-7));
    final fs=[[0,1,2],[0,2,3]],coords=[Offset.zero,const Offset(1,0),const Offset(1,1),Offset.zero,const Offset(1,1),const Offset(0,1)];
    expect(MeshUv.islands(fs,coords).length,1);expect(MeshUv.islands(fs,coords,seams:{(0,2)}).length,2);
    expect(MeshUv.welded(fs,coords,0,seams:{(0,2)}),[0]);
    expect(MeshUv.pack(fs,coords,seams:{(0,2)})[0],isNot(MeshUv.pack(fs,coords,seams:{(0,2)})[3]));
  });
  test('invalid seam metadata rejected',(){final d=MeshDocument.initial();for(final bad in [null,[],[[1,0]],[[0,7]],[[0,1],[0,1]],[[0,0]]]){expect(()=>MeshDocument.parse({...d.toJson(),'uv_seams':bad}),throwsFormatException);}});
}
