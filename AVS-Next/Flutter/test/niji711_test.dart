import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_affine659.dart';
import 'niji710_test.dart' show triangle710,draws710;

PuppetAffineGeometry659 extended711(int mode,{bool frozen=true}){
  final base=triangle710(0,frozen:false);
  List<double> block(int n)=>List<double>.generate(n,(i)=>i==0?-0.0:(i%13-6)/16);
  final g=PuppetAffineGeometry659(base.vertices,base.indices,base.rows,
    grid661:mode==0?null:(block(16)..[3]=mode.toDouble()),
    lattice662:mode==2?block(40):null,
    lattice663:mode>=3&&mode<=8?block(144):null,
    large695:mode>=9?block(640):null);
  return frozen?PuppetAffineGeometry659.frozen710(g):g;
}
void main(){
  test('all extension planes exact, including zero slots and reordered masks',(){
    final geos=[for(var i=0;i<=10;i++)extended711(i)],memo=PuppetAffinePacketMemo710();
    for(var i=0;i<=10;i++){
      final draws=draws710(geos[0],geos[i]);
      for(final order in [draws,draws.reversed.toList()]){
        final ref=PuppetAffinePacket659.encode(320,180,order)!;
        final actual=PuppetAffinePacket659.encode(320,180,order,memo710:memo)!;
        expect(actual.topology,ref.topology);
        expect(actual.packet(71),ref.packet(71));
        final out=Uint8List(actual.packetLength711)..fillRange(0,actual.packetLength711,255);
        actual.writePacket711(out,71);expect(out,ref.packet(71));
        expect(()=>actual.writePacket711(Uint8List(out.length-1),71),throwsArgumentError);
        if(i>=9){expect(actual.large695!.length,3*2560);}
      }
    }
    expect(memo.entries,11);expect(memo.hits,greaterThan(0));
    expect(memo.retainedBytes,11*132+10*64+160+6*576+2*2560);
  });
  test('extension cost included in admission; mutable data always reread',(){
    final ordinary=extended711(0),large=extended711(10),mutable=extended711(10,frozen:false);
    final memo=PuppetAffinePacketMemo710(maxBytes:132+64+2560-1);
    final draws=draws710(ordinary,large);
    PuppetAffinePacket659.encode(320,180,draws,memo710:memo);
    expect(memo.entries,1);expect(memo.retainedBytes,132);
    final a=PuppetAffinePacket659.encode(320,180,draws710(ordinary,mutable),memo710:memo)!;
    mutable.large695![5]=.75;
    final b=PuppetAffinePacket659.encode(320,180,draws710(ordinary,mutable),memo710:memo)!;
    expect(a.large695,isNot(b.large695));expect(memo.entries,1);
    mutable.large695![5]=double.nan;
    expect(PuppetAffinePacket659.encode(320,180,draws710(ordinary,mutable),memo710:memo),isNull);
    expect(()=>large.large695![0]=1,throwsUnsupportedError);
  });
}
