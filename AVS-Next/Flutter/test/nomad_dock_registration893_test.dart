
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/avs_language822.dart';
import 'package:avs_next/dock_catalog819.dart';
import 'package:avs_next/dock_identity.dart';
import 'package:avs_next/dock_tree.dart';
import 'package:avs_next/workspace_contract.dart';

const ws='3Dモデリング';
const blender='3Dプリミティブ',nomad='nomad_sculpt',timeline='タイムライン';

void main(){
  test('stable built-in IDs, separate factories, translated titles and searchable global catalog',(){
    expect(dockRegistration(blender,[])?.role,DockRole.module);
    expect(dockRegistration(nomad,[])?.role,DockRole.module);
    expect(dockRegistration(blender,[])!.builder,isNot(same(dockRegistration(nomad,[])!.builder)));
    expect(dockDisplayName(blender),'Blender準拠3Dモデリング');
    expect(dockDisplayName(nomad),'Nomad Sculpt風3Dモデリング');
    expect(const AvsUi822(Locale('en')).text(dockDisplayName(nomad)),'Nomad Sculpt-style 3D Modeling');
    expect(dockCatalogMatches(nomad,dockDisplayName(nomad),'nomad 彫刻'),isTrue);
    expect(dockCatalogMatches(blender,dockDisplayName(blender),'blender'),isTrue);
    expect(primaryDockCatalog([nomad]).where((id)=>id==nomad).length,1);
    final cache=DockPlacementCache<Object>();
    expect(cache.obtain(ws,blender,Object.new),isNot(same(cache.obtain(ws,nomad,Object.new))));
    expect(cache.length,2);
  });
  test('one shared timeline; old stock migrates, arbitrary saved split remains byte-identical',(){
    const stock=DockNode.branch('vertical',.81,DockNode.leaf(blender),DockNode.leaf(timeline));
    expect(isPriorModelingDefault([blender,timeline],stock),isTrue);
    expect(isPriorModelingDefault([blender,timeline],stock.resize('',.77)),isFalse);
    expect(isPriorModelingDefault([timeline,blender],stock),isFalse);
    expect(isPriorModelingDefault([blender,timeline],null),isFalse);
    final custom=DockNode.branch('horizontal',.66,DockNode.stack([blender,'素材プール'],'素材プール'),const DockNode.leaf(timeline));
    final json=jsonEncode(custom.toJson());
    final reopened=DockNode.parse(jsonDecode(json),custom.names)!;
    expect(isPriorModelingDefault(reopened.names,reopened),isFalse);
    expect(jsonEncode(reopened.toJson()),json);
    final layout=defaultWorkspaceTree(ws)!;
    expect(layout.names,[blender,nomad,timeline]);expect(layout.first!.tabs,[blender,nomad]);
    expect(layout.first!.name,blender);expect(layout.second!.name,timeline);
    expect(isPriorModelingDefault(layout.names,layout),isFalse);
    final active=layout.activate(nomad),newJson=active.toJson();
    expect(DockNode.parse(newJson,workspaceDefaults[ws]!)!.first!.name,nomad);
    final manuallyPlaced=custom.insert(nomad,blender,'tab');
    expect(manuallyPlaced.first!.names,[blender,'素材プール',nomad]);
    expect(manuallyPlaced.insert(nomad,blender,'tab'),same(manuallyPlaced));
  });
  testWidgets('ordinary tab switch swaps docking bodies while keeping the timeline', (t)async{
    var root=defaultWorkspaceTree(ws)!;
    await t.binding.setSurfaceSize(const Size(1060,760));addTearDown(()=>t.binding.setSurfaceSize(null));
    await t.pumpWidget(MaterialApp(home:Scaffold(body:StatefulBuilder(builder:(context,update)=>DockTreeView(
      root:root,onChanged:(r)=>update(()=>root=r),buildDock:(id)=>Text('dock body:$id'),
    )))));
    await t.pumpAndSettle();
    expect(find.text('dock body:$blender'),findsOneWidget);
    expect(find.text('dock body:$timeline'),findsOneWidget);
    await t.tap(find.byKey(const ValueKey('dock-tab-$nomad')));await t.pumpAndSettle();
    expect(find.text('dock body:$nomad'),findsOneWidget);
    expect(find.text('dock body:$blender'),findsNothing);
    expect(find.text('dock body:$timeline'),findsOneWidget);expect(root.first!.name,nomad);
  });
  testWidgets('custom layout can add Nomad from normal dock catalog without duplicates',(t)async{
    final placed={blender,timeline};
    await t.pumpWidget(MaterialApp(home:Builder(builder:(context)=>TextButton(
      onPressed:()=>showDockCatalog819(context,external:[],dockTitle:(id)=>dockDisplayName(id),
        isPlaced:placed.contains,showDock:(id)=>placed.add(id),hideDock:placed.remove),child:const Text('OPEN'),
    ))));
    await t.tap(find.text('OPEN'));await t.pumpAndSettle();
    await t.enterText(find.byType(TextField),'nomad');await t.pumpAndSettle();
    await t.tap(find.text('Nomad Sculpt風3Dモデリング'));await t.pumpAndSettle();
    expect(placed,{blender,timeline,nomad});
  });
}
