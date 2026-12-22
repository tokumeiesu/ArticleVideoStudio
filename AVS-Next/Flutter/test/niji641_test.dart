import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_grid_deformer612.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_bone625.dart';
import 'package:avs_next/puppet_physics637.dart';
import 'package:avs_next/niji_live607.dart';
import 'package:avs_next/niji_live_rig641.dart';
import 'package:avs_next/niji_live_physics640.dart';
import 'package:avs_next/niji_session607.dart';

PuppetDocument base641()=>PuppetDocument.empty('live rig').appendImage(0,'Part',base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAQAAAAECAYAAACp8Z5+AAAAEklEQVR4nGO4YKDwHxkzkC4AAH54IfF7HdrcAAAAAElFTkSuQmCC'),20,40);
PuppetDocument keys641(PuppetDocument doc,int index,int n,double amplitude){
  for(var x=0;x<3;x++){doc=PuppetKey609(0,x,0).write(doc,index,[for(var i=0;i<n;i++)...[(x-1)*amplitude,0.0]]);}
  return doc;
}
PuppetDocument grid641()=>keys641(base641().wrapGrid613(1,1).addParameter608(xy:false,signed:true),1,4,3);
PuppetDocument path641(bool spline)=>keys641(base641().wrapPath616(1,3,spline:spline).addParameter608(xy:false,signed:true),1,3,4);
void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  test('shared evaluator applies direct Grid and Bezier/Spline in live pose',(){
    for(final doc in [grid641(),path641(false),path641(true)]){
      final rig=NijiLiveRig641.validate(doc),session=NijiLivePhysics640(doc);
      expect(rig.grids+rig.paths,1);expect(session.activeCount,0);
      final pose=session.evaluate({0:(1.0,0.0)},0),delta=rig.grids==1?3:4;
      expect(pose.unsupported,0);expect(pose.document.parts[2].vertices[0],closeTo(doc.parts[2].vertices[0]+delta,1e-7));
    }
  });
  test('nested dynamic Grid with baked skeleton metadata and unchanged source',(){
    var doc=PuppetGridDeformer612.wrapOuter631(grid641(),1,1).changed(1,(r)=>r['dynamic']=true);
    doc=keys641(doc,1,4,2);doc=PuppetBone625.addRoot(doc,0);doc=PuppetBone625.standard(doc,doc.parts.last.index);
    final before=doc.encode(),rig=NijiLiveRig641.validate(doc),pose=NijiLivePhysics640(doc).evaluate({0:(1.0,0.0)},0);
    expect(rig.grids,2);expect(rig.bones,19);expect(pose.unsupported,0);
    expect(pose.document.parts[3].vertices[0],closeTo(doc.parts[3].vertices[0]+5,1e-7));expect(doc.encode(),before);
  });
  test('accept sparse nondefault key and reject invalid unkeyed hierarchy before streaming',(){
    final doc=grid641(),sparse=const PuppetKey609(0,2,0).write(doc,1,List<double>.filled(8,0),unset:true);
    expect(NijiLiveRig641.validate(sparse).grids,1);expect(NijiLivePhysics640(sparse).evaluate({0:(1.0,0.0)},0).unsupported,0);
    final invalid=base641().wrapPath616(1,3).changed(1,(r){r['dynamic_deformation']=true;r['physics']={'type':'Unsupported'};});
    expect(()=>NijiLiveRig641.validate(invalid),throwsFormatException);
    final mixed=PuppetGridDeformer612.wrapOuter631(grid641(),1,1).changed(2,(r){r['type']='PathDeformer';r['vertices']=[0.0,0.0,1.0,1.0];r['curve_type']=0;});
    expect(()=>NijiLiveRig641.validate(mixed),throwsFormatException);
  });
  test('physics driver can animate a supported Grid binding',(){
    var doc=grid641().addParameter608(xy:false,signed:true);doc=PuppetPhysics637.create(doc,0,parameter:0);
    final id=doc.parts.last.raw['uuid'];doc=doc.editRoot((r){(r['param'] as List)[1]['bindings']=[{'node':id,'param_name':'transform.t.x','interpolate_mode':'Linear','isSet':[[true],[true],[true]],'values':[[-30.0],[0.0],[30.0]]}];});
    NijiLiveRig641.validate(doc);final s=NijiLivePhysics640(doc),input=NijiSession607(doc).defaults();s.validate();
    s.evaluate(input,0);final moved={...input,1:(1.0,0.0)};
    final a=s.evaluate(moved,33000),b=s.evaluate(moved,66000);
    expect(a.unsupported,0);expect(b.unsupported,0);expect(a.document.parts[2].vertices,isNot(b.document.parts[2].vertices));
  });
  test('live source produces actual transparent RGBA with changing Grid pose',()async{
    final dir=await Directory.systemTemp.createTemp('avs641-');NijiLive607? source;
    try{final file=File('${dir.path}/test.inp');await file.writeAsBytes(grid641().encode());final live=await NijiLive607.open(file.path);source=live;
      final a=await live.frame();live.setParameter(0,(1.0,0.0));final b=await live.frame();
      expect(a.length,768*432*4);expect(b.length,a.length);expect(a[3],0);expect(b[3],0);expect(b,isNot(a));
      expect(identical(await live.frame(),b),true);
    }finally{source?.dispose();await dir.delete(recursive:true);}
  });
}
