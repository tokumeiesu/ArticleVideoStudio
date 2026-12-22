import 'puppet_document.dart';

class PuppetMeshSplitResult747 {
  const PuppetMeshSplitResult747({
    required this.document,
    required this.newVertex,
    required this.splitFaces,
  });

  final PuppetDocument document;
  final int newVertex;
  final int splitFaces;
}

/// Splits one existing mesh edge without changing its boundary or winding.
/// Per-vertex data is interpolated only for the known Niji attributes; unknown
/// vertex-indexed metadata and ambiguous skinning are rejected conservatively.
class PuppetMeshTopology747 {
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

  static dynamic _interpolate(dynamic a, dynamic b, String key) {
    if (key.toLowerCase() == 'bone_indices') {
      if (!_sameValue(a, b)) {
        throw const FormatException('異なるBone Indexを持つ辺は分割できません');
      }
      return _copyValue(a);
    }
    if (a is num && b is num && a.isFinite && b.isFinite) {
      final value = (a.toDouble() + b.toDouble()) * 0.5;
      if (!value.isFinite || value.abs() > 1e9) {
        throw const FormatException('頂点属性の補間結果が範囲外です');
      }
      if (a is int && b is int && key.toLowerCase().contains('color')) {
        return value.round();
      }
      return value;
    }
    if (a is List && b is List && a.length == b.length) {
      return [for (var i = 0; i < a.length; i++) _interpolate(a[i], b[i], key)];
    }
    if (a is Map && b is Map && a.length == b.length && a.keys.toSet().containsAll(b.keys)) {
      return {for (final keyName in a.keys) keyName: _interpolate(a[keyName], b[keyName], key)};
    }
    throw FormatException('頂点属性 $key を安全に補間できません');
  }

  static dynamic _copyValue(dynamic value) {
    if (value is List) return [for (final item in value) _copyValue(item)];
    if (value is Map) return {for (final entry in value.entries) entry.key: _copyValue(entry.value)};
    return value;
  }

  static bool _numericTree(dynamic value) {
    if (value is num) return value.isFinite && value.abs() <= 1e9;
    if (value is List) return value.every(_numericTree);
    if (value is Map) return value.values.every(_numericTree);
    return false;
  }

  static bool _sameTuple(List<dynamic> values, int a, int b, int stride) {
    for (var i = 0; i < stride; i++) {
      if (!_sameValue(values[a * stride + i], values[b * stride + i])) return false;
    }
    return true;
  }

  static PuppetMeshSplitResult747 splitEdge(
    PuppetDocument doc,
    int partIndex,
    Set<int> selected,
  ) {
    if (partIndex <= 0 || partIndex >= doc.parts.length || selected.length != 2) {
      throw const FormatException('辺分割には2頂点の選択が必要です');
    }
    if (doc.extensions.isNotEmpty) {
      throw const FormatException('vendor extensionを持つモデルのトポロジー変更は保護されています');
    }
    final part = doc.parts[partIndex];
    final mesh = part.mesh;
    if (part.raw['type'] != 'Part' || mesh == null || part.raw['lockToRoot'] == true ||
        part.raw.keys.any((k) => k.toLowerCase().contains('weld') ||
            k.toLowerCase().contains('depth'))) {
      throw const FormatException('辺分割に対応していないPartです');
    }
    final partId = part.raw['uuid'];
    for (final parameter in doc.parameters) {
      final bindings = parameter['bindings'];
      if (bindings == null) continue;
      if (bindings is! List) throw const FormatException('パラメータBindingが不正です');
      if (bindings.any((b) => b is Map && b['node'] == partId && b['param_name'] == 'deform')) {
        throw const FormatException('変形キーに結び付いたメッシュの辺分割は保護されています');
      }
    }

    final vertices = puppetNumbers(mesh['verts']);
    final uvs = puppetNumbers(mesh['uvs']);
    final rawIndices = puppetNumbers(mesh['indices']);
    final vertexCount = vertices.length ~/ 2;
    if (vertices.length < 6 || vertices.length.isOdd || vertexCount >= maxVertices ||
        (uvs.isNotEmpty && uvs.length != vertices.length) || rawIndices.length % 3 != 0 ||
        rawIndices.any((v) => v != v.truncateToDouble()) ||
        vertices.any((v) => !v.isFinite || v.abs() > 1e9) ||
        uvs.any((v) => !v.isFinite || v.abs() > 1e6)) {
      throw const FormatException('辺分割元メッシュの頂点・UV・面が不正です');
    }
    final indices = rawIndices.map((v) => v.toInt()).toList();
    if (indices.any((i) => i < 0 || i >= vertexCount) ||
        selected.any((i) => i < 0 || i >= vertexCount)) {
      throw const FormatException('辺分割対象のIndexが範囲外です');
    }
    final endpoints = selected.toList()..sort();
    final u = endpoints[0], v = endpoints[1];
    var adjacentFaces = 0;
    for (var i = 0; i < indices.length; i += 3) {
      final tri = [indices[i], indices[i + 1], indices[i + 2]];
      if (tri.toSet().length != 3) {
        throw const FormatException('縮退した既存三角形を含むメッシュは辺分割できません');
      }
      if (tri.contains(u) && tri.contains(v)) adjacentFaces++;
    }
    if (adjacentFaces == 0) throw const FormatException('選択した2頂点はメッシュ辺ではありません');
    if (adjacentFaces > 2) throw const FormatException('非多様体辺の分割は保護されています');

    final extraVertexArrays = <String, List<dynamic>>{};
    final extraStrides = <String, int>{};
    for (final entry in mesh.entries) {
      if (_baseKeys.contains(entry.key) || entry.value is! List) continue;
      final values = List<dynamic>.of(entry.value as List);
      final lower = entry.key.toLowerCase();
      final stride = values.length % vertexCount == 0 ? values.length ~/ vertexCount : 0;
      if (_knownPerVertexKeys.contains(lower)) {
        if (stride < 1 || stride > 16) {
          throw FormatException('頂点属性 ${entry.key} の形式が不正です');
        }
        if (values.any((value) => !_numericTree(value))) {
          throw FormatException('頂点属性 ${entry.key} に不正な値があります');
        }
        extraVertexArrays[entry.key] = values;
        extraStrides[entry.key] = stride;
      } else if (stride > 0 || lower.contains('vertex') || lower.contains('weight') ||
          lower.contains('bone') || lower.contains('skin') || lower.contains('weld') ||
          lower.contains('deform')) {
        throw FormatException('未対応の頂点属性 ${entry.key} を持つため辺分割を保留しました');
      }
    }
    String? boneIndicesKey;
    String? weightsKey;
    for (final key in extraVertexArrays.keys) {
      if (key.toLowerCase() == 'bone_indices') boneIndicesKey = key;
      if (key.toLowerCase() == 'weights' || key.toLowerCase() == 'bone_weights') weightsKey = key;
    }
    if (boneIndicesKey != null && weightsKey != null) {
      final boneIndices = extraVertexArrays[boneIndicesKey]!;
      final stride = extraStrides[boneIndicesKey]!;
      if (!_sameTuple(boneIndices, u, v, stride)) {
        throw const FormatException('異なるBone Influenceを持つ辺は分割できません');
      }
    }

    final midpointX = (vertices[u * 2] + vertices[v * 2]) * 0.5;
    final midpointY = (vertices[u * 2 + 1] + vertices[v * 2 + 1]) * 0.5;
    if (!midpointX.isFinite || !midpointY.isFinite ||
        midpointX.abs() > 1e9 || midpointY.abs() > 1e9) {
      throw const FormatException('辺の中点が範囲外です');
    }
    final newVertex = vertexCount;
    final nextVertices = List<double>.of(vertices)..addAll([midpointX, midpointY]);
    final nextUvs = List<double>.of(uvs);
    if (uvs.isNotEmpty) {
      nextUvs.add((uvs[u * 2] + uvs[v * 2]) * 0.5);
      nextUvs.add((uvs[u * 2 + 1] + uvs[v * 2 + 1]) * 0.5);
    }

    final nextIndices = <int>[];
    var splitFaces = 0;
    for (var i = 0; i < indices.length; i += 3) {
      final a = indices[i], b = indices[i + 1], c = indices[i + 2];
      final tri = [a, b, c];
      if (tri.contains(u) && tri.contains(v)) {
        var split = false;
        for (var edge = 0; edge < 3; edge++) {
          final first = tri[edge], second = tri[(edge + 1) % 3], opposite = tri[(edge + 2) % 3];
          if ((first == u && second == v) || (first == v && second == u)) {
            nextIndices.addAll([first, newVertex, opposite, newVertex, second, opposite]);
            split = true;
            splitFaces++;
            break;
          }
        }
        if (!split) throw const FormatException('辺の向きを解決できません');
      } else {
        nextIndices.addAll(tri);
      }
    }
    final totalTriangles = doc.parts.fold<int>(0, (sum, p) => sum + p.indices.length ~/ 3);
    if (totalTriangles + splitFaces > maxTriangles || nextIndices.length > 60000) {
      throw const FormatException('辺分割後の三角形数が上限を超えます');
    }

    final interpolated = <String, dynamic>{};
    for (final entry in extraVertexArrays.entries) {
      final stride = extraStrides[entry.key]!;
      final values = entry.value;
      final tuple = <dynamic>[];
      for (var i = 0; i < stride; i++) {
        tuple.add(_interpolate(values[u * stride + i], values[v * stride + i], entry.key));
      }
      interpolated[entry.key] = tuple;
    }

    final next = doc.changed(partIndex, (raw) {
      final target = raw['mesh'] as Map;
      target['verts'] = nextVertices;
      if (uvs.isNotEmpty) target['uvs'] = nextUvs;
      target['indices'] = nextIndices;
      for (final entry in extraVertexArrays.entries) {
        final values = List<dynamic>.of(entry.value)..addAll(interpolated[entry.key] as List);
        target[entry.key] = values;
      }
    });
    return PuppetMeshSplitResult747(document: next, newVertex: newVertex, splitFaces: splitFaces);
  }
}
