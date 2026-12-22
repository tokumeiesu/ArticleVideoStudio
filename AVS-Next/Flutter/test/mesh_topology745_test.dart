import 'package:flutter_test/flutter_test.dart';
import '../lib/puppet_document.dart';
import '../lib/puppet_mesh_topology745.dart';

PuppetDocument triangleDocument({Map<String, dynamic>? extra}) {
  var doc = PuppetDocument.empty('duplicate test').addNode(0, 'Mesh');
  doc = doc.changed(1, (raw) {
    raw['type'] = 'Part';
    raw['mesh'] = <String, dynamic>{
      'verts': <double>[0, 0, 10, 0, 0, 10],
      'uvs': <double>[0, 0, 1, 0, 0, 1],
      'indices': <int>[0, 1, 2],
      'origin': <double>[0, 0],
      ...?extra,
    };
  });
  return doc;
}

void main() {
  test('duplicates selected triangle vertices and UVs, then copies the face', () {
    final source = triangleDocument();
    final result = PuppetMeshTopology745.duplicate(source, 1, {0, 1, 2});
    final part = result.document.parts[1];
    expect(part.vertices, [0, 0, 10, 0, 0, 10, 12, -12, 22, -12, 12, -2]);
    expect(part.mesh!['uvs'], [0, 0, 1, 0, 0, 1, 0, 0, 1, 0, 0, 1]);
    expect(part.indices, [0, 1, 2, 3, 4, 5]);
    expect(result.selectedVertices, {3, 4, 5});
    expect(result.duplicatedFaces, 1);
  });

  test('partial face selection duplicates loose vertices without copying a face', () {
    final source = triangleDocument();
    final result = PuppetMeshTopology745.duplicate(source, 1, {0, 2});
    expect(result.document.parts[1].vertices.length ~/ 2, 5);
    expect(result.document.parts[1].indices, [0, 1, 2]);
    expect(result.selectedVertices, {3, 4});
    expect(result.duplicatedFaces, 0);
  });

  test('known per-vertex attributes are duplicated with their vertices', () {
    final source = triangleDocument(extra: {
      'normals': <double>[0, 0, 1, 0, 0, 1, 0, 0, 1],
    });
    final result = PuppetMeshTopology745.duplicate(source, 1, {1});
    expect(result.document.parts[1].mesh!['normals'],
        [0, 0, 1, 0, 0, 1, 0, 0, 1, 0, 0, 1]);
  });

  test('unknown per-vertex metadata is rejected rather than corrupted', () {
    final source = triangleDocument(extra: {
      'customVertexData': <double>[1, 2, 3],
    });
    expect(
      () => PuppetMeshTopology745.duplicate(source, 1, {0}),
      throwsFormatException,
    );
  });

  test('invalid selection and fractional indices are rejected', () {
    final source = triangleDocument();
    expect(() => PuppetMeshTopology745.duplicate(source, 1, {9}),
        throwsFormatException);
    final bad = triangleDocument();
    (bad.parts[1].raw['mesh'] as Map)['indices'] = [0, 1.5, 2];
    expect(() => PuppetMeshTopology745.duplicate(bad, 1, {0, 1, 2}),
        throwsFormatException);
  });
}
