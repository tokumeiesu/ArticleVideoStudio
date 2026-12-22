import 'core.dart' show Json;
import 'puppet_bone625.dart';
import 'puppet_document.dart';
import 'puppet_key_sample685.dart';
import 'puppet_keys609.dart';
import 'puppet_skin628.dart';
import 'puppet_sparse684.dart';

/// Live DepthBone parameter evaluation for the existing Grid/Path pose path.
///
/// The generated deform-key grid is treated as a compatibility certificate:
/// runtime skinning is enabled only while every authored grid point still
/// matches the canonical CPU skin result. A manually edited, sparse, shared,
/// or unsupported key grid remains on the established baked-key path.
///
/// The canonical influence result remains CPU/double precision for admission.
/// Eligible direct Grid and Path targets additionally emit compact source
/// packets for the same-device PMDF compute path; unsupported targets retain CPU offsets.
class PuppetBoneRuntime736 {
  static const channels = <String>[
    'transform.r.x', 'transform.r.y', 'transform.r.z',
    'transform.t.x', 'transform.t.y', 'transform.t.z',
  ];
  static final _verified = Expando<Map<int, Set<int>>>('Niji DepthBone runtime coverage 736');

  static List<double> _axisPoints(Json parameter, int axis) {
    final raw = parameter['axis_points'];
    final selected = raw is List && raw.length > axis ? raw[axis] : null;
    final points = selected is List
        ? selected.whereType<num>().map((v) => v.toDouble()).toList()
        : <double>[0.0, 1.0];
    if (points.isEmpty || points.length > 256 ||
        points.any((v) => !v.isFinite || v < 0.0 || v > 1.0)) {
      throw const FormatException('DepthBone parameter axis');
    }
    for (var i = 1; i < points.length; i++) {
      if (points[i] <= points[i - 1]) {
        throw const FormatException('DepthBone parameter axis order');
      }
    }
    return points;
  }

  static (int, int, double) _interval(List<double> points, double value) {
    if (!value.isFinite) throw const FormatException('DepthBone parameter value');
    if (value <= points.first) return (0, 0, 0.0);
    if (value >= points.last) {
      final last = points.length - 1;
      return (last, last, 0.0);
    }
    for (var i = 1; i < points.length; i++) {
      if (value == points[i]) return (i, i, 0.0);
      if (value < points[i]) {
        return (i - 1, i, (value - points[i - 1]) / (points[i] - points[i - 1]));
      }
    }
    throw StateError('DepthBone parameter interval');
  }

  static Map<int, Map<int, Json>> _readDrivers(
    PuppetDocument doc,
    int parameterIndex,
    Set<int> boneIds,
    List<double> xs,
    List<double> ys,
  ) {
    final raw = doc.parameters[parameterIndex]['bindings'];
    if (raw is! List) throw const FormatException('No DepthBone parameter drivers');
    final key = PuppetKey609(parameterIndex, 0, 0);
    final (nx, ny) = key.dimensions(doc);
    final drivers = <int, Map<int, Json>>{};
    for (final value in raw) {
      if (value is! Map) throw const FormatException('Invalid parameter binding');
      if (!boneIds.contains(value['node'])) continue;
      final channel = channels.indexOf(value['param_name'] is String ? value['param_name'] as String : '');
      if (channel < 0) throw const FormatException('Unsupported DepthBone driver');
      final perBone = drivers.putIfAbsent(value['node'] as int, () => <int, Json>{});
      if (perBone.containsKey(channel)) throw const FormatException('Duplicate DepthBone driver');
      final mode = value['interpolate_mode'];
      if (mode != null && !const {'Linear', 'linear', 'Nearest', 'nearest'}.contains(mode)) {
        throw const FormatException('Unsupported DepthBone driver interpolation');
      }
      if (value is! Json) throw const FormatException('Invalid DepthBone driver map');
      key.validateGrid(doc, value);
      final authored = List.generate(nx, (x) => List<double?>.generate(ny, (y) {
        if (value['isSet'][x][y] != true) return null;
        final number = value['values'][x][y];
        if (number is! num || !number.isFinite || number.abs() > 1e9) {
          throw const FormatException('Sparse or invalid DepthBone driver');
        }
        return number.toDouble();
      }));
      final resolved = PuppetSparse684.resolve(xs, ys, authored);
      perBone[channel] = {...value, 'values': resolved};
    }
    if (drivers.isEmpty) throw const FormatException('No authored DepthBone drivers');
    return drivers;
  }

  static Map<int, SkinPose628> _posesAtGrid(
    Map<int, Map<int, Json>> drivers,
    int x,
    int y,
  ) {
    final poses = <int, SkinPose628>{};
    for (final entry in drivers.entries) {
      double value(int channel) {
        final binding = entry.value[channel];
        if (binding == null) return 0.0;
        return (binding['values'][x][y] as num).toDouble();
      }
      poses[entry.key] = SkinPose628(
        rotation: SkinVec628(value(0), value(1), value(2)),
        translation: SkinVec628(value(3), value(4), value(5)),
      );
    }
    return poses;
  }

  static Map<int, SkinPose628> _posesAtValue(
    Json parameter,
    Map<int, Map<int, Json>> drivers,
    (double, double) value,
  ) {
    final xs = _axisPoints(parameter, 0);
    final ys = parameter['is_vec2'] == true ? _axisPoints(parameter, 1) : <double>[0.0];
    final xi = _interval(xs, value.$1);
    final yi = parameter['is_vec2'] == true ? _interval(ys, value.$2) : (0, 0, 0.0);
    final poses = <int, SkinPose628>{};
    for (final entry in drivers.entries) {
      double sample(int channel) {
        final binding = entry.value[channel];
        if (binding == null) return 0.0;
        final sampler = PuppetKeySample685.read(xs, ys, binding, 1, (raw) {
          if (raw is! num || !raw.isFinite) throw const FormatException('DepthBone scalar driver');
          return [raw.toDouble()];
        });
        return sampler.sample(xi, yi).single;
      }
      poses[entry.key] = SkinPose628(
        rotation: SkinVec628(sample(0), sample(1), sample(2)),
        translation: SkinVec628(sample(3), sample(4), sample(5)),
      );
    }
    return poses;
  }

  /// Returns target indices whose entire baked grid is still the exact
  /// canonical DepthBone output. Cached by immutable source-document identity.
  static Set<int> _verifiedTargets(PuppetDocument doc, int parameterIndex) {
    if (parameterIndex < 0 || parameterIndex >= doc.parameters.length) return const {};
    final cache = _verified[doc] ?? <int, Set<int>>{};
    _verified[doc] = cache;
    final existing = cache[parameterIndex];
    if (existing != null) return existing;
    final result = <int>{};
    try {
      if (!PuppetBone625.unique(doc) || !PuppetBone625.editable(doc)) {
        cache[parameterIndex] = const {};
        return const {};
      }
      final parameter = doc.parameters[parameterIndex];
      final xs = _axisPoints(parameter, 0);
      final ys = parameter['is_vec2'] == true ? _axisPoints(parameter, 1) : <double>[0.0];
      final key = PuppetKey609(parameterIndex, 0, 0);
      final (nx, ny) = key.dimensions(doc);
      if (nx * ny > 256) throw const FormatException('DepthBone runtime grid capacity');

      for (final rig in doc.parts.where((p) => p.raw['type'] == 'DepthRigRoot')) {
        try {
          final bones = PuppetBone625.bones(doc, rig.index);
          final ids = bones.map((b) => b.raw['uuid'] as int).toSet();
          if (ids.isEmpty || ids.length > 128) continue;
          final drivers = _readDrivers(doc, parameterIndex, ids, xs, ys);
          final links = PuppetBone625.bindings(rig);
          if (links.isEmpty || links.length > 64) continue;
          final targets = <int>[];
          var coordinates = 0;
          for (final link in links) {
            final target = doc.parts.indexWhere((p) => p.raw['uuid'] == link['target']);
            if (target < 0) throw const FormatException('Missing DepthBone target');
            final node = doc.parts[target];
            final kind = node.raw['type'] == 'GridDeformer' ? 'grid' : node.raw['type'] == 'PathDeformer' ? 'path' : '';
            if (kind.isEmpty || link['targetKind'] != kind) throw const FormatException('DepthBone target kind');
            for (final other in doc.parts.where((p) => p.index != rig.index && p.raw['type'] == 'DepthRigRoot')) {
              if (PuppetBone625.bindings(other).any((b) => b['target'] == link['target'])) {
                throw const FormatException('Shared DepthBone target');
              }
            }
            final binding = key.binding(doc, target);
            if (binding == null) throw const FormatException('Missing baked DepthBone key');
            if (binding['interpolate_mode'] != null &&
                !const {'Linear', 'linear', 'Nearest', 'nearest'}.contains(binding['interpolate_mode'])) {
              throw const FormatException('Unsupported baked DepthBone interpolation');
            }
            key.validateGrid(doc, binding);
            for (var x = 0; x < nx; x++) {
              for (var y = 0; y < ny; y++) {
                if (binding['isSet'][x][y] != true) throw const FormatException('Sparse baked DepthBone keys');
              }
            }
            coordinates += PuppetKey609.coordinateCount(node);
            if (coordinates * nx * ny > 1000000) throw const FormatException('DepthBone runtime capacity');
            targets.add(target);
          }

          // Only switch to live evaluation if every authored key is still
          // exactly the result of the current rest rig and source settings.
          for (var x = 0; x < nx; x++) {
            for (var y = 0; y < ny; y++) {
              final poses = _posesAtGrid(drivers, x, y);
              for (final target in targets) {
                final expected = PuppetSkin628.offsets(doc, rig.index, target, poses);
                final actual = PuppetKey609(parameterIndex, x, y).offsets(doc, target);
                if (actual.length != expected.length) throw const FormatException('DepthBone baked key size');
                for (var i = 0; i < actual.length; i++) {
                  if (!actual[i].isFinite || (actual[i] - expected[i]).abs() > 1e-5 + expected[i].abs() * 1e-6) {
                    throw const FormatException('DepthBone baked key was manually edited');
                  }
                }
              }
            }
          }
          result.addAll(targets);
        } catch (_) {
          // Preserve the existing baked-key path for this rig on any mismatch.
        }
      }
    } catch (_) {
      // Malformed/unsupported documents remain on the established pose path.
    }
    final frozen = Set<int>.unmodifiable(result);
    cache[parameterIndex] = frozen;
    return frozen;
  }

  /// Computes live target-local offsets for one parameter sample. A rig is
  /// committed all-or-none so unsupported linked targets cannot partially move.
  static Map<int, List<double>> evaluate(
    PuppetDocument doc,
    int parameterIndex,
    (double, double) value,
    {Map<int, PuppetSkinGpuPacket737>? gpuPackets737}
  ) {
    final eligible = _verifiedTargets(doc, parameterIndex);
    if (eligible.isEmpty || parameterIndex < 0 || parameterIndex >= doc.parameters.length) return const {};
    final parameter = doc.parameters[parameterIndex];
    final xs = _axisPoints(parameter, 0);
    final ys = parameter['is_vec2'] == true ? _axisPoints(parameter, 1) : <double>[0.0];
    final output = <int, List<double>>{};
    final targetRigCounts737=<int,int>{};
    for (final rig in doc.parts.where((p) => p.raw['type'] == 'DepthRigRoot')) {
      try {
        final links = PuppetBone625.bindings(rig);
        final targets = <int>[];
        for (final link in links) {
          final target = doc.parts.indexWhere((p) => p.raw['uuid'] == link['target']);
          if (target < 0 || !eligible.contains(target)) throw const FormatException('Unverified DepthBone target');
          targets.add(target);
        }
        if (targets.isEmpty) continue;
        for(final target in targets){targetRigCounts737[target]=(targetRigCounts737[target]??0)+1;}
        final bones = PuppetBone625.bones(doc, rig.index);
        final ids = bones.map((b) => b.raw['uuid'] as int).toSet();
        final drivers = _readDrivers(doc, parameterIndex, ids, xs, ys);
        final poses = _posesAtValue(parameter, drivers, value);
        final staged = <int, List<double>>{};
        final stagedPackets = <int, PuppetSkinGpuPacket737>{};
        for (final target in targets) {
          staged[target] = PuppetSkin628.offsets(doc, rig.index, target, poses,
            gpuPacket737: gpuPackets737 == null ? null : (packet) { stagedPackets[target] = packet; },
          gpuPacketOnly737: gpuPackets737 != null);
        }
        output.addAll(staged);
        gpuPackets737?.addAll(stagedPackets);
      } catch (_) {
        // Do not publish a partial rig. The caller will retain baked keys.
      }
    }
    if(gpuPackets737!=null){for(final entry in targetRigCounts737.entries){if(entry.value>1)gpuPackets737.remove(entry.key);}}
    return Map<int, List<double>>.unmodifiable(output);
  }
}
