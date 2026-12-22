import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';

import 'package:avs_next/mesh_editor.dart';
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

bool get captureFonts=>Platform.environment['AVS_NOMAD_CAPTURE_897']!=null;
ThemeData? captureTheme()=>captureFonts?ThemeData(fontFamily:'AVSQASans',
  fontFamilyFallback:const ['AVSQAJapanese'],brightness:Brightness.dark):null;
Future<void> loadCaptureFonts(WidgetTester tester)async{
  final src=Platform.environment['AVS_NOMAD_CAPTURE_FONTS_897'];
  if(!captureFonts||src==null)return;
  await tester.runAsync(()async{
    Future<void> add(String name,String path)async{
      final file=File(path);if(!await file.exists())return;
      final loader=FontLoader(name)..addFont(file.readAsBytes().then(ByteData.sublistView));
      await loader.load();
    }
    await add('AVSQASans','$src/roboto-regular.ttf');
    await add('MaterialIcons','$src/materialicons-regular.otf');
    final ja=Platform.environment['AVS_NOMAD_CAPTURE_JAPANESE_897'];
    if(ja!=null)await add('AVSQAJapanese',ja);
  });
}
Future<void> capture(WidgetTester tester,String file)async{
  final output=Platform.environment['AVS_NOMAD_CAPTURE_897'];
  if(output==null||output.isEmpty)return;
  final boundary=tester.renderObject<RenderRepaintBoundary>(key('nomad897-capture'));
  await tester.runAsync(()async{
    final image=await boundary.toImage();
    try{
      final png=(await image.toByteData(format:ui.ImageByteFormat.png))!;
      await File('$output/$file').writeAsBytes(png.buffer.asUint8List(png.offsetInBytes,png.lengthInBytes));
    }finally{image.dispose();}
  });
}


const gridKey='nomad-894-tool-grid';
const widthControl='nomad-897-toolbox-size';
const grip='nomad-897-toolbox-grip';
int columns(WidgetTester t)=>
  (t.widget<GridView>(key(gridKey)).gridDelegate
    as SliverGridDelegateWithFixedCrossAxisCount).crossAxisCount;

Future<void> openAt(WidgetTester t,Size size)async{
  await t.binding.setSurfaceSize(size);
  addTearDown(()=>t.binding.setSurfaceSize(null));
  await loadCaptureFonts(t);
  await t.pumpWidget(MaterialApp(theme:captureTheme(),home:Scaffold(
    body:RepaintBoundary(key:const ValueKey('nomad897-capture'),child:view()))));
  await t.pumpAndSettle();
  expect(painter(t).doc.vertices,hasLength(482));
}

Future<void> selectWidth(WidgetTester t,String option)async{
  final control=key(widthControl);
  final item=key('nomad-897-toolbox-$option');
  if(item.evaluate().isEmpty){
    expect(control,findsOneWidget);
    await t.tap(control);await t.pumpAndSettle();
  }
  expect(item,findsOneWidget);
  await t.tap(item);await t.pumpAndSettle();
  if(item.evaluate().isNotEmpty){
    await t.sendKeyEvent(LogicalKeyboardKey.escape);await t.pumpAndSettle();
  }
}

void main(){
  testWidgets('Auto follows window reflow in the same dock',(t)async{
    await openAt(t,const Size(810,590));
    expect(columns(t),4);
    final camera=painter(t).view;
    await t.binding.setSurfaceSize(const Size(900,590));
    await t.pumpAndSettle();
    expect(columns(t),5);
    await t.binding.setSurfaceSize(const Size(1116,590));
    await t.pumpAndSettle();
    expect(columns(t),6);
    expect(painter(t).view,same(camera));
    expect(t.takeException(),isNull);
  });
  testWidgets('four and six Toolbox columns at identical 1116 × 556 viewport',(t)async{
    await openAt(t,const Size(1116,556));
    expect(columns(t),6);
    final camera=painter(t).view;
    final before=t.getRect(key(gridKey));
    await capture(t,'nomad897-1116x556-auto-6.png');

    await selectWidth(t,'compact');
    expect(columns(t),4);
    final narrow=t.getRect(key(gridKey));
    expect(narrow.width,lessThan(before.width));
    expect(narrow.right,before.right);
    expect(painter(t).view,same(camera));
    await capture(t,'nomad897-1116x556-compact-4.png');
    final move=key('nomad-tool-Move-893-grid');expect(move,findsOneWidget);
    await t.ensureVisible(move);await t.tap(move);await t.pumpAndSettle();
    expect(key(gridKey),findsOneWidget);
    expect(t.widgetList<Semantics>(find.ancestor(of:move,matching:find.byType(Semantics)))
        .any((node)=>node.properties.selected==true),isTrue);
    expect(columns(t),4);

    await selectWidth(t,'wide');
    expect(columns(t),6);
    await selectWidth(t,'auto');
    expect(columns(t),6);
    expect(key(grip),findsOneWidget);
    await t.drag(key(grip),const Offset(95,0));await t.pumpAndSettle();
    expect(t.getRect(key(gridKey)).width,lessThan(before.width));
    expect(columns(t),lessThan(6));
    await selectWidth(t,'auto');
    expect(columns(t),6);
    expect(t.takeException(),isNull);
  });
  testWidgets('370-wide mobile Toolbox remains compact and usable',(t)async{
    await openAt(t,const Size(370,640));
    expect(key(gridKey),findsNothing);
    expect(key(grip),findsNothing);
    await t.tap(key('nomad-894-tools-menu'));await t.pumpAndSettle();
    expect(key(gridKey),findsOneWidget);
    final b=t.getRect(key(gridKey));
    expect(b.left,greaterThanOrEqualTo(0));
    expect(b.right,lessThanOrEqualTo(370));
    await capture(t,'nomad897-370x640-toolbox.png');
    final move=key('nomad-tool-Move-893-grid');await t.ensureVisible(move);
    await t.tap(move);await t.pumpAndSettle();
    expect(key(gridKey),findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);await t.pumpAndSettle();
    expect(key(gridKey),findsNothing);
    expect(t.takeException(),isNull);
  });
}
