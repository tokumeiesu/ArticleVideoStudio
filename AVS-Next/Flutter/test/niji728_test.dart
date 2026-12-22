import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_path_edit728.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_path614.dart';
import 'package:avs_next/puppet_document.dart';
import 'niji614_test.dart' show fixture;
void main(){
  test('Define inserts and removes, retains mesh and texture data',(){
    final d=fixture(),p=PuppetPath614.read(d.parts[1]).points;
    expect(PuppetPathEdit728.canDefine(d,1),true);
    final added=PuppetPathEdit728.insert(p,const Offset(0,3));
    final next=PuppetPathEdit728.define(d,1,added),decoded=PuppetDocument.parse(next.encode());
    expect(PuppetPath614.read(decoded.parts[1]).points,added);expect(decoded.tail,d.tail);expect(decoded.parts[2].vertices,d.parts[2].vertices);
    expect(PuppetPathEdit728.remove(added,1),p);expect(()=>PuppetPathEdit728.remove(p,0),throwsFormatException);
  });
  test('Define rejects existing bindings including child bindings and indexed depth',(){
    final d=fixture(),k=const PuppetKey609(0,1,0);
    expect(PuppetPathEdit728.canDefine(k.write(d,1,[0,0,1,2]),1),false);
    expect(PuppetPathEdit728.canDefine(k.write(d,2,List<double>.filled(d.parts[2].vertices.length,0)),1),false);
    expect(PuppetPathEdit728.canDefine(d.changed(1,(r)=>r['depths']=[0,0]),1),false);
  });
  test('locked center rotates only dragged side in both directions',(){
    final p=[const Offset(-2,0),const Offset(-1,0),Offset.zero,const Offset(1,0),const Offset(2,0)];
    final r=PuppetPathEdit728.rotate(p,2,3,p[3],const Offset(0,1));
    expect(r.take(3),p.take(3));expect(r[3].dx,closeTo(0,1e-10));expect(r[4].dy,closeTo(2,1e-10));
    final l=PuppetPathEdit728.rotate(p,2,1,p[1],const Offset(0,-1));
    expect(l.skip(2),p.skip(2));expect(l[0].dy,closeTo(-2,1e-10));
  });
  test('curve shift is projected to authored path, group key written atomically',(){
    final d=fixture(),p=PuppetPath614.read(d.parts[1]).points,k=const PuppetKey609(0,1,0);
    final q=PuppetPathEdit728.along(p,const Offset(3,7),spline:false);expect(q.dx,closeTo(3,.002));expect(q.dy,0);
    final next=PuppetPathEdit728.transform(d,k,1,p,[p[0]+const Offset(2,3),p[1]+const Offset(4,5)]);
    expect(k.offsets(next,1),[2,3,4,5]);expect(PuppetPath614.read(next.parts[1]).points,p);
    expect(()=>PuppetPathEdit728.transform(d,k,1,p,[Offset.zero,Offset.zero]),throwsFormatException);
  });
}
