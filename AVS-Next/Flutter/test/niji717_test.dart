import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_affine659.dart';
import 'niji710_test.dart' show triangle710,draws710;
import 'niji711_test.dart' show extended711;

List<Map<String,dynamic>> single717(PuppetAffineGeometry659 g)=>[
  {'texture':1,'blend':0,'geometry':g,'masks':<Map<String,dynamic>>[]},
];
void main(){
  test('frozen validation reused with identical packets; all extension modes',(){
    final memo=PuppetAffinePacketMemo710();
    final a=extended711(0),geos=[for(var i=1;i<=10;i++)extended711(i)];
    for(final b in geos){
      final draws=draws710(a,b);
      for(var i=0;i<3;i++){
        final actual=PuppetAffinePacket659.encode(320,180,draws,memo710:memo)!;
        final expected=PuppetAffinePacket659.encode(320,180,draws)!;
        expect(actual.topology,expected.topology);expect(actual.packet(7),expected.packet(7));
      }
    }
    expect(memo.validationScans717,11);expect(memo.validationReuses717,79);
    memo.clear();expect(memo.validationScans717,0);expect(memo.validationReuses717,0);
  });
  test('cached empty mask never admits empty Part; masks still counted',(){
    final memo=PuppetAffinePacketMemo710(),a=triangle710(0);
    final empty=PuppetAffineGeometry659.frozen710(PuppetAffineGeometry659([],[],[1,0,0,0,1,0]));
    final mask=<String,dynamic>{'texture':null,'mode':0,'threshold':0.0,'geometry':empty};
    final draws=single717(a);draws.first['masks']=<Map<String,dynamic>>[mask];
    expect(PuppetAffinePacket659.encode(320,180,draws,memo710:memo),isNotNull);
    expect(memo.entries,2);
    expect(PuppetAffinePacket659.encode(320,180,single717(empty),memo710:memo),isNull);
    draws.first['masks']=List<Map<String,dynamic>>.filled(33,mask);
    expect(PuppetAffinePacket659.encode(320,180,draws,memo710:memo),isNull);
    draws.first['masks']=<Map<String,dynamic>>[mask];mask['threshold']=double.nan;
    expect(PuppetAffinePacket659.encode(320,180,draws,memo710:memo),isNull);
  });
  test('mutable, invalid and evicted geometry must be scanned again',(){
    final memo=PuppetAffinePacketMemo710(maxEntries:1),a=triangle710(0),b=triangle710(1);
    PuppetAffinePacket659? encode(PuppetAffineGeometry659 g)=>PuppetAffinePacket659.encode(320,180,single717(g),memo710:memo);
    expect(encode(a),isNotNull);expect(encode(a),isNotNull);expect(memo.validationScans717,1);
    expect(encode(b),isNotNull);expect(encode(a),isNotNull);expect(memo.validationScans717,3);
    final mutable=extended711(10,frozen:false);expect(encode(mutable),isNotNull);
    mutable.large695![0]=double.nan;expect(encode(mutable),isNull);
    final invalid=PuppetAffineGeometry659.frozen710(mutable);
    expect(encode(invalid),isNull);expect(encode(invalid),isNull);expect(memo.validationScans717,7);
  });
  test('cached geometry still contributes to global index and size limits',(){
    final base=triangle710(0);
    final g=PuppetAffineGeometry659.frozen710(PuppetAffineGeometry659(base.vertices,List<int>.generate(30000,(i)=>i%3),base.rows));
    final memo=PuppetAffinePacketMemo710();
    expect(PuppetAffinePacket659.encode(320,180,single717(g),memo710:memo),isNotNull);
    final over=List<Map<String,dynamic>>.generate(11,(_)=>single717(g).single);
    expect(PuppetAffinePacket659.encode(320,180,over,memo710:memo),isNull);
  });
}
