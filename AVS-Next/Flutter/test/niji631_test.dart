import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_grid_deformer612.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_pose606.dart';

PuppetDocument fixture631()=>PuppetDocument.empty('nested').appendImage(0,'Part',Uint8List.fromList([137,80,78,71,13,10,26,10]),10,20).wrapGrid613(1,1).addParameter608(xy:false,signed:true);
const key=PuppetKey609(0,1,0);
List<double> shift(double x)=>[for(var i=0;i<4;i++)...[x,0.0]];
void main(){
  test('outer insertion preserves inner authored data and existing pose',(){
    final a=key.write(fixture631(),1,shift(2));
    final b=PuppetGridDeformer612.wrapOuter631(a,1,1);
    expect(b.parts[2].raw,a.parts[1].raw);expect(b.parameters,a.parameters);expect(b.tail,a.tail);
    expect(PuppetGridDeformer612.nestedScope631(b,1),true);
    final old=PuppetPose606.evaluate(a,{0:(.5,0.0)}),next=PuppetPose606.evaluate(b,{0:(.5,0.0)});
    expect(next.unsupported,0);expect(next.document.parts[3].vertices,old.document.parts[2].vertices);
  });
  test('outer and inner offsets compose, authored lattice remains unchanged',(){
    final a=PuppetGridDeformer612.wrapOuter631(fixture631(),1,1);
    final b=key.write(key.write(a,1,shift(3)),2,shift(2));
    final p=PuppetPose606.evaluate(b,{0:(.5,0.0)});
    expect(p.unsupported,0);expect(p.gridOffsets631[2],shift(5));
    expect(p.document.parts[3].vertices[0],closeTo(0,1e-8));
    Map<String,dynamic> lattice(Map<String,dynamic> node)=>Map.of(node)..remove('children');
    expect(lattice(p.document.parts[2].raw),lattice(b.parts[2].raw));
    expect(b.parts[2].raw['children'][0]['mesh']['verts'][0],-5);
    expect(b.parts[3].vertices[0],-5);
  });
  test('nonuniform parent is sampled at inner rest lattice points',(){
    final a=PuppetGridDeformer612.wrapOuter631(fixture631(),1,1);
    final b=key.write(key.write(a,1,[0,0,10,0,0,0,10,0]),2,shift(2));
    final p=PuppetPose606.evaluate(b,{0:(.5,0.0)});
    expect(p.unsupported,0);expect(p.gridOffsets631[2],[2,0,12,0,2,0,12,0]);
    expect(p.document.parts[3].vertices[0],closeTo(-3,1e-8));
    expect(p.document.parts[3].vertices[4],closeTo(17,1e-8));
  });
  test('unsupported nested welding leaves subtree unwarped',(){
    final a=PuppetGridDeformer612.wrapOuter631(fixture631(),1,1);
    final b=key.write(a,1,shift(3)).changed(2,(r)=>r['welding']=[1]);
    expect(PuppetGridDeformer612.nestedScope631(b,2),false);
    expect(()=>key.write(b,2,shift(2)),throwsFormatException);
    final p=PuppetPose606.evaluate(b,{0:(.5,0.0)});
    expect(p.unsupported,1);expect(p.document.parts[3].vertices,b.parts[3].vertices);
  });
}
