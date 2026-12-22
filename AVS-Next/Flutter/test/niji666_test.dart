import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_path614.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_mesh653.dart';
import 'package:avs_next/puppet_affine659.dart';
import 'niji614_test.dart' show fixture;

void main(){
  const key=PuppetKey609(0,1,0);
  test('rest frame cache survives immutable copy and invalidates geometry',(){
    final a=fixture(),b=PuppetDocument.parse(a.encode());
    final frames=PuppetPath614.read(a.parts[1]).restFrames666(a.parts[1],a.parts[2]);
    expect(identical(frames,PuppetPath614.read(b.parts[1]).restFrames666(b.parts[1],b.parts[2])),true);
    final c=b.changed(1,(r)=>r['vertices']=[-10.0,0.0,10.0,1.0]);
    expect(identical(frames,PuppetPath614.read(c.parts[1]).restFrames666(c.parts[1],c.parts[2])),false);
  });
  test('equal length rotation uses original vertices and affine draw',(){
    final d=key.write(fixture(),1,[10,-10,-10,10]);
    final p=PuppetPose606.evaluate(d,{0:(.5,0.0)});
    expect(p.unsupported,0);expect(p.pathAffine666.keys,[2]);expect(p.pathSource666!.parts[2].vertices,d.parts[2].vertices);
    final plan=PuppetAffinePlanCache664().resolve(p,d)!;
    final g=plan.single.$2;expect(g.grid661,isNull);
    final xy=d.parts[2].vertices,idx=d.parts[2].indices,first=idx.first;
    expect(g.vertices.first.take(2),[0.0,0.0]);
    final second=idx.firstWhere((i)=>i!=first);
    expect(g.vertices[1].take(2),[xy[second*2]-xy[first*2],xy[second*2+1]-xy[first*2+1]]);
    expect(g.rows[0].abs(),lessThan(1e-8));expect(g.rows[1].abs(),greaterThan(0));
  });
  test('stretch stays CPU and translation works for curved path',(){
    final a=key.write(fixture(),1,[0,0,5,0]);
    expect(PuppetPose606.evaluate(a,{0:(.5,0.0)}).pathAffine666,isEmpty);
    final b=fixture().changed(1,(r)=>r['vertices']=[-10.0,0.0,0.0,5.0,10.0,0.0]);
    final d=key.write(b,1,[3,4,3,4,3,4]);
    expect(PuppetPose606.evaluate(d,{0:(.5,0.0)}).pathAffine666.keys,[2]);
  });
  test('affine verification rejects differing CPU result',(){
    final xy=[0.0,0.0,1.0,0.0,0.0,1.0],m=[1.0,0.0,0.0,1.0,0.0,0.0];
    expect(PuppetAffineGeometry659.pathAffineChecked666(xy,[0.0,0.0,2.0,0.0,0.0,1.0],xy,[0,1,2],m,m,0,0,1,1),isNull);
  });
}
