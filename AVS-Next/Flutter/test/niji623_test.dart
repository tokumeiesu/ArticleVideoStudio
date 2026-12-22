import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_depth619.dart';
import 'package:avs_next/puppet_depth_batch623.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_pose606.dart';
PuppetDocument fixture({bool xy=true})=>PuppetDepth619.write(PuppetDocument.empty('rig').appendImage(0,'Part',Uint8List.fromList([137,80,78,71,13,10,26,10]),10,20).wrapGrid613(1,1).addParameter608(xy:xy,signed:true),1,[0,1,0,1]);
void main(){
  test('asymmetric parameter axes and unsigned defaults',(){
    final a=PuppetAxis606(-2,6,2,[0,.25,.5,.75,1]);
    expect(a.points.map((v)=>PuppetDepthBatch623.factor(a,v)),[-1,-.5,0,.5,1]);
    final b=PuppetAxis606(0,1,0,[0,.25,1]);expect(b.points.map((v)=>PuppetDepthBatch623.factor(b,v)),[0,.25,1]);
  });
  test('all 2D keys filled; authored key and original source preserved',(){
    const old=PuppetKey609(0,0,0),neutral=PuppetKey609(0,1,1);
    final a=old.write(fixture(),1,List<double>.filled(8,1));
    final (b,w,k)=PuppetDepthBatch623.write(a,0,1,yaw:.4,pitch:.3);
    expect(w,8);expect(k,1);expect(old.offsets(b,1),List.filled(8,1));expect(neutral.offsets(b,1),List.filled(8,0));
    for(var x=0;x<3;x++){for(var y=0;y<3;y++){final key=PuppetKey609(0,x,y);expect(key.binding(b,1)!['isSet'][x][y],true);}}
    expect(b.tail,a.tail);expect(b.parts[2].vertices,a.parts[2].vertices);expect(PuppetDepth619.read(b.parts[1]),[0,1,0,1]);
    final parsed=PuppetDocument.parse(b.encode());expect(PuppetPose606.evaluate(parsed,{0:(.8,.7)}).unsupported,0);
    final (same,zero,all)=PuppetDepthBatch623.write(b,0,1,yaw:0,pitch:0);expect(identical(same,b),true);expect(zero,0);expect(all,9);
  });
  test('1D generation and explicit replacement',(){
    final a=fixture(xy:false);final (b,w,k)=PuppetDepthBatch623.write(a,0,1,yaw:.4,pitch:.2);
    expect(w,3);expect(k,0);expect(const PuppetKey609(0,1,0).offsets(b,1),List.filled(8,0));
    final (c,w2,k2)=PuppetDepthBatch623.write(b,0,1,yaw:0,pitch:0,replace:true);expect(w2,3);expect(k2,0);expect(const PuppetKey609(0,2,0).offsets(c,1),List.filled(8,0));
  });
  test('unsupported depth metadata and nonfinite angle rejected',(){
    final a=fixture();expect(()=>PuppetDepthBatch623.write(a,0,1,yaw:double.nan,pitch:0),throwsFormatException);
    expect(()=>PuppetDepthBatch623.write(a.changed(1,(r)=>r['depthOps']=[]),0,1,yaw:0,pitch:0),throwsFormatException);
  });
}
