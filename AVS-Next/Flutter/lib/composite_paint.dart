import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'image_canvas.dart';

const compositePaintSize=Size(960,540);
Offset compositePaintPoint(Offset p,Size size)=>Offset((p.dx/size.width*960).clamp(0.0,960.0).toDouble(),(p.dy/size.height*540).clamp(0.0,540.0).toDouble());

/// Transient pointer feedback only. Committed ink is resolved to source placements.
void paintCompositeDraft(Canvas canvas,Iterable<CanvasStroke> strokes){
  final bounds=Offset.zero&compositePaintSize;
  canvas.saveLayer(bounds,Paint());canvas.clipRect(bounds);
  for(final stroke in strokes){drawCanvasStroke(canvas,stroke);}
  canvas.restore();
}
Future<Uint8List> compositePaintPng(List<CanvasStroke> strokes)async{
  final recorder=ui.PictureRecorder();paintCompositeDraft(Canvas(recorder),strokes);
  final picture=recorder.endRecording();final ui.Image image;
  try{image=await picture.toImage(960,540);}finally{picture.dispose();}
  try{final data=await image.toByteData(format:ui.ImageByteFormat.png);if(data==null)throw StateError('描画PNGを生成できません');return data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes);}finally{image.dispose();}
}

class CompositePaintSurface extends StatefulWidget{
  const CompositePaintSurface({super.key,required this.controls,required this.revision,required this.tick,required this.frameDuration,required this.enabled,required this.save,required this.onError});
  final RasterControls controls;final int revision,tick,frameDuration;final bool enabled;
  final Future<void> Function(List<CanvasStroke>,int,int,int) save;
  final ValueChanged<String> onError;
  @override State<CompositePaintSurface> createState()=>_CompositePaintSurfaceState();
}
class _CompositePaintSurfaceState extends State<CompositePaintSurface>{
  int? pointer;int? capturedRevision,capturedTick,capturedEpoch;CanvasStroke? live;
  Timer? air;
  void cancel(){air?.cancel();pointer=null;live=null;}
  @override void dispose(){air?.cancel();super.dispose();}
  @override void didUpdateWidget(covariant CompositePaintSurface old){super.didUpdateWidget(old);if(!widget.enabled||old.revision!=widget.revision||old.tick!=widget.tick||!identical(old.controls,widget.controls))cancel();}
  bool get valid=>widget.enabled&&!widget.controls.compositeSaving&&widget.controls.compositeMatches(widget.revision,widget.tick)&&widget.controls.brushTool&&!widget.controls.editing&&!widget.controls.hasDraft;
  @override Widget build(BuildContext context)=>ListenableBuilder(listenable:widget.controls,builder:(context,_)=>LayoutBuilder(builder:(context,box){
    final size=Size(box.maxWidth,box.maxHeight),c=widget.controls;
    if(size.isEmpty)return const SizedBox.shrink();
    CanvasSample sample(PointerEvent e){
      final brush=live?.brush??c.brush927;
      final varying=brush.pressureOpacity||brush.pressureFlow;
      return CanvasSample(compositePaintPoint(e.localPosition,size),
        (brush.pressureSize||varying)?canvasPressure(e,minimum:varying?0:brush.minimumSize):1);
    }
    return Listener(behavior:HitTestBehavior.opaque,
      onPointerDown:(e){if(!valid||pointer!=null||c.compositeStrokes.length>=256||(e.kind==ui.PointerDeviceKind.mouse&&e.buttons!=kPrimaryMouseButton))return;
        setState((){pointer=e.pointer;capturedRevision=widget.revision;capturedTick=widget.tick;capturedEpoch=c.projectEpoch;live=CanvasStroke(samples:[sample(e)],color:c.color.withAlpha((c.opacity*255).round()),width:c.width,brush:c.brush927,erase:c.erase||e.kind==ui.PointerDeviceKind.invertedStylus);});
        final stroke=live;if(stroke!=null&&stroke.brush.buildRate>0){
         air=Timer.periodic(Duration(milliseconds:(1000/stroke.brush.buildRate).round()),(timer){
          if(!mounted||!identical(stroke,live)||!valid||stroke.samples.length>=4096){timer.cancel();return;}
          setState(()=>stroke.samples.add(stroke.samples.last));
         });
        }
      },
      onPointerMove:(e){if(pointer!=e.pointer||live==null||!valid)return;if(live!.samples.length>=4096)return;setState(()=>live!.samples.add(sample(e)));},
      onPointerCancel:(e){if(pointer==e.pointer)setState(cancel);},
      onPointerUp:(e)async{if(pointer!=e.pointer)return;final stroke=live;setState(cancel);if(stroke==null||!valid||capturedRevision!=widget.revision||capturedTick!=widget.tick||capturedEpoch!=c.projectEpoch)return;
        if(stroke.samples.length<4096){final end=sample(e),last=stroke.samples.last;if((end.point-last.point).distance>=.8)stroke.samples.add(CanvasSample(end.point,last.pressure));}
        final rev=widget.revision,at=widget.tick,epoch=c.projectEpoch,save=widget.save;
        c.change((){c.compositeRevision=rev;c.compositeTick=at;c.compositeStrokes.add(stroke);c.compositeRedo.clear();c.compositeSaving=true;c.compositeError=null;});
        try{await save([stroke],rev,at,widget.frameDuration);}
        catch(e){if(mounted&&c.projectEpoch==epoch)widget.onError(e.toString());}
        finally{if(c.projectEpoch==epoch)c.change((){c.clearComposite();c.compositeSaving=false;});}},
      child:CustomPaint(painter:_CompositePainter(c.compositeMatches(widget.revision,widget.tick)?[...c.compositeStrokes,if(live!=null)live!]:const []),size:Size.infinite));
  }));
}
class _CompositePainter extends CustomPainter{
  _CompositePainter(this.strokes);final List<CanvasStroke> strokes;
  @override void paint(Canvas canvas,Size size){canvas.save();canvas.scale(size.width/960,size.height/540);paintCompositeDraft(canvas,strokes);canvas.restore();}
  @override bool shouldRepaint(covariant _CompositePainter old)=>true;
}

