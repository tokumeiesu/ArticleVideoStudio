import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_path614.dart';
import 'package:avs_next/puppet_path_nested671.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/niji_live_rig641.dart';
import 'package:avs_next/puppet_path_bake692.dart';
import 'niji614_test.dart' show fixture;

PuppetDocument mixed708(bool outerDynamic){
  var doc=fixture().wrapOuterPath671(1);
  for(final i in [1,2]){doc=doc.changed(i,(r){r['vertices']=[-10.0,0.0,10.0,0.0];r['transform']={'trans':[0.0,0.0,0.0],'rot':[0.0,0.0,0.0],'scale':[1.0,1.0]};});}
  const key=PuppetKey609(0,1,0);
  doc=PuppetPath614.switchDynamic689(doc,outerDynamic?1:2,true);
  doc=key.write(doc,outerDynamic?2:1,[3,4,3,4]);
  doc=key.write(doc,outerDynamic?1:2,[10,-10,-10,10]);
  return doc;
}
void main(){
  for(final outerDynamic in [false,true]){
    test('mixed order is static translation then dynamic rotation, outerDynamic=$outerDynamic',(){
      final doc=mixed708(outerDynamic),saved=doc.encode();
      expect(PuppetPathNested671.mixedScope708(doc,1),true);
      expect(NijiLiveRig641.validate(doc).paths,2);
      final pose=PuppetPose606.evaluate(doc,{0:(.5,0.0)});
      expect(pose.unsupported,0);expect(pose.pathCurve668[3],isNotNull);
      expect(pose.pathCurve668[3]!.parent688,isNull);
      final original=doc.parts[3],next=pose.document.parts[3];
      // Both Path matrices are identity relative to the same root. Compare
      // in the dynamic Path's space, not the leaf's possibly translated space.
      final path=doc.parts[outerDynamic?1:2];
      for(var i=0;i<original.vertices.length;i+=2){
        final a=PuppetPath614.into(original.matrix,path.matrix,Offset(original.vertices[i],original.vertices[i+1]));
        final b=PuppetPath614.into(next.matrix,path.matrix,Offset(next.vertices[i],next.vertices[i+1]));
        expect(b.dx,closeTo(-a.dy-4,1e-6));expect(b.dy,closeTo(a.dx+3,1e-6));
      }
      expect(doc.encode(),saved);expect(PuppetPathBake692.allowed(doc,1),false);
      final reverted=PuppetPath614.switchDynamic689(doc,outerDynamic?1:2,false);
      expect(PuppetPathNested671.scope(reverted,1),true);
    });
  }
  test('unsupported mixed driver and same-stage dynamic trees are rejected atomically',(){
    final doc=mixed708(false),physics=doc.changed(2,(r)=>r['physics']={'type':'Unsupported'});
    expect(PuppetPathNested671.mixedScope708(physics,1),false);
    expect(PuppetPose606.evaluate(physics,{0:(.5,0.0)}).unsupported,1);
    expect(()=>NijiLiveRig641.validate(physics),throwsFormatException);
    expect(()=>PuppetPath614.switchDynamic689(doc,1,true),throwsFormatException);
  });
}
