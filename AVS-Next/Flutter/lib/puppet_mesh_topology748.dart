import 'puppet_document.dart';

class PuppetMeshMultiSplitResult748 {
  const PuppetMeshMultiSplitResult748({
    required this.document,
    required this.newVertices,
    required this.splitEdges,
    required this.splitFaces,
  });

  final PuppetDocument document;
  final Set<int> newVertices;
  final int splitEdges;
  /// Number of edge-split events across all original faces. This also equals
  /// the number of triangles added by the subdivision.
  final int splitFaces;
}

/// Simultaneous multi-edge subdivision for Niji's triangulated mesh editor.
/// A selected edge receives one shared midpoint, even when referenced by two
/// adjacent faces. Each original triangle is rebuilt once, preserving winding
/// and avoiding repeated document serialization during a multi-edge edit.
class PuppetMeshTopology748 {
  static const int maxVertices = 30000;
  static const int maxTriangles = 10000;
  static const int maxSelectedEdges = 12000;
  static const Set<String> _baseKeys = {'verts', 'uvs', 'indices', 'origin'};
  static const Set<String> _knownPerVertexKeys = {
    'normals', 'colors', 'colour', 'tangents', 'weights', 'bone_weights',
    'bone_indices', 'vertex_colors', 'vertex_colours',
  };

  static (int, int) _edge(int a, int b) => a < b ? (a, b) : (b, a);

  static Set<(int, int)> selectedEdges(PuppetPart part, Set<int> selected) {
    final indices = part.indices;
    final edges = <(int, int)>{};
    for (var i = 0; i + 2 < indices.length; i += 3) {
      final a = indices[i], b = indices[i + 1], c = indices[i + 2];
      if (a == b || b == c || c == a) continue;
      for (final edge in [(a, b), (b, c), (c, a)]) {
        if (selected.contains(edge.$1) && selected.contains(edge.$2)) {
          edges.add(_edge(edge.$1, edge.$2));
        }
      }
    }
    return edges;
  }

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
      if (a is int && b is int && key.toLowerCase().contains('color')) return value.round();
      return value;
    }
    if (a is List && b is List && a.length == b.length) {
      return [for (var i = 0; i < a.length; i++) _interpolate(a[i], b[i], key)];
    }
    if (a is Map && b is Map && a.length == b.length && a.keys.toSet().containsAll(b.keys)) {
      return {for (final name in a.keys) name: _interpolate(a[name], b[name], key)};
    }
    throw FormatException('頂点属性 $key を安全に補間できません');
  }

  static PuppetMeshMultiSplitResult748 splitSelectedEdges(
    PuppetDocument doc,
    int partIndex,
    Set<int> selected,
  ) {
    if (partIndex <= 0 || partIndex >= doc.parts.length || selected.length < 3) {
      throw const FormatException('複数辺分割には3頂点以上の選択が必要です');
    }
    final part = doc.parts[partIndex];
    final vertexCount = part.vertices.length ~/ 2;
    if (selected.any((i) => i < 0 || i >= vertexCount)) {
      throw const FormatException('選択頂点が範囲外です');
    }
    final edges = selectedEdges(part, selected);
    if (edges.length < 2) {
      throw const FormatException('選択範囲に分割可能な辺が2本以上ありません');
    }
    return splitEdges(doc, partIndex, edges);
  }

  /// Explicit edge-set entry point used by future Edge Loop/Ring selection
  /// tools and by tests that need to address a precise pair of edges.
  static PuppetMeshMultiSplitResult748 splitEdges(
    PuppetDocument doc,
    int partIndex,
    Set<(int, int)> requestedEdges,
  ) {
    if (partIndex <= 0 || partIndex >= doc.parts.length || requestedEdges.length < 2) {
      throw const FormatException('一括分割には2本以上の辺が必要です');
    }
    if (doc.extensions.isNotEmpty) {
      throw const FormatException('vendor extensionを持つモデルのトポロジー変更は保護されています');
    }
    final part = doc.parts[partIndex];
    final mesh = part.mesh;
    if (part.raw['type'] != 'Part' || mesh == null || part.raw['lockToRoot'] == true ||
        part.raw.keys.any((k) => k.toLowerCase().contains('weld') ||
            k.toLowerCase().contains('depth'))) {
      throw const FormatException('複数辺分割に対応していないPartです');
    }
    final partId = part.raw['uuid'];
    for (final parameter in doc.parameters) {
      final bindings = parameter['bindings'];
      if (bindings == null) continue;
      if (bindings is! List) throw const FormatException('パラメータBindingが不正です');
      if (bindings.any((b) => b is Map && b['node'] == partId && b['param_name'] == 'deform')) {
        throw const FormatException('変形キーに結び付いたメッシュの分割は保護されています');
      }
    }

    final vertices = puppetNumbers(mesh['verts']);
    final uvs = puppetNumbers(mesh['uvs']);
    final rawIndices = puppetNumbers(mesh['indices']);
    final vertexCount = vertices.length ~/ 2;
    if (vertices.length < 6 || vertices.length.isOdd || vertexCount > maxVertices ||
        (uvs.isNotEmpty && uvs.length != vertices.length) || rawIndices.length % 3 != 0 ||
        rawIndices.any((v) => v != v.truncateToDouble()) ||
        vertices.any((v) => !v.isFinite || v.abs() > 1e9) ||
        uvs.any((v) => !v.isFinite || v.abs() > 1e6)) {
      throw const FormatException('分割元メッシュの頂点・UV・面が不正です');
    }
    final indices = rawIndices.map((v) => v.toInt()).toList();
    if (indices.any((i) => i < 0 || i >= vertexCount)) {
      throw const FormatException('分割対象のIndexが範囲外です');
    }

    final edges = requestedEdges.map((e) => _edge(e.$1, e.$2)).toSet().toList()
      ..sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
    if (edges.length < 2) throw const FormatException('一括分割には異なる2本以上の辺が必要です');
    if (edges.any((e) => e.$1 < 0 || e.$2 >= vertexCount || e.$1 == e.$2)) {
      throw const FormatException('分割対象の辺Indexが範囲外です');
    }
    if (edges.length > maxSelectedEdges || vertexCount + edges.length > maxVertices) {
      throw const FormatException('分割後の頂点数が上限を超えます');
    }
    final edgeSet = edges.toSet();
    final edgeUse = <(int, int), int>{};
    var addedTriangles = 0;
    for (var i = 0; i < indices.length; i += 3) {
      final a = indices[i], b = indices[i + 1], c = indices[i + 2];
      if ({a, b, c}.length != 3) {
        throw const FormatException('縮退した既存三角形を含むメッシュは分割できません');
      }
      var count = 0;
      for (final edge in [_edge(a, b), _edge(b, c), _edge(c, a)]) {
        final uses = (edgeUse[edge] ?? 0) + 1;
        edgeUse[edge] = uses;
        if (edgeSet.contains(edge)) count++;
      }
      addedTriangles += count;
    }
    for (final edge in edges) {
      final uses = edgeUse[edge] ?? 0;
      if (uses == 0) throw const FormatException('指定された辺はメッシュに存在しません');
      if (uses > 2) {
        throw const FormatException('非多様体辺の一括分割は保護されています');
      }
    }
    if (indices.length ~/ 3 + addedTriangles > maxTriangles ||
        indices.length + addedTriangles * 3 > 60000) {
      throw const FormatException('分割後の三角形数が上限を超えます');
    }

    final extraVertexArrays = <String, List<dynamic>>{};
    final extraStrides = <String, int>{};
    for (final entry in mesh.entries) {
      if (_baseKeys.contains(entry.key) || entry.value is! List) continue;
      final values = List<dynamic>.of(entry.value as List);
      final lower = entry.key.toLowerCase();
      final stride = values.length % vertexCount == 0 ? values.length ~/ vertexCount : 0;
      if (_knownPerVertexKeys.contains(lower)) {
        if (stride < 1 || stride > 16 || values.any((value) => !_numericTree(value))) {
          throw FormatException('頂点属性 ${entry.key} の形式が不正です');
        }
        extraVertexArrays[entry.key] = values;
        extraStrides[entry.key] = stride;
      } else if (stride > 0 || lower.contains('vertex') || lower.contains('weight') ||
          lower.contains('bone') || lower.contains('skin') || lower.contains('weld') ||
          lower.contains('deform')) {
        throw FormatException('未対応の頂点属性 ${entry.key} を持つため一括分割を保留しました');
      }
    }

    final nextVertices = List<double>.of(vertices);
    final nextUvs = List<double>.of(uvs);
    final nextAttributes = <String, List<dynamic>>{
      for (final entry in extraVertexArrays.entries) entry.key: List<dynamic>.of(entry.value),
    };
    final midpointByEdge = <(int, int), int>{};
    for (final edge in edges) {
      final a = edge.$1, b = edge.$2;
      final x = (vertices[a * 2] + vertices[b * 2]) * 0.5;
      final y = (vertices[a * 2 + 1] + vertices[b * 2 + 1]) * 0.5;
      if (!x.isFinite || !y.isFinite || x.abs() > 1e9 || y.abs() > 1e9) {
        throw const FormatException('辺の中点が範囲外です');
      }
      final index = nextVertices.length ~/ 2;
      midpointByEdge[edge] = index;
      nextVertices..add(x)..add(y);
      if (uvs.isNotEmpty) {
        nextUvs
          ..add((uvs[a * 2] + uvs[b * 2]) * 0.5)
          ..add((uvs[a * 2 + 1] + uvs[b * 2 + 1]) * 0.5);
      }
      for (final entry in extraVertexArrays.entries) {
        final stride = extraStrides[entry.key]!;
        final values = entry.value;
        final out = nextAttributes[entry.key]!;
        for (var i = 0; i < stride; i++) {
          out.add(_interpolate(values[a * stride + i], values[b * stride + i], entry.key));
        }
      }
    }

    final nextIndices = <int>[];
    for (var i = 0; i < indices.length; i += 3) {
      final a = indices[i], b = indices[i + 1], c = indices[i + 2];
      final ab = midpointByEdge[_edge(a, b)];
      final bc = midpointByEdge[_edge(b, c)];
      final ca = midpointByEdge[_edge(c, a)];
      final count = (ab == null ? 0 : 1) + (bc == null ? 0 : 1) + (ca == null ? 0 : 1);
      if (count == 0) {
        nextIndices.addAll([a, b, c]);
      } else if (count == 1) {
        if (ab != null) {
          nextIndices.addAll([a, ab, c, ab, b, c]);
        } else if (bc != null) {
          nextIndices.addAll([b, bc, a, bc, c, a]);
        } else {
          nextIndices.addAll([c, ca!, b, ca, a, b]);
        }
      } else if (count == 2) {
        if (ab != null && bc != null) {
          nextIndices.addAll([a, ab, c, ab, b, bc, ab, bc, c]);
        } else if (bc != null && ca != null) {
          nextIndices.addAll([b, bc, a, bc, c, ca, bc, ca, a]);
        } else {
          nextIndices.addAll([c, ca!, b, ca, a, ab!, ca, ab, b]);
        }
      } else {
        nextIndices.addAll([a, ab!, ca!, ab, b, bc!, ca, bc, c, ab, bc, ca]);
      }
    }

    final next = doc.changed(partIndex, (raw) {
      final target = raw['mesh'] as Map;
      target['verts'] = nextVertices;
      if (uvs.isNotEmpty) target['uvs'] = nextUvs;
      target['indices'] = nextIndices;
      for (final entry in nextAttributes.entries) {
        target[entry.key] = entry.value;
      }
    });
    return PuppetMeshMultiSplitResult748(
      document: next,
      newVertices: Set<int>.unmodifiable(midpointByEdge.values),
      splitEdges: edges.length,
      splitFaces: addedTriangles,
    );
  }
}
