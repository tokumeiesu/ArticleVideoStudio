import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_affine659.dart';
void main(){
 final xy=<double>[0,0,1,0,0,1,1,1],uv=<double>[0,0,1,0,0,1,1,1],m=<double>[1,0,0,1,0,0],idx=[0,1,2,1,3,2];
 final ax=<double>[0,.125,.25,.375,.5,.625,.875,1],ay=<double>[0,.25,.5,.75,1];
 PuppetAffineGeometry659? make(List<double> x,List<double> y,List<double> finalXY)=>PuppetAffineGeometry659.gridLattice662(xy,finalXY,uv,idx,m,m,x,y,List<double>.generate(x.length*y.length*2,(i)=>i.isEven?0.0:1.0),0,0,100,1);
 final warped=<double>[0,1,1,1,0,2,1,2];
 test('wide nonuniform rectangle and CPU disagreement',(){final g=make(ax,ay,warped)!;expect(g.grid661![3],3);expect(g.grid661!.sublist(8,10),[8,5]);expect(g.lattice662,isNull);expect(g.lattice663!.length,144);expect(g.lattice663!.sublist(0,8),ax);expect(g.lattice663!.sublist(8,13),ay);expect(make(ax,ay,xy),isNull);});
 test('unsupported dimensions and tiny cells fall back',(){expect(make(List.generate(18,(i)=>i/17),ay,warped),isNull);expect(make([0,.001,.25,.5,.75,1],ay,warped),isNull);});
 test('mixed PMD7 with PMD6 mask',(){final g=make(ax,ay,warped)!,small=make([0,.5,1],[0,.5,1],warped)!;final packet=PuppetAffinePacket659.encode(320,180,[{'texture':1,'blend':0,'geometry':g,'masks':<Map<String,dynamic>>[{'texture':2,'mode':0,'threshold':.5,'geometry':small}]}])!;expect(ByteData.sublistView(packet.packet(3)).getUint32(0,Endian.little),0x37444d50);expect(packet.lattices662!.length,320);expect(packet.lattices662!.take(160).every((x)=>x==0),isTrue);expect(packet.lattices663!.length,1152);expect(packet.lattices663!.skip(576).every((x)=>x==0),isTrue);});
}
