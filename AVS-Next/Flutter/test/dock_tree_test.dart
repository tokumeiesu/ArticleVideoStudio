import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/dock_tree.dart';
DockNode sampleTree()=>DockNode.branch('vertical',.5,
  DockNode.branch('horizontal',.67,DockNode.branch('horizontal',.5,const DockNode.leaf('A'),const DockNode.leaf('B')),const DockNode.leaf('C')),
  DockNode.branch('horizontal',.65,const DockNode.leaf('D'),const DockNode.leaf('E')));
DockNode transpose(DockNode n)=>n.leaf?n:DockNode.branch(n.axis=='horizontal'?'vertical':'horizontal',n.ratio,transpose(n.first!),transpose(n.second!));
void main(){
 test('slightly misaligned neighbours resize locally in all four directions',(){
   for(final direction in ['top','bottom','left','right']){
     final horizontal=direction=='left'||direction=='right';
     final before=direction=='top'||direction=='left';
     final size=horizontal?const Size(900,1500):const Size(1500,900);
     final tree=horizontal?transpose(sampleTree()):sampleTree();
     final old=dockLeafRects(tree,size);
     final changed=resizeDockEdge(tree,size,before?'E':'C',direction,before?-100:100);
     final next=dockLeafRects(changed,size);
     double extent(Rect r)=>horizontal?r.width:r.height;
     expect(changed.names.toSet(),tree.names.toSet());expect(changed.names.length,5);
     expect(extent(next[before?'E':'C']!),greaterThan(extent(old[before?'E':'C']!)+90));
     expect(extent(next['A']!),closeTo(extent(old['A']!),1));
     expect(extent(next['D']!),closeTo(extent(old['D']!),1));
     expect(next['A']!.overlaps(next['E']!),isFalse);
     expect(DockNode.parse(changed.toJson(),tree.names)!.toJson(),changed.toJson());
   }
 });
 test('large mismatch falls back to shared divider without deleting any dock',(){
   const a=DockNode.leaf('A'),b=DockNode.leaf('B'),c=DockNode.leaf('C');
   const tree=DockNode.branch('vertical',.5,a,DockNode.branch('horizontal',.5,b,c));
   final moved=resizeDockEdge(tree,const Size(1200,900),'C','top',-80);
   expect(moved.axis,'vertical');expect(moved.names,tree.names);expect(moved.ratio,lessThan(.5));
 });
 testWidgets('fixed title drag immediately produces a free drop',(tester)async{
   String? detached;Offset? drop;
   await tester.pumpWidget(MaterialApp(home:Scaffold(body:DockTreeView(root:const DockNode.leaf('A'),onChanged:(_){},buildDock:(_)=>const SizedBox.expand(),onFreeDrop:(name,point){detached=name;drop=point;}))));
   final title=find.byKey(const ValueKey('dock-header-A'));
   await tester.tap(title);await tester.pumpAndSettle();expect(detached,isNull);
   await tester.drag(title,const Offset(90,180));await tester.pumpAndSettle();
   expect(detached,'A');expect(drop,isNotNull);expect(tester.takeException(),isNull);
 });
 testWidgets('local top edge drag uses the shared topology',(tester)async{
   await tester.binding.setSurfaceSize(const Size(1500,900));addTearDown(()=>tester.binding.setSurfaceSize(null));
   var tree=sampleTree();
   await tester.pumpWidget(MaterialApp(home:Scaffold(body:StatefulBuilder(builder:(context,setState)=>DockTreeView(root:tree,onChanged:(n)=>setState(()=>tree=n),buildDock:(n)=>Text('body $n'))))));
   final before=dockLeafRects(tree,const Size(1500,900));
   await tester.drag(find.byKey(const ValueKey('dock-edge-E-top')),const Offset(0,-100));await tester.pumpAndSettle();
   final after=dockLeafRects(tree,const Size(1500,900));
   expect(after['E']!.height,greaterThan(before['E']!.height));expect(after['A']!.height,closeTo(before['A']!.height,1));expect(tester.takeException(),isNull);
 });
 test('arbitrary nested split, ratio, serialization and pruning',(){
   final n=DockNode.initial(['A','B','C'],2)!;
   final moved=n.move('C','A','bottom');
   expect(moved.names,['A','C','B']);expect(moved.axis,'horizontal');expect(moved.first!.axis,'vertical');
   final resized=moved.resize('',.7);expect(resized.ratio,.7);
   expect(DockNode.parse(resized.toJson(),['A','B','C'])!.toJson(),resized.toJson());
   expect(DockNode.sync(resized,['B','C'])!.names,['C','B']);
   expect(DockNode.sync(resized,['A','B','C','D'])!.names,['A','C','B','D']);
   expect(()=>DockNode.parse({'axis':'horizontal','ratio':.5,'first':{'dock':'A'},'second':{'dock':'A'}},['A','B']),throwsFormatException);
   expect(()=>DockNode.parse({'dock':'A'},['A','B']),throwsFormatException);
   expect(()=>DockNode.parse({'axis':'horizontal','ratio':.99,'first':{'dock':'A'},'second':{'dock':'B'}},['A','B']),throwsFormatException);
   expect(dockTreeMinHeight(resized,300),680);expect(dockTreeMinHeight(resized,1000),450);
 });
 test('tab grouping, active state, detach, pruning and malformed layout rejection',(){
   final initial=DockNode.initial(['A','B','C'],2)!;
   final grouped=initial.move('C','A','tab');
   expect(grouped.names,['A','C','B']);expect(grouped.first!.name,'C');
   final active=grouped.activate('A');expect(active.first!.name,'A');
   expect(DockNode.parse(active.toJson(),['A','B','C'])!.toJson(),active.toJson());
   final detached=active.move('C','A','bottom');expect(detached.first!.axis,'vertical');
   expect(detached.names,['A','C','B']);
   expect(DockNode.sync(grouped,['A','B'])!.first!.tabs,isNull);
   expect(()=>DockNode.parse({'tabs':['A','A'],'active':'A'},['A']),throwsFormatException);
   expect(()=>DockNode.parse({'tabs':['A','B'],'active':'C'},['A','B']),throwsFormatException);
   expect(()=>DockNode.parse({'tabs':['A','B'],'active':'A'},['A','B','C']),throwsFormatException);
 });
 testWidgets('only active dock mounted and tabs switch', (tester)async{
   var root=DockNode.stack(['A','B'],'A');
   await tester.pumpWidget(MaterialApp(home:Scaffold(body:StatefulBuilder(builder:(ctx,setState)=>DockTreeView(root:root,onChanged:(v)=>setState(()=>root=v),buildDock:(name)=>Text('content $name'))))));
   expect(find.text('content A'),findsOneWidget);expect(find.text('content B'),findsNothing);
   await tester.tap(find.byKey(const ValueKey('dock-tab-B')));await tester.pumpAndSettle();
   expect(root.name,'B');expect(find.text('content B'),findsOneWidget);expect(find.text('content A'),findsNothing);
   expect(tester.takeException(),isNull);
 });
 testWidgets('nested layout and direct splitter resize', (tester)async{
   var root=DockNode.initial(['A','B'],2)!;
   await tester.pumpWidget(MaterialApp(home:Scaffold(body:Center(child:SizedBox(width:700,height:550,child:StatefulBuilder(builder:(ctx,setState)=>DockTreeView(root:root,onChanged:(v)=>setState(()=>root=v),buildDock:(name)=>Text(name))))))));
   final grip=find.byKey(const ValueKey('split-'));expect(grip,findsOneWidget);
   final before=root.ratio;await tester.drag(grip,const Offset(60,0));await tester.pump();expect(root.ratio,greaterThan(before));
   expect(tester.takeException(),isNull);
 });
}
