import 'dart:ui' as ui;
import 'package:avs_next/mesh_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
Finder key(String k)=>find.byKey(ValueKey(k));
void main(){
 test('material names survive colors, texture operations, move and JSON; legacy has no new keys',(){
  final base=MeshDocument.initial().addMaterial();
  expect(base.slots.first.toJson().containsKey('name'),isFalse);
  final doc=base.addNamedMaterial845().addNamedMaterial845(duplicate:2).assignMaterial({0,1},2);
  expect(doc.slots.map((m)=>m.name),[null,'Material','Material.001']);
  final updated=doc.updateMaterial(2,doc.slots[1].named845('青い布').edit(rgb:[24,101,220]).withTexture(null));
  final reopened=MeshDocument.parse(updated.moveMaterialSlot844(2,3).toJson());
  expect(reopened.slotAt(0),3);
  expect(reopened.materialAt(0)!.name,'青い布');
  expect(reopened.materialAt(1)!.rgb,[24,101,220]);
  expect(()=>doc.slots[1].named845('x\ny'),throwsFormatException);
 });
 testWidgets('Properties add/new, named slots, actual assignment and select/deselect, preview, undo and re-open',
   (tester)async{
    tester.view.physicalSize=const Size(1152,920); tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    MeshDocument? saved;
    Widget app(MeshDocument doc,Key k)=>MaterialApp(home:Scaffold(body:MeshEditor(key:k,initial:doc,
      onApply:(d)async{saved=d;},workbenchOutliner:const Text('Tree'),workbenchPose:const Text('Pose'),
      workbenchRender:const Text('Camera'))));
    final start=MeshDocument.initial().addMaterial().updateMaterial(1,MeshMaterial([201,40,20])).assignMaterial({0,1},1);
    await tester.pumpWidget(app(start,const ValueKey('first')));
    await tester.pumpAndSettle();
    Future<void> click(Finder target)async{
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target,kind:ui.PointerDeviceKind.touch);await tester.pumpAndSettle();
    }
    await click(find.byTooltip('マテリアル').first);
    await click(key('material-slot-add-845'));
    expect(find.text('空のスロット'),findsOneWidget);
    await click(key('material-new-845'));
    expect(find.text('Material'),findsWidgets);
    await click(key('material-rename-845'));
    await tester.enterText(key('material-name-845'),'Blue');
    await click(find.widgetWithText(FilledButton,'名前を変更'));
    expect(find.text('Blue'),findsWidgets);
    await tester.tapAt(const Offset(305,200));await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit3);await tester.pumpAndSettle();
    await click(key('material-slot-1-845'));
    await click(key('material-select-845'));
    expect(find.text('選択面 2 / 全 12'),findsOneWidget);
    await click(key('material-slot-2-845'));
    await click(key('material-assign-845'));
    await click(key('material-deselect-845'));
    expect(find.text('選択面 0 / 全 12'),findsOneWidget);
    await click(key('material-select-845'));
    expect(find.text('選択面 2 / 全 12'),findsOneWidget);
    await click(key('material-preview-845'));
    await click(find.byTooltip('Undo'));
    expect(tester.widget<OutlinedButton>(key('material-select-845')).onPressed,isNull);
    await click(find.byTooltip('Redo'));
    await click(key('material-select-845'));
    await click(find.text('変更を確定'));
    expect(saved, isNotNull);
    expect(saved!.materialAt(0)?.name,'Blue');expect(saved!.materialAt(1)?.name,'Blue');
    expect(saved!.slotAt(2),0);
    final reopened=MeshDocument.parse(saved!.toJson());
    await tester.pumpWidget(app(reopened,const ValueKey('second')));
    await tester.pumpAndSettle();
    await click(find.byTooltip('マテリアル').first);
    expect(find.text('Blue'),findsWidgets);
    expect(tester.takeException(),isNull);
   });
}

