import 'dart:ui' show Offset;
import 'puppet_document.dart';

class PuppetMeshDuplicateResult745 {
  const PuppetMeshDuplicateResult745({
    required this.document,
    required this.selectedVertices,
    required this.duplicatedFaces,
  });
  final PuppetDocument document;
  final Set<int> selectedVertices;
  final int duplicatedFaces;
}

/// Safe topology duplication for the Niji mesh editor. Selected vertices are
/// copied with their UVs; triangles are duplicated only when all three source
/// vertices are selected. Unsupported per-vertex metadata is rejected rather
/// than silently left pointing at the old topology.
class PuppetMeshTopology745 {
  static const int maxVertices = 30000;
  static const int maxTriangles = 10000;
  static const Set<String> _baseKeys = {'verts', 'uvs', 'indices', 'origin'};
  static const Set<String> _knownPerVertexKeys = {
    'normals', 'colors', 'colour', 'tangents', 'weights', 'bone_weights',
    'bone_indices', 'vertex_colors', 'vertex_colours',
  };

  static PuppetMeshDuplicateResult745 duplicate(
    PuppetDocument doc,
    int partIndex,
    Set<int> selected, {
    Offset offset = const Offset(12, -12),
  }) {
    if (partIndex <= 0 || partIndex >= doc.parts.length || selected.isEmpty) {
      throw const FormatException('複製対象のメッシュ選択が不正です');
    }
    if (doc.extensions.isNotEmpty) {
      throw const FormatException('vendor extensionを持つモデルのトポロジー変更は保護されています');
    }
    if (!offset.dx.isFinite || !offset.dy.isFinite ||
        offset.dx.abs() > 1e6 || offset.dy.abs() > 1e6) {
      throw const FormatException('複製オフセットが不正です');
    }

    final part = doc.parts[partIndex];
    final mesh = part.mesh;
    if (part.raw['type'] != 'Part' || mesh == null ||
        part.raw['lockToRoot'] == true ||
        part.raw.keys.any((k) => k.toLowerCase().contains('weld') ||
            k.toLowerCase().contains('depth'))) {
      throw const FormatException('複製に対応していないPartです');
    }
    final partId = part.raw['uuid'];
    for (final parameter in doc.parameters) {
      final bindings = parameter['bindings'];
      if (bindings == null) continue;
      if (bindings is! List) {
        throw const FormatException('パラメータBindingが不正です');
      }
      if (bindings.any((b) => b is Map && b['node'] == partId &&
          b['param_name'] == 'deform')) {
        throw const FormatException('変形キーに結び付いたメッシュの複製は保護されています');
      }
    }

    final vertices = puppetNumbers(mesh['verts']);
    final uvs = puppetNumbers(mesh['uvs']);
    final rawIndices = puppetNumbers(mesh['indices']);
    final vertexCount = vertices.length ~/ 2;
    if (rawIndices.any((v) => v != v.truncateToDouble())) {
      throw const FormatException('複製元メッシュのIndexが整数ではありません');
    }
    final indices = rawIndices.map((v) => v.toInt()).toList();
    if (vertices.length < 6 || vertices.length.isOdd ||
        (uvs.isNotEmpty && uvs.length != vertices.length) ||
        indices.length % 3 != 0 ||
        indices.any((i) => i < 0 || i >= vertexCount)) {
      throw const FormatException('複製元メッシュの頂点・UV・面が不正です');
    }
    if (selected.any((i) => i < 0 || i >= vertexCount)) {
      throw const FormatException('複製選択に範囲外の頂点があります');
    }
    if (vertexCount + selected.length > maxVertices) {
      throw const FormatException('複製後の頂点数が上限を超えます');
    }

    // Known per-vertex arrays are duplicated with their source vertex. Any
    // unknown list that could be vertex-indexed is rejected to avoid corrupting
    // future extensions or skinning metadata.
    final extraVertexArrays = <String, List<dynamic>>{};
    for (final entry in mesh.entries) {
      if (_baseKeys.contains(entry.key)) continue;
      if (entry.value is! List) continue;
      final values = List<dynamic>.of(entry.value as List);
      final lower = entry.key.toLowerCase();
      final stride = values.length % vertexCount == 0
          ? values.length ~/ vertexCount
          : 0;
      if (_knownPerVertexKeys.contains(lower)) {
        if (stride < 1 || stride > 16) {
          throw FormatException('頂点属性 ${entry.key} の形式が不正です');
        }
        extraVertexArrays[entry.key] = values;
      } else if (stride > 0 ||
          lower.contains('vertex') || lower.contains('weight') ||
          lower.contains('bone') || lower.contains('skin') ||
          lower.contains('weld') || lower.contains('deform')) {
        throw FormatException('未対応の頂点属性 ${entry.key} を持つため複製を保留しました');
      }
    }

    final ordered = selected.toList()..sort();
    final remap = <int, int>{};
    final nextVertices = List<double>.of(vertices);
    final nextUvs = List<double>.of(uvs);
    for (final oldIndex in ordered) {
      final newIndex = nextVertices.length ~/ 2;
      remap[oldIndex] = newIndex;
      final x = vertices[oldIndex * 2] + offset.dx;
      final y = vertices[oldIndex * 2 + 1] + offset.dy;
      if (!x.isFinite || !y.isFinite || x.abs() > 1e9 || y.abs() > 1e9) {
        throw const FormatException('複製後の頂点座標が範囲外です');
      }
      nextVertices..add(x)..add(y);
      if (uvs.isNotEmpty) {
        nextUvs..add(uvs[oldIndex * 2])..add(uvs[oldIndex * 2 + 1]);
      }
    }

    final nextIndices = List<int>.of(indices);
    var duplicatedFaces = 0;
    for (var i = 0; i < indices.length; i += 3) {
      final a = indices[i], b = indices[i + 1], c = indices[i + 2];
      if (remap.containsKey(a) && remap.containsKey(b) && remap.containsKey(c)) {
        nextIndices.addAll([remap[a]!, remap[b]!, remap[c]!]);
        duplicatedFaces++;
      }
    }
    final totalTriangles = doc.parts.fold<int>(0, (sum, p) => sum + p.indices.length ~/ 3);
    if (totalTriangles + duplicatedFaces > maxTriangles || nextIndices.length > 60000) {
      throw const FormatException('複製後の三角形数が上限を超えます');
    }

    final next = doc.changed(partIndex, (raw) {
      final target = raw['mesh'] as Map;
      target['verts'] = nextVertices;
      if (uvs.isNotEmpty) target['uvs'] = nextUvs;
      target['indices'] = nextIndices;
      for (final entry in extraVertexArrays.entries) {
        final stride = entry.value.length ~/ vertexCount;
        final out = List<dynamic>.of(entry.value);
        for (final oldIndex in ordered) {
          out.addAll(entry.value.skip(oldIndex * stride).take(stride));
        }
        target[entry.key] = out;
      }
    });

    final newSelection = <int>{for (final oldIndex in ordered) remap[oldIndex]!};
    return PuppetMeshDuplicateResult745(
      document: next,
      selectedVertices: Set.unmodifiable(newSelection),
      duplicatedFaces: duplicatedFaces,
    );
  }
}
