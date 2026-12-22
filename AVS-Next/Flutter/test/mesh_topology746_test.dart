import 'package:flutter_test/flutter_test.dart';
import '../lib/puppet_document.dart';
import '../lib/puppet_mesh_topology746.dart';

PuppetDocument squareDocument({Map<String, dynamic>? extra}) {
  var doc = PuppetDocument.empty('merge test').addNode(0, 'Mesh');
  doc = doc.changed(1, (raw) {
    raw['type'] = 'Part';
    raw['mesh'] = <String, dynamic>{
      'verts': <double>[0, 0, 10, 0, 0, 10, 10, 10],
      'uvs': <double>[0, 0, 0, 0, 0, 1, 1, 1],
      'indices': <int>[0, 1, 2, 2, 1, 3],
      'origin': <double>[0, 0],
      ...?extra,
    };
  });
  return doc;
}

void main() {
  test('merges selected vertices at centroid and removes collapsed faces', () {
    final result = PuppetMeshTopology746.mergeAtCenter(squareDocument(), 1, {0, 1});
    final part = result.document.parts[1];
    expect(part.vertices, [5, 0, 0, 10, 10, 10]);
    expect(part.indices, [1, 0, 2]);
    expect(result.selectedVertex, 0);
    expect(result.mergedVertices, 1);
    expect(result.removedFaces, 1);
  });

  test('compacts known per-vertex arrays in lockstep', () {
    final source = squareDocument(extra: {
      'normals': <double>[0, 0, 1, 0, 0, 1, 0, 0, 1, 0, 0, 1],
      'colors': <int>[1, 2, 3, 1, 2, 3, 4, 5, 6, 7, 8, 9],
    });
    final result = PuppetMeshTopology746.mergeAtCenter(source, 1, {0, 1});
    final mesh = result.document.parts[1].mesh!;
    expect(mesh['normals'], [0, 0, 1, 0, 0, 1, 0, 0, 1]);
    expect(mesh['colors'], [1, 2, 3, 4, 5, 6, 7, 8, 9]);
  });

  test('compares nested per-vertex attributes structurally', () {
    final source = squareDocument(extra: {
      'bone_weights': <dynamic>[
        <double>[0.75, 0.25], <double>[0.75, 0.25],
        <double>[1, 0], <double>[0.5, 0.5],
      ],
    });
    final result = PuppetMeshTopology746.mergeAtCenter(source, 1, {0, 1});
    expect(result.document.parts[1].mesh!['bone_weights'], [
      [0.75, 0.25], [1, 0], [0.5, 0.5],
    ]);
  });

  test('rejects UV seams rather than corrupting texture coordinates', () {
    var source = squareDocument();
    source = source.changed(1, (raw) {
      (raw['mesh'] as Map)['uvs'] = [0, 0, 1, 0, 0, 1, 1, 1];
    });
    expect(() => PuppetMeshTopology746.mergeAtCenter(source, 1, {0, 1}),
        throwsFormatException);
  });

  test('rejects differing skinning attributes', () {
    final source = squareDocument(extra: {
      'weights': <double>[1, 0, 0, 1, 0, 0, 1, 0],
    });
    expect(() => PuppetMeshTopology746.mergeAtCenter(source, 1, {0, 1}),
        throwsFormatException);
  });

  test('keeps the minimum valid three-vertex mesh', () {
    expect(() => PuppetMeshTopology746.mergeAtCenter(squareDocument(), 1, {0, 1, 2}),
        throwsFormatException);
  });

  test('rejects unknown vertex-indexed metadata and invalid selection', () {
    final source = squareDocument(extra: {
      'customVertexData': <double>[1, 2, 3, 4],
    });
    expect(() => PuppetMeshTopology746.mergeAtCenter(source, 1, {0, 1}),
        throwsFormatException);
    expect(() => PuppetMeshTopology746.mergeAtCenter(squareDocument(), 1, {0}),
        throwsFormatException);
  });
}
