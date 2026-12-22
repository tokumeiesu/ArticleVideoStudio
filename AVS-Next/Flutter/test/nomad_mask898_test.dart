import 'dart:io';
import 'dart:convert';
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

bool get captureFonts=>Platform.environment['AVS_NOMAD_CAPTURE_898']!=null;
ThemeData? captureTheme()=>captureFonts?ThemeData(fontFamily:'AVSQASans',
  fontFamilyFallback:const ['AVSQAJapanese'],brightness:Brightness.dark):null;
Future<void> loadCaptureFonts(WidgetTester tester)async{
  final src=Platform.environment['AVS_NOMAD_CAPTURE_FONTS_898'];
  if(!captureFonts||src==null)return;
  await tester.runAsync(()async{
    Future<void> add(String name,String path)async{
      final file=File(path);if(!await file.exists())return;
      final loader=FontLoader(name)..addFont(file.readAsBytes().then(ByteData.sublistView));
      await loader.load();
    }
    await add('AVSQASans','$src/roboto-regular.ttf');
    await add('MaterialIcons','$src/materialicons-regular.otf');
    final ja=Platform.environment['AVS_NOMAD_CAPTURE_JAPANESE_898'];
    if(ja!=null)await add('AVSQAJapanese',ja);
  });
}
Future<void> capture(WidgetTester tester,String file)async{
  final output=Platform.environment['AVS_NOMAD_CAPTURE_898'];
  if(output==null||output.isEmpty)return;
  final boundary=tester.renderObject<RenderRepaintBoundary>(key('nomad898-capture'));
  await tester.runAsync(()async{
    final image=await boundary.toImage();
    try{
      final png=(await image.toByteData(format:ui.ImageByteFormat.png))!;
      await File('$output/$file').writeAsBytes(png.buffer.asUint8List(png.offsetInBytes,png.lengthInBytes));
    }finally{image.dispose();}
  });
}


Future<int> centerLuma(WidgetTester t) async {
  final b=t.renderObject<RenderRepaintBoundary>(key('nomad898-capture'));
  final center=b.globalToLocal(t.getCenter(key(viewport)));
  return (await t.runAsync(()async{
    final img=await b.toImage();
    try{
      final bytes=(await img.toByteData(format:ui.ImageByteFormat.rawRgba))!;
      var total=0;
      for(var y=center.dy.round()-2;y<=center.dy.round()+2;y++){
        for(var x=center.dx.round()-2;x<=center.dx.round()+2;x++){
          final i=(y*img.width+x)*4;
          total+=bytes.getUint8(i)*3+bytes.getUint8(i+1)*6+bytes.getUint8(i+2);
        }
      }
      return total;
    }finally{img.dispose();}
  }))!;
}

void main(){
  testWidgets('paint/subtract mask, block Clay, and persist history',(t)async{
    final original=dense();
    final history=<MeshDocument>[original];
    var cursor=0;
    late StateSetter outer;
    await t.binding.setSurfaceSize(const Size(1116,620));
    addTearDown(()=>t.binding.setSurfaceSize(null));
    await loadCaptureFonts(t);
    await t.pumpWidget(MaterialApp(theme:captureTheme(),home:Scaffold(
      body:RepaintBoundary(key:const ValueKey('nomad898-capture'),
      child:StatefulBuilder(builder:(c,setView){
        outer=setView;
        return NomadSculptWorkspace893(source:history[cursor],initialView:const MeshView(),
          onApply:(doc)async{
            final parsed=MeshDocument.parse(jsonDecode(jsonEncode(doc.toJson())) as Map<String,dynamic>);
            expect(parsed.toJson()['sculpt_mask898'],doc.toJson()['sculpt_mask898']);
            setView((){
              history.removeRange(cursor+1,history.length);
              history.add(parsed);cursor++;
            });
          },
          onUndo:(){if(cursor>0)setView(()=>cursor--);},
          onRedo:(){if(cursor+1<history.length)setView(()=>cursor++);});
      })))));
    await t.pumpAndSettle();
    const maskTool='nomad-tool-Mask-893-grid',clayTool='nomad-tool-Clay-893-grid';
    const maskQuick='nomad-896-mask-quick',sub='nomad-sub893';
    const invert='nomad-898-mask-invert',clear='nomad-898-mask-clear';
    final center=t.getCenter(key(viewport));
    const centerIndex=60;
    List<double> mask()=>maskValues(history[cursor]);
    Future<void> tap(String k)async{
      final f=key(k);expect(f,findsOneWidget,reason:k);
      await t.ensureVisible(f);await t.tap(f);await t.pumpAndSettle();
    }
    Future<void> applyMask(String action)async{
      final panel=key('nomad-898-mask-panel');
      if(key(action).evaluate().isEmpty)await tap('nomad-898-mask-menu');
      expect(panel,findsOneWidget);
      if(action.endsWith('blur'))await capture(t,'nomad898-mask-panel.png');
      await tap(action);
      if(panel.evaluate().isNotEmpty){
        await t.sendKeyEvent(LogicalKeyboardKey.escape);await t.pumpAndSettle();
      }
    }
    Future<void> dab(Offset p)async{
      final g=await t.startGesture(p);
      await g.moveBy(const Offset(4,0));await t.pump();
      await g.up();await t.pumpAndSettle();
    }
    await tap(maskTool);
    expect(find.byType(Dialog),findsNothing);
    expect(cursor,0,reason:'choosing Mask does not modify the scene');
    final beforeLuma=await centerLuma(t);
    await capture(t,'nomad898-mask-before.png');
    await dab(center);
    expect(cursor,1);
    final initialMask=mask();
    expect(initialMask[centerIndex],greaterThan(0));
    expect(initialMask.first,0);
    expect(history[cursor].vertices,original.vertices);
    await capture(t,'nomad898-mask-painted.png');
    expect(await centerLuma(t),lessThan(beforeLuma),reason:'painted protection darkens the actual rendered mesh');

    await tap(sub);await dab(center);
    expect(cursor,2);
    expect(mask()[centerIndex],lessThan(initialMask[centerIndex]));
    await tap(sub);
    await tap(clayTool);
    await tap(maskQuick);
    expect(find.byType(Dialog),findsNothing);
    await dab(center);
    final beforeBlur=mask();
    await applyMask('nomad-898-mask-blur');
    final blurred=mask();
    expect(blurred,isNot(beforeBlur));
    expect(blurred[centerIndex],lessThan(beforeBlur[centerIndex]));
    await applyMask('nomad-898-mask-sharpen');
    expect(mask(),isNot(blurred));
    expect(history[cursor].vertices,original.vertices);
    await applyMask(clear);expect(mask().every((v)=>v==0),isTrue);
    await applyMask(invert);expect(mask().every((v)=>v==1),isTrue);
    final full=cursor;
    await tap(clayTool);await dab(center);
    expect(cursor,full,reason:'fully protected Clay does not write a transaction');
    expect(history[cursor].vertices,original.vertices);
    await tap(maskTool);
    await applyMask(clear);
    expect(mask().every((v)=>v==0),isTrue);
    await tap(clayTool);await dab(center);
    expect(history[cursor].vertices[centerIndex][2],greaterThan(0));

    while(cursor>full)await tap('nomad-undo893');
    expect(mask().every((v)=>v==1),isTrue);
    expect(history[cursor].vertices,original.vertices);
    await tap('nomad-redo893');
    expect(mask().every((v)=>v==0),isTrue);
    outer(()=>history[cursor]=MeshDocument.parse(
      jsonDecode(jsonEncode(history[cursor].toJson())) as Map<String,dynamic>));
    await t.pumpAndSettle();
    expect(painter(t).doc.toJson()['sculpt_mask898'],history[cursor].toJson()['sculpt_mask898']);
    expect(t.takeException(),isNull);
  });
  testWidgets('only the protected vertices resist Clay within one brush footprint',(t)async{
    final original=dense();
    const protected=60;
    final source=MeshDocument.parse({...original.toJson(),
      'sculpt_mask898':[for(var i=0;i<original.vertices.length;i++)i==protected?1.0:0.0]});
    MeshDocument? result;
    await t.binding.setSurfaceSize(const Size(1116,620));
    addTearDown(()=>t.binding.setSurfaceSize(null));
    await t.pumpWidget(MaterialApp(home:Scaffold(body:NomadSculptWorkspace893(
      source:source,initialView:const MeshView(),onApply:(doc)async{result=doc;}))));
    await t.pumpAndSettle();
    final center=t.getCenter(key(viewport));
    final tap=await t.startGesture(center);
    await tap.moveBy(const Offset(4,0));await t.pump();
    await tap.up();await t.pumpAndSettle();
    expect(result,isNotNull);
    expect(result!.vertices[protected],original.vertices[protected]);
    expect([49,59,61,71].any((i)=>result!.vertices[i][2]>0),isTrue);
    expect(maskValues(result!)[protected],1);
    expect(t.takeException(),isNull);
  });
}
MeshDocument dense(){
  const n=11;
  return MeshDocument.initial().edit(rotation:[0,0,0],scale:[1,1,1]).geometry(
    [for(var y=0;y<n;y++)for(var x=0;x<n;x++)[(x-5)*.18,(y-5)*.18,0]],
    [for(var y=0;y<n-1;y++)for(var x=0;x<n-1;x++)...[
      [y*n+x,y*n+x+1,(y+1)*n+x+1],
      [y*n+x,(y+1)*n+x+1,(y+1)*n+x],
    ]]);
}
List<double> maskValues(MeshDocument doc){
  final raw=doc.toJson()['sculpt_mask898'];
  return raw==null?List.filled(doc.vertices.length,0):[for(final x in raw as List)(x as num).toDouble()];
}
