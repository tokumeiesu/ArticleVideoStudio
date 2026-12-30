import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/avs_language822.dart';
import 'package:avs_next/dock_identity.dart';
import 'package:avs_next/dock_tree.dart';
import 'package:avs_next/floating_docks.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

void main(){
 testWidgets('header close removes active tab only and can close final dock', (tester)async{
   DockNode? root=DockNode.stack(['A','B'],'A');var detached=0;
   await tester.pumpWidget(MaterialApp(home:Scaffold(body:StatefulBuilder(builder:(ctx,setState)=>DockTreeView(root:root,onChanged:(v)=>setState(()=>root=v),onHide:(name)=>setState(()=>root=DockNode.remove(root,name)),onDetach:(_)=>detached++,buildDock:(name)=>Text('body $name'))))));
   await tester.tap(find.byKey(const ValueKey('dock-hide-A')));await tester.pumpAndSettle();
   expect(root?.names,['B']);expect(find.text('body B'),findsOneWidget);expect(detached,0);
   await tester.tap(find.byKey(const ValueKey('dock-hide-B')));await tester.pumpAndSettle();
   expect(root,isNull);expect(find.text('ドックを追加してください'),findsOneWidget);expect(tester.takeException(),isNull);
 });
 testWidgets('floating header close callback does not redock', (tester)async{
   String? hidden;var docked=0;
   await tester.pumpWidget(MaterialApp(home:Scaffold(body:FloatingDockLayer(cards:const [FloatingDock('B',Rect.fromLTWH(40,40,300,250))],base:const SizedBox.expand(),buildDock:(_)=>const Text('body'),docked:const [],onRaise:(_){},onRect:(_,__){},onDock:(_,__,___)=>docked++,onHide:(n)=>hidden=n))));
   await tester.pumpAndSettle();await tester.tap(find.byKey(const ValueKey('dock-hide-B')));await tester.pumpAndSettle();expect(hidden,'B');expect(docked,0);expect(tester.takeException(),isNull);
 });
 test('clamp and resize preserve whole card in workspace',(){
   const area=Size(800,600);
   expect(fitFloatingRect(const Rect.fromLTWH(-40,900,300,250),area),const Rect.fromLTWH(0,350,300,250));
   expect(fitFloatingRect(const Rect.fromLTWH(100,100,900,800),area),const Rect.fromLTWH(0,0,800,600));
   expect(fitFloatingRect(const Rect.fromLTWH(100,100,900,800),const Size(200,160)),const Rect.fromLTWH(0,0,200,160));
   const r=Rect.fromLTWH(100,100,400,300);
   expect(resizeFloatingRect(r,const Offset(500,0),area,-1,0),const Rect.fromLTWH(240,100,260,300));
   expect(resizeFloatingRect(r,const Offset(0,500),area,0,-1),const Rect.fromLTWH(100,180,400,220));
   expect(resizeFloatingRect(r,const Offset(900,900),area,1,1),const Rect.fromLTWH(100,100,700,500));
 });
 testWidgets('floating and fixed overlaps never add theme strip tabs',(tester)async{
   const rect=Rect.fromLTWH(20,20,400,300);
   await tester.pumpWidget(MaterialApp(home:Scaffold(body:FloatingDockLayer(cards:const [FloatingDock('A',rect),FloatingDock('B',rect)],base:const Align(alignment:Alignment.topLeft,child:SizedBox(width:400,height:300,child:ExpressiveDockCard(name:'C',child:Text('fixed')))),docked:const ['C'],buildDock:(name)=>Text('body $name'),onRaise:(_){},onRect:(_,__){},onDock:(_,__,___){}))));
   await tester.pumpAndSettle();
   for(final strip in tester.widgetList<DockThemeStrip>(find.byType(DockThemeStrip))){expect(strip.names,[strip.active]);}
   expect(find.byKey(const ValueKey('dock-tab-A')),findsNothing);
   expect(tester.takeException(),isNull);
 });
 test('header stack priority, left right bottom and free body',(){
   const size=Size(400,300);
   for(final p in [const Offset(2,20),const Offset(200,25),const Offset(398,46)]){expect(dockDropZone(p,size),'tab');}
   expect(dockDropZone(const Offset(20,180),size),'left');
   expect(dockDropZone(const Offset(380,180),size),'right');
   expect(dockDropZone(const Offset(200,290),size),'bottom');
   expect(dockDropZone(const Offset(200,150),size),isNull);
   expect(dockDropZone(const Offset(500,20),size),isNull);
 });
 test('theme strip capacity preserves minimum width when possible',(){
   expect(dockTabCapacity(260,9),5);
   expect(dockTabCapacity(88,2),2);
   expect(dockTabCapacity(20,9),1);
   expect(dockTabCapacity(300,0),0);
 });
 testWidgets('narrow theme strip exposes every hidden dock without horizontal scroll',(tester)async{
   final names=List.generate(12,(i)=>'Dock $i');
   String active=names.first;
   await tester.pumpWidget(MaterialApp(home:Scaffold(body:Center(child:SizedBox(width:260,child:StatefulBuilder(builder:(context,setState)=>DockThemeStrip(names:names,active:active,onActivate:(name)=>setState(()=>active=name))))))));
   expect(find.byType(SingleChildScrollView),findsNothing);
   expect(tester.getSize(find.byKey(const ValueKey('dock-tab-Dock 0'))).width,greaterThanOrEqualTo(44));
   expect(tester.getSize(find.byKey(const ValueKey('dock-tab-overflow'))).height,12);
   await tester.tap(find.byKey(const ValueKey('dock-tab-overflow')));await tester.pumpAndSettle();
   await tester.ensureVisible(find.text('Dock 11'));await tester.tap(find.text('Dock 11'));await tester.pumpAndSettle();
   expect(active,'Dock 11');expect(tester.takeException(),isNull);
   await tester.tap(find.byKey(const ValueKey('dock-tab-Dock 0')));await tester.pumpAndSettle();
   expect(active,'Dock 0');
 });
 testWidgets('overlap does not push the body down and tab tap never detaches',(tester)async{
   var tabs=['A'];var active='A';var detached=0;
   await tester.pumpWidget(MaterialApp(home:Scaffold(body:StatefulBuilder(builder:(context,update)=>Column(children:[TextButton(onPressed:()=>update(()=>tabs=['A','B']),child:const Text('stack')),Expanded(child:ExpressiveDockCard(name:active,tabs:tabs,onActivate:(v)=>update(()=>active=v),onDetach:()=>detached++,onDetachAt:(_)=>detached++,child:const Center(child:Text('body'))))])))));
   final before=tester.getTopLeft(find.text('body'));await tester.tap(find.text('stack'));await tester.pumpAndSettle();expect(tester.getTopLeft(find.text('body')),before);
   await tester.tap(find.byKey(const ValueKey('dock-tab-B')));await tester.pumpAndSettle();expect(active,'B');expect(detached,0);expect(tester.getTopLeft(find.text('body')),before);
 });
 testWidgets('hover label itself activates a fixed tab without moving the card',(tester)async{
   var root=DockNode.stack(['A','B'],'A');
   await tester.pumpWidget(MaterialApp(home:Scaffold(body:StatefulBuilder(builder:(ctx,setState)=>DockTreeView(root:root,onChanged:(v)=>setState(()=>root=v),buildDock:(n)=>Center(child:Text('body $n')))))));
   final before=tester.getTopLeft(find.text('body A'));
   final mouse=await tester.createGesture(kind:PointerDeviceKind.mouse);await mouse.addPointer(location:tester.getCenter(find.byKey(const ValueKey('dock-tab-B'))));
   await tester.pumpAndSettle();final label=find.byKey(const ValueKey('dock-hover-B'));expect(label,findsOneWidget);
   await mouse.moveTo(tester.getCenter(label));await tester.pump(const Duration(milliseconds:250));expect(label,findsOneWidget);
   await tester.tap(label);await tester.pumpAndSettle();expect(root.name,'B');expect(tester.getTopLeft(find.text('body B')),before);await mouse.removePointer();expect(tester.takeException(),isNull);
 });
 testWidgets('floating header drag redocks on fixed title zone',(tester)async{
   const rect=Rect.fromLTWH(400,180,300,250);String? destination,zone;
   await tester.pumpWidget(MaterialApp(home:Scaffold(body:FloatingDockLayer(cards:const [FloatingDock('B',rect)],docked:const ['A'],base:const Align(alignment:Alignment.topLeft,child:SizedBox(width:350,height:450,child:ExpressiveDockCard(name:'A',child:Text('fixed')))),buildDock:(_)=>const Text('floating'),onRaise:(_){},onRect:(_,__){},onDock:(_,target,side){destination=target;zone=side;}))));
   await tester.pumpAndSettle();final start=tester.getCenter(find.text('B'));
   await tester.dragFrom(start,const Offset(170,30)-start);await tester.pumpAndSettle();expect(destination,'A');expect(zone,'tab');expect(tester.takeException(),isNull);
 });
 test('layout validation and ordered round trip',(){
   const cards=[FloatingDock('B',Rect.fromLTWH(5,10,300,300)),FloatingDock('A',Rect.fromLTWH(20,40,400,300))];
   final raw=cards.map((f)=>f.toJson()).toList();
   expect(FloatingDock.parse(raw,['A','B']).map((f)=>f.toJson()).toList(),raw);
   expect(()=>FloatingDock.parse([raw.first,raw.first],['A','B']),throwsFormatException);
   expect(()=>FloatingDock.parse(raw,['A']),throwsFormatException);
   expect(()=>FloatingDock.parse([{...raw.first,'width':double.nan}],['A','B']),throwsFormatException);
 });
 test('detach and redock never duplicate, center or edge',(){
   final tree=DockNode.initial(['A','B','C'],2)!;
   final docked=DockNode.remove(tree,'B')!;
   expect(docked.names,['A','C']);
   final tab=docked.insert('B','A','tab');
   expect(tab.names,['A','B','C']);expect(tab.first!.name,'B');
   expect(tab.insert('B','A','left'),same(tab));
   expect(docked.insert('B','invalid','tab'),same(docked));
   final edge=docked.insert('B','A','right');
   expect(edge.first!.axis,'horizontal');expect(edge.names.toSet(),{'A','B','C'});
 });
 testWidgets('floating card movement, resize, raising and return callback',(tester)async{
   var cards=[const FloatingDock('A',Rect.fromLTWH(15,15,300,250)),const FloatingDock('B',Rect.fromLTWH(170,100,350,300))];
   String? returned;
   await tester.pumpWidget(MaterialApp(home:Scaffold(body:StatefulBuilder(builder:(ctx,setState)=>FloatingDockLayer(cards:cards,base:const ColoredBox(color:Colors.grey),docked:const ['C'],
     buildDock:(name)=>Center(child:Text('body $name')),
     onRaise:(name)=>setState((){final i=cards.indexWhere((f)=>f.name==name);cards=[...cards.where((f)=>f.name!=name),cards[i]];}),
     onRect:(name,rect)=>setState(()=>cards=[for(final f in cards)f.name==name?FloatingDock(name,rect):f]),
     onDock:(name,target,side)=>setState((){returned=name;cards=cards.where((f)=>f.name!=name).toList();}))))));
   await tester.pumpAndSettle();
   await tester.tap(find.text('A'));await tester.pumpAndSettle();expect(cards.last.name,'A');
   await tester.drag(find.text('A'),const Offset(45,25));await tester.pumpAndSettle();expect(cards.last.rect.left,greaterThan(15));
   final grip=find.byKey(const ValueKey('float-resize-A-1-1'));
   await tester.drag(grip,const Offset(50,40));await tester.pumpAndSettle();expect(cards.last.rect.width,greaterThan(300));
   final title=find.text('A');
   await tester.tap(title);await tester.pump(const Duration(milliseconds:60));await tester.tap(title);await tester.pumpAndSettle();
   expect(returned,'A');expect(find.text('body A'),findsNothing);expect(find.text('body B'),findsOneWidget);expect(tester.takeException(),isNull);
 });
 testWidgets('dock headers localize built-in and numbered slot titles while preserving external titles',(tester)async{
   Widget host(Locale locale)=>MaterialApp(
     locale:locale,
     supportedLocales:avsLocales822,
     localizationsDelegates:const [AvsUi822.delegate,...GlobalMaterialLocalizations.delegates],
     home:Scaffold(body:FloatingDockLayer(
       titles:const {'ext.custom':'カスタム外部ドック'},
       cards:const [FloatingDock(secondaryPreviewDock,Rect.fromLTWH(20,20,300,220)),FloatingDock('ext.custom',Rect.fromLTWH(40,260,300,220))],
       docked:const ['タイムライン','素材プール',secondaryTimelineDock],
       base:const Row(children:[
         Expanded(child:ExpressiveDockCard(name:'タイムライン',tabs:['タイムライン','素材プール',secondaryTimelineDock],child:Text('tl'))),
       ]),
       buildDock:(name)=>Text('body $name'),
       onRaise:(_){},onRect:(_,__){},onDock:(_,__,___){},
     )),
   );
   await tester.pumpWidget(host(const Locale('en')));await tester.pumpAndSettle();
   expect(find.text('Timeline'),findsOneWidget);
   expect(find.text('Preview 2'),findsOneWidget);
   expect(find.text('カスタム外部ドック'),findsOneWidget);
   expect(find.text('タイムライン'),findsNothing);
   expect(find.bySemanticsLabel('Media Pool'),findsOneWidget);
   expect(find.bySemanticsLabel('Timeline 2'),findsOneWidget);
   await tester.pumpWidget(host(const Locale('ja')));await tester.pumpAndSettle();
   expect(find.text('タイムライン'),findsOneWidget);
   expect(find.text('プレイビュー 2'),findsOneWidget);
   expect(find.text('カスタム外部ドック'),findsOneWidget);
   expect(find.bySemanticsLabel('素材プール'),findsOneWidget);
   expect(find.bySemanticsLabel('タイムライン 2'),findsOneWidget);
 });
}
