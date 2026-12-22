import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_depth619.dart';
import 'package:avs_next/puppet_depth_batch623.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_pose606.dart';
final png=Uint8List.fromList([137,80,78,71,13,10,26,10]);
PuppetDocument fixture(){
  var a=PuppetDocument.empty('rig').addNode(0,'Group').appendImage(1,'A',png,10,20).wrapGrid613(2,1);
  a=PuppetDepth619.write(a,2,[0,1,0,1]).addParameter608(xy:true,signed:true);
  a=const PuppetKey609(0,0,0).write(a,2,List<double>.filled(8,1));
  a=a.addNode(1,'Nested').appendImage(4,'B',png,10,20).wrapPath616(5,3);
  a=PuppetDepth619.write(a,5,[0,1,0]);
  a=a.appendImage(0,'Outside',png,10,20).wrapGrid613(7,1);
  return PuppetDepth619.write(a,7,[0,1,0,1]);
}
void main(){
  test('independent Grid/Path creation with existing sibling rig',(){final a=fixture();expect(PuppetDepthBatch623.descendants(a,1),[2,5]);expect(PuppetDepthBatch623.descendants(a,4),[5]);expect(PuppetDepthBatch623.descendants(a,0),[2,5,7]);expect(a.canWrapGrid613(3),false);expect(a.parts.map((p)=>p.raw['uuid']).toSet().length,a.parts.length);});
  test('group generation preserves existing key and excluded sibling',(){final a=fixture();final (b,w,k)=PuppetDepthBatch623.writeMany(a,0,[2,5],yaw:.4,pitch:.3);expect(w,17);expect(k,1);const old=PuppetKey609(0,0,0),last=PuppetKey609(0,2,2);expect(old.offsets(b,2),List.filled(8,1));expect(last.binding(b,7),isNull);expect(last.binding(a,5),isNull);expect(b.tail,a.tail);expect(PuppetDocument.parse(b.encode()).parts.length,a.parts.length);final pose=PuppetPose606.evaluate(b,{0:(1.0,1.0)});expect(pose.unsupported,0);expect(pose.document.parts[3].vertices,isNot(a.parts[3].vertices));expect(pose.document.parts[6].vertices,isNot(a.parts[6].vertices));expect(pose.document.parts[8].vertices,a.parts[8].vertices);});
  test('invalid target cannot partially commit',(){final a=fixture(),before=a.encode();expect(()=>PuppetDepthBatch623.writeMany(a,0,[2,3],yaw:.4,pitch:.3),throwsFormatException);expect(()=>PuppetDepthBatch623.writeMany(a,0,[2,2],yaw:.4,pitch:.3),throwsFormatException);expect(()=>PuppetDepthBatch623.writeMany(a,0,[],yaw:.4,pitch:.3),throwsFormatException);expect(a.encode(),before);});
  test('all authored keys retained without cloning again',(){final a=fixture();final (b,w1,k1)=PuppetDepthBatch623.writeMany(a,0,[2,5],yaw:.4,pitch:.3);expect(w1+k1,18);final (c,w,k)=PuppetDepthBatch623.writeMany(b,0,[2,5],yaw:0,pitch:0);expect(identical(b,c),true);expect(w,0);expect(k,18);});
}
