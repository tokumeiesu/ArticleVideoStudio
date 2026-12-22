import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/composite_paint.dart';
import 'package:avs_next/image_canvas.dart';
import 'package:avs_next/photocraft_adjustments.dart';
import 'package:avs_next/workspace_contract.dart';
import 'package:avs_next/dock_tree.dart';

void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  test('both canvas docks share one slot and old custom layouts remain custom',(){
    final tree=defaultWorkspaceTree('画像編集')!;
    final rects=dockLeafRects(tree,const Size(1660,820));
    expect(rects['画像キャンバス'],rects['プレイビュー']);
    expect(tree.activate('プレイビュー').names.toSet(),tree.names.toSet());
    expect(isPriorRasterDefault(previousWorkspaceDefaults['画像編集'],null),true);
    expect(isPriorRasterDefault(previousWorkspaceDefaults['画像編集'],DockNode.leaf('画像キャンバス')),false);
    expect(isPriorRasterDefault(workspaceDefaults['画像編集'],tree),false);
  });
  test('composite paint coordinates independent from preview zoom',(){
    expect(compositePaintPoint(const Offset(320,180),const Size(640,360)),const Offset(480,270));
    expect(compositePaintPoint(const Offset(640,360),const Size(1280,720)),const Offset(480,270));
  });
  test('draft scope is separate from folder painting and resets on new project',(){
    final c=RasterControls();addTearDown(c.dispose);
    c.compositeRevision=2;c.compositeTick=100;
    c.compositeStrokes.add(CanvasStroke(samples:const [CanvasSample(Offset(10,10),1)],color:Colors.red,width:12));
    expect(c.hasDraft,false);expect(c.hasCompositeDraft,true);
    expect(c.compositeMatches(2,100),true);expect(c.compositeMatches(2,101),false);
    c.undoComposite();expect(c.compositeStrokes,isEmpty);c.redoComposite();expect(c.compositeStrokes.length,1);
    c.resetProject();expect(c.hasCompositeDraft,false);
  });
  test('neutral color matrix is identity and alpha unchanged',(){
    final matrix=photoCraftColorMatrix(0,1,1,false);
    expect(matrix,[1,0,0,0,0,0,1,0,0,0,0,0,1,0,0,0,0,0,1,0]);
    expect(photoCraftColorMatrix(0,1,1,true).sublist(15),[0,0,0,1,0]);
  });
  testWidgets('paint erases only its own transparent layer',(tester)async{
    await tester.runAsync(()async{
      final paint=CanvasStroke(samples:const [CanvasSample(Offset(480,270),1)],color:Colors.red,width:100);
      final erase=CanvasStroke(samples:const [CanvasSample(Offset(480,270),1)],color:Colors.black,width:30,erase:true);
      final png=await compositePaintPng([paint,erase]);final codec=await ui.instantiateImageCodec(png);
      try{final image=(await codec.getNextFrame()).image;try{final bytes=(await image.toByteData(format:ui.ImageByteFormat.rawStraightRgba))!;
        expect(bytes.getUint8((270*960+480)*4+3),0);expect(bytes.getUint8((270*960+510)*4+3),255);
      }finally{image.dispose();}}finally{codec.dispose();}
    });
  });
}
