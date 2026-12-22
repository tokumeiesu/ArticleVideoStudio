import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/image_canvas.dart';
import '../lib/photo_visible_hit.dart';
import '../lib/placement_paint.dart';

void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  test('bilinear coverage and pixel-centre bounds',(){
    int at(int x,int y)=>x==0?255:0;
    expect(photoSampleAlpha(const Offset(.5,.5),2,1,at),1);
    expect(photoSampleAlpha(const Offset(1,.5),2,1,at),.5);
    expect(photoSampleAlpha(const Offset(1.5,.5),2,1,at),0);
    expect(photoSampleAlpha(const Offset(2,.5),2,1,at),0);
    expect(photoSampleAlpha(const Offset(-.01,.5),2,1,at),0);
    expect(photoSampleAlpha(const Offset(double.nan,.5),2,1,at),0);
  });
  test('clip base identity is placement-specific, not asset path',(){
    final scopes=[{'id':'folder','opacity':.8},{'id':'base','opacity':1,'clipping':true}];
    expect(photoCompositeClipBase('base',scopes),isNull);
    expect(photoCompositeClipBase('other',scopes),'base');
    expect(photoCompositeClipBase('other',[{'id':'folder'}]),isNull);
    expect(photoVisibleClippedHit(sourceHit:true,baseId:'base',baseHit:(id)=>false),false);
    expect(photoVisibleClippedHit(sourceHit:true,baseId:'base',baseHit:(id)=>id=='base'),true);
    expect(photoVisibleClippedHit(sourceHit:false,baseId:'base',baseHit:(id)=>throw StateError('unneeded')),false);
  });
  test('direct paint routes outside clip to real lower layer and respects locks',()async{
    final dir=await Directory.systemTemp.createTemp('avs-clip-hit-');
    Future<String> image(String name,bool half)async{
      final r=ui.PictureRecorder(),c=Canvas(r);
      c.drawRect(Rect.fromLTWH(0,0,half?8:16,9),Paint()..color=Colors.white);
      final p=r.endRecording();final im=await p.toImage(16,9);p.dispose();
      try{final b=(await im.toByteData(format:ui.ImageByteFormat.png))!;final f=File('${dir.path}/$name.png');await f.writeAsBytes(b.buffer.asUint8List(b.offsetInBytes,b.lengthInBytes));return f.path;}finally{im.dispose();}
    }
    final transform={'x':0.0,'y':0.0,'scale':1.0,'rotation':0.0,'opacity':1.0};
    final group=[{'id':'base','opacity':1.0,'clipping':true}];
    CanvasStroke dab(double x)=>CanvasStroke(samples:[CanvasSample(Offset(x,270),1)],color:Colors.red,width:8);
    try{
      final full=await image('full',false),half=await image('half',true);
      final plan=<Map<String,dynamic>>[
        {'id':'outside','path':full,'kind':'image','transform':transform},
        {'id':'base','path':half,'kind':'image','transform':transform,'group_scopes':group},
        {'id':'top','path':full,'kind':'image','transform':transform,'group_scopes':group},
      ];
      final inside=await preparePlacementPaint(plan,[dab(240)],dir,(_)=>true);
      expect(inside.map((v)=>v['id']),['top']);
      final outside=await preparePlacementPaint(plan,[dab(720)],dir,(id)=>id!='top');
      expect(outside.map((v)=>v['id']),['outside']);
      await expectLater(preparePlacementPaint(plan,[dab(240)],dir,(id)=>id!='top'),throwsStateError);
      plan[1]['transform']={...transform,'opacity':0.0};
      final invisible=await preparePlacementPaint(plan,[dab(240)],dir,(id)=>id!='top');
      expect(invisible.map((v)=>v['id']),['outside']);
      plan[1]['transform']={...transform,'rotation':180.0};
      final rotated=await preparePlacementPaint(plan,[dab(720)],dir,(_)=>true);
      expect(rotated.map((v)=>v['id']),['top']);
      final both=await preparePlacementPaint(plan,[dab(240),dab(720)],dir,(_)=>true);
      expect(both.map((v)=>v['id']),['outside','top']);
    }finally{await dir.delete(recursive:true);}
  });
}
