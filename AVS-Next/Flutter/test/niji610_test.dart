import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_mesh610.dart';
import 'package:avs_next/puppet_topology610.dart';
import 'package:avs_next/puppet_hierarchy610.dart';
import 'package:avs_next/puppet_keys609.dart';
PuppetDocument fixture()=>PuppetDocument.empty('rig').appendImage(0,'Part',Uint8List.fromList([137,80,78,71,13,10,26,10]),10,20);
void main(){
 test('triangle insertion interpolates UVs; deletion remaps faces and preserves binary tail',(){final a=fixture();final b=PuppetTopology610.insert(a,1,const Offset(-2,-3));expect(b.parts[1].vertices.length,10);expect(b.parts[1].indices.length,12);final uv=puppetNumbers(b.parts[1].mesh!['uvs']);expect(uv[8],closeTo(.3,1e-8));expect(uv[9],closeTo(.35,1e-8));final c=PuppetTopology610.remove(b,1,{4});expect(c.parts[1].indices,[2,1,3]);expect(c.tail,a.tail);expect(PuppetDocument.parse(c.encode()).parts[1].vertices,a.parts[1].vertices);});
 test('topology guard refuses armed bindings',(){final a=fixture().addParameter608(xy:false,signed:true);final b=const PuppetKey609(0,1,0).move(a,1,0,2,0);expect(PuppetTopology610.allowed(b,1),false);expect(()=>PuppetTopology610.remove(b,1,{0}),throwsFormatException);});
 test('lasso supports concave shape',(){final p=[const Offset(0,0),const Offset(10,0),const Offset(10,3),const Offset(3,3),const Offset(3,10),const Offset(0,10)];expect(PuppetMesh610.contains(p,const Offset(1,9)),true);expect(PuppetMesh610.contains(p,const Offset(6,6)),false);});
 test('reparent retains 2D world matrix and rejects cycles',(){final a=fixture().addNode(0,'Group').changed(2,(r)=>r['transform']={'trans':[10.0,20.0,0.0],'rot':[0.0,0.0,.3],'scale':[2.0,2.0]});final b=PuppetHierarchy610.move(a,1,2);final p=b.parts.last;expect(p.name,'Part');expect(p.parent,1);for(var i=0;i<6;i++)expect(p.matrix[i],closeTo(a.parts[1].matrix[i],1e-8));expect(PuppetHierarchy610.canMove(b,1,2),false);expect(b.tail,a.tail);});
 testWidgets('select all then drag commits all vertices once',(t)async{final a=fixture();var calls=0;Set<int>? ids;await t.pumpWidget(MaterialApp(home:Scaffold(body:Center(child:SizedBox(width:500,height:450,child:PuppetMesh610(part:a.parts[1],vertices:a.parts[1].vertices,editable:true,topology:true,onMove:(s,v){calls++;ids=s;},onInsert:(_){},onDelete:(_){},onError:(e)=>fail('$e')))))));await t.tap(find.byTooltip('全選択'));await t.pump();final area=find.descendant(of:find.byType(PuppetMesh610),matching:find.byType(GestureDetector)).last;final rect=t.getRect(area);final scale=(rect.height-32)/20;final start=rect.center+Offset(-5*scale,-10*scale);final g=await t.startGesture(start);await g.moveBy(const Offset(22,18));await g.moveBy(const Offset(10,10));await g.up();await t.pump();expect(calls,1);expect(ids,{0,1,2,3});});
}
