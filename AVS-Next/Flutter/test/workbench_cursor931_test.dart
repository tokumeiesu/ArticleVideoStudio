import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/blender_mesh842.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/modeling_chrome.dart';

MeshDocument flat981(){
 final (verts,faces)=blenderCustomMesh842('plane')!;
 return MeshDocument('custom',[0,0,0],[1,1,1],[155,155,155],vertices:verts,faces:faces);
}
void main(){
 test('scene coordinates roundtrip through exact workbench projection at same zoom, pan, and angle',(){
   const view=MeshView(pitch:25,yaw:35,zoom:1.8,pan:Offset(40,-25)),size=Size(920,540);
   for(final point in [const [0.3,-0.2,0.0],const [-0.4,0.3,0.0],const [2.1,1.5,0.0]]){
     final pixel=view.project(view.transform(modelingWorldToMesh(point)),size);
     final got=workbenchCursorPoint931(flat981(),view,pixel,size,[0,0,0])!;
     for(var i=0;i<3;i++)expect(got[i],closeTo(point[i],1e-8));
   }
   final cube=MeshDocument('cube',[0,0,0],[1,1,1],[155,155,155]);
   const view2=MeshView();
   final center=workbenchCursorPoint931(cube,view2,size.center(Offset.zero),size,[0,0,0])!;
   expect(center[1],lessThan(-.1)); // front-most visible face; not world origin
 });
 for(final kind in ['plane','cube']){
  testWidgets('tap real cursor shelf control keeps projection and grid for $kind',(t)async{
    t.view.physicalSize=const Size(1440,900);t.view.devicePixelRatio=1;
    addTearDown(t.view.resetPhysicalSize);addTearDown(t.view.resetDevicePixelRatio);
    final boundary=GlobalKey(),placed=<List<double>>[];
    final doc=kind=='plane'?flat981():MeshDocument('cube',[0,0,0],[1,1,1],[155,155,155]);
    final saved=ValueNotifier<List<double>>([0,0,0]);addTearDown(saved.dispose);
    await t.pumpWidget(MaterialApp(home:Scaffold(body:RepaintBoundary(key:boundary,child:ValueListenableBuilder(
     valueListenable:saved,builder:(context,p,_)=>MeshEditor(initial:doc,
     onApply:(_)async{},workbenchOutliner:const Text('Scene tree'),workbenchPose:const Text('Pose'),
     objectName:kind, workbenchCursor:p,workbenchSceneSettings:const {
       'location':[4,4,4],'rotation':[0,0,0],'perspective':true,'fov':50,'ortho_scale':2,
       'light_strength':0,'extra_lights':[],'camera_guides':[],
     },onWorkbenchCursor931:(p){placed.add(p);saved.value=p;},
    ))))));
    await t.pumpAndSettle();
    final vp=find.byKey(const ValueKey('workbench-viewport931')),control=find.byKey(const ValueKey('blender-shelf-cursor'));
    expect(vp,findsOneWidget);expect(control,findsOneWidget);
    final rect=t.getRect(vp);
    Future<(int,Uint8List)> shot()async{
      final render=boundary.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image=await render.toImage();
      try{final b=(await image.toByteData(format:ui.ImageByteFormat.rawRgba))!;return (image.width,b.buffer.asUint8List());}finally{image.dispose();}
    }
    final proof=Platform.environment['AVS_CURSOR_PROOF931'];
    Future<void> save(String label)async{
      if(proof==null)return;
      await t.runAsync(()async{
        final render=boundary.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final image=await render.toImage();
        try{
          final data=(await image.toByteData(format:ui.ImageByteFormat.png))!;
          await File('$proof/AVS-931-$kind-$label.png').writeAsBytes(data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes));
        }finally{image.dispose();}
      });
    }
    await save('before');
    final before=await t.runAsync(shot);
    await t.tap(control,kind:ui.PointerDeviceKind.mouse);await t.pumpAndSettle();
    expect(t.widget<IconButton>(control).isSelected,true);
    expect(t.getRect(vp),rect);
    final armed=await t.runAsync(shot);
    final data=before!.$2,other=armed!.$2;var grid=0,neutral=0;
    for(var y=rect.top.toInt()+60;y<rect.bottom.toInt()-32;y+=2){
      for(var x=rect.left.toInt()+55;x<rect.right.toInt()-85;x+=2){
        final i=(y*before.$1+x)*4;
        expect(other[i],data[i]);expect(other[i+1],data[i+1]);expect(other[i+2],data[i+2]);
        final r=data[i],g=data[i+1],b=data[i+2];
        if(r>=51&&r<=73&&r==g&&g==b)grid++;
        if(r==g&&g==b&&r>105)neutral++;
      }
    }
    expect(grid,greaterThan(0));expect(neutral,greaterThan(0));
    final target=rect.center+const Offset(54,-20);
    await t.tapAt(target,kind:ui.PointerDeviceKind.mouse);await t.pumpAndSettle();
    expect(placed.length,1);expect(placed.single,isNot([0,0,0]));expect(t.getRect(vp),rect);
    await save('cursor');
    await t.sendKeyEvent(LogicalKeyboardKey.escape);await t.pumpAndSettle();
    expect(t.widget<IconButton>(control).isSelected,false);
  });
 }
}
