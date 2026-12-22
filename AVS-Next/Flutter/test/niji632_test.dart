import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_grid_deformer612.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'niji631_test.dart' show fixture631,key,shift;

void main(){
  test('dynamic parent samples child own offset before propagating',(){
    final a=PuppetGridDeformer612.wrapOuter631(fixture631(),1,1);
    final b=key.write(key.write(a,1,[0,0,10,0,0,0,10,0]),2,shift(2));
    final c=b.changed(1,(r)=>r['dynamic']=true);
    final p=PuppetPose606.evaluate(c,{0:(.5,0.0)});
    expect(p.unsupported,0);expect(p.gridOffsets631[2],[4,0,12,0,4,0,12,0]);
    expect(p.document.parts[3].vertices[0],closeTo(-1,1e-8));
    expect(c.parts[3].vertices[0],-5);expect(c.parts[2].raw,b.parts[2].raw);
    expect(PuppetGridDeformer612.canDragNested632(c,2),false);
    expect(PuppetGridDeformer612.canDragNested632(c,1),true);
  });
  test('dynamic inner grid samples already posed leaf',(){
    final a=PuppetGridDeformer612.wrapOuter631(fixture631(),1,1);
    final b=key.write(key.write(key.write(a,1,[0,0,10,0,0,0,10,0]),2,shift(2)),3,shift(2));
    final c=b.changed(2,(r)=>r['dynamic']=true);
    final p=PuppetPose606.evaluate(c,{0:(.5,0.0)});
    final q=PuppetPose606.evaluate(b,{0:(.5,0.0)});
    expect(p.unsupported,0);expect(q.unsupported,0);
    expect(p.document.parts[3].vertices[0],closeTo(1,1e-8));
    expect(q.document.parts[3].vertices[0],closeTo(-1,1e-8));
  });
  test('adding identity outer grid preserves existing dynamic pose',(){
    final a=key.write(key.write(fixture631(),1,[0,0,10,0,0,0,10,0]),2,shift(2)).changed(1,(r)=>r['dynamic']=true);
    final b=PuppetGridDeformer612.wrapOuter631(a,1,1);
    final p=PuppetPose606.evaluate(a,{0:(.5,0.0)}),q=PuppetPose606.evaluate(b,{0:(.5,0.0)});
    expect(q.unsupported,0);expect(q.document.parts[3].vertices,p.document.parts[2].vertices);
    expect(b.parts[2].raw,a.parts[1].raw);expect(b.parameters,a.parameters);expect(b.tail,a.tail);
  });
  test('invalid dynamic type is rejected without applying parent subtree',(){
    final a=PuppetGridDeformer612.wrapOuter631(fixture631(),1,1);
    final b=key.write(a,1,shift(3)).changed(2,(r)=>r['dynamic']='true');
    expect(PuppetGridDeformer612.nestedScope631(b,2),false);
    final p=PuppetPose606.evaluate(b,{0:(.5,0.0)});
    expect(p.unsupported,1);expect(p.document.parts[3].vertices,b.parts[3].vertices);
  });
}
