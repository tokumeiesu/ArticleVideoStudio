import 'dart:typed_data';
import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_affine659.dart';
import 'package:avs_next/puppet_path614.dart';
import 'package:avs_next/puppet_skin628.dart';
import 'package:avs_next/puppet_bone_refresh681.dart';
import 'package:avs_next/puppet_bone_runtime736.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/puppet_mesh653.dart';
import 'niji627_test.dart' show fixture;

PuppetDocument _pathRig738(){
  final base=fixture();
  var path=base.changed(1,(r){
    r['type']='PathDeformer';
    r.remove('grid_axis_x');r.remove('grid_axis_y');r.remove('formation');r.remove('dynamic');
    r['vertices']=[0.0,-100.0,0.0,100.0];r['curve_type']=0;r['dynamic_deformation']=false;r['depths']=[0.0,0.0];
  });
  path=path.changed(3,(r){for(final binding in r['bindings'] as List){binding['targetKind']='path';}});
  final bone=path.parts[4].raw['uuid'];
  return path.editRoot((root){(root['param'] as List)[0]['bindings']=[{'node':bone,'param_name':'transform.r.z','interpolate_mode':'Linear','isSet':[[true],[true],[true]],'values':[[0.0],[0.0],[1.0]]}];});
}

void main(){
  test('PathDeformer PMDF mode 15 applies skin offsets before curve evaluation',(){
    final m=<double>[1,0,0,1,0,0],uv=<double>[0,0,.5,0,1,0],indices=[0,1,2];
    final data=PuppetCurveTransport668([Offset.zero,const Offset(10,0)],false,m,[(0,0,0),(.6,1,0),(1,0,0)]);
    final source=List<double>.filled(20,0)..[5]=1..[11]=1..[16]=1..[17]=1..[19]=10;
    final packet=PuppetSkinGpuPacket737(points:[0,0,0,0,10,0,0,0],sources:source,influences:1,linear:false,rigToTarget:[1,0,0,1],pathControls:true);
    expect(packet.valid,isTrue);
    final geometry=PuppetAffineGeometry659.pathCurveChecked668(data,[0,0,7,0,10,0],uv,indices,m,0,0,1,.7,skin737:packet);
    expect(geometry,isNotNull);
    expect(geometry!.grid661![3],15);
    expect(geometry.grid661![8],2);
    expect(geometry.grid661![10],4);
    expect(geometry.grid661![11],.7);
    expect(geometry.skin737!.pathControls,isTrue);
    expect(geometry.skin737!.clipFromRig,[.1,0,0,.1]);
    final encoded=PuppetAffinePacket659.encode(320,180,[{'texture':1,'blend':0,'geometry':geometry,'masks':<Map<String,dynamic>>[]}]);
    expect(encoded,isNotNull);
    expect(ByteData.sublistView(encoded!.packet(3)).getUint32(0,Endian.little),0x46444d50);
  });

  test('PathDepthBone uses packet-only runtime and falls back atomically',(){
    final source=_pathRig738();
    expect(PuppetPath614.directDynamicScope689(source,1),isTrue);
    final (baked,count)=PuppetBoneRefresh681.refresh(source,3,0);
    expect(count,3);
    final packets=<int,PuppetSkinGpuPacket737>{};
    final live=PuppetBoneRuntime736.evaluate(baked,0,(.75,0.0),gpuPackets737:packets);
    expect(live[1],isNotNull);
    expect(live[1]!.every((v)=>v==0.0),isTrue);
    expect(packets[1]!.pathControls,isTrue);
    final cpuPose=PuppetPose606.evaluate(baked,{0:(.75,0.0)});
    expect(cpuPose.gpuBonePackets737,isEmpty);
    expect(cpuPose.pathOffsets671[1]!.any((v)=>v.abs()>1e-8),isTrue);
    final pose=PuppetPose606.evaluate(baked,{0:(.75,0.0)},allowGpuSkin737:true);
    expect(pose.unsupported,0);
    expect(pose.gpuBonePackets737[1]!.pathControls,isTrue);
    final plan=PuppetAffinePlanCache664().resolve(pose,source);
    expect(plan,isNotNull);
    expect(plan!.single.$2.skin737!.pathControls,isTrue);
    final fallback=pose.cpuFallback737();
    expect(fallback.gpuBonePackets737,isEmpty);
    expect(fallback.pathCurve668,isNotEmpty);
  });
}
