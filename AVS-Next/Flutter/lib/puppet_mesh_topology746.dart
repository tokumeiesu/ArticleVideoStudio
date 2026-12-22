import 'puppet_document.dart';

class PuppetMeshMergeResult746 {
  const PuppetMeshMergeResult746({
    required this.document,
    required this.selectedVertex,
    required this.mergedVertices,
    required this.removedFaces,
  });

  final PuppetDocument document;
  final int selectedVertex;
  final int mergedVertices;
  final int removedFaces;
}

/// Conservative Niji mesh vertex merge. Vertices are merged at their centroid
/// only when UVs and recognized per-vertex attributes agree, so this operation
/// never silently destroys a texture seam or skinning-weight distinction.
class PuppetMeshTopology746 {
  static const int maxVertices = 30000;
  static const int maxTriangles = 10000;
  static const Set<String> _baseKeys = {'verts', 'uvs', 'indices', 'origin'};
  static const Set<String> _knownPerVertexKeys = {
    'normals', 'colors', 'colour', 'tangents', 'weights', 'bone_weights',
    'bone_indices', 'vertex_colors', 'vertex_colours',
  };

  static bool _sameValue(dynamic a, dynamic b) {
    if (a is num && b is num) {
      return a.isFinite && b.isFinite && (a.toDouble() - b.toDouble()).abs() <= 1e-6;
    }
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (!_sameValue(a[i], b[i])) return false;
      }
      return true;
    }
    if (a is Map && b is Map) {
      if (a.length != b.length || !a.keys.toSet().containsAll(b.keys)) return false;
      for (final key in a.keys) {
        if (!_sameValue(a[key], b[key])) return false;
      }
      return true;
    }
    return a == b;
  }

  static bool _sameTuple(List<dynamic> values, int a, int b, int stride) {
    for (var i = 0; i < stride; i++) {
      if (!_sameValue(values[a * stride + i], values[b * stride + i])) return false;
    }
    return true;
  }

  static PuppetMeshMergeResult746 mergeAtCenter(
    PuppetDocument doc,
    int partIndex,
    Set<int> selected,
  ) {
    if (partIndex <= 0 || partIndex >= doc.parts.length || selected.length < 2) {
      throw const FormatException('結合対象のメッシュ選択が不正です');
    }
    if (doc.extensions.isNotEmpty) {
      throw const FormatException('vendor extensionを持つモデルのトポロジー変更は保護されています');
    }

    final part = doc.parts[partIndex];
    final mesh = part.mesh;
    if (part.raw['type'] != 'Part' || mesh == null ||
        part.raw['lockToRoot'] == true ||
        part.raw.keys.any((k) => k.toLowerCase().contains('weld') ||
            k.toLowerCase().contains('depth'))) {
      throw const FormatException('結合に対応していないPartです');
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
        throw const FormatException('変形キーに結び付いたメッシュの結合は保護されています');
      }
    }

    final vertices = puppetNumbers(mesh['verts']);
    final uvs = puppetNumbers(mesh['uvs']);
    final rawIndices = puppetNumbers(mesh['indices']);
    final vertexCount = vertices.length ~/ 2;
    if (vertices.length < 8 || vertices.length.isOdd || vertexCount > maxVertices ||
        (uvs.isNotEmpty && uvs.length != vertices.length) ||
        rawIndices.length % 3 != 0 ||
        rawIndices.any((v) => v != v.truncateToDouble())) {
      throw const FormatException('結合元メッシュの頂点・UV・面が不正です');
    }
    final indices = rawIndices.map((v) => v.toInt()).toList();
    if (indices.any((i) => i < 0 || i >= vertexCount) ||
        selected.any((i) => i < 0 || i >= vertexCount)) {
      throw const FormatException('結合対象のIndexが範囲外です');
    }
    if (vertexCount - selected.length + 1 < 3) {
      throw const FormatException('結合後も最低3頂点を残す必要があります');
    }
    if (vertices.any((v) => !v.isFinite || v.abs() > 1e9) ||
        uvs.any((v) => !v.isFinite || v.abs() > 1e6)) {
      throw const FormatException('結合元メッシュに不正な数値があります');
    }

    final ordered = selected.toList()..sort();
    final canonical = ordered.first;
    if (uvs.isNotEmpty) {
      for (final index in ordered.skip(1)) {
        if (!_sameTuple(uvs, canonical, index, 2)) {
          throw const FormatException('UVシームをまたぐ頂点は結合できません');
        }
      }
    }

    final extraVertexArrays = <String, List<dynamic>>{};
    final extraStrides = <String, int>{};
    for (final entry in mesh.entries) {
      if (_baseKeys.contains(entry.key) || entry.value is! List) continue;
      final values = List<dynamic>.of(entry.value as List);
      final lower = entry.key.toLowerCase();
      final stride = values.length % vertexCount == 0
          ? values.length ~/ vertexCount
          : 0;
      if (_knownPerVertexKeys.contains(lower)) {
        if (stride < 1 || stride > 16) {
          throw FormatException('頂点属性 ${entry.key} の形式が不正です');
        }
        for (final index in ordered.skip(1)) {
          if (!_sameTuple(values, canonical, index, stride)) {
            throw FormatException('頂点属性 ${entry.key} が異なるため結合できません');
          }
        }
        extraVertexArrays[entry.key] = values;
        extraStrides[entry.key] = stride;
      } else if (stride > 0 || lower.contains('vertex') ||
          lower.contains('weight') || lower.contains('bone') ||
          lower.contains('skin') || lower.contains('weld') ||
          lower.contains('deform')) {
        throw FormatException('未対応の頂点属性 ${entry.key} を持つため結合を保留しました');
      }
    }

    var x = 0.0;
    var y = 0.0;
    for (final index in ordered) {
      x += vertices[index * 2];
      y += vertices[index * 2 + 1];
    }
    x /= ordered.length;
    y /= ordered.length;
    if (!x.isFinite || !y.isFinite || x.abs() > 1e9 || y.abs() > 1e9) {
      throw const FormatException('結合後の頂点座標が範囲外です');
    }

    // Keep the lowest selected index as the merged vertex. Remove the other
    // selected vertices and compact every parallel per-vertex array identically.
    final removed = selected.where((i) => i != canonical).toSet();
    final kept = <int>[for (var i = 0; i < vertexCount; i++) if (!removed.contains(i)) i];
    final oldToNew = <int, int>{for (var i = 0; i < kept.length; i++) kept[i]: i};
    final remappedIndices = <int>[];
    var removedFaces = 0;
    for (var i = 0; i < indices.length; i += 3) {
      final old = [indices[i], indices[i + 1], indices[i + 2]];
      final mapped = old.map((v) => oldToNew[selected.contains(v) ? canonical : v]!).toList();
      if (mapped.toSet().length != 3) {
        removedFaces++;
        continue;
      }
      remappedIndices.addAll(mapped);
    }
    final totalTriangles = doc.parts.fold<int>(0, (sum, p) => sum + p.indices.length ~/ 3);
    if (totalTriangles - removedFaces > maxTriangles || remappedIndices.length > 60000) {
      throw const FormatException('結合後の三角形数が上限を超えます');
    }

    final nextVertices = <double>[];
    for (final old in kept) {
      if (old == canonical) {
        nextVertices..add(x)..add(y);
      } else {
        nextVertices..add(vertices[old * 2])..add(vertices[old * 2 + 1]);
      }
    }
    final nextUvs = <double>[];
    if (uvs.isNotEmpty) {
      for (final old in kept) {
        nextUvs..add(uvs[old * 2])..add(uvs[old * 2 + 1]);
      }
    }
    final next = doc.changed(partIndex, (raw) {
      final target = raw['mesh'] as Map;
      target['verts'] = nextVertices;
      if (uvs.isNotEmpty) target['uvs'] = nextUvs;
      target['indices'] = remappedIndices;
      for (final entry in extraVertexArrays.entries) {
        final stride = extraStrides[entry.key]!;
        final out = <dynamic>[];
        for (final old in kept) {
          out.addAll(entry.value.skip(old * stride).take(stride));
        }
        target[entry.key] = out;
      }
    });

    return PuppetMeshMergeResult746(
      document: next,
      selectedVertex: oldToNew[canonical]!,
      mergedVertices: ordered.length - 1,
      removedFaces: removedFaces,
    );
  }
}
