import 'dart:typed_data';
import 'puppet_document.dart';
import 'puppet_affine659.dart';
import 'puppet_welding673.dart';

/// PMDC modes 8/10 retain their compact legacy blocks. PMDE mode 13 uploads
/// larger seam gathers through a variable-length read-only GPU storage buffer.
class PuppetWeldGpu694 {
  static const capacity = 6000;

  static PuppetAffineGeometry659? build(
    PuppetPart source,
    PuppetPart posed,
    List<PuppetWeldTerm694> terms,
    List<double> uv,
    List<int> indices,
    double cx,
    double cy,
    double scale,
    double opacity, {
    bool solid = false,
  }) {
    if (terms.isEmpty || terms.length > capacity || indices.isEmpty || indices.length % 3 != 0) return null;
    final src = source.worldVertices, dst = posed.worldVertices;
    if (src.length != dst.length || src.length > 12000 || (!solid && uv.length != src.length) ||
        indices.any((i) => i < 0 || i >= src.length ~/ 2)) return null;
    final scratch = Float32List(1);
    double f(double x) { scratch[0] = x; return scratch[0]; }
    (double, double) clip(double x, double y) => ((x - cx) * scale / 384, -(y - cy) * scale / 216);
    final remap = <int, int>{}, vertices = <List<double>>[], idx = <int>[];
    for (final i in indices) {
      idx.add(remap.putIfAbsent(i, () {
        final (x, y) = clip(src[2 * i], src[2 * i + 1]);
        vertices.add([f(x), f(y), solid ? 0.0 : uv[2 * i].clamp(0, 1).toDouble(),
          solid ? 0.0 : uv[2 * i + 1].clamp(0, 1).toDouble(), opacity.clamp(0, 1).toDouble()]);
        return vertices.length - 1;
      }));
    }
    if (vertices.length > 6000 || vertices.any((v) => v.any((x) => !x.isFinite) || v[0].abs() > 4 || v[1].abs() > 4)) return null;

    final encoded = <double>[];
    final byVertex = <int, List<int>>{};
    for (final (i, x, y, w) in terms) {
      if (i < 0 || i >= src.length ~/ 2 || !w.isFinite || w < 0 || w > 1) return null;
      final local = remap[i];
      if (local == null) continue;
      final (a, b) = clip(x, y);
      if (!a.isFinite || !b.isFinite || a.abs() > 4 || b.abs() > 4) return null;
      final term = encoded.length ~/ 4;
      encoded.addAll([f(a), f(b), f(w), f(local / 8192)]);
      byVertex.putIfAbsent(local, () => []).add(term);
    }
    final n = encoded.length ~/ 4;
    if (n == 0 || n > capacity) return null;

    // CPU canonical pose is retained for editing, fallback and admission.
    // Float32 operations mirror the GPU shader, including repeated anchors.
    for (final entry in remap.entries) {
      final v = vertices[entry.value], x = v[0], y = v[1];
      var ax = x, ay = y, boundX = x.abs(), boundY = y.abs();
      for (final j in byVertex[entry.value] ?? const <int>[]) {
        final k = j * 4;
        final dx = f(f(encoded[k] - x) * encoded[k + 2]);
        final dy = f(f(encoded[k + 1] - y) * encoded[k + 2]);
        ax = f(ax + dx); ay = f(ay + dy); boundX += dx.abs(); boundY += dy.abs();
      }
      final (ex, ey) = clip(dst[2 * entry.key], dst[2 * entry.key + 1]);
      if (!ex.isFinite || !ey.isFinite || boundX > 4 || boundY > 4 ||
          (ax - ex).abs() > 5e-6 || (ay - ey).abs() > 5e-6) return null;
    }

    final meta = List<double>.filled(16, 0);
    meta[0] = n.toDouble();
    if (n > 160) {
      // Sorted by compact vertex index so the vertex shader can binary-search
      // the first matching gather instead of scanning all seams per vertex.
      final sorted = List<List<double>>.generate(n, (i) => encoded.sublist(i * 4, i * 4 + 4))
        ..sort((a, b) => a[3].compareTo(b[3]));
      encoded.clear();
      for (final term in sorted) { encoded.addAll(term); }
      meta[3] = 13;
      return PuppetAffineGeometry659(vertices, idx, [1, 0, 0, 0, 1, 0],
        grid661: meta, weldTerms733: Float32List.fromList(encoded));
    }
    if (n > 36) {
      final block = Float32List(640)..setRange(0, encoded.length, encoded);
      meta[3] = 10;
      return PuppetAffineGeometry659(vertices, idx, [1, 0, 0, 0, 1, 0], grid661: meta, large695: block);
    }
    final block = Float32List(144)..setRange(0, encoded.length, encoded);
    meta[3] = 8;
    return PuppetAffineGeometry659(vertices, idx, [1, 0, 0, 0, 1, 0], grid661: meta, lattice663: block);
  }
}
