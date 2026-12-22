import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_affine659.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_weld_gpu694.dart';
import 'package:avs_next/puppet_welding673.dart';
import 'niji641_test.dart' as live;
void main(){
  final xy=<double>[0,0,1,0,0,1,1,1],uv=<double>[0,0,1,0,0,1,1,1],m=<double>[1,0,0,1,0,0],idx=[0,1,2,1,3,2];
  final axis=List<double>.generate(17,(i)=>i/16),warped=<double>[0,1,1,1,0,2,1,2];
  test('17x17 grid with legacy mask produces PMDD, unused blocks zero',(){
    final g=PuppetAffineGeometry659.gridLattice662(xy,warped,uv,idx,m,m,axis,axis,List<double>.generate(578,(i)=>i.isEven?0.0:1.0),0,0,100,1)!;
    expect(g.grid661![3],9);expect(g.large695!.length,640);expect(g.large695![16],1);expect(g.large695![36],1);expect(g.lattice663,isNull);
    final mask=PuppetAffineGeometry659.build(xy,uv,idx,m,0,0,100,1)!;
    final packet=PuppetAffinePacket659.encode(320,180,[{'texture':1,'blend':0,'geometry':g,'masks':<Map<String,dynamic>>[{'texture':2,'mode':0,'threshold':.5,'geometry':mask}]}])!;
    expect(ByteData.sublistView(packet.packet(1)).getUint32(0,Endian.little),0x44444d50);
    expect(packet.large695!.length,5120);expect(packet.large695!.skip(2560).every((x)=>x==0),isTrue);expect(packet.lattices663!.every((x)=>x==0),isTrue);
    expect(PuppetAffineGeometry659.gridLattice662(xy,xy,uv,idx,m,m,axis,axis,List<double>.generate(578,(i)=>i.isEven?0.0:1.0),0,0,100,1),isNull);
  });
  test('160 seam terms gather in PMDD; 161 switch to PMDE; over-capacity is rejected',(){
    final d=live.base641(),p=d.parts[1],uv=puppetNumbers(p.mesh!['uvs']),world=p.worldVertices;
    final terms=List<PuppetWeldTerm694>.filled(160,(0,world[0],world[1],.5));
    final g=PuppetWeldGpu694.build(p,p,terms,uv,p.indices,0,0,1,1)!;
    expect(g.grid661![3],10);expect(g.grid661![0],160);expect(g.large695!.length,640);
    final dense=PuppetWeldGpu694.build(p,p,[...terms,terms.first],uv,p.indices,0,0,1,1)!;
    expect(dense.grid661![3],13);
    expect(dense.grid661![0],161);
    expect(dense.weldTerms733,hasLength(161*4));
    final packet=PuppetAffinePacket659.encode(320,180,[{'texture':1,'blend':0,'geometry':dense,'masks':<Map<String,dynamic>>[]}])!;
    expect(ByteData.sublistView(packet.packet(1)).getUint32(0,Endian.little),0x45444d50);
    final excessive=List<PuppetWeldTerm694>.filled(PuppetWeldGpu694.capacity+1,terms.first);
    expect(PuppetWeldGpu694.build(p,p,excessive,uv,p.indices,0,0,1,1),isNull);
  });
}
