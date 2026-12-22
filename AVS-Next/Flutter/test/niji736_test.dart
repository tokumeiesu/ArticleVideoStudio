import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_bone625.dart';
import 'package:avs_next/puppet_bone_refresh681.dart';
import 'package:avs_next/puppet_bone_runtime736.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/puppet_skin628.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'niji627_test.dart' show fixture;

PuppetDocument _rotationDriven736() {
  final doc = fixture();
  final bone = doc.parts[4].raw['uuid'];
  return doc.editRoot((root) {
    (root['param'] as List)[0]['bindings'] = [
      {
        'node': bone,
        'param_name': 'transform.r.z',
        'interpolate_mode': 'Linear',
        'isSet': [[true], [true], [true]],
        'values': [[0.0], [0.0], [1.0]],
      },
    ];
  });
}

void main() {
  test('runtime DepthBone follows continuous parameter values between baked grid keys', () {
    final source = _rotationDriven736();
    final (baked, count) = PuppetBoneRefresh681.refresh(source, 3, 0);
    expect(count, 3);
    expect(PuppetBoneRuntime736.evaluate(baked, 0, (0.75, 0.0)), isNotEmpty);

    final boneId = source.parts[4].raw['uuid'] as int;
    final expected = PuppetSkin628.offsets(
      source,
      3,
      1,
      {boneId: const SkinPose628(rotation: SkinVec628(0, 0, 0.5))},
    );
    final cpuPose = PuppetPose606.evaluate(baked, {0: (0.75, 0.0)});
    expect(cpuPose.gpuBonePackets737, isEmpty);
    expect(cpuPose.directGridOffsets661[1]!.any((v)=>v.abs()>1e-8), isTrue);
    final pose = PuppetPose606.evaluate(baked, {0: (0.75, 0.0)}, allowGpuSkin737:true);
    expect(pose.unsupported, 0);
    expect(pose.directGridOffsets661[1], isNotNull);
    final actual = pose.directGridOffsets661[1]!;
    // Only the renderer opts into packet-only output; ordinary editor callers
    // keep canonical CPU offsets and never observe an unskinned preview.
    expect(actual.length, expected.length);
    expect(actual.every((v) => v == 0.0), isTrue);
    final packet = pose.gpuBonePackets737[1];
    expect(packet, isNotNull);
    expect(packet!.valid, isTrue);
    expect(packet.points.length, expected.length * 2);
    expect(packet.sources.length, 2 * 20);
    expect(packet.influences, greaterThanOrEqualTo(1));
    final fallback = pose.cpuFallback737();
    expect(fallback.gpuBonePackets737, isEmpty);
    final fallbackOffsets = fallback.directGridOffsets661[1]!;
    expect(fallbackOffsets.length, expected.length);
    for (var i = 0; i < expected.length; i++) {
      expect(fallbackOffsets[i], closeTo(expected[i], 1e-7));
    }
  });

  test('manually changed baked key disables runtime replacement and remains authoritative', () {
    final source = _rotationDriven736();
    final (baked, _) = PuppetBoneRefresh681.refresh(source, 3, 0);
    final key = const PuppetKey609(0, 1, 0);
    final changed = key.offsets(baked, 1);
    changed[0] += 3.0;
    final manual = key.write(baked, 1, changed);
    expect(PuppetBoneRuntime736.evaluate(manual, 0, (0.75, 0.0)), isEmpty);
    final pose = PuppetPose606.evaluate(manual, {0: (0.75, 0.0)});
    expect(pose.unsupported, 0);
    expect(pose.directGridOffsets661[1], isNotNull);
    expect(pose.gpuBonePackets737, isEmpty);
  });

  test('runtime offsets are all-or-none across linked targets', () {
    final png=Uint8List.fromList([137,80,78,71,13,10,26,10]);
    final initial=PuppetDocument.empty('two targets').appendImage(0,'first',png,100,200)
      .wrapGrid613(1,1).appendImage(0,'second',png,100,200).wrapGrid613(3,1)
      .addParameter608(xy:false,signed:true);
    const rig=5, bone=6, second=3;
    var source=PuppetBone625.addBone(PuppetBone625.addRoot(initial,0),rig);
    source=PuppetBone625.link(PuppetBone625.link(source,rig,1,bone),rig,second,bone);
    final id=source.parts[bone].raw['uuid'];
    source=source.editRoot((root){
      (root['param'] as List)[0]['bindings']=[{'node':id,'param_name':'transform.r.z',
        'interpolate_mode':'Linear','isSet':[[true],[true],[true]],'values':[[0.0],[0.0],[1.0]]}];
    });
    final (baked, _) = PuppetBoneRefresh681.refresh(source, rig, 0);
    expect(PuppetBoneRuntime736.evaluate(baked, 0, (1.0, 0.0)).keys.toSet(), {1,second});
    const key = PuppetKey609(0,2,0);
    final changed = key.offsets(baked,second)..[0]+=3;
    final manual = key.write(baked,second,changed);
    final packets = <int,PuppetSkinGpuPacket737>{};
    expect(PuppetBoneRuntime736.evaluate(manual,0,(1.0,0.0),gpuPackets737:packets),isEmpty);
    expect(packets,isEmpty);
  });
}
