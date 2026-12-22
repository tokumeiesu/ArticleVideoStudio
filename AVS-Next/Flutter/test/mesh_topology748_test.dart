import 'package:flutter_test/flutter_test.dart';
import '../lib/puppet_document.dart';
import '../lib/puppet_mesh_topology748.dart';

PuppetDocument meshDocument748({
  required List<double> vertices,
  required List<double> uvs,
  required List<int> indices,
  Map<String, dynamic>? extra,
}) {
  var doc = PuppetDocument.empty('multi-edge split test').addNode(0, 'Mesh');
  doc = doc.changed(1, (raw) {
    raw['type'] = 'Part';
    raw['mesh'] = <String, dynamic>{
      'verts': vertices,
      'uvs': uvs,
      'indices': indices,
      'origin': <double>[0, 0],
      ...?extra,
    };
  });
  return doc;
}

PuppetDocument oneTriangle748({Map<String, dynamic>? extra}) => meshDocument748(
  vertices: [0, 0, 10, 0, 0, 10],
  uvs: [0, 0, 1, 0, 0, 1],
  indices: [0, 1, 2],
  extra: extra,
);

double area748(List<double> xy, List<int> indices) {
  var area = 0.0;
  for (var i = 0; i < indices.length; i += 3) {
    final a = indices[i], b = indices[i + 1], c = indices[i + 2];
    area += ((xy[b * 2] - xy[a * 2]) * (xy[c * 2 + 1] - xy[a * 2 + 1]) -
        (xy[b * 2 + 1] - xy[a * 2 + 1]) * (xy[c * 2] - xy[a * 2])) * 0.5;
  }
  return area;
}

void main() {
  test('detects unique selected edges, not repeated face references', () {
    final doc = meshDocument748(
      vertices: [0, 0, 10, 0, 0, 10, 10, 10],
      uvs: [0, 0, 1, 0, 0, 1, 1, 1],
      indices: [0, 1, 2, 2, 1, 3],
    );
    expect(PuppetMeshTopology748.selectedEdges(doc.parts[1], {1, 2, 3}),
        {(1, 2), (1, 3), (2, 3)});
  });

  test('subdivides all three selected edges of one triangle with shared midpoints', () {
    final source = oneTriangle748();
    final result = PuppetMeshTopology748.splitSelectedEdges(source, 1, {0, 1, 2});
    final part = result.document.parts[1];
    expect(result.splitEdges, 3);
    expect(result.splitFaces, 3);
    expect(result.newVertices, {3, 4, 5});
    expect(part.vertices.length ~/ 2, 6);
    expect(part.indices.length ~/ 3, 4);
    expect(area748(part.vertices, part.indices), closeTo(50, 1e-8));
    for (var i = 0; i < part.indices.length; i += 3) {
      final tri = part.indices.sublist(i, i + 3);
      expect(tri.toSet().length, 3);
      final signed = ((part.vertices[tri[1] * 2] - part.vertices[tri[0] * 2]) *
          (part.vertices[tri[2] * 2 + 1] - part.vertices[tri[0] * 2 + 1]) -
          (part.vertices[tri[1] * 2 + 1] - part.vertices[tri[0] * 2 + 1]) *
          (part.vertices[tri[2] * 2] - part.vertices[tri[0] * 2])) * 0.5;
      expect(signed, greaterThan(0));
    }
  });

  test('explicit two-edge mask inside one triangle creates three faces', () {
    final source = oneTriangle748();
    final result = PuppetMeshTopology748.splitEdges(source, 1, {(0, 1), (1, 2)});
    final part = result.document.parts[1];
    expect(result.splitEdges, 2);
    expect(part.indices.length ~/ 3, 3);
    expect(area748(part.vertices, part.indices), closeTo(50, 1e-8));
    for (var i = 0; i < part.indices.length; i += 3) {
      final tri = part.indices.sublist(i, i + 3);
      expect(tri.toSet().length, 3);
    }
  });

  test('two selected edges across adjacent faces subdivide in one transaction', () {
    final source = meshDocument748(
      vertices: [0, 0, 10, 0, 0, 10, 10, 10],
      uvs: [0, 0, 1, 0, 0, 1, 1, 1],
      indices: [0, 1, 2, 2, 1, 3],
    );
    final result = PuppetMeshTopology748.splitSelectedEdges(source, 1, {0, 1, 3});
    final part = result.document.parts[1];
    expect(part.indices.length ~/ 3, 4);
    expect(area748(part.vertices, part.indices), closeTo(100, 1e-8));
    for (var i = 0; i < part.indices.length; i += 3) {
      final tri = part.indices.sublist(i, i + 3);
      expect(tri.toSet().length, 3);
    }
  });

  test('splits disconnected selected edges in one transaction', () {
    final source = meshDocument748(
      vertices: [0, 0, 10, 0, 0, 10, 20, 0, 30, 0, 20, 10],
      uvs: [0, 0, 1, 0, 0, 1, 2, 0, 3, 0, 2, 1],
      indices: [0, 1, 2, 3, 4, 5],
    );
    final result = PuppetMeshTopology748.splitSelectedEdges(source, 1, {0, 1, 3, 4});
    expect(result.splitEdges, 2);
    expect(result.newVertices.length, 2);
    expect(result.document.parts[1].indices.length ~/ 3, 4);
    expect(result.document.parts[1].vertices.length ~/ 2, 8);
  });

  test('shared edge midpoint is reused by both faces during multi-edge subdivision', () {
    final source = meshDocument748(
      vertices: [0, 0, 10, 0, 0, 10, 10, 10],
      uvs: [0, 0, 1, 0, 0, 1, 1, 1],
      indices: [0, 1, 2, 2, 1, 3],
    );
    final result = PuppetMeshTopology748.splitSelectedEdges(source, 1, {0, 1, 2});
    final part = result.document.parts[1];
    final sharedMidpoint = List.generate(part.vertices.length ~/ 2, (i) => i)
        .singleWhere((i) => (part.vertices[i * 2] - 5).abs() < 1e-9 &&
            (part.vertices[i * 2 + 1] - 5).abs() < 1e-9);
    expect(result.newVertices.length, 3);
    expect(part.indices.where((i) => i == sharedMidpoint).length,
        greaterThanOrEqualTo(4));
    expect(part.indices.length ~/ 3, 6);
  });

  test('interpolates known attributes and refuses unknown or incompatible skin data', () {
    final source = oneTriangle748(extra: {
      'normals': [0, 0, 1, 0, 0, 1, 0, 0, 1],
      'weights': [1.0, 0.0, 0.8, 0.2, 0.6, 0.4],
      'bone_indices': [1, 2, 1, 2, 1, 2],
    });
    final result = PuppetMeshTopology748.splitSelectedEdges(source, 1, {0, 1, 2});
    expect((result.document.parts[1].mesh!['weights'] as List).length, 12);
    expect(() => PuppetMeshTopology748.splitSelectedEdges(
      oneTriangle748(extra: {'customVertexData': [1, 2, 3]}), 1, {0, 1, 2}),
      throwsFormatException,
    );
    final differentBones = oneTriangle748(extra: {
      'weights': [1.0, 0.0, 0.8, 0.2, 0.6, 0.4],
      'bone_indices': [1, 2, 3, 2, 1, 2],
    });
    expect(() => PuppetMeshTopology748.splitSelectedEdges(differentBones, 1, {0, 1, 2}),
        throwsFormatException);
  });

  test('requires at least two actual selected edges', () {
    final source = oneTriangle748();
    expect(() => PuppetMeshTopology748.splitSelectedEdges(source, 1, {0, 1}),
        throwsFormatException);
    expect(() => PuppetMeshTopology748.splitSelectedEdges(source, 1, {0, 2, 8}),
        throwsFormatException);
  });
}
