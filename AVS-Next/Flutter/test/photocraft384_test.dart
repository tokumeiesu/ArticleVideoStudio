import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/placement_paint.dart';
import 'package:avs_next/preview_geometry.dart';
import 'package:avs_next/image_canvas.dart';
import 'package:avs_next/photocraft_tone.dart';

void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  Map<String,dynamic> transform({double x=0,double y=0,double scale=1,double rotation=0})=>{'x':x,'y':y,'scale':scale,'rotation':rotation,'opacity':1.0};
  test('inverse transform follows source pixels under rotation and resize',(){
    final g=PreviewGeometry(const Size(960,540),const Size(640,480),transform(x:.2,y:-.1,scale:1.4,rotation:37));
    final q=const Offset(123,234),p=g.center+g.rotate(Offset((q.dx/640-.5)*g.fitted.width*g.scaleX,(q.dy/480-.5)*g.fitted.height*g.scaleY));
    expect((paintSourcePoint(g,p)-q).distance,lessThan(1e-8));
  });
  test('PhotoCraft channel first then master, levels identity, selection inversion',(){
    final ident=[Offset.zero,const Offset(1,1)],red=[Offset.zero,const Offset(128/255,64/255),const Offset(1,1)],master=[Offset.zero,const Offset(128/255,200/255),const Offset(1,1)];
    expect(photoCurveLut(ident),List.generate(256,(i)=>i));expect(const PhotoLevels().lut(),List.generate(256,(i)=>i));
    final l=photoToneLuts([master,red,ident,ident],List.filled(4,const PhotoLevels()),curveMode:true);
    expect([l[0][192],l[0][128],l[0][64]],[217,114,37]);
    const region=Rect.fromLTWH(.25,.25,.5,.5);expect(const PhotoToneMask(region,ellipse:true).has(.5,.5),true);expect(const PhotoToneMask(region,ellipse:true,invert:true).has(.5,.5),false);
  });
  testWidgets('wide brush is clipped and routed to two overlapping image placements',(tester)async{
    await tester.runAsync(()async{
      final dir=await Directory.systemTemp.createTemp('avs384-test-');try{
        Future<String> image(String name)async{final r=ui.PictureRecorder(),c=Canvas(r);c.drawRect(const Rect.fromLTWH(0,0,96,54),Paint()..color=Colors.white);final p=r.endRecording(),im=await p.toImage(96,54);try{final data=(await im.toByteData(format:ui.ImageByteFormat.png))!;final f=File('${dir.path}/$name.png');await f.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes));return f.path;}finally{im.dispose();p.dispose();}}
        final back=await image('back'),front=await image('front');final output=await Directory('${dir.path}/out').create();
        final plan=[{'id':'back','kind':'image','path':back,'transform':transform()},{'id':'front','kind':'image','path':front,'transform':transform(x:.5)}];
        final edits=await preparePlacementPaint(plan,[CanvasStroke(samples:const [CanvasSample(Offset(460,270),1),CanvasSample(Offset(500,270),1)],color:const Color(0xffff0000),width:40)],output,(_)=>true);
        expect(edits.map((v)=>v['id']).toSet(),{'back','front'});
        Future<List<int>> pixel(String path,int x,int y)async{final codec=await ui.instantiateImageCodec(await File(path).readAsBytes());final im=(await codec.getNextFrame()).image;try{final b=(await im.toByteData(format:ui.ImageByteFormat.rawStraightRgba))!;return [for(var c=0;c<4;c++)b.getUint8((y*im.width+x)*4+c)];}finally{im.dispose();codec.dispose();}}
        final paths={for(final v in edits)v['id']:v['path'] as String};expect(await pixel(paths['back']!,50,27),[255,255,255,255]);expect(await pixel(paths['back']!,46,27),[255,0,0,255]);
        expect(await pixel(paths['front']!,1,27),[255,0,0,255]);
      }finally{await dir.delete(recursive:true);}
    });
  });
}
