import 'dart:ui' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/image_canvas.dart';
import '../lib/layer_blend.dart';

void main() {
  test('transparent image layer is a 960x540 PNG', () async {
    final bytes = await ImageCanvasEditor.transparentPng();
    expect(bytes.take(8).toList(), [137, 80, 78, 71, 13, 10, 26, 10]);
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      final frame = await codec.getNextFrame();
      expect(frame.image.width, 960);
      expect(frame.image.height, 540);
      frame.image.dispose();
    } finally {
      codec.dispose();
    }
  });

  testWidgets('drawing input is disabled without a folder image layer', (tester) async {
    var saved = false;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox(
      height: 560,
      child: ImageCanvasEditor(
        layerId: null,
        basePath: null,
        layers: const [],
        enabled: false,
        onSave: (_) async { saved = true; },
      ),
    ))));
    expect(find.textContaining('フォルダー内の画像レイヤーを選択'), findsOneWidget);
    final listener = tester.widget<Listener>(find.byKey(const ValueKey('image-canvas-pointer')));
    expect(listener.onPointerDown, isNull);
    expect(listener.onPointerMove, isNull);
    expect(find.text('レイヤーに反映'), findsOneWidget);
    expect(saved, isFalse);
  });

  test('pressure normalizes stylus only and supports inverted stylus', () {
    const pen = PointerDownEvent(kind: ui.PointerDeviceKind.stylus, pressure: 3, pressureMin: 2, pressureMax: 6);
    expect(canvasPressure(pen), .25);
    expect(canvasPressure(const PointerDownEvent(kind: ui.PointerDeviceKind.stylus, pressure: 0, pressureMin: 0, pressureMax: 1)), .15);
    expect(canvasPressure(const PointerDownEvent(kind: ui.PointerDeviceKind.invertedStylus, pressure: .6, pressureMin: 0, pressureMax: 1)), .6);
    expect(canvasPressure(const PointerDownEvent(kind: ui.PointerDeviceKind.touch, pressure: .2, pressureMin: 0, pressureMax: 1)), 1);
    expect(canvasPressure(const PointerDownEvent(kind: ui.PointerDeviceKind.stylus, pressure: 1, pressureMin: 1, pressureMax: 1)), 1);
  });
  test('shared renderer: pressure width, single alpha composite and erasure', () async {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    drawCanvasStroke(canvas, CanvasStroke(samples: const [CanvasSample(Offset(100,100), .25), CanvasSample(Offset(200,100),1), CanvasSample(Offset(200,100),1)], color: const Color(0x80ff0000), width: 40));
    drawCanvasStroke(canvas, CanvasStroke(samples: const [CanvasSample(Offset(200,100),1)], color: Colors.black, width: 10, erase: true));
    drawCanvasStroke(canvas, CanvasStroke(samples: const [CanvasSample(Offset(300,100),1)], color: Colors.blue, width: 20));
    final picture = recorder.endRecording();
    final image = await picture.toImage(960,540);picture.dispose();
    try {
      final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      int alpha(int x,int y) => data.getUint8((y*960+x)*4+3);
      expect(alpha(100,112),0); // narrow pressure endpoint
      expect(alpha(200,112), inInclusiveRange(127,129)); // wide, repeated samples do not darken
      expect(alpha(200,100),0); // erase only this layer
      expect(alpha(300,100),255); // dot
    } finally { image.dispose(); }
  });
  test('shared decoded path does not paint into another placement', () async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder);
    final pic = recorder.endRecording();
    final base = await pic.toImage(960,540);pic.dispose();
    final out = ui.PictureRecorder();
    ImageCanvasPainter(images: {'shared':base}, layers: const [CanvasLayer('active','shared'),CanvasLayer('other','shared')], activeId:'active', strokes:[CanvasStroke(samples:const [CanvasSample(Offset(100,100),1)],color:const Color(0x80ff0000),width:20)],enabled:true).paint(ui.Canvas(out),const Size(960,540));
    final picture=out.endRecording();final image=await picture.toImage(960,540);picture.dispose();
    try {final data=(await image.toByteData(format:ui.ImageByteFormat.rawRgba))!; final r=data.getUint8((100*960+100)*4);expect(r,inInclusiveRange(219,242)); // one 50% red stroke over checker, not two
      expect(data.getUint8((100*960+100)*4+1),inInclusiveRange(85,115));
    } finally {image.dispose();base.dispose();}
  });
  test('layer blend uses artwork, not checkerboard; multiply on empty keeps source', () async {
    Future<ui.Image> solid(Color color) async {
      final r=ui.PictureRecorder();ui.Canvas(r).drawColor(color,ui.BlendMode.src);final p=r.endRecording();
      try{return await p.toImage(960,540);}finally{p.dispose();}
    }
    final bottom=await solid(const Color(0xff80c040)),top=await solid(const Color(0xffc04080));
    try {
      for(final entry in <(List<CanvasLayer>,List<int>)>[
        ([const CanvasLayer('b','b'),const CanvasLayer('t','t',blend:'multiply')],[96,48,32]),
        ([const CanvasLayer('t','t',blend:'multiply')],[192,64,128]),
        ([const CanvasLayer('b','b'),const CanvasLayer('t','t',blend:'screen')],[224,208,160]),
      ]){
        final r=ui.PictureRecorder();ImageCanvasPainter(images:{'b':bottom,'t':top},layers:entry.$1,activeId:null,strokes:const [],enabled:true).paint(ui.Canvas(r),const Size(960,540));
        final p=r.endRecording();final image=await p.toImage(960,540);p.dispose();
        try{final bytes=(await image.toByteData(format:ui.ImageByteFormat.rawRgba))!;for(var i=0;i<3;i++){expect(bytes.getUint8(i),inInclusiveRange(entry.$2[i]-1,entry.$2[i]+1));}}finally{image.dispose();}
      }
      expect(layerBlendKey(null),'normal');expect(layerBlendLabels.length,6);
    }finally{bottom.dispose();top.dispose();}
  });
  test('eyedropper samples shared artwork, raw selected layer and pending ink', () async {
    Future<ui.Image> solid(Color color) async {
      final r=ui.PictureRecorder();ui.Canvas(r).drawColor(color,ui.BlendMode.src);final p=r.endRecording();
      try{return await p.toImage(960,540);}finally{p.dispose();}
    }
    final bottom=await solid(const Color(0xff80c040));
    final top=await solid(const Color(0xffc04080));
    final empty=await solid(Colors.transparent);
    try {
      final images={'b':bottom,'t':top,'e':empty};
      Future<Color?> pick(CanvasPickSource source, List<CanvasLayer> layers,
        {String id='t', List<CanvasStroke> strokes=const [], Offset point=const Offset(100,100)}) =>
        sampleCanvasColor(point:point,images:images,layers:layers,activeId:id,basePath:id,strokes:strokes,source:source);
      const stack=[CanvasLayer('b','b'),CanvasLayer('t','t',blend:'multiply')];
      final merged=(await pick(CanvasPickSource.artwork,stack))!;
      expect(merged.red,inInclusiveRange(95,97));expect(merged.green,inInclusiveRange(47,49));expect(merged.blue,inInclusiveRange(31,33));
      expect(await pick(CanvasPickSource.activeLayer,stack),const Color(0xffc04080));
      expect(await pick(CanvasPickSource.activeLayer,const [CanvasLayer('t','t',opacity:0)]),const Color(0xffc04080));
      expect(await pick(CanvasPickSource.artwork,const [CanvasLayer('t','t',opacity:0)]),isNull);
      expect(await pick(CanvasPickSource.artwork,const [CanvasLayer('e','e')],id:'e'),isNull);
      expect(await pick(CanvasPickSource.artwork,stack,point:const Offset(960,0)),isNull);
      final ink=CanvasStroke(samples:const [CanvasSample(Offset(100,100),1)],color:const Color(0x804080c0),width:20);
      final picked=(await pick(CanvasPickSource.activeLayer,const [CanvasLayer('e','e')],id:'e',strokes:[ink]))!;
      expect(picked.alpha,255);expect(picked.red,inInclusiveRange(63,65));expect(picked.green,inInclusiveRange(127,129));expect(picked.blue,inInclusiveRange(190,193));
      await expectLater(pick(CanvasPickSource.artwork,const [CanvasLayer('missing','missing')]),throwsStateError);
    } finally {bottom.dispose();top.dispose();empty.dispose();}
  });
  test('soft eraser composites strength once per stroke and leaves remaining alpha', () async {
    final r=ui.PictureRecorder();final canvas=ui.Canvas(r);
    canvas.drawColor(const Color(0xffff0000),ui.BlendMode.src);
    drawCanvasStroke(canvas,CanvasStroke(samples:const [CanvasSample(Offset(100,100),1),CanvasSample(Offset(100,100),1)],color:const Color(0x80000000),width:20,erase:true));
    final p=r.endRecording();final image=await p.toImage(960,540);p.dispose();
    try {
      final bytes=(await image.toByteData(format:ui.ImageByteFormat.rawStraightRgba))!;
      final i=(100*960+100)*4;
      expect(bytes.getUint8(i),inInclusiveRange(254,255));expect(bytes.getUint8(i+1),0);expect(bytes.getUint8(i+2),0);expect(bytes.getUint8(i+3),inInclusiveRange(126,128));
      expect(bytes.getUint8(3),255);
    } finally {image.dispose();}
  });
}
