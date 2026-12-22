import 'package:flutter_test/flutter_test.dart';
import '../lib/blender_mesh842.dart';

void main() {
  test('Blender default primitive mesh vertex and face counts', () {
    const expected = {
      'plane': (4, 2, 1),
      'sphere': (482, 960, 512),
      'cylinder': (64, 124, 34),
      'cone': (33, 62, 33),
      'torus': (576, 1152, 576),
      'icosphere': (42, 80, 80),
    };
    for (final entry in expected.entries) {
      final (v, f) = blenderCustomMesh842(entry.key)!;
      final layout = blenderLogicalFaces895(entry.key);
      expect((v.length, f.length, layout?.length ?? f.length), entry.value,
          reason: entry.key);
      if (layout != null) {
        expect(layout.expand((g) => g), List.generate(f.length,(i)=>i),
            reason: entry.key);
      }
      final directedEdges = <(int,int), int>{};
      for (final [a,b,c] in f) {
        expect({a,b,c}.length, 3);
        for (final edge in [(a,b),(b,c),(c,a)]) {
          directedEdges.update(edge,(n)=>n+1,ifAbsent:()=>1);
        }
      }
      if (entry.key!='plane') {
        expect(directedEdges.entries.every((e) =>
          e.value==1 && directedEdges[(e.key.$2,e.key.$1)]==1), isTrue,
            reason: entry.key);
      }
      double volume=0;
      for(final [a,b,c] in f){
        final [x,y,z]=v[a]; final [u,w,q]=v[b]; final [i,j,k]=v[c];
        volume+=x*(w*k-q*j)+y*(q*i-u*k)+z*(u*j-w*i);
      }
      if(entry.key!='plane')expect(volume,greaterThan(0),reason:entry.key);
    }
    expect(blenderCustomMesh842('circle'), isNull);
    expect(blenderShapes842.containsKey('circle'), isFalse);
  });
}

