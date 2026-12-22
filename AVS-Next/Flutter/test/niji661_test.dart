import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_affine659.dart';
void main(){
  final xy=<double>[0,0,1,0,0,1,1,1],uv=<double>[0,0,1,0,0,1,1,1],matrix=<double>[1,0,0,1,0,0],idx=[0,1,2,1,3,2];
  PuppetAffineGeometry659? make(List<double> warped)=>PuppetAffineGeometry659.gridQuad661(xy,warped,uv,idx,matrix,matrix,[0,1],[0,1],[0,0,0,0,0,0,1,2],0,0,100,1);
  test('quad retains source vertices and clip offsets',(){final g=make([0,0,1,0,0,1,2,3])!;expect(g.vertices[3].take(2),[1,1]);expect(g.grid661![3],1);expect(g.grid661![14],closeTo(100/384,1e-12));expect(g.grid661![15],closeTo(-200/216,1e-12));});
  test('unexpected CPU pose falls back',(){expect(make([0,0,1,0,0,1,1,1]),isNull);});
  test('PMD5 block ordering with legacy mask',(){final g=make([0,0,1,0,0,1,2,3])!;final legacy=PuppetAffineGeometry659.build(xy,uv,idx,matrix,0,0,100,1)!;final packet=PuppetAffinePacket659.encode(320,180,[{'texture':1,'blend':0,'geometry':g,'masks':<Map<String,dynamic>>[{'texture':2,'mode':0,'threshold':.5,'geometry':legacy}]}])!;final bytes=packet.packet(7);final d=ByteData.sublistView(bytes);expect(d.getUint32(0,Endian.little),0x35444d50);expect(packet.grids661!.length,128);expect(packet.grids661!.skip(64).every((v)=>v==0),isTrue);});
}
