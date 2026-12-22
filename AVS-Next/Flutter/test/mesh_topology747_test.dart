import 'package:flutter_test/flutter_test.dart';
import '../lib/puppet_document.dart';
import '../lib/puppet_mesh_topology747.dart';

PuppetDocument splitDocument({Map<String, dynamic>? extra}) {
  var doc = PuppetDocument.empty('edge split test').addNode(0, 'Mesh');
  doc = doc.changed(1, (raw) {
    raw['type'] = 'Part';
    raw['mesh'] = <String, dynamic>{
      'verts': <double>[0, 0, 10, 0, 0, 10, 10, 10],
      'uvs': <double>[0, 0, 1, 0, 0, 1, 1, 1],
      'indices': <int>[0, 1, 2, 2, 1, 3],
      'origin': <double>[0, 0],
      ...?extra,
    };
  });
  return doc;
}

void main() {
  test('splits one boundary edge at its midpoint and preserves winding', () {
    final result = PuppetMeshTopology747.splitEdge(splitDocument(), 1, {0, 1});
    final part = result.document.parts[1];
    expect(part.vertices, [0, 0, 10, 0, 0, 10, 10, 10, 5, 0]);
    expect(part.mesh!['uvs'], [0, 0, 1, 0, 0, 1, 1, 1, 0.5, 0]);
    expect(part.indices, [0, 4, 2, 4, 1, 2, 2, 1, 3]);
    expect(result.newVertex, 4);
    expect(result.splitFaces, 1);
  });

  test('splits both faces of a manifold interior edge', () {
    final result = PuppetMeshTopology747.splitEdge(splitDocument(), 1, {1, 2});
    expect(result.document.parts[1].indices,
        [1, 4, 0, 4, 2, 0, 2, 4, 3, 4, 1, 3]);
    expect(result.splitFaces, 2);
  });

  test('interpolates known vertex arrays and preserves matching bone indices', () {
    final source = splitDocument(extra: {
      'normals': <double>[0, 0, 1, 0, 0, 1, 0, 0, 1, 0, 0, 1],
      'colors': <int>[0, 0, 0, 255, 0, 0, 0, 255, 0, 0, 0, 255],
      'weights': <double>[1, 0, 0.8, 0.2, 0.6, 0.4, 1, 0],
      'bone_indices': <int>[1, 2, 1, 2, 1, 2, 1, 2],
    });
    final result = PuppetMeshTopology747.splitEdge(source, 1, {1, 2});
    final mesh = result.document.parts[1].mesh!;
    expect((mesh['normals'] as List).length, 15);
    expect((mesh['colors'] as List).last, 0);
    expect((mesh['weights'] as List)[8], closeTo(0.7, 1e-9));
    expect((mesh['weights'] as List)[9], closeTo(0.3, 1e-9));
    expect((mesh['bone_indices'] as List).sublist(8, 10), [1, 2]);
  });

  test('rejects different bone influence layouts', () {
    final source = splitDocument(extra: {
      'weights': <double>[1, 0, 0.8, 0.2, 0.6, 0.4, 1, 0],
      'bone_indices': <int>[1, 2, 1, 2, 3, 2, 1, 2],
    });
    expect(() => PuppetMeshTopology747.splitEdge(source, 1, {1, 2}),
        throwsFormatException);
  });

  test('rejects non-edge selections, non-manifold edges and unknown vertex arrays', () {
    expect(() => PuppetMeshTopology747.splitEdge(splitDocument(), 1, {0, 3}),
        throwsFormatException);
    final nonManifold = splitDocument().changed(1, (raw) {
      (raw['mesh'] as Map)['verts'] = [0, 0, 10, 0, 0, 10, 10, 10, 5, -10];
      (raw['mesh'] as Map)['uvs'] = [0, 0, 1, 0, 0, 1, 1, 1, 0.5, -1];
      (raw['mesh'] as Map)['indices'] = [0, 1, 2, 1, 0, 3, 0, 1, 4];
    });
    expect(() => PuppetMeshTopology747.splitEdge(nonManifold, 1, {0, 1}),
        throwsFormatException);
    final unknown = splitDocument(extra: {'customVertexData': [1, 2, 3, 4]});
    expect(() => PuppetMeshTopology747.splitEdge(unknown, 1, {0, 1}),
        throwsFormatException);
  });
}
