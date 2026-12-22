import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_affine659.dart';
void main(){
  final xy=<double>[0,0,1,0,0,1,1,1],uv=<double>[0,0,1,0,0,1,1,1],m=<double>[1,0,0,1,0,0],idx=[0,1,2,1,3,2];
  final ax=<double>[0,.25,1],ay=<double>[0,.4,.8,1];
  final offsets=List<double>.generate(24,(i)=>i.isEven?0.0:1.0);
  PuppetAffineGeometry659? make(List<double> warped,{List<double>? axis})=>PuppetAffineGeometry659.gridLattice662(xy,warped,uv,idx,m,m,axis??ax,ay,offsets,0,0,100,1);
  test('nonuniform rectangular grid retains geometry',(){final g=make([0,1,1,1,0,2,1,2])!;expect(g.grid661![3],2);expect(g.grid661!.sublist(8,10),[3,4]);expect(g.lattice662!.sublist(0,4),[0,.25,1,0]);expect(g.lattice662!.sublist(4,8),ay);expect(g.vertices.length,4);});
  test('CPU disagreement and tiny cell fall back',(){expect(make(xy),isNull);expect(make([0,1,1,1,0,2,1,2],axis:[0,.001,1]),isNull);});
  test('mixed grid and legacy packet',(){final g=make([0,1,1,1,0,2,1,2])!;final legacy=PuppetAffineGeometry659.build(xy,uv,idx,m,0,0,100,1)!;final packet=PuppetAffinePacket659.encode(320,180,[{'texture':1,'blend':0,'geometry':g,'masks':<Map<String,dynamic>>[{'texture':2,'mode':0,'threshold':.5,'geometry':legacy}]}])!;expect(ByteData.sublistView(packet.packet(3)).getUint32(0,Endian.little),0x36444d50);expect(packet.grids661!.length,128);expect(packet.lattices662!.length,320);expect(packet.lattices662!.skip(160).every((x)=>x==0),isTrue);});
}
