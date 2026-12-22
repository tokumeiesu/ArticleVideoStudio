import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_grid_deformer612.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/puppet_mesh653.dart';
import 'package:avs_next/puppet_affine659.dart';
import 'niji631_test.dart' show fixture631,key,shift;

void main(){
  test('nested three-level static cage feeds accumulated offsets to GPU leaf',(){
    final a=PuppetGridDeformer612.wrapOuter631(fixture631(),1,1);
    final b=PuppetGridDeformer612.wrapOuter631(a,1,1);
    final d=key.write(key.write(key.write(b,1,shift(1)),2,shift(2)),3,shift(3));
    final before=d.encode(),p=PuppetPose606.evaluate(d,{0:(.5,0.0)});
    expect(p.unsupported,0);expect(p.directGridOffsets661.keys,[3]);
    expect(p.directGridOffsets661[3],shift(6));expect(p.gridOffsets631[3],shift(6));
    expect(p.gridSource661!.parts[4].vertices,d.parts[4].vertices);
    final g=PuppetAffinePlanCache664().resolve(p,d)!.single.$2;
    expect(g.grid661![3],6);expect(g.lattice663,hasLength(144));
    expect(d.encode(),before);
    final packet=PuppetAffinePacket659.encode(320,180,[{'texture':1,'blend':0,'geometry':g,'masks':<Map<String,dynamic>>[]}])!;
    expect(ByteData.sublistView(packet.packet(5)).getUint32(0,Endian.little),0x41444d50);
  });
  test('dynamic parent and leaf use posed samples; static leaf with separate keys falls back',(){
    final a=PuppetGridDeformer612.wrapOuter631(fixture631(),1,1);
    final b=key.write(key.write(key.write(a,1,[0,0,10,0,0,0,10,0]),2,shift(2)),3,shift(2)).changed(1,(r)=>r['dynamic']=true);
    final d=b.changed(2,(r)=>r['dynamic']=true),p=PuppetPose606.evaluate(d,{0:(.5,0.0)});
    expect(p.unsupported,0);expect(p.directGridOffsets661[2],[4,0,12,0,4,0,12,0]);
    expect(p.gridSource661!.parts[3].vertices[0],-3);
    final g=PuppetAffinePlanCache664().resolve(p,d)!.single.$2;
    expect(g.grid661,isNotNull);
    final q=PuppetPose606.evaluate(b,{0:(.5,0.0)});
    expect(PuppetAffinePlanCache664().resolve(q,b)!.single.$2.grid661,isNull);
  });
  test('wide inner lattice composes on CPU and is submitted as PMD7',(){
    final a=PuppetGridDeformer612.wrapOuter631(fixture631(),1,1).changed(2,(r){r['grid_axis_x']=[-5.0,-3.0,-1.0,1.0,3.0,5.0];});
    final d=key.write(a,1,shift(1)),p=PuppetPose606.evaluate(d,{0:(.5,0.0)});
    expect(p.unsupported,0);expect(p.directGridOffsets661[2]!.length,24);
    final g=PuppetAffinePlanCache664().resolve(p,d)!.single.$2;
    expect(g.lattice663,isNotNull);expect(g.grid661!.sublist(8,10),[6,2]);
    final packet=PuppetAffinePacket659.encode(320,180,[{'texture':1,'blend':0,'geometry':g,'masks':<Map<String,dynamic>>[]}])!;
    expect(ByteData.sublistView(packet.packet(9)).getUint32(0,Endian.little),0x37444d50);
  });
  test('invalid or oversized nested cage is never advertised for GPU',(){
    final a=PuppetGridDeformer612.wrapOuter631(fixture631(),1,1);
    final b=key.write(a,1,shift(1));
    final invalid=b.changed(2,(r)=>r['welding']=[1]);
    final p=PuppetPose606.evaluate(invalid,{0:(.5,0.0)});
    expect(p.unsupported,1);expect(p.directGridOffsets661,isEmpty);expect(p.gridSource661,isNull);
    final big=b.changed(2,(r)=>r['grid_axis_x']=List<double>.generate(18,(i)=>-5+i*(10/17)));
    final q=PuppetPose606.evaluate(big,{0:(.5,0.0)});
    expect(q.document.parts[3].vertices[0],closeTo(big.parts[3].vertices[0]+1,1e-8));
    expect(q.unsupported,0);expect(q.directGridOffsets661,isEmpty);expect(q.gridSource661,isNull);
    expect(PuppetAffinePlanCache664().resolve(q,big)!.single.$2.grid661,isNull);
  });
}
