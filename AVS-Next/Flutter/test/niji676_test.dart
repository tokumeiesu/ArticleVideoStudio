import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/niji_vmc676.dart';
import 'package:avs_next/puppet_auto_physics671.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_physics637.dart';
import 'niji637_test.dart' as physics;

List<int> text(String s){final b=[...utf8.encode(s),0];while(b.length%4!=0){b.add(0);}return b;}
List<int> f(double x)=>(ByteData(4)..setFloat32(0,x)).buffer.asUint8List();
List<int> w(int x)=>(ByteData(4)..setUint32(0,x)).buffer.asUint8List();
Uint8List blend(String name,double x)=>Uint8List.fromList([...text('/VMC/Ext/Blend/Val'),...text(',sf'),...text(name),...f(x)]);
Uint8List bone(List<double> v)=>Uint8List.fromList([...text('/VMC/Ext/Bone/Pos'),...text(',sfffffff'),...text('Head'),for(final x in v)...f(x)]);
void main(){
  test('VMC bundle decodes source names and nijiexpose quaternion axes',(){
    final a=blend('EyeBlink',.25),b=bone([1,2,3,0.5,0,0,math.sqrt(.75)]);
    final pack=Uint8List.fromList([...text('#bundle'),...w(0),...w(1),...w(a.length),...a,...w(b.length),...b]);
    final signals=NijiVmc676.decode(pack);expect(signals['Blendshape:EyeBlink'],.25);expect(signals['BonePosY:Head'],2);expect(signals['BoneRotPitch:Head'],closeTo(60,.0001));expect(signals['BoneRotYaw:Head'],closeTo(0,.0001));
    expect(()=>NijiVmc676.decode(Uint8List.sublistView(pack,0,pack.length-1)),throwsFormatException);
    expect(()=>NijiVmc676.decode(blend('EyeBlink',double.nan)),throwsFormatException);
    expect(()=>NijiVmc676.decode(bone([1,2,3,0,0,0,0])),throwsFormatException);
  });
  test('four fixed sides and two-end option preserve corresponding fixed vertices',(){
    final a=physics.fixture().subdivide(1).subdivide(1).subdivide(1),part=a.parts[1];
    for(final e in PuppetAutoPhysics671.directions.entries){
      for(final two in [false,true]){
        final b=PuppetAutoPhysics671.create(a,1,'sheet',direction:e.key,twoEnds:two),o=PuppetKey609(0,2,1).offsets(b,1),world=part.worldVertices;
        final projection=[for(var i=0;i<world.length;i+=2)world[i]*e.value.$1+world[i+1]*e.value.$2];
        final lo=projection.reduce(math.min),hi=projection.reduce(math.max);
        for(var i=0;i<projection.length;i++){if(projection[i]==lo||(two&&projection[i]==hi)){expect(o[i*2],0);expect(o[i*2+1],0);}}
        expect(o.any((v)=>v.abs()>1e-8),true);expect(b.parts[1].vertices,part.vertices);
      }
    }
  });
  test('batch uses UUID after insertion and fails atomically',(){
    final png=Uint8List.fromList([137,80,78,71,13,10,26,10]);
    final a=PuppetDocument.empty('batch').addNode(0,'Group').appendImage(1,'Cloth',png,40,100).appendImage(0,'Hair',png,20,100);
    final b=a.subdivide(2).subdivide(2).subdivide(3).subdivide(3);
    final first=b.parts[2].raw['uuid'] as int,second=b.parts[3].raw['uuid'] as int;
    final before=b.encode();
    final c=PuppetAutoPhysics671.createMany(b,{first:('sheet','top',false),second:('hair','bottom',false)});
    expect(c.parameters.length,2);expect(c.parameters.map((p)=>(p['bindings'] as List).single['node']),[first,second]);
    expect(c.parts.where((p)=>p.raw['type']=='SimplePhysics').map((p)=>PuppetPhysics637.target(c,p)).toSet(),{0,1});
    expect(()=>PuppetAutoPhysics671.createMany(b,{first:('sheet','top',false),second:('invalid','top',false)}),throwsFormatException);expect(b.encode(),before);
    expect(PuppetDocument.parse(c.encode()).tail,b.tail);
  });
}
