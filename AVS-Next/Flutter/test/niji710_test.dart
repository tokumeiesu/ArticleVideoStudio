import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_affine659.dart';

PuppetAffineGeometry659 triangle710(double x,{bool frozen=true}){
  final g=PuppetAffineGeometry659([[x,0,0,0,1],[1,0,1,0,1],[0,1,0,1,.5]],[0,1,2],[1,0,-0.0,0,1,0]);
  return frozen?PuppetAffineGeometry659.frozen710(g):g;
}
List<Map<String,dynamic>> draws710(PuppetAffineGeometry659 a,PuppetAffineGeometry659 b)=>[
  {'texture':1,'blend':0,'geometry':a,'masks':<Map<String,dynamic>>[{'texture':2,'mode':0,'threshold':.5,'geometry':b}]},
  {'texture':2,'blend':0,'geometry':b,'masks':<Map<String,dynamic>>[]},
];
void main(){
  test('immutable fragments reproduce exact packets across edits, masks, order and size',(){
    final a=triangle710(0),b=triangle710(.1),memo=PuppetAffinePacketMemo710();
    void compare(List<Map<String,dynamic>> draws,int w,int h){
      final actual=PuppetAffinePacket659.encode(w,h,draws,memo710:memo)!;
      final expected=PuppetAffinePacket659.encode(w,h,draws)!;
      expect(actual.topology,expected.topology);expect(actual.packet(17),expected.packet(17));
    }
    compare(draws710(a,b),320,180);
    expect(memo.entries,2);expect(memo.hits,1);expect(memo.misses,2);
    compare(draws710(a,b).reversed.toList(),640,360);
    expect(memo.hits,4);
    compare(draws710(a,triangle710(.3)),320,180);
    expect(memo.hits,6);expect(memo.misses,3);
    expect(memo.encodedBytesAvoided,6*(3*32+3*4+24));
    expect(()=>a.vertices.first[0]=99,throwsUnsupportedError);
    memo.clear();expect(memo.entries,0);expect(memo.retainedBytes,0);
  });
  test('mutable geometry never cached; bounded identity eviction; validation still runs',(){
    final memo=PuppetAffinePacketMemo710(maxEntries:1,maxBytes:132),mutable=triangle710(0,frozen:false),a=triangle710(0),b=triangle710(.5);
    PuppetAffinePacket659? encode(PuppetAffineGeometry659 g)=>PuppetAffinePacket659.encode(320,180,[{'texture':1,'blend':0,'geometry':g,'masks':<Map<String,dynamic>>[]}],memo710:memo);
    final p=encode(mutable)!;mutable.vertices[0][0]=.25;expect(encode(mutable)!.body,isNot(p.body));expect(memo.entries,0);
    encode(a);encode(b);expect(memo.entries,1);expect(memo.retainedBytes,132);encode(a);expect(memo.misses,3);
    mutable.indices[0]=999;expect(encode(mutable),isNull);
    final invalid=draws710(a,b);invalid.first['texture']=0;
    expect(PuppetAffinePacket659.encode(320,180,invalid,memo710:memo),isNull);
    expect(PuppetAffinePacket659.encode(321,180,draws710(a,b),memo710:memo),isNull);
  });
  test('mixed PMDD and ordinary geometry retain extension bytes',(){
    final g=triangle710(.1),meta=List<double>.filled(16,0)..[3]=10;
    final extended=PuppetAffineGeometry659.frozen710(PuppetAffineGeometry659(g.vertices,g.indices,g.rows,grid661:meta,large695:List<double>.filled(640,0)));
    final memo=PuppetAffinePacketMemo710(),draws=draws710(g,extended);
    final baseline=PuppetAffinePacket659.encode(320,180,draws)!;
    PuppetAffinePacket659.encode(320,180,draws,memo710:memo);
    final reused=PuppetAffinePacket659.encode(320,180,draws,memo710:memo)!;
    expect(reused.topology,baseline.topology);expect(reused.packet(9),baseline.packet(9));
    expect(memo.hits,4);
  });
}
