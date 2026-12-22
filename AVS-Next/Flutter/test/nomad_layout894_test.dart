import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';

import 'package:avs_next/dock_tree.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/workspace_contract.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Finder key(String id)=>find.byKey(ValueKey(id));
const sym='nomad-894-symmetry-menu', symPanel='nomad-894-symmetry-panel';
const camera='nomad-894-camera-menu', cameraPanel='nomad-894-camera-panel';
const compact='nomad-894-left-menu';
const axes=['nomad-894-axis-x','nomad-894-axis-y','nomad-894-axis-z'];
const viewport='nomad-893-viewport';
MeshPainter painter(WidgetTester t)=>t.widgetList<CustomPaint>(find.descendant(of:key(viewport),matching:find.byType(CustomPaint)))
  .map((w)=>w.painter).whereType<MeshPainter>().single;

Widget view()=>NomadSculptWorkspace893(source:MeshDocument.createPrimitive842('sphere'),initialView:const MeshView(),onApply:(_)async{},
  onUndo:(){},onRedo:(){});

bool get captureFonts=>Platform.environment['AVS_NOMAD_CAPTURE_896']!=null;
ThemeData? captureTheme()=>captureFonts?ThemeData(fontFamily:'AVSQASans',
  fontFamilyFallback:const ['AVSQAJapanese'],brightness:Brightness.dark):null;
Future<void> loadCaptureFonts(WidgetTester tester)async{
  final src=Platform.environment['AVS_NOMAD_CAPTURE_FONTS_896'];
  if(!captureFonts||src==null)return;
  await tester.runAsync(()async{
    Future<void> add(String name,String path)async{
      final file=File(path);if(!await file.exists())return;
      final loader=FontLoader(name)..addFont(file.readAsBytes().then(ByteData.sublistView));
      await loader.load();
    }
    await add('AVSQASans','$src/roboto-regular.ttf');
    await add('MaterialIcons','$src/materialicons-regular.otf');
    final ja=Platform.environment['AVS_NOMAD_CAPTURE_JAPANESE_896'];
    if(ja!=null)await add('AVSQAJapanese',ja);
  });
}
Future<void> capture(WidgetTester tester,String file)async{
  final output=Platform.environment['AVS_NOMAD_CAPTURE_896'];
  if(output==null||output.isEmpty)return;
  final boundary=tester.renderObject<RenderRepaintBoundary>(key('nomad896-capture'));
  await tester.runAsync(()async{
    final image=await boundary.toImage();
    try{
      final png=(await image.toByteData(format:ui.ImageByteFormat.png))!;
      await File('$output/$file').writeAsBytes(png.buffer.asUint8List(png.offsetInBytes,png.lengthInBytes));
    }finally{image.dispose();}
  });
}

void main(){
  final previous=Platform.environment['AVS_NOMAD_BASELINE_896']=='1';
  for(final size in const [Size(1116,556),Size(1440,900)]){
    testWidgets('matched viewport at ${size.width} × ${size.height}', (t)async{
      await t.binding.setSurfaceSize(size);
      addTearDown(()=>t.binding.setSurfaceSize(null));
      await loadCaptureFonts(t);
      await t.pumpWidget(MaterialApp(theme:captureTheme(),home:Scaffold(
        body:RepaintBoundary(key:const ValueKey('nomad896-capture'),child:view()))));
      await t.pumpAndSettle();
      expect(painter(t).doc.vertices,hasLength(482));
      expect(t.takeException(),isNull);
      await capture(t,'nomad${previous?'895':'896'}-${size.width.toInt()}x${size.height.toInt()}.png');
      if(previous)return;
      expect(key('nomad-896-orientation'),findsOneWidget);
      final tools=key('nomad-894-tool-grid');
      expect(tools,findsOneWidget);
      final grid=t.widget<GridView>(tools);
      expect((grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount).crossAxisCount,6);
      final move=key('nomad-tool-Move-893-grid');
      expect(move,findsOneWidget);
      await t.ensureVisible(move); await t.tap(move); await t.pumpAndSettle();
      expect(tools,findsOneWidget);
      expect(t.widgetList<Semantics>(find.ancestor(of:move,matching:find.byType(Semantics)))
        .any((node)=>node.properties.selected==true),isTrue);
      expect(t.takeException(),isNull);
      final cube=key('nomad-896-orientation');
      expect(t.getRect(cube).right,lessThan(t.getRect(tools).left));
      final trackball=key('nomad-941-cube');
      final origin=t.getTopLeft(trackball);
      await t.dragFrom(origin+const Offset(36,32),const Offset(48,-31));await t.pumpAndSettle();
      expect(painter(t).view.yaw,greaterThan(0));
      expect(painter(t).view.pitch,greaterThan(0));
      await t.tapAt(origin+const Offset(25,37));await t.pumpAndSettle();
      expect([0.0,90.0,-90.0,180.0],contains(painter(t).view.yaw));
      expect([0.0,90.0,-90.0],contains(painter(t).view.pitch));
      expect(t.takeException(),isNull);
    });
  }
  if(previous)return;

  testWidgets('Nomad anchored panels, adjustable axes, Escape, and common timeline', (t)async{
    var root=defaultWorkspaceTree('3Dモデリング')!.activate(nomadSculptDock893);
    await t.binding.setSurfaceSize(const Size(1120,760));
    addTearDown(()=>t.binding.setSurfaceSize(null));
    await loadCaptureFonts(t);
    await t.pumpWidget(MaterialApp(theme:captureTheme(),home:Scaffold(body:RepaintBoundary(key:const ValueKey('nomad896-capture'),child:StatefulBuilder(builder:(context,setView)=>DockTreeView(
      root:root,onChanged:(r)=>setView(()=>root=r),buildDock:(id)=>id==nomadSculptDock893?view():
        Text(id==blenderModelingDock893?'live Blender dock':'shared timeline preserved'),
    ))))));
    await t.pumpAndSettle();
    await capture(t,'nomad896-dock-timeline.png');
    expect(key(viewport),findsOneWidget);
    expect(find.text('shared timeline preserved'),findsOneWidget);
    final initial=t.getRect(key(viewport));
    final anchor=t.getRect(key(sym));
    await t.tap(key(sym));await t.pumpAndSettle();
    final box=t.getRect(key(symPanel));
    await capture(t,'nomad896-symmetry.png');
    expect(box.left,greaterThanOrEqualTo(0));expect(box.right,lessThanOrEqualTo(1120));
    expect(box.top,greaterThanOrEqualTo(0));expect(box.bottom,lessThanOrEqualTo(760));
    expect((box.center-anchor.center).distance,lessThan(500));
    expect(t.getRect(key(viewport)),initial,reason:'the panel overlays the viewport instead of reflowing it');
    for(final axis in axes){
      expect(key(axis),findsOneWidget);
      final before=t.widget<FilterChip>(key(axis)).selected;
      await t.tap(key(axis));await t.pumpAndSettle();
      expect(t.widget<FilterChip>(key(axis)).selected,!before);
      expect(key(symPanel),findsOneWidget,reason:'editing each axis does not dismiss the panel');
    }
    await t.sendKeyEvent(LogicalKeyboardKey.escape);await t.pumpAndSettle();
    expect(key(symPanel),findsNothing);
    expect(key(viewport),findsOneWidget);
    await t.tap(key(camera));await t.pumpAndSettle();
    expect(key(cameraPanel),findsOneWidget);expect(key(symPanel),findsNothing);
    final english=key('nomad-894-view-Right');
    final face=english.evaluate().isNotEmpty?english:key('nomad-894-view-右');expect(face,findsOneWidget);
    await t.tap(face);await t.pumpAndSettle();
    expect(painter(t).view.yaw,90);expect(painter(t).view.pitch,0);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);await t.pumpAndSettle();
    expect(key(cameraPanel),findsNothing);
    expect(find.text('shared timeline preserved'),findsOneWidget);
    final tools=key('nomad-894-tool-grid');
    expect(tools,findsOneWidget);
    await t.tap(key('nomad-894-tools-menu'));await t.pumpAndSettle();
    expect(tools,findsNothing);
    await t.tap(key('nomad-894-tools-menu'));await t.pumpAndSettle();
    expect(tools,findsOneWidget);
    final grid=t.widget<GridView>(tools);
    expect((grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount).crossAxisCount,6);
    await capture(t,'nomad896-toolbox.png');
    await t.tap(key('nomad-tool-Move-893-grid'));await t.pumpAndSettle();
    expect(tools,findsOneWidget);
    final stripMove=key('nomad-tool-Move-893-grid');expect(stripMove,findsOneWidget);
    expect(t.widgetList<Semantics>(find.ancestor(of:stripMove,matching:find.byType(Semantics)))
      .any((node)=>node.properties.selected==true),isTrue);
    expect(painter(t).hideGrid,isTrue);expect(painter(t).wire,isFalse);
    await t.tap(key('nomad-894-grid'));await t.pumpAndSettle();
    expect(painter(t).hideGrid,isFalse);expect(painter(t).workbenchGrid,isTrue);
    await t.tap(key('nomad-894-wire'));await t.pumpAndSettle();
    expect(painter(t).wire,isTrue);
    expect(t.takeException(),isNull);
  });
  testWidgets('narrow Nomad collapses navigation without losing camera or symmetry', (t)async{
    await t.binding.setSurfaceSize(const Size(370,640));
    addTearDown(()=>t.binding.setSurfaceSize(null));
    await t.pumpWidget(MaterialApp(home:Scaffold(body:view())));
    await t.pumpAndSettle();
    expect(key(viewport),findsOneWidget);
    expect(key(compact),findsOneWidget);
    final tools=key('nomad-894-tool-grid');
    expect(tools,findsNothing);
    await t.tap(key('nomad-894-tools-menu'));await t.pumpAndSettle();
    expect(tools,findsOneWidget);
    final move=key('nomad-tool-Move-893-grid');
    await t.ensureVisible(move);await t.tap(move);await t.pumpAndSettle();
    expect(tools,findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);await t.pumpAndSettle();
    expect(tools,findsNothing);
    await t.tap(key(compact));await t.pumpAndSettle();
    expect(key('nomad-894-controls-panel'),findsOneWidget);
    final compactSym=key('nomad-894-compact-symmetry');
    expect(compactSym,findsOneWidget);
    await t.tap(compactSym);await t.pumpAndSettle();
    expect(key(symPanel),findsOneWidget);
    await t.tap(key(axes[1]));await t.pumpAndSettle();
    expect(key(symPanel),findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);await t.pumpAndSettle();
    expect(key(symPanel),findsNothing);
    expect(key(camera),findsOneWidget);
    await t.tap(key(camera));await t.pumpAndSettle();
    expect(key(cameraPanel),findsOneWidget);
    final b=t.getRect(key(cameraPanel));
    expect(b.left,greaterThanOrEqualTo(0));expect(b.right,lessThanOrEqualTo(370));
    await t.sendKeyEvent(LogicalKeyboardKey.escape);await t.pumpAndSettle();
    expect(key(cameraPanel),findsNothing);
    expect(t.takeException(),isNull);
  });
}

