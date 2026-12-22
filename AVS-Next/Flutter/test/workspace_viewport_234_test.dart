import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/dock_tree.dart';
import 'package:avs_next/expressive_theme.dart';
import 'package:avs_next/floating_docks.dart';
import 'package:avs_next/wide_dock_toolbar.dart';

void main(){
  test('viewport fit preserves every dock and selected tab at five viewport sizes',(){
    final names=['A','B','C','D','E','F','G','H','タイムライン','音楽トランスポート'];
    final root=DockNode.initial(names,3)!;final original=root.toJson();
    for(final size in [const Size(1920,1000),const Size(1366,650),const Size(1024,600),const Size(800,360),const Size(360,620)]){
      final fitted=fitDockTree(root,size,preferred:'音楽トランスポート');
      expect(fitted.names.toSet(),names.toSet());expect(fitted.names.length,names.length);
      final bounds=dockLeafRects(fitted,size);
      for(final r in bounds.values){expect(r.left,greaterThanOrEqualTo(-.01));expect(r.top,greaterThanOrEqualTo(-.01));expect(r.right,lessThanOrEqualTo(size.width+.01));expect(r.bottom,lessThanOrEqualTo(size.height+.01));}
      DockNode leaf(DockNode n)=>n.leaf?n:leaf(n.first!.names.contains('音楽トランスポート')?n.first!:n.second!);
      expect(leaf(fitted).name,'音楽トランスポート');
      expect(DockNode.parse(fitted.toJson(),names)!.names.toSet(),names.toSet());
    }
    expect(root.toJson(),original);
  });
  test('wide dock grid is a dedicated full-width row',(){
    final tree=DockNode.fromGrid(['A','B','タイムライン','C'],3,1200,300,{}, {})!;
    final rect=dockLeafRects(tree,const Size(1200,900))['タイムライン']!;
    expect(rect.width,1200);
  });
  testWidgets('many added docks never create a workspace scroll surface',(tester)async{
    await tester.binding.setSurfaceSize(const Size(360,620));addTearDown(()=>tester.binding.setSurfaceSize(null));
    final names=List.generate(14,(i)=>'Dock $i');
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:DockTreeView(root:DockNode.initial(names,3),preferred:names.last,onChanged:(_){},buildDock:(n)=>Center(child:Text('body $n'))))));
    await tester.pumpAndSettle();expect(find.text('body ${names.last}'),findsOneWidget);expect(find.byType(Scrollable),findsNothing);expect(tester.takeException(),isNull);
  });
  testWidgets('wide header uses compact title and independent action; add is right of tabs',(tester)async{
    var presses=0;
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Column(children:[ExpressiveWorkspaceTabs(names:const ['素材','編集'],selected:'編集',onSelected:(_){},actions:const [],addAction:const SizedBox(key:ValueKey('add'),width:48,height:48)),Expanded(child:ExpressiveDockCard(name:'音楽トランスポート',header:WideDockToolbar(controls:[IconButton(key:const ValueKey('play'),onPressed:()=>presses++,icon:const Icon(Icons.play_arrow))]),onHide:(){},child:const SizedBox.expand()))]))));
    expect(tester.getCenter(find.byKey(const ValueKey('add'))).dx,greaterThan(tester.getCenter(find.byKey(const ValueKey('編集'))).dx));
    final title=find.byKey(const ValueKey('dock-header-音楽トランスポート'));expect(tester.getSize(title).width,lessThan(140));
    await tester.tap(find.byKey(const ValueKey('play')));expect(presses,1);expect(tester.takeException(),isNull);
  });
}
