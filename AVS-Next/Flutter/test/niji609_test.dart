import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_mesh609.dart';
import 'package:avs_next/puppet_pose606.dart';

PuppetDocument fixture()=>PuppetDocument.empty('rig').appendImage(0,'Part',Uint8List.fromList([137,80,78,71,13,10,26,10]),10,20).addParameter608(xy:true,signed:true);
void main(){
 test('armed 2D key preserves base mesh, other keys and texture/extension tail',(){
   final a=fixture();final center=PuppetKey609.nearest(a,0,(.49,.51));expect(center.position(a),(.5,.5));
   final b=center.move(a,1,0,3,-2);final edge=const PuppetKey609(0,2,1);final c=edge.move(b,1,2,4,5);
   expect(c.parts[1].vertices,a.parts[1].vertices);expect(c.tail,a.tail);
   expect(center.offsets(c,1),[3,-2,0,0,0,0,0,0]);expect(edge.offsets(c,1),[0,0,0,0,4,5,0,0]);
   final r=PuppetDocument.parse(c.encode());expect(r.parameters[0]['bindings'][0]['values'][1][1][0],[3,-2]);
   final posed=PuppetPose606.evaluate(r,{0:(.5,.5)});expect(posed.unsupported,0);expect(posed.document.parts[1].vertices[0],a.parts[1].vertices[0]+3);
   final d=center.write(r,1,List.filled(8,0.0),unset:true);expect(d.parameters[0]['bindings'][0]['isSet'][1][1],false);expect(edge.offsets(d,1),edge.offsets(r,1));
 });
 test('screen movement inverts rotated/scaled parent transform',(){
   final a=fixture().changed(0,(r)=>r['transform']={'trans':[10.0,20.0,0.0],'rot':[0.0,0.0,0.7],'scale':[2.0,0.5]});
   final f=PuppetMeshFrame609(a.parts[1],const Size(600,400));final p=f.screen(1,2),q=f.screen(4,-3),v=f.localDelta(q-p);expect(v.dx,closeTo(3,1e-9));expect(v.dy,closeTo(-5,1e-9));
 });
 testWidgets('one drag produces exactly one commit; canceled drag does not save',(t)async{
   final a=fixture(),part=a.parts[1];var count=0;Offset? delta;
   await t.pumpWidget(MaterialApp(home:Center(child:SizedBox(width:400,height:300,child:PuppetMesh609(part:part,vertices:part.vertices,editable:true,onMove:(i,v){expect(i,0);count++;delta=v;},onError:(e)=>fail('$e'))))));
   final widget=find.byType(PuppetMesh609),f=PuppetMeshFrame609(part,const Size(400,300));final origin=t.getTopLeft(widget)+f.screen(part.vertices[0],part.vertices[1]);
   final gesture=await t.startGesture(origin);await gesture.moveBy(const Offset(20,20));await gesture.moveBy(const Offset(10,10));await gesture.up();await t.pump();expect(count,1);expect(delta,isNotNull);
   final cancelled=await t.startGesture(origin);await cancelled.moveBy(const Offset(25,25));await cancelled.cancel();await t.pump();expect(count,1);
 });
}
