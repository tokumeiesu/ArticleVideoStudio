import 'avs_language822.dart';
import 'photo_stroke_reuse944.dart';
import 'photo_view937.dart';
import 'photo_graphic_canvas936.dart';
import 'photo_canvas_warp936.dart';
import 'photo_advanced935.dart';
import 'photo_native_brush934.dart';
import 'photo_brush_catalog928.dart';
import 'photocraft_document_adjustment.dart';
import 'photocraft_effect.dart';
import 'photocraft_gradient_handles420.dart';
import 'photocraft_live_gradient.dart';
import 'photocraft_cube415.dart';
import 'dart:async';
import 'dart:convert';
import 'photo_brush927.dart';
import 'vector_editor.dart';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show compute,listEquals;
import 'photocraft_bucket.dart';
import 'photocraft_retouch.dart';
import 'photocraft_clipboard.dart';
import 'photo_layer_transform.dart';
import 'photo_visible_hit.dart';
import 'photo_pixel_transform.dart';
import 'photocraft_document_crop.dart';
import 'color_circle.dart';
import 'layer_blend.dart';

/// Pressure is normalized only for a stylus with a usable hardware range.
/// Mouse, finger and devices without pressure reporting retain full brush width.
double canvasPressure(PointerEvent event,{double minimum=.15}) {
  if (event.kind != ui.PointerDeviceKind.stylus && event.kind != ui.PointerDeviceKind.invertedStylus) return 1;
  final range = event.pressureMax - event.pressureMin;
  if (!range.isFinite || range <= 0 || !event.pressure.isFinite) return 1;
  return ((event.pressure - event.pressureMin) / range).clamp(minimum, 1.0).toDouble();
}

class CanvasSample {
  const CanvasSample(this.point, this.pressure,{this.ms934=0,this.hasPressure934=false});
  final double ms934;
  final bool hasPressure934;
  final Offset point;
  final double pressure;
}
class CanvasStroke {
  CanvasStroke({required this.samples, required this.color, required this.width, this.erase = false,this.selection,this.gradientEnd,this.gradientColor,this.radial=false,this.brush=const PhotoBrush927(),this.native934,this.exactSelection935});
  final List<CanvasSample> samples;
  final Color color;
  final double width;
  final bool erase;
  final Path? selection;
  final PhotoCanvasSelection? exactSelection935;
  final Offset? gradientEnd;
  final Color? gradientColor;
  final bool radial;
  final PhotoBrush927 brush;
  final Map<String,dynamic>? native934;
}

/// A stroke is composited once. Overlapping pressure stamps cannot darken its joins.
/// Same drawing function for the live canvas and the saved PNG.
void drawCanvasStroke(ui.Canvas canvas, CanvasStroke stroke) {
  if (stroke.samples.isEmpty) return;
  const bounds = ui.Rect.fromLTWH(0, 0, 960, 540);
  if(stroke.gradientEnd!=null&&stroke.gradientColor!=null){
    final start=stroke.samples.first.point,end=stroke.gradientEnd!;
    if((end-start).distanceSquared<1e-8)return;
    final colors=[stroke.color,stroke.gradientColor!];
    final shader=stroke.radial?ui.Gradient.radial(start,(end-start).distance,colors):ui.Gradient.linear(start,end,colors);
    canvas.save();if(stroke.selection!=null)canvas.clipPath(stroke.selection!);
    canvas.drawRect(bounds,ui.Paint()..shader=shader);canvas.restore();return;
  }
  // PhotoCraft limits accumulated paint to the dab's pressure opacity.
  // At full flow the peak of the overlapping round dabs is the practical
  // envelope; ordinary source-over would turn a light long stroke opaque.
  final brush=stroke.brush;
  if(brush.tip=='round'&&brush.pressureOpacity&&brush.flow==1&&!brush.pressureFlow&&brush.buildRate==0){
    final dabs=photoBrushDabs927(stroke.samples.map((v)=>(v.point,v.pressure)).toList(),stroke.width,brush);
    if(dabs.isEmpty)return;
    canvas.save();
    if(stroke.selection!=null)canvas.clipPath(stroke.selection!);
    canvas.saveLayer(bounds,ui.Paint()
      ..blendMode=stroke.erase?ui.BlendMode.dstOut:ui.BlendMode.srcOver
      ..colorFilter=ui.ColorFilter.matrix([
        0,0,0,0,stroke.color.r*255,
        0,0,0,0,stroke.color.g*255,
        0,0,0,0,stroke.color.b*255,
        stroke.color.a,0,0,0,0,
      ]));
    canvas.drawRect(bounds,ui.Paint()..color=Colors.black);
    for(final dab in dabs){drawPhotoDab927(canvas,dab,brush,stroke.color,ceilingMask933:true);}
    canvas.restore();canvas.restore();return;
  }
  final composite = ui.Paint()
    ..color = Colors.white.withAlpha(stroke.color.alpha)
    ..blendMode = stroke.erase ? ui.BlendMode.dstOut : ui.BlendMode.srcOver;
  canvas.save();
  canvas.saveLayer(bounds, composite);
  if(stroke.selection!=null)canvas.clipPath(stroke.selection!);
  if(!stroke.brush.isClassic){
    final dabs=photoBrushDabs927(stroke.samples.map((v)=>(v.point,v.pressure)).toList(),stroke.width,stroke.brush);
    for(final dab in dabs){drawPhotoDab927(canvas,dab,stroke.brush,stroke.color);}
    canvas.restore();canvas.restore();return;
  }
  final ink = ui.Paint()..color = stroke.color.withAlpha(255);
  double radius(CanvasSample s) => stroke.width * (stroke.brush.pressureSize?photoPressure933(s.pressure,stroke.brush.minimumSize):1) / 2;
  for (var i = 0; i < stroke.samples.length; i++) {
    final b = stroke.samples[i], rb = radius(b);
    canvas.drawCircle(b.point, rb, ink);
    if (i == 0) continue;
    final a = stroke.samples[i - 1], ra = radius(a), d = b.point - a.point;
    if (d.distanceSquared <= 1e-12) continue;
    final n = Offset(-d.dy, d.dx) / d.distance;
    final path = ui.Path()..moveTo((a.point+n*ra).dx,(a.point+n*ra).dy)
      ..lineTo((b.point+n*rb).dx,(b.point+n*rb).dy)
      ..lineTo((b.point-n*rb).dx,(b.point-n*rb).dy)
      ..lineTo((a.point-n*ra).dx,(a.point-n*ra).dy)..close();
    canvas.drawPath(path, ink);
  }
  canvas.restore();
  canvas.restore();
}

/// Placement identity is distinct from the shared decoded image path.
class CanvasLayer {
  const CanvasLayer(this.id, this.path, {this.opacity = 1, this.blend = 'normal',this.transform=const PhotoLayerTransform(),this.transformable=false,this.groupScopes=const [],this.clipped=false,this.adjustmentOverride,this.previewBounds421});
  // Only canvas-local previews may set this; path remains the committed asset.
  final PhotoDocumentAdjustment? adjustmentOverride;
  final Rect? previewBounds421;
  PhotoDocumentAdjustment? get adjustment=>adjustmentOverride??PhotoDocumentAdjustment.parse(path);
  final List<(String,double)> groupScopes;final bool clipped;
  final PhotoLayerTransform transform;final bool transformable;
  final String id, path;
  final double opacity;
  final String blend;
}

/// Substitute the displayed PNG for one placement while preserving its geometry.
CanvasLayer photoStyleLayer421(CanvasLayer layer,String previewPath,Rect? bounds)=>CanvasLayer(layer.id,previewPath,opacity:layer.opacity,blend:layer.blend,transform:layer.transform,transformable:layer.transformable,groupScopes:layer.groupScopes,clipped:layer.clipped,previewBounds421:bounds);

enum CanvasPickSource { artwork, activeLayer }

/// Source-space pixels, never the checkerboard or the disabled-state scrim.
/// Active-layer mode samples raw layer content (including pending strokes),
/// not placement opacity/blend. A fully transparent pixel has no usable color.
Future<Color?> sampleCanvasColor({required Offset point, required Map<String, ui.Image> images,
  required List<CanvasLayer> layers, required String? activeId, required String? basePath,
  required List<CanvasStroke> strokes, required CanvasPickSource source}) async {
  if (!point.dx.isFinite || !point.dy.isFinite || point.dx < 0 || point.dy < 0 || point.dx >= 960 || point.dy >= 540) return null;
  final program=source==CanvasPickSource.artwork&&layers.any((l)=>PhotoDocumentAdjustment.parse(l.path)?.nonlinear==true)?await photoToneProgram():null;
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  if (source == CanvasPickSource.activeLayer) {
    final base = images[basePath];
    if (base == null) { recorder.endRecording().dispose(); throw StateError('画像レイヤーを読み込めません'); }
    drawCanvasImage(canvas, base);
    canvas.save();canvas.clipRect(canvasImageRect(base.width,base.height));for (final stroke in strokes) { drawCanvasStroke(canvas, stroke); }canvas.restore();
  } else {
    if (layers.any((l) => !photoAdjustmentPath(l.path)&&!images.containsKey(l.path))) {
      recorder.endRecording().dispose(); throw StateError('未読み込みのレイヤーがあるため合成色を取得できません');
    }
    drawCanvasArtwork(canvas, images, layers, activeId, strokes,toneProgram:program);
  }
  final picture = recorder.endRecording();
  final ui.Image image;
  try { image = await picture.toImage(960, 540); } finally { picture.dispose(); }
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
    if (data == null) throw StateError('色を取得できません');
    final i = (point.dy.floor() * 960 + point.dx.floor()) * 4;
    if (data.getUint8(i + 3) == 0) return null;
    return Color.fromARGB(255, data.getUint8(i), data.getUint8(i+1), data.getUint8(i+2));
  } finally { image.dispose(); }
}

/// Shared view/tool state for all image editing docks, not a project or a clock.
/// Drafts are keyed by folder/placement/source, never by workspace or asset alone.
class RasterDraft {
  final strokes=<CanvasStroke>[],redo=<CanvasStroke>[];
}
/// Source-normalized selection, scoped to one document and layer, never screen pixels.
class PhotoCanvasSelection {
  PhotoCanvasSelection(this.layer,this.shape,Iterable<Offset> points,{this.invert=false,this.mask935}):points=List.unmodifiable(points);
  final String layer,shape;final List<Offset> points;final bool invert;
  final PhotoMask935? mask935;
  Uint8List? exact935(int w,int h){final m=mask935;if(m==null||m.w!=w||m.h!=h)return null;return invert?Uint8List.fromList(m.coverage.map((n)=>255-n).toList(growable:false)):m.coverage;}
  bool get valid=>mask935!=null|| (shape=='lasso'?points.length>=3:points.length==2&&points.first.dx!=points.last.dx&&points.first.dy!=points.last.dy);
  PhotoCanvasSelection transformed(Rect bounds,PhotoLayerTransform pose){
    if(mask935!=null)return this; // Mask movement is unavailable on the path-only transform tools.
    Offset local(Offset p)=>Offset(bounds.left+p.dx*bounds.width,bounds.top+p.dy*bounds.height);
    final List<Offset> vertices;
    if(shape=='lasso'){vertices=points.map(local).toList();}
    else{final r=Rect.fromPoints(local(points.first),local(points.last));
      if(shape=='ellipse'){vertices=List.generate(128,(i){final a=i*2*math.pi/128;return r.center+Offset(math.cos(a)*r.width/2,math.sin(a)*r.height/2);});}
      else{vertices=[r.topLeft,r.topRight,r.bottomRight,r.bottomLeft];}}
    return PhotoCanvasSelection(layer,'lasso',vertices.map((p){final q=pose.forward(p);return Offset((q.dx-bounds.left)/bounds.width,(q.dy-bounds.top)/bounds.height);}));
  }
  Path path(Rect bounds){
    Offset at(Offset p)=>Offset(bounds.left+p.dx*bounds.width,bounds.top+p.dy*bounds.height);
    final p=mask935?.path(bounds)??Path();if(!valid)return p;
    if(mask935!=null)return invert?Path.combine(PathOperation.difference,Path()..addRect(bounds),p):p;
    if(shape=='lasso'){final a=at(points.first);p.moveTo(a.dx,a.dy);for(final x in points.skip(1)){final q=at(x);p.lineTo(q.dx,q.dy);}p.close();p.fillType=PathFillType.evenOdd;}
    else{final r=Rect.fromPoints(at(points.first),at(points.last));if(shape=='ellipse'){p.addOval(r);}else{p.addRect(r);}}
    return invert?Path.combine(PathOperation.difference,Path()..addRect(bounds),p):p;
  }
}
// The tool picks one source pixel, regardless of preview magnification.
PhotoCanvasSelection photoSinglePixelMarquee929(String layer,Offset q,int width,int height,{required bool horizontal}){
 if(width<1||height<1||!q.dx.isFinite||!q.dy.isFinite)throw ArgumentError('invalid image geometry');
 final steps=horizontal?height:width;
 final index=((horizontal?q.dy:q.dx)*steps).floor().clamp(0,steps-1);
 return PhotoCanvasSelection(layer,'rect',horizontal?
   [Offset(0,index/steps),Offset(1,(index+1)/steps)]:
   [Offset(index/steps,0),Offset((index+1)/steps,1)]);
}
/// A transient PNG from the effect editor, never a project asset.
class PhotoStylePreview421 {
  const PhotoStylePreview421(this.owner,this.id,this.path,this.revision,this.epoch,this.png);
  final Object owner;
  final String id,path;
  final int revision,epoch;
  final Uint8List png;
  bool matches(String? layer,String? source,int rev,int project)=>id==layer&&path==source&&revision==rev&&epoch==project;
}
class RasterControls extends ChangeNotifier {
  String brushPreset933='カスタム';
  bool nativeBrush934=false;
  String? nativeBrushError934;
  List<BrushPreset928> get brushLibrary934 {
    if(!nativeBrush934)return photoBrushCatalog928;
    try{return PhotoNativeBrush934.catalog();}
    catch(_){nativeBrushError934='PhotoCraft ブラシライブラリが読み込めません。AVSを再ビルドしてください。';return const [];}
  }
  Map<String,dynamic> brushOptions934() {
    BrushPreset928? preset;
    for(final candidate in brushLibrary934){if(candidate.name==brushPreset933){preset=candidate;break;}}
    final b=brush927,original=preset?.brush;
    return {
      if(preset!=null)'preset':preset.name,
      'size':width.clamp(1,5000).toDouble(),'opacity':opacity,
      'rgb':[color.r,color.g,color.b],
      if(b.hardness!=original?.hardness)'hardness':b.hardness,
      if(b.spacing!=original?.spacing)'spacing':b.spacing,
      if(b.roundness!=original?.roundness)'roundness':b.roundness,
      if(b.angle!=original?.angle)'angle':b.angle,
      if(b.flow!=original?.flow)'flow':b.flow,
      if(b.smoothing!=original?.smoothing)'smoothing':b.smoothing,
      if(b.pressureSize!=original?.pressureSize)'pressureSize':b.pressureSize,
      if(b.pressureOpacity!=original?.pressureOpacity)'pressureOpacity':b.pressureOpacity,
      if(b.pressureFlow!=original?.pressureFlow)'pressureFlow':b.pressureFlow,
    };
  }
  Color color=const Color(0xffa38bd0);
  double width=12,opacity=1,zoom=1;
  Offset center=const Offset(.5,.5);
  bool pressure=true,erase=false,picking=false;
  PhotoBrush927 _brush927=const PhotoBrush927();
  PhotoBrush927 get brush927=>_brush927.withSettings(pressureSize:pressure);
  set brush927(PhotoBrush927 v){_brush927=v;pressure=v.pressureSize;}
  String? _otherTool='move';
  String marqueeTool='rect',gradientTool='gradient';
  Color backgroundColor=Colors.white;
  bool moveAutoSelect=true,showTransformControls=false;
  bool gradientRadial=false,gradientTransparent=false,gradientReverse=false,bucketContiguous=true;
  int bucketTolerance=32;
  String? retouchLayer;
  Offset? retouchSource,cloneOffset,healOffset;
  bool cloneAligned=true,healAligned=false,healReplace=false,retouchPick=false;
  bool get retouchTool=>currentTool=='clone'||currentTool=='heal';
  void setRetouchSource(String layer,Offset point)=>change((){retouchLayer=layer;retouchSource=point;cloneOffset=null;healOffset=null;retouchPick=false;});
  void clearRetouch()=>change((){retouchLayer=null;retouchSource=null;cloneOffset=null;healOffset=null;retouchPick=false;});
  // Session-local pixel clipboard, deliberately separate from the timeline clipboard.
  Map<String,Object>? pixelClipboard;
  void setPixelClipboard(Map<String,Object> value)=>change(()=>pixelClipboard=value);
  PhotoCanvasSelection? photoSelection;
  String? maskTarget;
  void targetMask(String layer)=>change((){maskTarget=layer;_otherTool='maskBrush';erase=false;picking=false;color=Colors.black;backgroundColor=Colors.white;});
  void targetPixels()=>change((){maskTarget=null;if(_otherTool=='maskBrush'){_otherTool=null;erase=false;picking=false;}});
  bool get brushTool=>currentTool=='pen'||currentTool=='erase';
  void setSelection(PhotoCanvasSelection? value)=>change(()=>photoSelection=value);
  void selectAll(String layer)=>setSelection(PhotoCanvasSelection(layer,'rect',[Offset.zero,const Offset(1,1)]));
  void invertSelection(String layer){final old=photoSelection;if(old!=null&&old.layer==layer)setSelection(PhotoCanvasSelection(layer,old.shape,old.points,invert:!old.invert,mask935:old.mask935));}
  PhotoCanvasSelection? selectionFor(String? layer)=>photoSelection?.layer==layer?photoSelection:null;
  CanvasPickSource pickSource=CanvasPickSource.artwork;
  final Map<String,RasterDraft> _drafts={};
  RasterDraft? draft(String key)=>_drafts[key]??(_drafts.length<16?(_drafts[key]=RasterDraft()):null);
  void forget(String key){_drafts.remove(key);}
  final compositeStrokes=<CanvasStroke>[],compositeRedo=<CanvasStroke>[];
  int? compositeRevision,compositeTick;
  bool compositeSaving=false;
  String? compositeError;
  bool get hasCompositeDraft=>compositeStrokes.isNotEmpty||compositeRedo.isNotEmpty;
  bool compositeMatches(int revision,int tick)=>!hasCompositeDraft||(compositeRevision==revision&&compositeTick==tick);
  void clearComposite(){compositeStrokes.clear();compositeRedo.clear();compositeRevision=null;compositeTick=null;compositeError=null;}
  void discardComposite()=>change(clearComposite);
  void undoComposite()=>change((){if(compositeStrokes.isNotEmpty)compositeRedo.add(compositeStrokes.removeLast());});
  void redoComposite()=>change((){if(compositeRedo.isNotEmpty)compositeStrokes.add(compositeRedo.removeLast());});
  int photoPanel=0,photoPanelRequest=0;
  String? photoFilterRequest;
  void requestPhotoPanel(int value)=>change((){photoFilterRequest=null;photoPanel=value;photoPanelRequest++;});
  void requestPhotoFilter(String mode)=>change((){photoFilterRequest=mode;photoPanel=3;photoPanelRequest++;});
  String? takePhotoFilterRequest(){final mode=photoFilterRequest;photoFilterRequest=null;return mode;}
  // One modal adjustment preview, scoped to a project epoch, placement and revision.
  ({Object owner,String id,int revision,int epoch,PhotoDocumentAdjustment recipe,String signature})? _adjustmentPreview417;
  PhotoDocumentAdjustment? adjustmentPreview417(String id,int revision){final p=_adjustmentPreview417;return p!=null&&p.id==id&&p.revision==revision&&p.epoch==projectEpoch?p.recipe:null;}
  void setAdjustmentPreview417(Object owner,String id,int revision,int epoch,PhotoDocumentAdjustment recipe){
    if(_closed||epoch!=projectEpoch)return;
    final signature=recipe.previewSignature417,p=_adjustmentPreview417;
    if(p!=null&&identical(p.owner,owner)&&p.id==id&&p.revision==revision&&p.epoch==epoch&&p.signature==signature)return;
    change(()=>_adjustmentPreview417=(owner:owner,id:id,revision:revision,epoch:epoch,recipe:recipe,signature:signature));
  }
  void clearAdjustmentPreview417(Object owner){if(identical(_adjustmentPreview417?.owner,owner))change(()=>_adjustmentPreview417=null);}
  PhotoStylePreview421? _stylePreview421;
  PhotoStylePreview421? stylePreview421(String? id,String? path,int revision){
    final p=_stylePreview421;
    return !_closed&&!editing&&!hasDraft&&!hasCompositeDraft&&p!=null&&p.matches(id,path,revision,projectEpoch)?p:null;
  }
  void setStylePreview421(PhotoStylePreview421 value){
    if(_closed||value.epoch!=projectEpoch||editing||hasDraft||hasCompositeDraft)return;
    change(()=>_stylePreview421=value);
  }
  void clearStylePreview421(Object owner){if(identical(_stylePreview421?.owner,owner))change(()=>_stylePreview421=null);}
  PhotoGraphicCanvas936? _graphic936;
  PhotoGraphicCanvas936? graphic936(int revision){
    final g=_graphic936;
    return g!=null&&g.live&&g.revision==revision&&g.epoch==projectEpoch&&g.valid()?g:null;
  }
  void setGraphic936(PhotoGraphicCanvas936? v){
    if(identical(_graphic936,v))return;
    _graphic936?.live=false;
    if(v!=null)setWarp936(null);
    change(()=>_graphic936=v);
  }
  void clearGraphic936(PhotoGraphicCanvas936 v){if(identical(_graphic936,v))setGraphic936(null);}
  PhotoWarp936? _warp936;
  PhotoWarp936? warp936(String? id,String? path,int revision){
    final v=_warp936;
    return v!=null&&v.matches(id,path,revision,projectEpoch)?v:null;
  }
  void setWarp936(PhotoWarp936? v){
    final old=_warp936;
    if(identical(v,old))return;
    if(v!=null)setGraphic936(null);
    if(old!=null){old.live=false;clearStylePreview421(old);}
    change(()=>_warp936=v);
  }
  int projectEpoch=0;bool _closed=false;
  bool editing=false;
  bool get hasDraft=>_drafts.values.any((d)=>d.strokes.isNotEmpty||d.redo.isNotEmpty);
  @override void dispose(){_closed=true;_warp936?.live=false;_graphic936?.live=false;super.dispose();}
  void resetProject(){_graphic936?.live=false;_graphic936=null;_warp936?.live=false;_warp936=null;projectEpoch++;_adjustmentPreview417=null;_stylePreview421=null;maskTarget=null;photoFilterRequest=null;pixelClipboard=null;retouchLayer=null;retouchSource=null;cloneOffset=null;healOffset=null;retouchPick=false;photoSelection=null;_otherTool='move';_drafts.clear();clearComposite();compositeSaving=false;center=const Offset(.5,.5);zoom=1;editing=false;_owner=null;_actions={};}
  void change(VoidCallback edit){if(_closed)return;edit();notifyListeners();}
  void tool(String value)=>change((){if((value=='pen'||value=='erase')&&maskTarget!=null)value='maskBrush';retouchPick=false;erase=value=='erase';picking=value=='pick';_otherTool=['rect','ellipse','row','column','lasso','hand','zoom','gradient','bucket','move','transform','clone','heal','crop','maskBrush'].contains(value)?value:null;if(value=='gradient'||value=='bucket')gradientTool=value;if(['rect','ellipse','row','column'].contains(value))marqueeTool=value;});
  String get currentTool=>_otherTool??(picking?'pick':erase?'erase':'pen');
  void view(double value,{Offset? at}){
    final z=photoZoomClip937(value),p=photoViewClamp937(z,at??center);
    if(z==zoom&&p==center)return;
    change((){zoom=z;center=p;});
  }
  void zoomAt937(double value,Offset cursor){
    final z=photoZoomClip937(value);
    view(z,at:photoZoomAnchor937(center,zoom,z,cursor));
  }
  Object? _owner;
  Map<String,VoidCallback> _actions={};
  Object? get actionOwner=>_owner;
  bool can(String action)=>_actions.containsKey(action);
  void run(String action)=>_actions[action]?.call();
  void publish(Object owner,Map<String,VoidCallback> actions,{required bool inProgress}){
    if(_closed)return;
    final changed=editing!=inProgress||!identical(_owner,owner)||_actions.length!=actions.length||!_actions.keys.every(actions.containsKey);
    _owner=owner;_actions=actions;editing=inProgress;if(changed)notifyListeners();
  }
  void detach(Object owner){if(!_closed&&identical(_owner,owner)){_owner=null;_actions={};editing=false;notifyListeners();}}
}

/// Folder-scoped raster layer painter. It cannot accept input without a real active layer.
class ImageCanvasEditor extends StatefulWidget {
  const ImageCanvasEditor({super.key, required this.layerId, required this.basePath,
    required this.layers, required this.enabled, required this.onSave, this.controls, this.draftKey, this.overview=false, this.autoCommit=false,this.documentSize,this.onTransform,this.onSelect,this.onPaste,this.onCrop,this.onMaskStroke,this.adjustmentMaskCanvas=false,this.revision=0,this.effectRecipe420,this.renderEffect420,this.commitGradient420,this.beforeDecode933,this.nativeBrush934=false});
  final Future<void> Function(String)? beforeDecode933;
  final bool nativeBrush934;
  final PhotoEffectRecipe? effectRecipe420;
  final Future<Uint8List> Function(PhotoEffectRecipe)? renderEffect420;
  final Future<void> Function(PhotoEffectRecipe)? commitGradient420;
  final Future<void> Function(List<List<double>> dabs)? onMaskStroke;
  final bool adjustmentMaskCanvas;
  final Future<void> Function(Uint8List png)? onPaste;
  final Future<void> Function(List<int>)? onCrop;
  final void Function(String,PhotoLayerTransform,int)? onTransform;
  final ValueChanged<String>? onSelect;
  final int revision;
  final bool autoCommit;
  final Size? documentSize;
  final RasterControls? controls;
  final String? draftKey;
  final bool overview;
  final String? layerId;
  final String? basePath;
  final List<CanvasLayer> layers;
  List<String> get backgroundPaths => layers.where((l)=>!photoAdjustmentPath(l.path)).map((l) => l.path).toList();
  final bool enabled;
  final Future<void> Function(Uint8List png) onSave;

  static Future<Uint8List> transparentPng({int width=960,int height=540,bool white=false}) async {
    if(width<1||height<1||width>8192||height>8192||width*height>32*1024*1024)throw ArgumentError("画像サイズは8192px / 32MP以下");
    final recorder = ui.PictureRecorder();
    final canvas=ui.Canvas(recorder); // begin a recording, even for an empty transparent image
    if(white)canvas.drawColor(Colors.white,ui.BlendMode.src);
    final picture = recorder.endRecording();
    final ui.Image image;
    try { image = await picture.toImage(width, height); } finally { picture.dispose(); }
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('透明PNGを生成できません');
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      image.dispose();
    }
  }

  @override State<ImageCanvasEditor> createState() => _ImageCanvasEditorState();
}

class _ImageCanvasEditorState extends State<ImageCanvasEditor> {
  final Map<String, ui.Image> _images = {};
  bool _loading = true;
  List<CanvasLayer>? _lastLayers933;
  List<CanvasStroke> _lastStrokes933=const [];
  String? _lastActive933;
  String? _shownBase933;
  bool _shownOverview933=false;
  String? _submittedBase933;
  List<CanvasStroke> _submitted933=const [];
  List<CanvasStroke> get _pendingPreview933=>_submittedBase933==widget.basePath&&_submitted933.isNotEmpty
    ?_submitted933:_strokes;
  double get _brushScale933 {
    final image=_images[widget.basePath];
    return _photoNavigation&&image!=null?canvasImageRect(image.width,image.height).width/image.width:1;
  }
  ui.Image? _nativeFront934;
  String? _nativePath934,_nativeLayer934;
  int _nativeRevision934=0,_nativeShown934=0;
  Future<void>? _nativeJob934;
  final _nativeFrames944=PhotoStrokeReuse944();
  final _nativeReadback944=PhotoStrokeReadback944<(Uint8List,Uint8List?)>();
  CanvasStroke? _nativeFinal944;
  double _strokeClock934=0;
  static const _nativePreviewKey934='avs-photocraft-native-preview-934';

  bool get _nativeDisplay934=>_nativeFront934!=null&&_nativePath934==(_lastLayers933==null?widget.basePath:_shownBase933)&&_nativeLayer934==(_lastLayers933==null?widget.layerId:_lastActive933);
  void _clearNative934(){
    _nativeRevision934++;
    _nativeShown934=_nativeRevision934;
    _nativeFrames944.reset();_nativeReadback944.clear();_nativeFinal944=null;
    final old=_nativeFront934;_nativeFront934=null;_nativePath934=null;_nativeLayer934=null;
    if(old!=null)WidgetsBinding.instance.addPostFrameCallback((_)=>old.dispose());
  }
  List<CanvasLayer> _nativeLayers934(List<CanvasLayer> old)=>!_nativeDisplay934?old:[
    for(final l in old)if(l.id==_nativeLayer934)CanvasLayer(l.id,_nativePreviewKey934,opacity:l.opacity,blend:l.blend,transform:l.transform,
      transformable:l.transformable,groupScopes:l.groupScopes,clipped:l.clipped)else l,
  ];
  Map<String,ui.Image> _nativeImages934(Map<String,ui.Image> old)=>_nativeDisplay934?{...old,_nativePreviewKey934:_nativeFront934!}:old;
  Future<Uint8List> _nativeMask934(ui.Image source,Rect fit,Path selection)async{
    final r=ui.PictureRecorder(),c=ui.Canvas(r);
    c.scale(source.width/fit.width,source.height/fit.height);c.translate(-fit.left,-fit.top);
    c.drawPath(selection,Paint()..color=Colors.white);
    final p=r.endRecording();
    final image=await p.toImage(source.width,source.height);p.dispose();
    try{final a=(await image.toByteData(format:ui.ImageByteFormat.rawRgba))!;final mask=Uint8List(a.lengthInBytes~/4);for(var i=0;i<mask.length;i++){mask[i]=a.getUint8(i*4+3);}return mask;}
    finally{image.dispose();}
  }
  Future<ui.Image> _nativeRender934(ui.Image source,CanvasStroke stroke)async{
    final fit=canvasImageRect(source.width,source.height);
    final req=<String,dynamic>{...stroke.native934!,'erase':stroke.erase,
      'points':[for(final p in stroke.samples)[(p.point.dx-fit.left)*source.width/fit.width,(p.point.dy-fit.top)*source.height/fit.height,
        p.pressure,p.ms934.clamp(0,3600000),p.hasPressure934]]};
    final w=source.width,h=source.height;
    final (base,mask)=await _nativeReadback944.get(stroke,()async{
      final mask=stroke.exactSelection935?.exact935(w,h)??(stroke.selection==null?null:await _nativeMask934(source,fit,stroke.selection!));
      final data=await source.toByteData(format:ui.ImageByteFormat.rawStraightRgba);
      if(data==null)throw StateError('編集中の画像ピクセルを取得できません');
      return (data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes),mask);
    });
    return PhotoNativeBrush934.paint(base,w,h,req,mask:mask);
  }
  void _publishNative934(ui.Image image,String path,String? layer){
    final old=_nativeFront934;
    _nativeFront934=image;_nativePath934=path;_nativeLayer934=layer;
    if(old!=null)WidgetsBinding.instance.addPostFrameCallback((_)=>old.dispose());
  }
  void _scheduleNative934(){
    _nativeRevision934++;
    _driveNative934();
  }
  void _driveNative934(){
    if(_nativeJob934!=null||_saving||_nativeRevision934==_nativeShown934)return;
    final stroke=_active,path=widget.basePath,id=widget.layerId,token=_loadToken,version=_nativeRevision934;
    final current=_images[path];
    if(stroke?.native934==null||path==null||current==null)return;
    final img=current.clone(),count=stroke!.samples.length;
    _nativeFrames944.begin(stroke,count);
    _nativeJob934=()async{
      try{
        final fresh=await _nativeRender934(img,stroke);
        if(!mounted||_loadToken!=token||widget.layerId!=id||
            (!identical(stroke,_active)&&!identical(stroke,_nativeFinal944))||
            (_saving&&(!identical(stroke,_nativeFinal944)||count!=stroke.samples.length))){
          fresh.dispose();return;
        }
        setState((){_nativeFrames944.publish(stroke,count);_publishNative934(fresh,path,id);});
      }catch(e){if(mounted&&_loadToken==token&&identical(stroke,_active))setState(()=>_loadError='PhotoCraft: $e');}
      finally{img.dispose();_nativeFrames944.complete(stroke);_nativeJob934=null;_nativeShown934=version;if(mounted)_driveNative934();}
    }();
  }

  Future<void> _saveNative934(CanvasStroke stroke)async{
    final src=_images[widget.basePath],path=widget.basePath,id=widget.layerId,token=_loadToken;
    if(src==null||path==null)return;
    final savedDraft=_draft??_fallback,key=widget.draftKey,save=widget.onSave,count=stroke.samples.length;
    setState((){_saving=true;_nativeFinal944=stroke;_loadError=null;});
    ui.Image? encoding;
    try{
      // Only wait for a frame which can actually satisfy this commit.
      if(!_nativeFrames944.ready(stroke,count)&&_nativeFrames944.pending(stroke,count))await _nativeJob934;
      if(!mounted||token!=_loadToken||widget.layerId!=id)return;
      if(_nativeFrames944.ready(stroke,count)&&_nativePath934==path&&_nativeLayer934==id){
        encoding=_nativeFront934?.clone();
      }
      if(encoding==null){
        final copy=src.clone();
        try{
          final fresh=await _nativeRender934(copy,stroke);
          if(!mounted||token!=_loadToken||widget.layerId!=id){fresh.dispose();return;}
          encoding=fresh.clone();
          setState((){_nativeFrames944.publish(stroke,count);_publishNative934(fresh,path,id);});
        }finally{copy.dispose();}
      }
      final data=await encoding.toByteData(format:ui.ImageByteFormat.png);
      if(!mounted||token!=_loadToken||widget.layerId!=id)return;
      if(data==null)throw StateError('PhotoCraft PNG エンコード失敗');
      await save(data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes));
      savedDraft.strokes.clear();savedDraft.redo.clear();
      if(key!=null&&key!=widget.draftKey)_controls.forget(key);
    }catch(e){if(mounted)setState(()=>_loadError='PhotoCraft: $e');}
    finally{
      encoding?.dispose();_nativeReadback944.clear();
      if(identical(_nativeFinal944,stroke))_nativeFinal944=null;
      if(mounted)setState(()=>_saving=false);
    }
  }

  PhotoTonePrograms? _toneShader;
  String? _toneError;
  bool _toneLoading=false;
  bool get _toneNeeded=>widget.layers.any((l)=>PhotoDocumentAdjustment.parse(l.path)?.nonlinear==true);
  bool get _toneReady=>!_toneNeeded||_toneShader!=null;
  Future<void> _loadTone() async {
    if(!_toneNeeded||_toneShader!=null||_toneLoading||_toneError!=null)return;
    _toneLoading=true;
    try{final shader=await photoToneProgram();if(mounted)setState(()=>_toneShader=shader);}
    catch(e){if(mounted)setState(()=>_toneError='レベル補正／トーンカーブの描画シェーダーを読み込めません: $e');}
    finally{_toneLoading=false;}
  }
  late final RasterControls _controls=widget.controls??RasterControls();
  late RasterDraft? _draft=widget.draftKey==null?RasterDraft():_controls.draft(widget.draftKey!);
  final RasterDraft _fallback=RasterDraft();
  List<CanvasStroke> get _strokes=>(_draft??_fallback).strokes;
  List<CanvasStroke> get _redo=>(_draft??_fallback).redo;
  CanvasStroke? _active;
  int? _pointer;
  bool get _pressure=>_controls.pressure;
  set _pressure(bool v)=>_controls.change(()=>_controls.pressure=v);
  double get _opacity=>_controls.opacity;
  set _opacity(double v)=>_controls.change(()=>_controls.opacity=v);
  static const _maxSamples = 32768;
  static const _maxStrokes = 1024;
  int get _sampleCount => _strokes.fold(0, (int n, s) => n + s.samples.length) + (_active?.samples.length ?? 0);
  bool get _atLimit => _sampleCount >= _maxSamples || _strokes.length >= _maxStrokes;
  Color get _color=>_controls.color;
  set _color(Color v)=>_controls.change(()=>_controls.color=v);
  double get _width=>_controls.width;
  set _width(double v)=>_controls.change(()=>_controls.width=v);
  bool get _erase=>_controls.erase;
  set _erase(bool v)=>_controls.change(()=>_controls.erase=v);
  bool _saving = false;
  int? _photoPointer;
  String? _photoGesture;
  Offset? _photoStartGlobal;
  Offset? _gradientStart;
  CanvasStroke? _gradientPreview;
  final List<CanvasSample> _retouchSamples=[];
  Offset? _retouchOffset;
  Offset? _photoStartCenter;
  CanvasLayer? _transformLayer;
  PhotoLayerTransform? _transformPreview,_transformStart;
  Offset? _transformPointerStart;
  int _transformHandle=-1,_transformRevision=0;
  bool _freeTransform=false;
  ui.Image? _liftedPixels;
  Path? _liftedPath;
  PhotoCanvasSelection? _liftedSelection;
  Rect? _liftedBounds;
  bool get _pixelTransform=>_freeTransform&&_liftedPixels!=null;
  bool get _canPixelTransform=>_controls.selectionFor(widget.layerId)?.mask935==null&&_canPaint&&_clipboardReady&&_loadError==null&&_controls.selectionFor(widget.layerId)?.invert==false&&_controls.selectionFor(widget.layerId)?.valid==true&&_sourceBounds!=null&&_activeLayer?.transformable==true;
  Future<void> _beginPixelTransform() async {
    final base=_images[widget.basePath],bounds=_sourceBounds,selection=_controls.selectionFor(widget.layerId),layer=_activeLayer;
    if(!_canPixelTransform||base==null||bounds==null||selection==null||layer==null)return;
    final path=Path.combine(PathOperation.intersect,selection.path(bounds),Path()..addRect(bounds)),frame=path.getBounds();
    if(frame.isEmpty)return;
    final token=_loadToken,epoch=_controls.projectEpoch,revision=widget.revision,tool=_controls.currentTool;
    setState(()=>_sampling=true);
    ui.Image? lifted;
    try{
      lifted=await photoLiftSelection(base,bounds,path);
      if(!mounted||token!=_loadToken||epoch!=_controls.projectEpoch||revision!=widget.revision||!identical(selection,_controls.selectionFor(widget.layerId))||tool!=_controls.currentTool||!_canPaint)return;
      setState((){_liftedPixels=lifted;_liftedPath=path;_liftedSelection=selection;_liftedBounds=frame;_freeTransform=true;_transformLayer=layer;_transformPreview=const PhotoLayerTransform();_transformRevision=revision;});
      lifted=null;_controls.tool('transform');
    }catch(e){if(mounted)setState(()=>_loadError=e.toString());}
    finally{lifted?.dispose();if(mounted)setState(()=>_sampling=false);}
  }
  Future<void> _commitPixelTransform() async {
    final source=_images[widget.basePath],lifted=_liftedPixels,path=_liftedPath,selection=_liftedSelection,bounds=_sourceBounds,pose=_transformPreview;
    if(!_pixelTransform||_saving||_sampling||_photoPointer!=null||source==null||lifted==null||path==null||selection==null||bounds==null||pose==null)return;
    if(_transformRevision!=widget.revision||!identical(selection,_controls.selectionFor(widget.layerId))||!_canPaint){_cancelTransform();return;}
    if(pose==const PhotoLayerTransform()){_cancelTransform();return;}
    final w=source.width,h=source.height,token=_loadToken,epoch=_controls.projectEpoch,revision=widget.revision,layer=widget.layerId,save=widget.onSave;
    bool current()=>mounted&&token==_loadToken&&epoch==_controls.projectEpoch&&revision==widget.revision&&layer==widget.layerId&&_pixelTransform&&identical(selection,_controls.selectionFor(layer));
    setState((){_saving=true;_loadError=null;});
    try{
      final warped=await photoWarpSelection416(lifted,bounds,path.getBounds(),pose);
      final ui.Image output;
      try{
        if(!current())return;
        final recorder=ui.PictureRecorder(),canvas=ui.Canvas(recorder);
        canvas.scale(w/bounds.width,h/bounds.height);canvas.translate(-bounds.left,-bounds.top);
        photoDrawTransformedPixels(canvas,source,lifted,bounds,path,pose,quality:FilterQuality.none,warped:warped);
        final picture=recorder.endRecording();
        try{output=await picture.toImage(w,h);}finally{picture.dispose();}
      }finally{warped.dispose();}
      try{
        final data=await output.toByteData(format:ui.ImageByteFormat.png);
        if(data==null)throw StateError('変形画像のPNGエンコードに失敗しました');
        if(!current())return;
        setState((){_photoCancel();_resetTransform();});_controls.tool('move');
        await save(data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes));
        if(epoch==_controls.projectEpoch&&layer==widget.layerId&&identical(selection,_controls.selectionFor(layer))){
          final next=selection.transformed(bounds,pose);
          _controls.setSelection(Path.combine(PathOperation.intersect,next.path(bounds),Path()..addRect(bounds)).getBounds().isEmpty?null:next);
        }
      }finally{output.dispose();}
    }catch(e){if(mounted)setState(()=>_loadError=e.toString());}
    finally{if(mounted)setState(()=>_saving=false);}
  }
  Offset _pixelTransformScreen(Offset p)=>_activePose.forward(_transformPreview!.forward(p));
  bool _pixelTransformDown(PointerDownEvent e,Size size){
    if(!_pixelTransform||_saving||_sampling)return true;
    final pose=_transformPreview!,frame=_liftedBounds!,p=_screenPoint(e.localPosition,size),unit=960/size.width/_controls.zoom,handles=photoTransformHandles(frame);
    var handle=-1;var nearest=double.infinity;
    for(var i=0;i<handles.length;i++){final d=(_pixelTransformScreen(handles[i])-p).distance;if(d<nearest){nearest=d;handle=i;}}
    final local=_activePose.inverse(p);
    if(nearest>10*unit){if(handle.isEven&&nearest<=24*unit&&!frame.contains(pose.inverse(local))){handle=-2;}else{handle=-1;}}
    if(handle==-1&&!frame.contains(pose.inverse(local)))return true;
    setState((){_transformStart=pose;_transformPointerStart=local;_transformHandle=handle;_photoPointer=e.pointer;_photoGesture='layer_transform';});return true;
  }
  void _flipSelectedPixels419(bool horizontal){
    if(!_pixelTransform||_saving||_sampling||_photoPointer!=null||_transformRevision!=widget.revision)return;
    setState(()=>_transformPreview=_transformPreview!.flippedPixels(_liftedBounds!.center,horizontal:horizontal));
  }
  void _pixelTransformMove(PointerEvent e,Size size){
    final t=_transformStart!,p=_canvasPoint(e.localPosition,size),start=_transformPointerStart!,delta=p-start,keys=HardwareKeyboard.instance,i=_transformHandle,frame=_liftedBounds!;
    if((_activePose.forward(p)-_activePose.forward(start)).distance<2*960/size.width/_controls.zoom){setState(()=>_transformPreview=t);return;}
    final handles=photoTransformHandles(frame);
    final next=i==-2?photoRotateSelection(t,frame.center,start,p,snap:keys.isShiftPressed):i>=0?t.resized(handles[i],keys.isAltPressed?frame.center:handles[(i+4)%8],delta,horizontal:i!=1&&i!=5,vertical:i!=3&&i!=7,proportional:!keys.isShiftPressed):t.moved(delta,constrain:keys.isShiftPressed);
    setState(()=>_transformPreview=next);
  }
  final Map<String,Uint8List> _hitAlpha={};
  CanvasLayer? get _activeLayer {for(final l in widget.layers){if(l.id==widget.layerId)return l;}return null;}
  PhotoLayerTransform get _activePose=>_activeLayer?.transform??const PhotoLayerTransform();
  bool get _canTransform=>_toneReady&&widget.onTransform!=null&&!_loading&&!_saving&&!_sampling&&!_controls.hasDraft&&!_controls.hasCompositeDraft&&_controls.selectionFor(widget.layerId)==null&&_loadError==null;
  Rect? _boundsFor(CanvasLayer l){final image=_images[l.path];return image==null?null:canvasImageRect(image.width,image.height);}
  bool _sourceHit(CanvasLayer l,Offset p){
    final r=_boundsFor(l),alpha=_hitAlpha[l.path];
    if(r==null||alpha==null||l.opacity<=0||l.groupScopes.any((g)=>g.$2<=0))return false;
    final local=l.transform.inverse(p);if(!r.contains(local))return false;
    return photoSampleAlpha(Offset((local.dx-r.left)/r.width*128,(local.dy-r.top)/r.height*128),128,128,(x,y)=>alpha[y*128+x])>0;
  }
  bool _hit(CanvasLayer l,Offset p,Map<String,CanvasLayer> byId){
    if(l.clipped&&l.groupScopes.isEmpty)return false;
    return photoVisibleClippedHit(sourceHit:_sourceHit(l,p),baseId:l.clipped?l.groupScopes.last.$1:null,baseHit:(id){
      final base=byId[id];return base!=null&&!base.clipped&&base.id!=l.id&&_sourceHit(base,p);
    });
  }
  void _resetTransform(){_liftedPixels?.dispose();_liftedPixels=null;_liftedPath=null;_liftedSelection=null;_liftedBounds=null;_transformLayer=null;_transformPreview=null;_transformStart=null;_transformPointerStart=null;_transformHandle=-1;_freeTransform=false;}
  void _cancelTransform(){if(!mounted||_saving)return;setState((){_photoCancel();_resetTransform();});if(_controls.currentTool=='transform')_controls.tool('move');}
  void _beginFreeTransform(){if(_controls.selectionFor(widget.layerId)!=null){unawaited(_beginPixelTransform());return;}final l=_activeLayer;if(!_canTransform||_freeTransform||_photoPointer!=null||_active!=null||l==null||!l.transformable||_boundsFor(l)==null)return;setState((){_freeTransform=true;_transformLayer=l;_transformPreview=l.transform;_transformRevision=widget.revision;});_controls.tool('transform');}
  void _commitTransform(){if(_saving||_sampling||(_freeTransform&&_photoPointer!=null))return;if(_pixelTransform){unawaited(_commitPixelTransform());return;}final l=_transformLayer,t=_transformPreview,rev=_transformRevision;setState((){_photoCancel();_resetTransform();});if(_controls.currentTool=='transform')_controls.tool('move');if(l==null||t==null||rev!=widget.revision)return;try{if(t!=l.transform)widget.onTransform?.call(l.id,t,rev);else if(l.id!=widget.layerId)widget.onSelect?.call(l.id);}catch(e){if(mounted)setState(()=>_loadError=e.toString());}}
  bool _transformDown(PointerDownEvent e,Size size,String mode){
    if(_pixelTransform)return _pixelTransformDown(e,size);
    if(!_canTransform||_controls.selectionFor(widget.layerId)!=null)return true;
    final p=_screenPoint(e.localPosition,size),keys=HardwareKeyboard.instance;
    CanvasLayer? l=_freeTransform?_transformLayer:_activeLayer;
    final selectedBounds=l==null?null:_boundsFor(l);
    final handleHit=!_freeTransform&&_controls.showTransformControls&&l!=null&&selectedBounds!=null&&photoTransformHandles(selectedBounds).any((q)=>(l!.transform.forward(q)-p).distance<=24*960/size.width/_controls.zoom);
    if(!_freeTransform&&!handleHit&&(_controls.moveAutoSelect!=(keys.isControlPressed||keys.isMetaPressed))){if(widget.layers.any((v)=>!photoAdjustmentPath(v.path)&&!_hitAlpha.containsKey(v.path)))return true;final byId={for(final layer in widget.layers)layer.id:layer};l=null;for(final candidate in widget.layers.reversed){if(_hit(candidate,p,byId)){l=candidate;break;}}}
    final chosen=l;if(chosen==null||!chosen.transformable||_boundsFor(chosen)==null)return true;
    final t=_freeTransform?_transformPreview!:chosen.transform,r=_boundsFor(chosen)!;
    var handle=-1;
    if(_freeTransform||_controls.showTransformControls){final handles=photoTransformHandles(r),unit=960/size.width/_controls.zoom;var nearest=double.infinity;for(var i=0;i<handles.length;i++){final d=(t.forward(handles[i])-p).distance;if(d<nearest){nearest=d;handle=i;}}if(nearest>10*unit){final corner=handle.isEven;if(corner&&nearest<=24*unit&&!r.contains(t.inverse(p)))handle=-2;else handle=-1;}}
    if(handle==-1&&!r.contains(t.inverse(p)))return true;
    setState((){_transformLayer=chosen;_transformRevision=widget.revision;_transformStart=t;_transformPreview=t;_transformPointerStart=p;_transformHandle=handle;_photoPointer=e.pointer;_photoGesture='layer_transform';});return true;
  }
  void _transformMove(PointerEvent e,Size size){if(_pixelTransform){_pixelTransformMove(e,size);return;}final t=_transformStart!,p=_screenPoint(e.localPosition,size),start=_transformPointerStart!,d=p-start,keys=HardwareKeyboard.instance;final i=_transformHandle;PhotoLayerTransform next;
    if(d.distance<2*960/size.width/_controls.zoom){setState(()=>_transformPreview=t);return;}
    if(i==-2){next=t.rotated(start,p,snap:keys.isShiftPressed);}else if(i>=0){final h=photoTransformHandles(_boundsFor(_transformLayer!)!);next=t.resized(h[i],h[(i+4)%8],d,horizontal:i!=1&&i!=5,vertical:i!=3&&i!=7,proportional:!keys.isShiftPressed,centered:keys.isAltPressed);}else{next=t.moved(d,constrain:keys.isShiftPressed);}
    setState(()=>_transformPreview=next);
  }
  // One worker in flight. Each cancellation invalidates any delayed image.
  ui.Image? _effectImage420;
  PhotoEffectRecipe? _effectPending420,_gradientDraft420;
  int _effectGeneration420=0;
  bool _effectRunning420=false;
  String get _effectKey420=>'avs-canvas-draft:${widget.layerId}';
  // The dock owns the encoded frame; the canvas owns its decoded image.
  // One decode at a time, with only the latest pending frame retained.
  PhotoStylePreview421? _styleDecoded421,_stylePending421,_styleInFlight421;
  ui.Image? _styleImage421;
  bool _styleDecoding421=false;
  int _styleGeneration421=0;
  String get _styleKey421=>'avs-style-preview:${widget.layerId}';
  PhotoStylePreview421? get _styleWanted421=>widget.overview?null:_controls.stylePreview421(widget.layerId,widget.basePath,widget.revision);
  bool get _showStyle421 {
    final wanted=_styleWanted421,shown=_styleDecoded421;
    return _styleImage421!=null&&wanted!=null&&shown!=null&&identical(wanted.owner,shown.owner)&&shown.matches(widget.layerId,widget.basePath,widget.revision,_controls.projectEpoch)&&_effectImage420==null&&_photoPointer==null&&_active==null&&!_freeTransform&&!_saving&&!_sampling;
  }
  void _clearStyle421(){_styleGeneration421++;_stylePending421=null;_styleInFlight421=null;_styleDecoded421=null;_styleImage421?.dispose();_styleImage421=null;}
  void _syncStyle421(){
    final wanted=_styleWanted421;
    if(wanted==null){if(_styleImage421!=null||_stylePending421!=null||_styleDecoding421)_clearStyle421();return;}
    if(identical(wanted,_styleDecoded421)||identical(wanted,_stylePending421)||identical(wanted,_styleInFlight421))return;
    _stylePending421=wanted;
    if(!_styleDecoding421)unawaited(_decodeStyle421());
  }
  Future<void> _decodeStyle421()async{
    _styleDecoding421=true;
    try{
      while(mounted&&_stylePending421!=null){
        final frame=_stylePending421!,generation=_styleGeneration421;_stylePending421=null;_styleInFlight421=frame;
        ui.Image? image;
        try{
          final codec=await ui.instantiateImageCodec(frame.png);
          try{image=(await codec.getNextFrame()).image;}finally{codec.dispose();}
          if(!mounted||generation!=_styleGeneration421||!identical(_styleWanted421,frame))continue;
          final old=_styleImage421;setState((){_styleImage421=image;_styleDecoded421=frame;});image=null;old?.dispose();
        }catch(_){/* A transient decode failure must not replace the committed artwork. */
          if(mounted&&generation==_styleGeneration421&&identical(_styleWanted421,frame))setState(_clearStyle421);
        }finally{image?.dispose();}
      }
    }finally{_styleInFlight421=null;_styleDecoding421=false;}
  }
  Map<String,ui.Image> get _displayImages420=>_effectImage420==null&&!_showStyle421?_images:{..._images,if(_effectImage420!=null)_effectKey420:_effectImage420!,if(_showStyle421)_styleKey421:_styleImage421!};
  void _clearEffect420(){_effectGeneration420++;_effectPending420=null;_gradientDraft420=null;final old=_effectImage420;_effectImage420=null;old?.dispose();}
  void _queueEffect420(PhotoEffectRecipe recipe){
    if(widget.renderEffect420==null)return;
    _effectPending420=recipe;
    if(!_effectRunning420)unawaited(_drainEffect420());
  }
  Future<void> _drainEffect420() async {
    _effectRunning420=true;
    try{
      while(mounted&&_effectPending420!=null){
        final recipe=_effectPending420!,generation=_effectGeneration420,revision=widget.revision,epoch=_controls.projectEpoch,render=widget.renderEffect420;
        _effectPending420=null;if(render==null)break;
        ui.Image? image;
        try{
          final bytes=await render(recipe);
          if(!mounted||generation!=_effectGeneration420||revision!=widget.revision||epoch!=_controls.projectEpoch)continue;
          final codec=await ui.instantiateImageCodec(bytes);
          try{image=(await codec.getNextFrame()).image;}finally{codec.dispose();}
          if(!mounted||generation!=_effectGeneration420||revision!=widget.revision||epoch!=_controls.projectEpoch)continue;
          final old=_effectImage420;
          setState(()=>_effectImage420=image);image=null;old?.dispose();
        }catch(e){if(mounted&&generation==_effectGeneration420&&revision==widget.revision&&epoch==_controls.projectEpoch)setState(()=>_loadError=e.toString());}
        finally{image?.dispose();}
      }
    }finally{_effectRunning420=false;}
  }
  List<Offset>? _gradientLineStart420;
  Offset? _gradientPointerStart420,_angleLast427;
  double _angleAccumulated427=0;
  int _gradientHandle420=-1;
  PhotoGradientStop422? _gradientStop422;
  Offset? _gradientPress425;
  Duration? _gradientTime425;
  bool _gradientDragged425=false,_gradientMenu425=false;
  String? _gradientLastTapKey425;
  Duration? _gradientLastTapTime425;
  Offset? _gradientLastTapPoint425;
  PhotoGradientStop422? _gradientSelected425;
  String? _gradientSelectedIdentity425;
  PhotoGradientStop422? get _selectedStop425=>_gradientSelectedIdentity425==_gradientIdentity425()?_gradientSelected425:null;
  void _selectGradientStop425(PhotoGradientStop422? stop){
    _gradientSelected425=stop;_gradientSelectedIdentity425=stop==null?null:_gradientIdentity425();
  }
  void _deleteGradientStop425(){
    final root=widget.effectRecipe420,stop=_selectedStop425;
    if(root==null||stop==null||!_canGradient420||_gradientMenu425||_photoPointer!=null)return;
    final next=photoGradientEdit425(root,stop,remove:true);
    if(identical(root,next))return;
    setState(()=>_selectGradientStop425(null));unawaited(_commitGradient420(next));
  }
  String _gradientIdentity425()=>jsonEncode([_controls.projectEpoch,widget.revision,widget.layerId,widget.basePath,widget.effectRecipe420?.toJson()]);
  bool get _angleGradient427=>_gradientStage422?.gradientShape=='angle';
  double _gradientLocalUnit427(double unit){
    final local=_gradientLocal420,world=_gradientGuide420;
    if(local.length!=2||world.length!=2)return unit;
    return unit*(local[1]-local[0]).distance/math.max((world[1]-world[0]).distance,1e-9);
  }
  Offset _gradientMarker427(PhotoGradientStop422 stop,List<Offset> guide,double unit)=>_angleGradient427
      ?_activePose.forward(photoAngleStopPoint427(stop,_gradientLocal420,_gradientLocalUnit427(unit)))
      :photoGradientStopPoint422(stop,guide,unit);
  double? _gradientTrack427(Offset screen,List<Offset> guide,double unit,int row)=>_angleGradient427
      ?photoAngleTrack427(_activePose.inverse(screen),_gradientLocal420,_gradientLocalUnit427(unit),row:row)
      :photoGradientTrack425(screen,guide,unit,row:row);
  PhotoGradientStop422? _gradientHit425(Offset screen,List<Offset> guide,double tolerance){
    if(guide.length!=2||(guide[1]-guide[0]).distanceSquared<=1e-8)return null;
    PhotoGradientStop422? stop;var nearest=tolerance*.85;
    for(final marker in _gradientStops422){final dist=(screen-_gradientMarker427(marker,guide,tolerance/12)).distance;if(dist<nearest){nearest=dist;stop=marker;}}
    if(stop!=null||_angleGradient427)return stop;
    // Interior color-stop anchors on the line are also valid targets;
    // the endpoint circles retain priority for geometric drags.
    if((screen-guide[0]).distance<=tolerance||(screen-guide[1]).distance<=tolerance)return null;
    nearest=tolerance*.55;
    for(final marker in _gradientStops422){
      if(marker.alpha)continue;
      final dist=(screen-(guide[0]+(guide[1]-guide[0])*marker.location)).distance;
      if(dist<nearest){nearest=dist;stop=marker;}
    }
    return stop;
  }
  Future<void> _gradientEditMenu425(PhotoGradientStop422 stop,Offset global,{bool direct=false})async{
    final root=widget.effectRecipe420;
    if(root==null||!_canGradient420||_gradientMenu425||_photoPointer!=null)return;
    final identity=_gradientIdentity425();
    bool current()=>mounted&&_canGradient420&&_photoPointer==null&&identity==_gradientIdentity425();
    setState((){_gradientMenu425=true;_gradientLastTapKey425=null;_selectGradientStop425(stop);});
    try{
      final overlay=Overlay.of(context).context.findRenderObject() as RenderBox;
      final pos=overlay.globalToLocal(global);
      final choice=direct?'edit':await showMenu<String>(context:context,position:RelativeRect.fromSize(Rect.fromLTWH(pos.dx,pos.dy,1,1),overlay.size),items:[
        PopupMenuItem(value:'edit',child:Text(stop.alpha?avsMessage822(context,'gui.18dedfa5ee288850'):avsMessage822(context,'gui.cd93ba1d29d8ba70'))),
        PopupMenuItem(value:'delete',enabled:_gradientStops422.where((s)=>s.alpha==stop.alpha).length>2,child: Text(avsMessage822(context,'gui.8deafb711f09a3a2')))]);
      if(!current()||choice==null)return;
      PhotoEffectRecipe next=root;
      if(choice=='delete'){next=photoGradientEdit425(root,stop,remove:true);}
      else if(choice=='edit'){
        if(stop.alpha){
          final stage=photoLiveGradient422(root)!;
          final ramp=PhotoGradientRamp(stage.styleColor,stage.gradientTo,stage.gradientEndOpacity,stage.gradientColorStops,stage.gradientOpacityStops);
          var value=ramp.opacities[stop.index][1];
          final result=await showDialog<double>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>AlertDialog(title: Text(avsMessage822(context,'gui.0a6943450455cb86')),content:Column(mainAxisSize:MainAxisSize.min,children:[Text('${(value*100).round()}%'),Slider(value:value,onChanged:(v)=>refresh(()=>value=v))]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),TextButton(onPressed:()=>Navigator.pop(ctx,value),child:const Text('OK'))])));
          if(!current()||result==null)return;
          next=photoGradientEdit425(root,stop,value:result);
        }else{
          final color=await showColorCircle(context,stop.color);
          if(!current()||color==null)return;
          next=photoGradientEdit425(root,stop,value:(color.toARGB32()&0xffffff).toDouble());
        }
      }
      if(current()&&!identical(root,next))await _commitGradient420(next);
    }finally{if(mounted)setState(()=>_gradientMenu425=false);else _gradientMenu425=false;}
  }
  void _gradientTap425(PointerUpEvent e,Size size,int handle,PhotoGradientStop422? stop,Duration? pressed){
    final root=widget.effectRecipe420;if(root==null||!_canGradient420||size.isEmpty)return;
    if(stop!=null){
      setState(()=>_selectGradientStop425(stop));
      final key=jsonEncode([_gradientIdentity425(),stop.alpha,stop.index,stop.location]);
      final last=_gradientLastTapTime425,point=_gradientLastTapPoint425;
      final doubleTap=key==_gradientLastTapKey425&&last!=null&&point!=null&&e.timeStamp>=last&&e.timeStamp-last<=const Duration(milliseconds:300)&&(e.position-point).distance<=18;
      final longPress=e.kind==ui.PointerDeviceKind.touch&&pressed!=null&&e.timeStamp-pressed>=const Duration(milliseconds:500);
      if(longPress||doubleTap){_gradientLastTapKey425=null;unawaited(_gradientEditMenu425(stop,e.position,direct:!longPress));return;}
      _gradientLastTapKey425=key;_gradientLastTapTime425=e.timeStamp;_gradientLastTapPoint425=e.position;return;
    }
    _gradientLastTapKey425=null;setState(()=>_selectGradientStop425(null));
    if(handle!=2&&handle!=4&&handle!=5)return;
    if(_angleGradient427&&handle==2)return;
    final t=_gradientTrack427(_screenPoint(e.localPosition,size),_gradientGuide420,960/size.width/_controls.zoom,handle==4?-1:handle==5?1:0);
    if(t==null)return;
    final next=photoGradientInsert425(root,handle==4,t);
    if(!identical(next,root))unawaited(_commitGradient420(next));
  }
  bool get _canGradient420=>!widget.overview&&widget.commitGradient420!=null&&widget.renderEffect420!=null&&_controls.currentTool=='gradient'&&_controls.maskTarget==null&&!_loading&&!_saving&&!_sampling&&!_freeTransform&&!_controls.hasDraft&&!_controls.hasCompositeDraft&&_sourceBounds!=null&&photoLiveGradient422(widget.effectRecipe420)!=null;
  List<Offset> get _gradientLocal420 {if(!_canGradient420)return const [];final recipe=photoLiveGradient422(_gradientDraft420??widget.effectRecipe420);return recipe==null?const []:photoLiveHandles422(recipe,_sourceBounds!);}
  List<Offset> get _gradientGuide420=>_gradientLocal420.map(_activePose.forward).toList();
  PhotoEffectRecipe? get _gradientStage422=>_canGradient420?photoLiveGradient422(_gradientDraft420??widget.effectRecipe420):null;
  Path? get _gradientOutline422 {final r=_gradientStage422;return r==null?null:photoGradientOutline422(r.gradientShape,_gradientLocal420)?.transform(_activePose.matrix);}
  List<PhotoGradientStop422> get _gradientStops422 {final r=_gradientStage422;return r==null?const []:photoGradientStops422(r);}

  bool _gradientDown420(PointerDownEvent e,Size size){
    final line=_gradientLocal420,p=_canvasPoint(e.localPosition,size),screen=_screenPoint(e.localPosition,size),guide=_gradientGuide420;
    if(line.length!=2)return true;
    final tolerance=12*960/size.width/_controls.zoom,d=guide[1]-guide[0];
    var handle=-1;
    final stop=_gradientHit425(screen,guide,tolerance);
    if(stop!=null){handle=3;}
    else if((screen-guide[0]).distance<=tolerance){handle=0;}else if((screen-guide[1]).distance<=tolerance){handle=1;}else if(d.distanceSquared>0){final q=screen-guide[0],t=((q.dx*d.dx+q.dy*d.dy)/d.distanceSquared).clamp(0.0,1.0).toDouble();if((q-d*t).distance<=tolerance)handle=2;}
    if(handle<0){
      if(_gradientTrack427(screen,guide,tolerance/12,-1)!=null){handle=4;}
      else if(_gradientTrack427(screen,guide,tolerance/12,1)!=null){handle=5;}
    }
    if(handle<0){_gradientLastTapKey425=null;setState(()=>_selectGradientStop425(null));return true;}
    setState((){_gradientPress425=e.position;_gradientTime425=e.timeStamp;_gradientDragged425=false;_photoPointer=e.pointer;_photoGesture='live_gradient420';_gradientLineStart420=line;_gradientPointerStart420=p;_angleLast427=p;_angleAccumulated427=0;_gradientHandle420=handle;_gradientStop422=stop;_loadError=null;});return true;
  }
  void _gradientMove420(PointerEvent e,Size size){
    final line=_gradientLineStart420,origin=_gradientPointerStart420,root=widget.effectRecipe420;
    if(line==null||origin==null||root==null||_sourceBounds==null)return;
    final press=_gradientPress425;
    if(!_gradientDragged425){if(press==null||(e.position-press).distance<5)return;_gradientDragged425=true;_gradientLastTapKey425=null;}
    if(_gradientHandle420>=4)return;
    final delta=_canvasPoint(e.localPosition,size)-origin;
    if(delta.distanceSquared<1e-8&&_gradientDraft420==null)return;
    final d=line[1]-line[0],stop=_gradientStop422;
    final angleStop=stop!=null&&photoLiveGradient422(root)?.gradientShape=='angle';
    if(angleStop){final current=origin+delta;_angleAccumulated427+=photoAngleDelta427(_angleLast427??origin,current,line);_angleLast427=current;}
    final next=delta.distanceSquared<1e-8&&!angleStop?root:stop!=null&&d.distanceSquared>1e-8?photoGradientMoveStop422(root,stop,angleStop?_angleAccumulated427:(delta.dx*d.dx+delta.dy*d.dy)/d.distanceSquared):photoGradientLine422(root,_sourceBounds!,line[0]+(_gradientHandle420==1?Offset.zero:delta),line[1]+(_gradientHandle420==0?Offset.zero:delta));
    if(jsonEncode(next.toJson())==jsonEncode((_gradientDraft420??root).toJson()))return;
    setState(()=>_gradientDraft420=next);_queueEffect420(next);
  }
  Future<void> _commitGradient420(PhotoEffectRecipe recipe)async{
    final save=widget.commitGradient420;if(save==null)return;
    setState(()=>_saving=true);
    try{await save(recipe);}catch(e){if(mounted)setState(()=>_loadError=e.toString());}finally{if(mounted)setState(()=>_saving=false);}
  }
  List<CanvasLayer> get _displayLayers=>[for(final l in widget.layers)if(_effectImage420!=null&&l.id==widget.layerId)CanvasLayer(l.id,_effectKey420,opacity:l.opacity,blend:l.blend,transform:l.transform,transformable:l.transformable,groupScopes:l.groupScopes,clipped:l.clipped)else if(_showStyle421&&l.id==widget.layerId)photoStyleLayer421(l,_styleKey421,_boundsFor(l))else if(_maskPreview!=null&&l.id==widget.layerId)CanvasLayer(l.id,l.path,opacity:l.opacity,blend:l.blend,transform:l.transform,transformable:l.transformable,groupScopes:l.groupScopes,clipped:l.clipped,adjustmentOverride:_maskPreview)else if(!widget.overview&&_controls.adjustmentPreview417(l.id,widget.revision)!=null)CanvasLayer(l.id,l.path,opacity:l.opacity,blend:l.blend,transform:l.transform,transformable:l.transformable,groupScopes:l.groupScopes,clipped:l.clipped,adjustmentOverride:_controls.adjustmentPreview417(l.id,widget.revision))else if(!_pixelTransform&&l.id==_transformLayer?.id&&_transformPreview!=null)CanvasLayer(l.id,l.path,opacity:l.opacity,blend:l.blend,transform:_transformPreview!,transformable:l.transformable,groupScopes:l.groupScopes,clipped:l.clipped)else l];
  Path? get _transformOutline {if(_pixelTransform)return (Path()..addRect(_liftedBounds!)).transform(_transformPreview!.matrix).transform(_activePose.matrix);final l=_transformLayer??_activeLayer;if(l==null||!l.transformable||!(_freeTransform||_controls.currentTool=='move'&&_controls.showTransformControls))return null;final r=_boundsFor(l);if(r==null)return null;final t=_transformPreview??l.transform;return (Path()..addRect(r)).transform(t.matrix);}
  List<Offset> get _transformPoints {if(_pixelTransform)return photoTransformHandles(_liftedBounds!).map(_pixelTransformScreen).toList();final l=_transformLayer??_activeLayer;if(_transformOutline==null||l==null)return [];return photoTransformHandles(_boundsFor(l)!).map((_transformPreview??l.transform).forward).toList();}

  List<Offset> _selectionPoints=[];
  Offset? _pixelStart;
  Offset _pixelDelta=Offset.zero;
  Path? get _pixelMovePath=>_photoGesture=='pixel_move'&&_sourceBounds!=null?_controls.selectionFor(widget.layerId)?.path(_sourceBounds!):null;
  Path? get _displaySelection {final bounds=_sourceBounds;if(widget.overview||bounds==null)return null;if(_pixelTransform)return _liftedPath!.transform(_transformPreview!.matrix).transform(_activePose.matrix);final path=_selection?.path(bounds);return path==null?null:path.shift(_photoGesture=='pixel_move'?_pixelDelta:Offset.zero).transform(_activePose.matrix);}
  final Map<int,Offset> _fingers={};
  bool _pinching=false,_suppressTouch=false;
  (int,double,Offset,Offset)? _track937;
  (int,Offset,Offset)? _middle937;
  double _pinchDistance=1,_pinchZoom=1;
  Offset _pinchMid=Offset.zero,_pinchCenter=Offset.zero;
  bool _touchDown(PointerDownEvent e,Size size){
    if(!_photoNavigation||e.kind!=ui.PointerDeviceKind.touch)return false;
    _fingers[e.pointer]=e.position;
    if(_suppressTouch)return true;
    if(_fingers.length<2)return false;
    // Abort only transient gestures. Never interrupt an already committed edit.
    if(_saving||_sampling||_freeTransform||size.isEmpty||(_pointer==null&&_photoPointer==null&&!['hand','move','rect','ellipse','lasso','pen','erase','gradient'].contains(_controls.currentTool))){_fingers.remove(e.pointer);return true;}
    final p=_fingers.values.take(2).toList();
    _pinchDistance=math.max(1.0,(p[0]-p[1]).distance);_pinchMid=(p[0]+p[1])/2;_pinchZoom=_controls.zoom;_pinchCenter=_controls.center;
    // The second pointer local position is already inverse-transformed.
    final anchor=Offset(e.localPosition.dx/size.width,e.localPosition.dy/size.height)-Offset((e.position.dx-_pinchMid.dx)/(size.width*_pinchZoom),(e.position.dy-_pinchMid.dy)/(size.height*_pinchZoom));
    _pinchAnchor=anchor;
    _gradientLastTapKey425=null;
    setState((){_active=null;_pointer=null;if(_photoGesture=='crop')_cropRect=_cropStart;_photoCancel();_resetTransform();_pinching=true;_suppressTouch=true;});return true;
  }
  Offset _pinchAnchor=Offset.zero;
  bool _touchMove(PointerMoveEvent e,Size size){
    if(e.kind!=ui.PointerDeviceKind.touch||!_fingers.containsKey(e.pointer))return false;
    _fingers[e.pointer]=e.position;if(!_suppressTouch)return false;
    if(_pinching&&_fingers.length>=2&&!size.isEmpty){final p=_fingers.values.take(2).toList(),mid=(p[0]+p[1])/2;final z=(photoZoomClip937(_pinchZoom*(p[0]-p[1]).distance/_pinchDistance));final shift=mid-_pinchMid;_controls.view(z,at:_pinchAnchor-(_pinchAnchor-_pinchCenter)*(_pinchZoom/z)-Offset(shift.dx/(size.width*z),shift.dy/(size.height*z)));}return true;
  }
  bool _touchEnd(PointerEvent e){
    if(e.kind!=ui.PointerDeviceKind.touch||!_fingers.containsKey(e.pointer))return false;
    _fingers.remove(e.pointer);final suppressed=_suppressTouch;
    if(suppressed)_pinching=false;if(_fingers.isEmpty){_suppressTouch=false;if(suppressed&&mounted)setState((){});}return suppressed;
  }
  PhotoDocumentAdjustment? _maskPreview;
  final List<List<double>> _maskDabs=[];
  Offset? _maskLast;
  bool _maskOverflow=false;
  Rect? get _maskBounds=>widget.adjustmentMaskCanvas?const Rect.fromLTWH(0,0,960,540):_sourceBounds;
  bool get _canMask=>_toneReady&&widget.onMaskStroke!=null&&widget.layerId!=null&&_controls.maskTarget==widget.layerId&&!_loading&&!_saving&&!_sampling&&!_controls.hasDraft&&!_controls.hasCompositeDraft&&_maskBounds!=null;
  void _maskSample(PointerEvent e,Size size){
    final b=_maskBounds;if(b==null)return;
    final p=widget.adjustmentMaskCanvas?_screenPoint(e.localPosition,size):_canvasPoint(e.localPosition,size);
    if(!b.contains(p)){_maskLast=null;return;}
    final pressure=_pressure?canvasPressure(e):1.0;
    final radius=(_width*pressure/2/math.min(b.width,b.height)).clamp(.001,.05).toDouble();
    final last=_maskLast;
    final spacing=math.max(.5,radius*math.min(b.width,b.height)*.4);
    final distance=last==null?0.0:(p-last).distance;
    if(last!=null&&distance<spacing)return;
    final count=math.max(1,(distance/spacing).ceil());
    if(_maskOverflow)return;
    if(_maskDabs.length+count>2048){_maskOverflow=true;_maskPreview=null;_clearEffect420();return;}
    final first=_maskDabs.length;
    final gray=widget.adjustmentMaskCanvas?photoAdjustmentMaskGray417(_color):(_color.computeLuminance()>=.5?1.0:0.0);
    for(var i=1;i<=count;i++){
      final q=last==null?p:Offset.lerp(last,p,i/count)!;
      _maskDabs.add([(q.dx-b.left)/b.width,(q.dy-b.top)/b.height,radius,_opacity,gray]);
    }
    // Reuse exactly the same quantized brush routine as the final Core command.
    // Apply only new dabs, not the entire accumulated stroke at every move.
    if(widget.adjustmentMaskCanvas){
      final recipe=_maskPreview??_activeLayer?.adjustment;
      if(recipe!=null&&recipe.mask!=null){_maskPreview=recipe.withMask(recipe.mask!.withDabs(_maskDabs.sublist(first)));}
    }
    if(!widget.adjustmentMaskCanvas&&widget.renderEffect420!=null){
      try{_queueEffect420(photoMaskWithDabs(widget.effectRecipe420,_maskDabs));}
      catch(e){_maskOverflow=true;_clearEffect420();_loadError=e.toString();}
    }
    _maskLast=p;
  }
  Future<void> _commitMask(List<List<double>> dabs)async{
    final save=widget.onMaskStroke;if(save==null||dabs.isEmpty)return;
    setState((){_saving=true;_loadError=null;});
    try{await save(dabs);}catch(e){if(mounted)setState(()=>_loadError=e.toString());}finally{if(mounted)setState(()=>_saving=false);}
  }
  Rect? get _sourceBounds {final image=_images[widget.basePath];return image==null?null:canvasImageRect(image.width,image.height);}
  bool get _photoNavigation=>!widget.overview&&widget.controls!=null;
  PhotoCanvasSelection? get _selection {
    final gesture=_photoGesture,id=widget.layerId,im=_images[widget.basePath];
    if(id!=null&&im!=null&&['row','column'].contains(gesture)&&_selectionPoints.isNotEmpty){
      return photoSinglePixelMarquee929(id,_selectionPoints.last,im.width,im.height,horizontal:gesture=='row');
    }
    return gesture!=null&&['rect','ellipse','lasso'].contains(gesture)&&id!=null?
      PhotoCanvasSelection(id,gesture,_selectionPoints):_controls.selectionFor(id);
  }

  Offset _normalizedSelection(Offset p,Size size,Rect r){final q=_canvasPoint(p,size);return Offset(((q.dx-r.left)/r.width).clamp(0.0,1.0).toDouble(),((q.dy-r.top)/r.height).clamp(0.0,1.0).toDouble());}
  Rect? _cropRect,_cropStart;
  Offset? _cropOrigin;
  int _cropHandle=-1;
  Rect? get _docBounds {final doc=widget.documentSize;return doc==null?null:canvasImageRect(doc.width.round(),doc.height.round());}
  bool get _cropReady=>widget.onCrop!=null&&_docBounds!=null&&!_loading&&!_saving&&!_sampling&&!_controls.hasDraft&&!_controls.hasCompositeDraft;
  Rect? get _shownCrop=>_controls.currentTool=='crop'&&_cropReady?(_cropRect??_docBounds):null;
  void _cancelCrop(){setState((){_cropRect=null;_photoCancel();});_controls.tool('move');}
  Future<void> _applyCrop()async{
    final doc=widget.documentSize,r=_cropRect,b=_docBounds,save=widget.onCrop;
    if(!_cropReady||_photoPointer!=null||doc==null||r==null||b==null||save==null)return;
    final pixels=photoCropPixels(r,b,doc.width.round(),doc.height.round());
    if(pixels[2]<1||pixels[3]<1)return;
    setState(()=>_saving=true);try{await save(pixels);if(mounted){setState(()=>_cropRect=null);_controls.tool('move');}}
    catch(e){if(mounted)setState(()=>_loadError=e.toString());}finally{if(mounted)setState(()=>_saving=false);}
  }
  void _photoCancel(){_maskDabs.clear();_maskPreview=null;_maskLast=null;_maskOverflow=false;_pixelStart=null;_pixelDelta=Offset.zero;_photoPointer=null;_photoGesture=null;_selectionPoints=[];_gradientStart=null;_gradientPreview=null;_retouchSamples.clear();_retouchOffset=null;_clearEffect420();_gradientLineStart420=null;_gradientPointerStart420=null;_gradientStop422=null;_gradientPress425=null;_gradientTime425=null;_gradientDragged425=false;}
  bool _photoDown(PointerDownEvent e,Size size){
    if(!_photoNavigation||_saving||_sampling||_pointer!=null||size.isEmpty)return false;
    if(_photoPointer!=null)return true;
    final keys=HardwareKeyboard.instance;
    final space=keys.isLogicalKeyPressed(LogicalKeyboardKey.space);
    final tool=space?'hand':_controls.currentTool;
    final middle=e.kind==ui.PointerDeviceKind.mouse&&e.buttons==kMiddleMouseButton;
    if(!middle&&!['rect','ellipse','row','column','lasso','hand','zoom','gradient','bucket','move','transform','clone','heal','crop','maskBrush'].contains(tool))return false;
    if(e.kind==ui.PointerDeviceKind.mouse&&!middle&&e.buttons!=kPrimaryMouseButton)return true;
    final mode=middle?'hand':tool;
    if(_freeTransform&&mode!='hand'&&mode!='transform')return true;
    if(mode=='gradient'&&_canGradient420)return _gradientDown420(e,size);
    if(mode=='maskBrush'){
      if(!_canMask||_freeTransform)return true;
      if(_controls.selectionFor(widget.layerId)!=null){setState(()=>_loadError='マスクブラシを使用する前に選択範囲を解除してください。');return true;}
      if(!_maskBounds!.contains(widget.adjustmentMaskCanvas?_screenPoint(e.localPosition,size):_canvasPoint(e.localPosition,size)))return true;
      setState((){_photoPointer=e.pointer;_photoGesture='maskBrush';_maskDabs.clear();_maskPreview=null;_maskLast=null;_maskOverflow=false;_maskSample(e,size);_loadError=null;});return true;
    }
    if(mode=='crop'){
      final doc=_docBounds;if(!_cropReady||doc==null)return true;
      final p=_screenPoint(e.localPosition,size),start=_cropRect??doc;
      final handles=photoTransformHandles(start);int handle=-1;
      for(var i=0;i<handles.length;i++){if((handles[i]-p).distance<=12*960/size.width/_controls.zoom){handle=i;break;}}
      if(handle<0&&_cropRect!=null&&start.contains(p))handle=8;
      if(handle<0&&!doc.contains(p))return true;
      setState((){_cropStart=start;_cropOrigin=p;_cropHandle=handle;_photoPointer=e.pointer;_photoGesture='crop';});return true;
    }
    if(mode=='move'&&_controls.selectionFor(widget.layerId)!=null){
      final b=_sourceBounds,sel=_controls.selectionFor(widget.layerId),p=_canvasPoint(e.localPosition,size);
      if(_canPaint&&_clipboardReady&&b!=null&&sel!=null&&sel.mask935==null&&sel.path(b).contains(p)){setState((){_photoPointer=e.pointer;_photoGesture='pixel_move';_pixelStart=p;_pixelDelta=Offset.zero;});}return true;
    }
    if(mode=='move'||mode=='transform')return _transformDown(e,size,mode);
    if(_freeTransform&&mode!='hand'&&mode!='zoom')return true;
    if(mode=='zoom'){final q=_screenPoint(e.localPosition,size);_controls.zoomAt937(_controls.zoom*(keys.isAltPressed ? .8 : 1.25),const Offset(.5,.5)+(Offset(q.dx/960,q.dy/540)-_controls.center)*_controls.zoom);return true;}
    if(mode!='hand'&&(!_canPaint||_sourceBounds==null))return true;
    if(mode=='clone'||mode=='heal'){
      final bounds=_sourceBounds!,point=_canvasPoint(e.localPosition,size);if(!bounds.contains(point)||_strokes.isNotEmpty)return true;
      final normalized=Offset((point.dx-bounds.left)/bounds.width,(point.dy-bounds.top)/bounds.height);
      if((keys.isAltPressed&&!keys.isControlPressed)||_controls.retouchPick){_controls.setRetouchSource(widget.layerId!,normalized);setState(()=>_loadError=null);return true;}
      if(_controls.retouchLayer!=widget.layerId||_controls.retouchSource==null){setState(()=>_loadError='Alt＋クリックでサンプル元を指定してください。タッチでは「サンプル元を指定」を使用します。');return true;}
      final aligned=mode=='clone'?_controls.cloneAligned:_controls.healAligned,previous=mode=='clone'?_controls.cloneOffset:_controls.healOffset;
      setState((){_photoPointer=e.pointer;_photoGesture=mode;_retouchOffset=aligned&&previous!=null?previous:_controls.retouchSource!-normalized;_retouchSamples.add(_sample(e,size));_loadError=null;});return true;
    }
    if(mode=='bucket'){if(_sourceBounds!.contains(_canvasPoint(e.localPosition,size)))unawaited(_bucket(_canvasPoint(e.localPosition,size)));return true;}
    if(mode=='gradient'){
      final point=_canvasPoint(e.localPosition,size);if(!_sourceBounds!.contains(point)||_atLimit)return true;
      setState((){_photoPointer=e.pointer;_photoGesture=mode;_photoStartGlobal=e.position;_gradientStart=point;});return true;
    }
    setState((){_photoPointer=e.pointer;_photoGesture=mode;_photoStartGlobal=e.position;_photoStartCenter=_controls.center;if(mode!='hand'){final q=_normalizedSelection(e.localPosition,size,_sourceBounds!);_selectionPoints=mode=='lasso'?[q]:[q,q];}});return true;
  }
  bool _photoMove(PointerEvent e,Size size){
    if(e.pointer!=_photoPointer)return false;
    if(size.isEmpty)return true;
    if(_photoGesture=='live_gradient420'){_gradientMove420(e,size);return true;}
    if(_photoGesture=='maskBrush'){setState(()=>_maskSample(e,size));return true;}
    if(_photoGesture=='crop'){final doc=_docBounds;if(doc!=null&&_cropStart!=null&&_cropOrigin!=null)setState(()=>_cropRect=photoCropDrag(_cropStart!,doc,_cropOrigin!,_screenPoint(e.localPosition,size),_cropHandle));return true;}
    if(_photoGesture=='pixel_move'){
      final b=_sourceBounds,img=_images[widget.basePath];if(b==null||img==null)return true;
      var d=_canvasPoint(e.localPosition,size)-_pixelStart!;
      if(HardwareKeyboard.instance.isShiftPressed)d=d.dx.abs()>=d.dy.abs()?Offset(d.dx,0):Offset(0,d.dy);
      setState(()=>_pixelDelta=Offset((d.dx*img.width/b.width).round()*b.width/img.width,(d.dy*img.height/b.height).round()*b.height/img.height));return true;
    }
    if(_photoGesture=='layer_transform'){_transformMove(e,size);return true;}
    if(_photoGesture=='hand'){final d=e.position-_photoStartGlobal!;_controls.view(_controls.zoom,at:_photoStartCenter!-Offset(d.dx/(size.width*_controls.zoom),d.dy/(size.height*_controls.zoom)));return true;}
    if(_sourceBounds==null)return true;
    if(_photoGesture=='clone'||_photoGesture=='heal'){
      final q=_sample(e,size);if(_retouchSamples.length<4096&&(q.point-_retouchSamples.last.point).distance>=.5)setState(()=>_retouchSamples.add(q));return true;
    }
    if(_photoGesture=='gradient'){
      final start=_gradientStart!,raw=_canvasPoint(e.localPosition,size);var end=raw;
      if(HardwareKeyboard.instance.isShiftPressed){final d=raw-start,a=(math.atan2(d.dy,d.dx)/(math.pi/4)).round()*math.pi/4;end=start+Offset(math.cos(a),math.sin(a))*d.distance;}
      final fg=_color.withAlpha((_opacity*255).round()),bg=(_controls.gradientTransparent?_color.withAlpha(0):_controls.backgroundColor.withAlpha((_opacity*255).round()));
      setState(()=>_gradientPreview=(e.position-_photoStartGlobal!).distance<4||(end-start).distanceSquared<1e-8?null:CanvasStroke(samples:[CanvasSample(start,1)],color:_controls.gradientReverse?bg:fg,width:1,gradientEnd:end,gradientColor:_controls.gradientReverse?fg:bg,radial:_controls.gradientRadial,selection:_controls.selectionFor(widget.layerId)?.path(_sourceBounds!)));return true;
    }
    final q=_normalizedSelection(e.localPosition,size,_sourceBounds!);
    setState((){if(_photoGesture=='lasso'){if(_selectionPoints.length<256&&(q-_selectionPoints.last).distance>.002)_selectionPoints.add(q);else if(_selectionPoints.length==256)_selectionPoints[255]=q;}else if(_selectionPoints.length==2){_selectionPoints[1]=q;}});return true;
  }
  bool _photoUp(PointerUpEvent e,Size size){if(e.pointer!=_photoPointer)return false;if(_photoGesture=='live_gradient420'){_gradientMove420(e,size);final draft=_gradientDraft420,stop=_gradientStop422,pressed=_gradientTime425,handle=_gradientHandle420,dragged=_gradientDragged425;setState(_photoCancel);if(draft!=null&&jsonEncode(draft.toJson())!=jsonEncode(widget.effectRecipe420?.toJson()))unawaited(_commitGradient420(draft));else if(!dragged)_gradientTap425(e,size,handle,stop,pressed);return true;}if(_photoGesture=='maskBrush'){final dabs=List<List<double>>.of(_maskDabs),overflow=_maskOverflow||!_canMask;final tooLong=_maskOverflow;setState(_photoCancel);if(overflow){setState(()=>_loadError=tooLong?'マスクの筆跡が長すぎます。':'マスク編集対象が変更されました。');}else{unawaited(_commitMask(dabs));}return true;}_photoMove(e,size);if(_photoGesture=='crop'){setState(_photoCancel);return true;}if(_photoGesture=='pixel_move'){final d=_pixelDelta;setState(_photoCancel);if(d!=Offset.zero)unawaited(_movePixels(d));return true;}if(_photoGesture=='layer_transform'){if(_freeTransform){setState(_photoCancel);}else{_commitTransform();}return true;}if(_photoGesture=='clone'||_photoGesture=='heal'){final mode=_photoGesture!,samples=List<CanvasSample>.of(_retouchSamples),offset=_retouchOffset!;setState(_photoCancel);unawaited(_retouch(mode,samples,offset));return true;}if(_photoGesture=='gradient'){final stroke=_gradientPreview;setState((){_photoCancel();if(stroke!=null){_strokes.add(stroke);_redo.clear();}});if(stroke!=null&&widget.autoCommit)unawaited(_save());return true;}final s=_selection;final hand=_photoGesture=='hand';setState(_photoCancel);if(!hand)_controls.setSelection(s!=null&&s.valid?s:null);return true;}

  List<Offset> get _retouchGuide {
    final b=_sourceBounds,source=_controls.retouchSource;if(b==null||source==null||_controls.retouchLayer!=widget.layerId)return const [];
    if(_retouchSamples.isNotEmpty&&_retouchOffset!=null){final target=_retouchSamples.last.point,off=_retouchOffset!;return [_activePose.forward(target+Offset(off.dx*b.width,off.dy*b.height)),_activePose.forward(target)];}
    return [_activePose.forward(Offset(b.left+source.dx*b.width,b.top+source.dy*b.height))];
  }
  bool _sampling = false;
  bool get _picking=>_controls.picking;
  set _picking(bool v)=>_controls.change(()=>_controls.picking=v);
  CanvasPickSource get _pickSource=>_controls.pickSource;
  set _pickSource(CanvasPickSource v)=>_controls.change(()=>_controls.pickSource=v);
  int _pickToken = 0;
  String? _pickMessage;
  int _loadToken = 0;
  String? _loadError;

  bool get _canPaint => _toneReady&&!widget.overview && _controls.maskTarget!=widget.layerId && _draft!=null && widget.enabled && widget.layerId != null &&
      widget.basePath != null && !_loading && _lastLayers933==null && widget.layers.length <= 32 && widget.backgroundPaths.toSet().length + (widget.backgroundPaths.contains(widget.basePath) ? 0 : 1) <= 32 && _images.containsKey(widget.basePath);

  @override void initState() { super.initState(); if(!widget.overview)_controls.addListener(_changed); unawaited(_reload());unawaited(_loadTone());_syncStyle421(); }
  void _changed(){if(mounted)setState((){if(_freeTransform&&(_controls.currentTool!='transform'||(_pixelTransform&&!identical(_liftedSelection,_controls.selectionFor(widget.layerId))))){_photoCancel();_resetTransform();}if(_controls.currentTool!='gradient'){_gradientLastTapKey425=null;_selectGradientStop425(null);}if(_controls.currentTool!='crop')_cropRect=null;if(_photoGesture=='maskBrush'&&(_controls.currentTool!='maskBrush'||_controls.maskTarget!=widget.layerId))_photoCancel();if(_photoGesture=='live_gradient420'&&_controls.currentTool!='gradient')_photoCancel();_syncStyle421();});}
  void _undo(){if(mounted&&_canPaint&&!_saving&&!_sampling&&_active==null&&_strokes.isNotEmpty)setState((){_redo.add(_strokes.removeLast());_clearNative934();});}
  void _discard(){if(mounted&&!_saving&&!_sampling&&_active==null)setState((){_strokes.clear();_redo.clear();_clearNative934();});}
  void _redoStroke(){if(mounted&&_canPaint&&!_saving&&!_sampling&&_active==null&&_redo.isNotEmpty)setState(()=>_strokes.add(_redo.removeLast()));}

  @override void didUpdateWidget(covariant ImageCanvasEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    final pathsChanged = oldWidget.basePath != widget.basePath ||
        oldWidget.layerId != widget.layerId ||
        (oldWidget.layers.length > 32) != (widget.layers.length > 32) ||
        oldWidget.backgroundPaths.toSet().difference(widget.backgroundPaths.toSet()).isNotEmpty ||
        widget.backgroundPaths.toSet().difference(oldWidget.backgroundPaths.toSet()).isNotEmpty;
    final artworkChanged = oldWidget.layers.length != widget.layers.length ||
        List.generate(widget.layers.length, (i) => i).any((i) {
          if (i >= oldWidget.layers.length) return true;
          final a = oldWidget.layers[i], b = widget.layers[i];
          return a.id != b.id || a.path != b.path || a.opacity != b.opacity || a.blend != b.blend || a.transform!=b.transform||a.clipped!=b.clipped||!listEquals(a.groupScopes,b.groupScopes);
        });
    if (pathsChanged || artworkChanged || oldWidget.enabled != widget.enabled) {
      _pickToken++; _pickMessage = null;
    }
    if(pathsChanged&&_lastLayers933==null&&_images.isNotEmpty){
      _lastLayers933=List.of(oldWidget.layers);
      _lastActive933=oldWidget.layerId;
      // The old frame still includes the stroke released just before saving.
      _lastStrokes933=List.of(_submittedBase933==oldWidget.basePath&&_submitted933.isNotEmpty?_submitted933:_strokes);
    }
    if (oldWidget.layerId != widget.layerId || oldWidget.basePath != widget.basePath) {
      if(oldWidget.draftKey!=widget.draftKey){
        final oldKey=oldWidget.draftKey;
        if(oldKey!=null&&_strokes.isEmpty&&_redo.isEmpty)_controls.forget(oldKey);
        _draft=widget.draftKey==null?RasterDraft():_controls.draft(widget.draftKey!);
      }else if(widget.draftKey==null){_strokes.clear();_redo.clear();}
      _active=null;_pointer=null;
    }
    if(oldWidget.basePath!=widget.basePath&&_submittedBase933==oldWidget.basePath){
      _submittedBase933=null;_submitted933=const [];
    }
    if ((!widget.enabled&&_photoGesture!='maskBrush'&&_photoGesture!='live_gradient420') || ((widget.onMaskStroke==null||artworkChanged)&&_photoGesture=='maskBrush') || (_photoGesture=='live_gradient420'&&(widget.commitGradient420==null||artworkChanged)) || pathsChanged) { _active = null; _pointer = null; _photoCancel();_fingers.clear();_pinching=false;_suppressTouch=false; }
    if(widget.revision!=oldWidget.revision||pathsChanged){_gradientLastTapKey425=null;_selectGradientStop425(null);}
    if(widget.revision!=oldWidget.revision||oldWidget.documentSize!=widget.documentSize)_cropRect=null;
    if(widget.revision!=oldWidget.revision||pathsChanged||(_transformLayer!=null&&!widget.layers.any((l)=>l.id==_transformLayer!.id&&(_pixelTransform||l.transformable)))){_resetTransform();_photoCancel();if(_controls.currentTool=='transform')WidgetsBinding.instance.addPostFrameCallback((_) {if(mounted&&_controls.currentTool=='transform')_controls.tool('move');});}
    if (pathsChanged) unawaited(_reload());
    else if(oldWidget.layerId!=widget.layerId)_clearNative934();
    _syncStyle421();
    unawaited(_loadTone());
  }

  Future<void> _reload() async {
    final token = ++_loadToken;
    _loading = true;
    final paths = <String>{...widget.backgroundPaths, if (widget.basePath != null) widget.basePath!};
    if (paths.length > 32 || widget.layers.length > 32) {
      final previous = List<ui.Image>.of(_images.values);
      if (mounted) setState(() { _lastLayers933=null;_lastStrokes933=const [];_images.clear(); _loadError = '画像キャンバスの同時読み込み上限は32画像です'; _loading = false; });
      for (final image in previous) { image.dispose(); }
      return;
    }
    final next = <String, ui.Image>{};final hits=<String,Uint8List>{};
    final base=widget.basePath,overview=widget.overview;
    String? failure;
    for (final path in paths) {
      if (!mounted || token != _loadToken) break;
      try {
        final cached=_images[path],native=!overview&&path==base,wasNative=!_shownOverview933&&path==_shownBase933;
        if(cached!=null&&native==wasNative){next[path]=cached.clone();final alpha=_hitAlpha[path];if(alpha!=null)hits[path]=alpha;continue;}
        final before=widget.beforeDecode933;
        if(before!=null){await before(path);if(!mounted||token!=_loadToken)break;}
        final file = File(path);
        if (!await file.exists()) throw StateError('レイヤー画像が見つかりません: $path');
        final length = await file.length();
        if (length <= 0 || length > 64 * 1024 * 1024) throw StateError('レイヤーPNGのサイズ上限');
        if(path.toLowerCase().endsWith('.avsv')){
          if(length>128*1024)throw StateError('AVSV は128 KiB以下');
          final doc=VectorDocument.parse(jsonDecode(await file.readAsString()));
          final recorder=ui.PictureRecorder();drawVectorArtwork(ui.Canvas(recorder),const Size(960,540),doc.shapes);
          final picture=recorder.endRecording();try{next[path]=await picture.toImage(960,540);}finally{picture.dispose();}
          continue;
        }
        final buffer = await ui.ImmutableBuffer.fromUint8List(await file.readAsBytes());
        try {
          final descriptor = await ui.ImageDescriptor.encoded(buffer);
          try {
            final width = descriptor.width, height = descriptor.height;
            if (width <= 0 || height <= 0 || width > 8192 || height > 8192 || width * height > 32 * 1024 * 1024) {
              throw StateError('画像レイヤーは8192px / 32MP以下にしてください');
            }
            final scale = native?1.0:math.min(1.0, math.min(960 / width, 540 / height));
            final targetWidth = (width * scale).round().clamp(1, width).toInt();
            final targetHeight = (height * scale).round().clamp(1, height).toInt();
            final codec = await descriptor.instantiateCodec(targetWidth: targetWidth, targetHeight: targetHeight);
            try { next[path] = (await codec.getNextFrame()).image; }
            finally { codec.dispose(); }
          } finally { descriptor.dispose(); }
        } finally { buffer.dispose(); }
      } catch (e) { failure ??= e.toString(); }
    }
    if(widget.onTransform!=null){for(final entry in next.entries){if(!mounted||token!=_loadToken)break;if(hits.containsKey(entry.key))continue;try{final rec=ui.PictureRecorder(),c=ui.Canvas(rec);c.drawImageRect(entry.value,Rect.fromLTWH(0,0,entry.value.width.toDouble(),entry.value.height.toDouble()),const Rect.fromLTWH(0,0,128,128),Paint()..filterQuality=FilterQuality.low);final pic=rec.endRecording();final ui.Image thumb;try{thumb=await pic.toImage(128,128);}finally{pic.dispose();}try{final rgba=await thumb.toByteData(format:ui.ImageByteFormat.rawRgba);if(rgba!=null){final a=Uint8List(128*128);for(var i=0;i<a.length;i++){a[i]=rgba.getUint8(i*4+3);}hits[entry.key]=a;}}finally{thumb.dispose();}}catch(_){/* No guessed hit if alpha is unavailable. */}}}
    if (!mounted || token != _loadToken) {
      for (final image in next.values) { image.dispose(); }
      return;
    }
    if(failure!=null&&_lastLayers933!=null){
      for(final image in next.values){image.dispose();}
      setState((){_loadError=failure;_loading=false;});
      return;
    }
    final previous = List<ui.Image>.of(_images.values);
    setState(() {
      _images..clear()..addAll(next);_hitAlpha..clear()..addAll(hits);
      _shownBase933=base;_shownOverview933=overview;_lastLayers933=null;
      _lastStrokes933=const [];_lastActive933=null;_loadError=failure;_loading=false;_clearNative934();
    });
    for (final image in previous) { image.dispose(); }
  }

  final _brushCursor927=ValueNotifier<Offset?>(null);
  @override void dispose() {
    _brushCursor927.dispose();
    _nativeFront934?.dispose();_nativeFront934=null;
    if(!widget.overview)_controls.removeListener(_changed);
    if(widget.draftKey!=null&&_draft!=null&&_strokes.isEmpty&&_redo.isEmpty)_controls.forget(widget.draftKey!);
    if(widget.controls==null){_controls.dispose();}else if(!widget.overview){final controls=_controls;WidgetsBinding.instance.addPostFrameCallback((_){if(identical(controls.actionOwner,this)&&controls.currentTool=='transform')controls.tool('move');controls.detach(this);});}
    _clearEffect420();
    _clearStyle421();
    _loadToken++; _pickToken++;
    _resetTransform();
    for (final image in _images.values) { image.dispose(); }
    _images.clear();
    super.dispose();
  }

  Offset _screenPoint(Offset p,Size size)=>Offset(p.dx/size.width*960,p.dy/size.height*540);
  Offset _canvasPoint(Offset p, Size size) {final q=_activePose.inverse(_screenPoint(p,size));return _photoNavigation?q:Offset(q.dx.clamp(0.0,960.0).toDouble(),q.dy.clamp(0.0,540.0).toDouble());}

  CanvasSample _sample(PointerEvent e, Size size) {
    final brush=_active?.brush??_controls.brush927;
    final varying=brush.pressureOpacity||brush.pressureFlow;
    final pen=(e.kind==ui.PointerDeviceKind.stylus||e.kind==ui.PointerDeviceKind.invertedStylus)&&e.pressureMax>e.pressureMin;
    return CanvasSample(_canvasPoint(e.localPosition,size),
      (widget.nativeBrush934||brush.pressureSize||varying)?canvasPressure(e,minimum:0):1,
      ms934:math.max(_active?.samples.last.ms934??0,e.timeStamp.inMicroseconds/1000-_strokeClock934),hasPressure934:pen);

  }

  Future<void> _pick(Offset point) async {
    final token = ++_pickToken,source=_pickSource;
    setState(() { _sampling = true; _pickMessage = null; });
    try {
      final color = await sampleCanvasColor(point: point, images: Map.of(_images),
        layers: List.of(widget.layers), activeId: widget.layerId, basePath: widget.basePath,
        strokes: List.of(_strokes), source: _pickSource);
      if (!mounted || token != _pickToken || !_picking || _pickSource!=source) return;
      setState(() {
        if (color == null) { _pickMessage = '透明部分です。色は変更していません。'; return; }
        _color = color; _picking = false; _erase = false;
        _pickMessage = '色を取得しました';
      });
    } catch (e) {
      if (mounted && token == _pickToken) setState(() => _pickMessage = e.toString());
    } finally { if (mounted) setState(() => _sampling = false); }
  }

  Future<void> _canvasContext(Offset global)async{
    if(!_photoNavigation||_saving||_sampling||_pointer!=null||_photoPointer!=null)return;
    if(_freeTransform){final overlay=Overlay.of(context).context.findRenderObject() as RenderBox;final pos=overlay.globalToLocal(global);final choice=await showMenu<String>(context:context,position:RelativeRect.fromSize(Rect.fromLTWH(pos.dx,pos.dy,1,1),overlay.size),items:[if(_pixelTransform)...[ PopupMenuItem(value:'flip_h',child:Text(avsMessage822(context,'gui.06d5c4624e34e911'))), PopupMenuItem(value:'flip_v',child:Text(avsMessage822(context,'gui.d3f76a4002776a7f')))], PopupMenuItem(value:'apply',child:Text(avsMessage822(context,'gui.fec6336bf9f47497'))), PopupMenuItem(value:'cancel',child:Text(avsMessage822(context,'gui.fc2226a60a027c54')))]);if(mounted&&_freeTransform){if(choice=='apply')_commitTransform();else if(choice=='cancel')_cancelTransform();else if(choice=='flip_h'||choice=='flip_v')_flipSelectedPixels419(choice=='flip_h');}return;}
    final layer=widget.layerId,epoch=_controls.projectEpoch;
    final overlay=Overlay.of(context).context.findRenderObject() as RenderBox;
    final pos=overlay.globalToLocal(global);
    final choice=await showMenu<String>(context:context,position:RelativeRect.fromSize(Rect.fromLTWH(pos.dx,pos.dy,1,1),overlay.size),items:[
      PopupMenuItem(value:'all',enabled:_canPaint,child: Text(avsMessage822(context,'gui.031cf4f6974f2993'))),
      PopupMenuItem(value:'none',enabled:_controls.selectionFor(layer)!=null,child: Text(avsMessage822(context,'gui.6901d78fecf6f306'))),
      PopupMenuItem(value:'inverse',enabled:_canPaint&&_controls.selectionFor(layer)!=null,child: Text(avsMessage822(context,'gui.71314d6b4e4a78f9'))),
      PopupMenuItem(value:'cut',enabled:_canPaint&&_clipboardReady,child: Text(avsMessage822(context,'gui.34a8e192f3587351'))),
      PopupMenuItem(value:'copy',enabled:_canPaint&&_clipboardReady,child: Text(avsMessage822(context,'gui.817420e434f2fd79'))),
      PopupMenuItem(value:'paste',enabled:_canPaste,child: Text(avsMessage822(context,'gui.4237b60ffe0eb11c'))),
      PopupMenuItem(value:'transform',enabled:_canPixelTransform||(_canTransform&&_activeLayer?.transformable==true),child: Text(avsMessage822(context,'gui.ce0713292be0b825'))),
      PopupMenuItem(value:'clear',enabled:_canPaint&&_controls.selectionFor(layer)!=null,child: Text(avsMessage822(context,'gui.53e94423ab074de9'))),
      const PopupMenuDivider(), PopupMenuItem(value:'fit',child:Text(avsMessage822(context,'gui.16620a35bc1f215b')))]);
    if(!mounted||epoch!=_controls.projectEpoch||layer!=widget.layerId||choice==null||_saving||_sampling)return;
    switch(choice){case 'all':if(_canPaint&&layer!=null)_controls.selectAll(layer);break;case 'none':_controls.setSelection(null);break;case 'inverse':if(_canPaint&&layer!=null)_controls.invertSelection(layer);break;case 'cut':unawaited(_copyPixels(cut:true));break;case 'copy':unawaited(_copyPixels());break;case 'paste':unawaited(_pastePixels());break;case 'transform':_beginFreeTransform();break;case 'clear':_clearPixels();break;case 'fit':_controls.view(1);break;}
  }
  void _clearPixels(){final bounds=_sourceBounds,sel=_controls.selectionFor(widget.layerId);if(!_canPaint||_saving||_sampling||_active!=null||_photoPointer!=null||bounds==null||sel==null||_atLimit)return;
    setState((){_strokes.add(CanvasStroke(samples:const [CanvasSample(Offset(480,270),1)],color:Colors.black,width:2400,erase:true,selection:sel.path(bounds)));_redo.clear();});if(widget.autoCommit)unawaited(_save());
  }
  bool get _clipboardReady=>_toneReady&&!_suppressTouch&&!_saving&&!_sampling&&!_loading&&_active==null&&_photoPointer==null&&!_freeTransform&&_strokes.isEmpty&&!_controls.hasDraft&&!_controls.hasCompositeDraft;
  bool get _canPaste=>_clipboardReady&&widget.onPaste!=null&&_controls.pixelClipboard!=null&&widget.layers.length<32;
  Future<Uint8List> _pixelPng(Uint8List straight,int w,int h)async{
    final bytes=Uint8List.fromList(straight);
    for(var i=0;i<bytes.length;i+=4){final a=bytes[i+3];for(var k=0;k<3;k++){bytes[i+k]=(bytes[i+k]*a/255).round();}}
    final done=Completer<ui.Image>();ui.decodeImageFromPixels(bytes,w,h,ui.PixelFormat.rgba8888,done.complete);
    final img=await done.future;try{final png=await img.toByteData(format:ui.ImageByteFormat.png);if(png==null)throw StateError('PNGエンコードに失敗しました');return png.buffer.asUint8List(png.offsetInBytes,png.lengthInBytes);}finally{img.dispose();}
  }
  Future<Uint8List> _pixelSelectionMask(Path selection,Rect bounds,int w,int h)async{
    final rec=ui.PictureRecorder(),c=ui.Canvas(rec);c.scale(w/bounds.width,h/bounds.height);c.translate(-bounds.left,-bounds.top);c.drawPath(selection,ui.Paint()..color=Colors.white..isAntiAlias=false);
    final pic=rec.endRecording();final ui.Image img;try{img=await pic.toImage(w,h);}finally{pic.dispose();}
    try{final bytes=await img.toByteData(format:ui.ImageByteFormat.rawRgba);if(bytes==null)throw StateError('選択範囲を読み込めません');final mask=Uint8List(w*h);for(var i=0;i<mask.length;i++){mask[i]=bytes.getUint8(i*4+3);}return mask;}finally{img.dispose();}
  }
  Future<void> _movePixels(Offset delta)async{
    final base=_images[widget.basePath],bounds=_sourceBounds,selection=_controls.selectionFor(widget.layerId);
    if(!_canPaint||!_clipboardReady||base==null||bounds==null||selection==null)return;
    final w=base.width,h=base.height,dx=(delta.dx*w/bounds.width).round(),dy=(delta.dy*h/bounds.height).round();if(dx==0&&dy==0)return;
    final token=_loadToken,epoch=_controls.projectEpoch,revision=widget.revision,layer=widget.layerId,save=widget.onSave;
    bool current()=>mounted&&token==_loadToken&&epoch==_controls.projectEpoch&&revision==widget.revision&&layer==widget.layerId;
    setState((){_saving=true;_loadError=null;});
    try{final data=await base.toByteData(format:ui.ImageByteFormat.rawStraightRgba);if(data==null)throw StateError('画素を読み込めません');if(!current())return;
      final mask=selection.exact935(w,h)??await _pixelSelectionMask(selection.path(bounds),bounds,w,h);if(!current())return;
      final result=await compute(photoMovePixels,{'pixels':data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes),'width':w,'height':h,'mask':mask,'dx':dx,'dy':dy});if(!current())return;
      final png=await _pixelPng(result,w,h);if(!current())return;await save(png);
      if(epoch==_controls.projectEpoch){final d=Offset(dx/w,dy/h);_controls.setSelection(selection.invert?null:PhotoCanvasSelection(selection.layer,selection.shape,selection.points.map((p)=>p+d)));}
    }catch(e){if(mounted)setState(()=>_loadError=e.toString());}finally{if(mounted)setState(()=>_saving=false);}
  }
  Future<void> _copyPixels({bool cut=false})async{
    final base=_images[widget.basePath],bounds=_sourceBounds;
    if(!_canPaint||!_clipboardReady||base==null||bounds==null)return;
    final selection=_controls.selectionFor(widget.layerId)?.path(bounds),w=base.width,h=base.height;
    final token=_loadToken,epoch=_controls.projectEpoch,revision=widget.revision,layer=widget.layerId,save=widget.onSave;
    bool current()=>mounted&&token==_loadToken&&epoch==_controls.projectEpoch&&revision==widget.revision&&layer==widget.layerId;
    setState((){_saving=true;_loadError=null;});
    try{
      final data=await base.toByteData(format:ui.ImageByteFormat.rawStraightRgba);if(data==null)throw StateError('画素を読み込めません');if(!current())return;
      Uint8List? mask;
      if(selection!=null){
        final rec=ui.PictureRecorder(),c=ui.Canvas(rec);c.scale(w/bounds.width,h/bounds.height);c.translate(-bounds.left,-bounds.top);c.drawPath(selection,ui.Paint()..color=Colors.white..isAntiAlias=false);
        final pic=rec.endRecording();final ui.Image img;try{img=await pic.toImage(w,h);}finally{pic.dispose();}
        try{final bytes=await img.toByteData(format:ui.ImageByteFormat.rawRgba);if(bytes==null)throw StateError('選択範囲を読み込めません');mask=Uint8List(w*h);for(var i=0;i<mask.length;i++){mask[i]=bytes.getUint8(i*4+3);}}finally{img.dispose();}
      }
      if(!current())return;
      final result=await compute(photoExtractPixels,{'pixels':data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes),'width':w,'height':h,'mask':mask,'cut':cut});
      if(!current()||result==null)return;
      if(cut){final remaining=result.remove('remaining') as Uint8List;final png=await _pixelPng(remaining,w,h);if(!current())return;await save(png);}
      if(epoch==_controls.projectEpoch)_controls.setPixelClipboard(result);
    }catch(e){if(mounted)setState(()=>_loadError=e.toString());}finally{if(mounted)setState(()=>_saving=false);}
  }
  Future<void> _pastePixels()async{
    if(!_canPaste)return;
    final clip=_controls.pixelClipboard!,paste=widget.onPaste!,doc=widget.documentSize??const Size(960,540),w=doc.width.round(),h=doc.height.round();
    final token=_loadToken,epoch=_controls.projectEpoch,revision=widget.revision;
    bool current()=>mounted&&token==_loadToken&&epoch==_controls.projectEpoch&&revision==widget.revision&&widget.onPaste!=null;
    setState((){_saving=true;_loadError=null;});
    try{final pixels=await compute(photoPasteCentered,{'pixels':clip['pixels'],'clipWidth':clip['width'],'clipHeight':clip['height'],'width':w,'height':h});if(!current())return;final png=await _pixelPng(pixels,w,h);if(!current())return;await paste(png);if(epoch==_controls.projectEpoch)_controls.setSelection(null);}
    catch(e){if(mounted)setState(()=>_loadError=e.toString());}finally{if(mounted)setState(()=>_saving=false);}
  }
  Future<void> _retouch(String mode,List<CanvasSample> samples,Offset offset) async {
    final base=_images[widget.basePath],bounds=_sourceBounds;
    if(!_canPaint||_saving||_sampling||base==null||bounds==null||samples.isEmpty||_strokes.isNotEmpty)return;
    final token=_loadToken,epoch=_controls.projectEpoch,revision=widget.revision,save=widget.onSave,layer=widget.layerId;
    final w=base.width,h=base.height,selection=_controls.selectionFor(layer)?.path(bounds),width=_width,opacity=_opacity,heal=mode=='heal'&&!_controls.healReplace;
    bool current()=>mounted&&token==_loadToken&&epoch==_controls.projectEpoch&&widget.revision==revision&&widget.layerId==layer;
    setState((){_saving=true;_loadError=null;});
    try{
      final data=await base.toByteData(format:ui.ImageByteFormat.rawStraightRgba);if(data==null)throw StateError('画素を読み込めません');if(!current())return;
      final rec=ui.PictureRecorder(),c=ui.Canvas(rec);c.scale(w/bounds.width,h/bounds.height);c.translate(-bounds.left,-bounds.top);c.clipRect(bounds);
      drawCanvasStroke(c,CanvasStroke(samples:samples,color:Colors.white,width:width,selection:selection));
      final pic=rec.endRecording();final ui.Image coverageImage;try{coverageImage=await pic.toImage(w,h);}finally{pic.dispose();}
      final coverage=Uint8List(w*h);try{final bytes=await coverageImage.toByteData(format:ui.ImageByteFormat.rawRgba);if(bytes==null)throw StateError('筆跡を読み込めません');for(var i=0;i<coverage.length;i++){coverage[i]=bytes.getUint8(i*4+3);}}finally{coverageImage.dispose();}
      if(!current())return;
      final result=await compute(photoRetouch,{'pixels':data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes),'coverage':coverage,'width':w,'height':h,'dx':(offset.dx*w).round(),'dy':(offset.dy*h).round(),'opacity':opacity,'heal':heal});
      if(!current()||result==null)return;
      for(var i=0;i<result.length;i+=4){final a=result[i+3];for(var k=0;k<3;k++){result[i+k]=(result[i+k]*a/255).round();}}
      final done=Completer<ui.Image>();ui.decodeImageFromPixels(result,w,h,ui.PixelFormat.rgba8888,done.complete);
      final img=await done.future;
      try{final png=await img.toByteData(format:ui.ImageByteFormat.png);if(png==null)throw StateError('PNGエンコードに失敗しました');if(current()){await save(png.buffer.asUint8List(png.offsetInBytes,png.lengthInBytes));if(epoch==_controls.projectEpoch&&_controls.retouchLayer==layer){_controls.change((){if(mode=='clone')_controls.cloneOffset=offset;else _controls.healOffset=offset;});}}}finally{img.dispose();}
    }catch(e){if(mounted)setState(()=>_loadError=e.toString());}finally{if(mounted)setState(()=>_saving=false);}
  }
  Future<void> _bucket(Offset point) async {
    final base=_images[widget.basePath],bounds=_sourceBounds;
    if(!_canPaint||_saving||_sampling||base==null||bounds==null||_strokes.isNotEmpty||!bounds.contains(point))return;
    final token=_loadToken,epoch=_controls.projectEpoch,save=widget.onSave;
    final w=base.width,h=base.height,selection=_controls.selectionFor(widget.layerId)?.path(bounds);
    final color=_color.withAlpha((_opacity*255).round()),tolerance=_controls.bucketTolerance,contiguous=_controls.bucketContiguous;
    setState((){_saving=true;_loadError=null;});
    try{
      final data=await base.toByteData(format:ui.ImageByteFormat.rawStraightRgba);if(data==null)throw StateError('画素を読み込めません');
      Uint8List? mask;
      if(selection!=null){
        final rec=ui.PictureRecorder(),c=ui.Canvas(rec);c.scale(w/bounds.width,h/bounds.height);c.translate(-bounds.left,-bounds.top);c.drawPath(selection,ui.Paint()..color=Colors.white..isAntiAlias=false);
        final pic=rec.endRecording();final ui.Image img;try{img=await pic.toImage(w,h);}finally{pic.dispose();}
        try{final bytes=await img.toByteData(format:ui.ImageByteFormat.rawRgba);if(bytes==null)throw StateError('選択範囲を読み込めません');mask=Uint8List(w*h);for(var i=0;i<mask.length;i++){mask[i]=bytes.getUint8(i*4+3);}}finally{img.dispose();}
      }
      final result=await compute(photoBucket,{'pixels':data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes),'width':w,'height':h,'x':((point.dx-bounds.left)*w/bounds.width).floor().clamp(0,w-1).toInt(),'y':((point.dy-bounds.top)*h/bounds.height).floor().clamp(0,h-1).toInt(),'rgba':[color.red,color.green,color.blue,color.alpha],'tolerance':tolerance,'contiguous':contiguous,'mask':mask});
      if(!mounted||token!=_loadToken||epoch!=_controls.projectEpoch||result==null)return;
      // decodeImageFromPixels expects premultiplied RGBA. Convert only the transport copy.
      for(var i=0;i<result.length;i+=4){final a=result[i+3];for(var k=0;k<3;k++){result[i+k]=(result[i+k]*a/255).round();}}
      final done=Completer<ui.Image>();ui.decodeImageFromPixels(result,w,h,ui.PixelFormat.rgba8888,done.complete);
      final img=await done.future;
      try{final png=await img.toByteData(format:ui.ImageByteFormat.png);if(png==null)throw StateError('PNGエンコードに失敗しました');if(mounted&&token==_loadToken&&epoch==_controls.projectEpoch)await save(png.buffer.asUint8List(png.offsetInBytes,png.lengthInBytes));}finally{img.dispose();}
    }catch(e){if(mounted)setState(()=>_loadError=e.toString());}finally{if(mounted)setState(()=>_saving=false);}
  }
  Timer? _air928;
  void _start(PointerDownEvent e, Size size) {
    if(_gradientMenu425)return;
    if(_touchDown(e,size)||_suppressTouch)return;
    if(_photoNavigation&&e.kind==ui.PointerDeviceKind.mouse&&e.buttons==kSecondaryMouseButton){
      if(_canGradient420&&_photoPointer==null&&!size.isEmpty){final stop=_gradientHit425(_screenPoint(e.localPosition,size),_gradientGuide420,12*960/size.width/_controls.zoom);if(stop!=null){unawaited(_gradientEditMenu425(stop,e.position));return;}}
      _gradientLastTapKey425=null;unawaited(_canvasContext(e.position));return;
    }
    if (_photoDown(e,size))return;
    if(_freeTransform||(_photoNavigation&&!_controls.brushTool&&!_picking))return;
    if (!_canPaint || _saving || _sampling || _pointer != null || size.isEmpty) return;
    if (e.kind == ui.PointerDeviceKind.mouse && e.buttons != kPrimaryMouseButton) return;
    if (_picking) {
      final p = _pickSource==CanvasPickSource.artwork?_screenPoint(e.localPosition,size):_canvasPoint(e.localPosition,size);
      if(p.dx>=0&&p.dx<960&&p.dy>=0&&p.dy<540)unawaited(_pick(p));
      return;
    }
    if (_atLimit||widget.nativeBrush934&&_strokes.isNotEmpty) return;
    if(_photoNavigation&&_sourceBounds?.contains(_activePose.inverse(_screenPoint(e.localPosition,size)))!=true)return;
    setState(() {
      _pointer = e.pointer;
      _strokeClock934=e.timeStamp.inMicroseconds/1000;
      _active = CanvasStroke(samples: [_sample(e, size)], color: _color.withAlpha((_opacity*255).round()),
        width: _width*_brushScale933, brush:_controls.brush927.withPixelScale933(_brushScale933),native934:widget.nativeBrush934?_controls.brushOptions934():null,exactSelection935:_controls.selectionFor(widget.layerId), erase: _erase || e.kind == ui.PointerDeviceKind.invertedStylus,selection:_sourceBounds==null?null:_controls.selectionFor(widget.layerId)?.path(_sourceBounds!));
    });
    final stroke=_active;
    if(stroke?.native934!=null)_scheduleNative934();
    if(stroke!=null&&stroke.brush.buildRate>0){
      _air928?.cancel();
      _air928=Timer.periodic(Duration(milliseconds:(1000/stroke.brush.buildRate).round()),(timer){
        if(!mounted||!identical(_active,stroke)||_pointer!=e.pointer||!_canPaint||_saving||_sampleCount>=_maxSamples){timer.cancel();return;}
        if(stroke.native934==null){setState(()=>stroke.samples.add(stroke.samples.last));}
        else {
          final previous=stroke.samples.last;
          setState(()=>stroke.samples.add(CanvasSample(previous.point,previous.pressure,ms934:previous.ms934+1000/stroke.brush.buildRate,hasPressure934:previous.hasPressure934)));
          _scheduleNative934();
        }
      });
    }
  }
  void _update(PointerMoveEvent e, Size size) {
    if(_touchMove(e,size))return;
    if(_photoMove(e,size))return;
    final active = _active;
    if (!_canPaint || active == null || _saving || e.pointer != _pointer || _sampleCount >= _maxSamples) return;
    if (size.isEmpty) return;
    final sample = _sample(e, size), last = active.samples.last;
    if ((sample.point-last.point).distance < .8 && (sample.pressure-last.pressure).abs() < .04) return;
    setState(() => active.samples.add(sample));
    if(active.native934!=null)_scheduleNative934();
  }
  void _finish(PointerUpEvent e, Size size) {
    if(_touchEnd(e))return;
    if(_photoUp(e,size))return;
    final active = _active;
    if (active == null || e.pointer != _pointer) return;
    _air928?.cancel();
    setState(() {
      // The release coordinate can arrive without a final move event. Reuse
      // the last pressure rather than the pen-up hardware pressure (often 0).
      if (!size.isEmpty && _sampleCount < _maxSamples) {
        final point = _canvasPoint(e.localPosition, size), last = active.samples.last;
        if ((point-last.point).distance >= .8) active.samples.add(CanvasSample(point,last.pressure,ms934:math.max(last.ms934,e.timeStamp.inMicroseconds/1000-_strokeClock934),hasPressure934:last.hasPressure934));
      }
      _strokes.add(active); _redo.clear(); _active = null; _pointer = null;
    });
    if(widget.autoCommit)unawaited(_save());
  }
  void _cancel(PointerCancelEvent e) {
    _gradientLastTapKey425=null;
    if(_touchEnd(e))return;
    if(e.pointer==_photoPointer){setState((){if(_photoGesture=='crop')_cropRect=_cropStart;if(_photoGesture=='layer_transform'){if(_freeTransform){_transformPreview=_transformStart;}else{_resetTransform();}}_photoCancel();});return;}
    if (e.pointer != _pointer) return;
    _air928?.cancel();
    setState(() { _active=null;_pointer=null;_clearNative934(); });
  }

  Future<Uint8List> _renderLayer() async {
    final base = _images[widget.basePath];
    if (base == null) throw StateError('編集対象のレイヤー画像を読み込めません');
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    // Save at native image dimensions, using the exact inverse of its preview fit.
    final fit=canvasImageRect(base.width,base.height);
    canvas.scale(base.width/fit.width,base.height/fit.height);
    canvas.translate(-fit.left,-fit.top);
    canvas.clipRect(fit);
    drawCanvasImage(canvas, base);
    for (final stroke in [..._strokes, if (_active != null) _active!]) { drawCanvasStroke(canvas, stroke); }
    final picture = recorder.endRecording();
    final ui.Image image;
    try { image = await picture.toImage(base.width, base.height); } finally { picture.dispose(); }
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('PNGエンコードに失敗しました');
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally { image.dispose(); }
  }

  Future<void> _save() async {
    if (!_canPaint || _saving || _sampling || _active != null || _strokes.isEmpty) return;
    if(_strokes.last.native934!=null){await _saveNative934(_strokes.last);return;}
    final save=widget.onSave,savedDraft=_draft??_fallback,savedKey=widget.draftKey,savedBase=widget.basePath;
    setState(() {_saving=true;_loadError=null;if(widget.autoCommit){_submittedBase933=savedBase;_submitted933=List.of(savedDraft.strokes);}});
    try {
      final png = await _renderLayer();
      if (!mounted) return;
      await save(png);
      savedDraft.strokes.clear();savedDraft.redo.clear();
      if(savedKey!=null&&savedKey!=widget.draftKey)_controls.forget(savedKey);
      if(mounted)setState((){_active=null;_pointer=null;if(!widget.autoCommit){_submittedBase933=null;_submitted933=const [];}});
    } catch (e) { if (mounted) setState((){_loadError=e.toString();if(_submittedBase933==savedBase){_submittedBase933=null;_submitted933=const [];}}); }
    finally { if (mounted) setState(() => _saving = false); }
  }

  @override Widget build(BuildContext context) {
    final canPaint = _canPaint && !_saving && !_sampling;
    final canInteract=canPaint||(_photoNavigation&&!_saving&&!_sampling);
    final canChangeTool = canPaint && _active == null;
    if(widget.controls!=null&&!widget.overview){WidgetsBinding.instance.addPostFrameCallback((_){if(!mounted)return;final available=_canPaint&&!_suppressTouch&&!_saving&&!_sampling&&_active==null&&_photoPointer==null;_controls.publish(this,{
      if(_canGradient420&&!_gradientMenu425&&_photoPointer==null)'gradient_delete':_deleteGradientStop425,
      if((_photoGesture=='maskBrush'||_photoGesture=='live_gradient420')&&!_saving&&!_sampling)'cancel_mask':()=>setState((){_gradientLastTapKey425=null;_photoCancel();}),
      if(_controls.currentTool=='crop'&&!_saving&&!_sampling)'cancel_crop':_cancelCrop,
      if(_controls.currentTool=='crop'&&_cropReady&&_photoPointer==null&&_cropRect!=null&&_cropRect!=_docBounds&&_cropRect!.width>0&&_cropRect!.height>0)'apply_crop':()=>unawaited(_applyCrop()),
      if(!_suppressTouch&&!_freeTransform&&_photoPointer==null&&(_canPixelTransform||(_canTransform&&_activeLayer?.transformable==true)))'begin_transform':_beginFreeTransform,
      if(_pixelTransform&&!_saving&&!_sampling&&_photoPointer==null)...{'flip_horizontal':()=>_flipSelectedPixels419(true),'flip_vertical':()=>_flipSelectedPixels419(false)},
      if(_freeTransform&&!_saving&&!_sampling&&_photoPointer==null)'apply_transform':_commitTransform,
      if(_freeTransform&&!_saving&&!_sampling)'cancel_transform':_cancelTransform,
      if(available&&_strokes.isNotEmpty)'undo':_undo,
      if(available&&_controls.selectionFor(widget.layerId)!=null)'clear_pixels':_clearPixels,
      if(available&&_clipboardReady)'copy_pixels':()=>unawaited(_copyPixels()),
      if(available&&_clipboardReady)'cut_pixels':()=>unawaited(_copyPixels(cut:true)),
      if(_canPaste)'paste_pixels':()=>unawaited(_pastePixels()),
      if(available&&_redo.isNotEmpty)'redo':_redoStroke,
      if(available&&_strokes.isNotEmpty)'save':()=>unawaited(_save()),
      if(!_saving&&!_sampling&&_active==null&&(_strokes.isNotEmpty||_redo.isNotEmpty))'discard':_discard,
    },inProgress:_saving||_sampling||_active!=null||_photoPointer!=null||_freeTransform||_suppressTouch);});}
    final warp936=widget.overview?null:_controls.warp936(widget.layerId,widget.basePath,widget.revision);
    final graphic936=widget.overview?null:_controls.graphic936(widget.revision);
    return Column(children: [
      if(graphic936!=null)PhotoGraphicBar936(graphic936,key:ObjectKey(graphic936)),
      if(warp936!=null)PhotoWarpBar936(warp936),
      if(widget.controls==null&&!widget.overview)...[
      Wrap(spacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        SegmentedButton<bool>(segments:  [
          ButtonSegment(value: false, icon: Icon(Icons.brush_outlined), label: Text(avsMessage822(context,'gui.7fa1a0161a12e188'))),
          ButtonSegment(value: true, icon: Icon(Icons.auto_fix_high_outlined), label: Text(avsMessage822(context,'gui.6cbf771aa05aea0f'))),
        ], selected: {_erase}, onSelectionChanged: canChangeTool ? (v) => setState(() { _erase = v.first; _picking = false; _pickMessage = null; }) : null),
        OutlinedButton.icon(onPressed: canPaint && !_erase && _active == null ? () async {
          final chosen = await showColorCircle(context, _color);
          if (mounted && chosen != null) setState(() => _color = chosen);
        } : null, icon: Container(width: 18, height: 18, decoration: BoxDecoration(color: _color, shape: BoxShape.circle, border: Border.all(color: Theme.of(context).colorScheme.outline))), label:  Text(avsMessage822(context,'gui.ffee4722a5be22c8'))),
        IconButton(tooltip: _picking ? avsMessage822(context,'gui.6a6bbc1b7b0902b2') : avsMessage822(context,'gui.6815a2d0401ffac5'), isSelected: _picking,
          onPressed: canChangeTool ? () => setState(() { _picking = !_picking; _pickMessage = null; }) : null,
          icon: const Icon(Icons.colorize)),
        if (_picking) PopupMenuButton<CanvasPickSource>(
          enabled: canChangeTool, tooltip: avsMessage822(context,'gui.456cb490197b93d7'), initialValue: _pickSource,
          onSelected: (v) => setState(() { _pickSource = v; _pickMessage = null; }),
          itemBuilder: (_) =>  [PopupMenuItem(value: CanvasPickSource.artwork, child: Text(avsMessage822(context,'gui.82a9c1c407dcf7d3'))),
            PopupMenuItem(value: CanvasPickSource.activeLayer, child: Text(avsMessage822(context,'gui.f8d8ac7ad9f0f956')))],
          child: Padding(padding: const EdgeInsets.all(8), child: Text(_pickSource == CanvasPickSource.artwork ? avsMessage822(context,'gui.5c2d296f4e30ac8d') : avsMessage822(context,'gui.989feca31369883d')))),
        IconButton(tooltip: 'Undo', onPressed: canPaint && _active == null && _strokes.isNotEmpty ? () => setState(() { _redo.add(_strokes.removeLast()); }) : null, icon: const Icon(Icons.undo)),
        IconButton(tooltip: 'Redo', onPressed: canPaint && _active == null && _redo.isNotEmpty ? () => setState(() { _strokes.add(_redo.removeLast()); }) : null, icon: const Icon(Icons.redo)),
        FilledButton.tonalIcon(onPressed: canPaint && _strokes.isNotEmpty && _active == null ? _save : null,
          icon: _saving ? const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2)) : const Icon(Icons.save_outlined),
          label: Text(_saving ? avsMessage822(context,'gui.13f84c5bb9e6d3eb') : avsMessage822(context,'gui.2cdcf91cec664c01'))),
      ]),
      Row(children: [ Text(avsMessage822(context,'gui.fc819ceeac5f395c')), Expanded(child: Slider(min: 1, max: 96, value: _width,
        onChanged: canChangeTool ? (v) => setState(() => _width = v) : null)), Text('${_width.round()} px')]),
      Row(children: [Text(_erase ? avsMessage822(context,'gui.422f70abe0f95115') : avsMessage822(context,'gui.0a6943450455cb86')), Expanded(child: Slider(min: .05, max: 1, value: _opacity,
        onChanged: canChangeTool ? (v) => setState(() => _opacity = v) : null)), Text('${(_opacity*100).round()}%')]),
      Row(children: [Checkbox(value: _pressure, onChanged: canPaint && _active == null ? (v) => setState(() => _pressure = v!) : null),  Expanded(child: Text(avsMessage822(context,'gui.e85bf90956a62221')))]),
      ],
      if(_pixelTransform) Text(avsMessage822(context,'gui.f6e49988d5f3312b')),
      if(_photoNavigation&&_controls.currentTool=='crop'&&!_cropReady) Text(avsMessage822(context,'gui.0b7db6e79597775d')),
      if (_sampling)  Text(avsMessage822(context,'gui.b17fed828f2633b1')) else if (_pickMessage != null) Text(_pickMessage!) else if (_picking)  Text(avsMessage822(context,'gui.1540a0288b7b1df5')),
      if(_showStyle421&&warp936==null) Text(avsMessage822(context,'gui.64430da76c020429')),
      if (_draft==null)  Text(avsMessage822(context,'gui.1a6328f9a06c3ab2')),
      if (_atLimit)  Text(avsMessage822(context,'gui.9ddcd7813d2238b8')),
      if(!_toneReady) Text(_toneError??avsMessage822(context,'gui.9d14496f7e628037'),style:TextStyle(color:Theme.of(context).colorScheme.error)),
      if (_loadError != null) Padding(padding: const EdgeInsets.all(4), child: Text(_loadError!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
      Expanded(child: ClipRect(child: Center(child: AspectRatio(aspectRatio: 16 / 9, child: LayoutBuilder(builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final brushCursor=canPaint&&_controls.brushTool&&!widget.overview;
        final drawing=RawGestureDetector(gestures: canInteract ? <Type, GestureRecognizerFactory>{
          EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(() => EagerGestureRecognizer(), (_) {}),
        } : const <Type, GestureRecognizerFactory>{}, child: MouseRegion(onHover:brushCursor?(e)=>_brushCursor927.value=e.localPosition:null,
          onExit:(_)=>_brushCursor927.value=null,cursor:brushCursor?SystemMouseCursors.none:_controls.currentTool=='move'||_controls.currentTool=='transform'?SystemMouseCursors.move:_controls.currentTool=='hand'?SystemMouseCursors.grab:_controls.currentTool=='zoom'?SystemMouseCursors.zoomIn:_controls.currentTool=='pick'||['rect','ellipse','lasso','row','column'].contains(_controls.currentTool)?SystemMouseCursors.precise:MouseCursor.defer,child:Listener(key: const ValueKey('image-canvas-pointer'), behavior: HitTestBehavior.opaque,
          onPointerDown: canInteract && _toneReady ? (e) => _start(e, size) : null,
          onPointerMove: canInteract && _toneReady ? (e) => _update(e, size) : null,
          onPointerUp: canInteract && _toneReady ? (e) => _finish(e, size) : null,
          onPointerCancel: canInteract ? _cancel : null,
          child: CustomPaint(size:size,foregroundPainter:brushCursor?PhotoBrushOutline927(cursor:_brushCursor927,brush:_controls.brush927.withPixelScale933(_brushScale933),width:_width*_brushScale933,
            toArtwork:(p)=>_canvasPoint(p,size),toDisplay:(p){final screen=_activePose.forward(p);return Offset(screen.dx/960*size.width,screen.dy/540*size.height);}):null,
            painter: ImageCanvasPainter(
            images: _nativeImages934(_lastLayers933==null?_displayImages420:_images), layers: _nativeLayers934(_lastLayers933??_displayLayers).where((l)=>l.id!=graphic936?.target).toList(growable:false),gradientGuide420:_gradientGuide420,gradientOutline422:_gradientOutline422,gradientStops422:_gradientStops422,angleGuide427:_angleGradient427?_gradientLocal420:const [],gradientPose427:_activePose,selectedGradientStop425:_selectedStop425, activeId: _lastLayers933==null?widget.layerId:_lastActive933,toneProgram:_toneShader,
            strokes: (_lastLayers933==null?[..._pendingPreview933, if (_active != null) _active!,if(_gradientPreview!=null)_gradientPreview!]:_lastStrokes933).where((s)=>s.native934==null).toList(growable:false), enabled: true,documentSize:widget.documentSize,selectionPath:widget.overview?null:_displaySelection,pixelMovePath:_pixelMovePath,pixelMoveDelta:_pixelDelta,liftedPixels:_liftedPixels,liftedPath:_liftedPath,pixelPose:_pixelTransform?_transformPreview:null,transformOutline:_transformOutline,transformPoints:_transformPoints,viewZoom:_controls.zoom,retouchGuide:widget.overview||!_controls.retouchTool?const []:_retouchGuide,cropRect:_shownCrop,maskGuide:_photoGesture=='maskBrush'&&_maskLast!=null?(widget.adjustmentMaskCanvas?_maskLast!:_activePose.forward(_maskLast!)):null)),
        )));
        Widget view=drawing;
        final bounds=_sourceBounds;
        if(warp936!=null&&bounds!=null){
          Offset normal(Offset p){final q=_canvasPoint(p,size);return Offset((q.dx-bounds.left)/bounds.width,(q.dy-bounds.top)/bounds.height);}
          Offset display(Offset p){final q=_activePose.forward(Offset(bounds.left+p.dx*bounds.width,bounds.top+p.dy*bounds.height));return Offset(q.dx/960*size.width,q.dy/540*size.height);}
          view=Stack(fit:StackFit.expand,children:[drawing,PhotoWarpOverlay936(warp936,normal,display,key:ObjectKey(warp936))]);
        }
        final docBounds=_docBounds;
        if(graphic936!=null&&docBounds!=null){
          final pose=graphic936.target==null?const PhotoLayerTransform():_activePose;
          Offset norm(Offset p){final q=pose.inverse(_screenPoint(p,size));return Offset((q.dx-docBounds.left)/docBounds.width,(q.dy-docBounds.top)/docBounds.height);}
          Offset pos(Offset p){final q=pose.forward(Offset(docBounds.left+p.dx*docBounds.width,docBounds.top+p.dy*docBounds.height));return Offset(q.dx/960*size.width,q.dy/540*size.height);}
          view=Stack(fit:StackFit.expand,children:[view,PhotoGraphicOverlay936(graphic936,norm,pos,key:ObjectKey(graphic936))]);
        }
        if(widget.overview||widget.controls==null)return view;
        final special=warp936!=null||graphic936!=null;
        Offset normalize(Offset p)=>Offset(p.dx/size.width,p.dy/size.height);
        return Listener(
          key:const ValueKey('photo-view-navigation937'),
          behavior:HitTestBehavior.opaque,
          onPointerSignal:(event){
            if(event is! PointerScrollEvent||size.isEmpty||_active!=null||_photoPointer!=null||event.buttons!=0)return;
            GestureBinding.instance.pointerSignalResolver.register(event,(_){
              if(event.scrollDelta.dy!=0&&HardwareKeyboard.instance.isAltPressed&&!HardwareKeyboard.instance.isControlPressed){
                _controls.view(_controls.zoom,at:_controls.center+Offset(0,event.scrollDelta.dy/(size.height*_controls.zoom)));
              }else if(event.scrollDelta.dy!=0){
                _controls.zoomAt937(_controls.zoom*photoWheelScale937(event.scrollDelta.dy),normalize(event.localPosition));
              }else if(event.scrollDelta.dx!=0){
                _controls.view(_controls.zoom,at:_controls.center+Offset(event.scrollDelta.dx/(size.width*_controls.zoom),0));
              }
            });
          },
          onPointerPanZoomStart:(e){
            if(_active!=null||_photoPointer!=null||size.isEmpty)return;
            _track937=(e.pointer,_controls.zoom,_controls.center,normalize(e.localPosition));
          },
          onPointerPanZoomUpdate:(e){
            final t=_track937;if(t==null||e.pointer!=t.$1)return;
            final z=photoZoomClip937(t.$2*e.scale);
            _controls.view(z,at:photoZoomAnchor937(t.$3,t.$2,z,t.$4,translated:normalize(e.pan)));
          },
          onPointerPanZoomEnd:(_)=>_track937=null,
          onPointerDown:special?(e){
            if((e.buttons&kMiddleMouseButton)!=0){_middle937=(e.pointer,e.localPosition,_controls.center);}
          }:null,
          onPointerMove:special?(e){final pan=_middle937;if(pan==null||pan.$1!=e.pointer)return;
            _controls.view(_controls.zoom,at:pan.$3-normalize(e.localPosition-pan.$2)/_controls.zoom);
          }:null,
          onPointerUp:special?(e){if(_middle937?.$1==e.pointer)_middle937=null;}:null,
          onPointerCancel:special?(e){if(_middle937?.$1==e.pointer)_middle937=null;}:null,
          child:ClipRect(child:Transform.translate(offset:Offset((.5-_controls.center.dx)*size.width*_controls.zoom,(.5-_controls.center.dy)*size.height*_controls.zoom),child:Transform.scale(scale:_controls.zoom,child:view))),
        );
      }))))),
      if(_canPaint&&_loadError!=null&&!widget.overview)Padding(padding:const EdgeInsets.all(4),child:Text(_loadError!,textAlign:TextAlign.center)),
      if (!_canPaint&&!_canMask&&!widget.overview&&(_images.isEmpty||!_loading&&_lastLayers933==null)) Padding(padding: const EdgeInsets.all(8), child: Text(
        widget.layerId == null ? avsMessage822(context,'gui.12bc72d88aa17f6c') :
        widget.adjustmentMaskCanvas ? avsMessage822(context,'gui.5b05d73aca148122') : widget.basePath == null ? avsMessage822(context,'gui.c7183aa5cde0ce15') :
        _loadError ?? avsMessage822(context,'gui.b249504cc02893d0'), textAlign: TextAlign.center)),
    ]);
  }
}

Rect canvasImageRect(int width,int height){
  final fit=applyBoxFit(BoxFit.contain,Size(width.toDouble(),height.toDouble()),const Size(960,540));
  return Alignment.center.inscribe(fit.destination,const Rect.fromLTWH(0,0,960,540));
}

void drawCanvasImage(ui.Canvas canvas, ui.Image image,{Rect? destination}) {
    final source = Size(image.width.toDouble(), image.height.toDouble());
    final fit = applyBoxFit(BoxFit.contain, source, const Size(960, 540));
    final src = Alignment.center.inscribe(fit.source, Offset.zero & source);
    final dst = Alignment.center.inscribe(fit.destination, const Rect.fromLTWH(0, 0, 960, 540));
    canvas.drawImageRect(image, src, destination??dst, ui.Paint()..filterQuality = ui.FilterQuality.medium);
  }

void drawCanvasArtwork(ui.Canvas canvas, Map<String, ui.Image> images, List<CanvasLayer> layers,
    String? activeId, List<CanvasStroke> strokes,{Path? pixelMovePath,Offset pixelMoveDelta=Offset.zero,ui.Image? liftedPixels,Path? liftedPath,PhotoLayerTransform? pixelPose,PhotoTonePrograms? toneProgram}) {
    const bounds = Rect.fromLTWH(0, 0, 960, 540);
    // Do not display silently unadjusted pixels if the nonlinear shader failed.
    if(toneProgram==null&&layers.any((l)=>l.adjustment?.nonlinear==true))return;
    // Isolate artwork from the checkerboard; blend against other layers only.
    canvas.saveLayer(bounds, ui.Paint());
    void drawLeaf(ui.Canvas canvas,CanvasLayer layer) {
      final image = images[layer.path];
      if (image == null) return;
      final active = layer.id == activeId;
      final alpha = (layer.opacity.clamp(0.0, 1.0) * 255).round();
      if (active || alpha != 255 || layer.blend != 'normal' || layer.clipped) {
        canvas.saveLayer(bounds, ui.Paint()..color = Colors.white.withAlpha(alpha)..blendMode = layer.clipped ? BlendMode.srcATop : layerBlendMode(layer.blend));
        canvas.save();canvas.transform(layer.transform.matrix);
        if(active&&liftedPixels!=null&&liftedPath!=null&&pixelPose!=null){photoDrawTransformedPixels(canvas,image,liftedPixels,canvasImageRect(image.width,image.height),liftedPath,pixelPose);}else{drawCanvasImage(canvas, image,destination:layer.previewBounds421);}
        if(active&&pixelMovePath!=null&&pixelMoveDelta!=Offset.zero){
          canvas.save();canvas.clipRect(canvasImageRect(image.width,image.height));canvas.drawPath(pixelMovePath,Paint()..blendMode=BlendMode.clear..isAntiAlias=false);
          canvas.save();canvas.translate(pixelMoveDelta.dx,pixelMoveDelta.dy);canvas.clipPath(pixelMovePath,doAntiAlias:false);drawCanvasImage(canvas,image);canvas.restore();canvas.restore();
        }
        if (active) { canvas.save();canvas.clipRect(canvasImageRect(image.width,image.height));for (final stroke in strokes) { drawCanvasStroke(canvas, stroke); }canvas.restore(); }
        canvas.restore();canvas.restore();
      } else {
        canvas.save();canvas.transform(layer.transform.matrix);drawCanvasImage(canvas, image,destination:layer.previewBounds421);canvas.restore();
      }
    }
    // At each scope, the last adjustment wraps only its lower prefix. Recursive
    // prefixes preserve the order of multiple adjustments and nested groups.
    void drawRange(int start,int end,int depth,ui.Canvas canvas) {
      for(var i=end-1;i>=start;i--){
        final l=layers[i];final recipe=l.adjustment;
        if(l.groupScopes.length==depth&&recipe!=null){
          if(recipe.nonlinear){
            // The shader samples a transparent picture of the lower prefix only.
            // Never sample the outer group's/background canvas or upper layers.
            if(l.opacity==0){drawRange(start,i,depth,canvas);}else{
              final recorder=ui.PictureRecorder();
              drawRange(start,i,depth,ui.Canvas(recorder));
              final picture=recorder.endRecording();final ui.Image lower;
              try{lower=picture.toImageSync(960,540);}finally{picture.dispose();}
              final shader=toneProgram!.fragmentShader(recipe.shaderMode);
              try{
                shader.setFloat(0,960);shader.setFloat(1,540);shader.setFloat(2,recipe.shaderMode.toDouble());
                final values=recipe.shaderValues;
                for(var j=0;j<values.length;j++){shader.setFloat(3+j,values[j]);}
                shader.setFloat(8,l.opacity.clamp(0.0,1.0).toDouble());shader.setImageSampler(0,lower);
                final mask=recipe.mask,active=mask?.active==true;
                shader.setFloat(9,active?1.0:0.0);shader.setFloat(10,active?mask!.density/100:0.0);
                shader.setFloat(11,active?mask!.width.toDouble():960);shader.setFloat(12,active?mask!.height.toDouble():540);
                final channelValues=recipe.channelUniforms;for(var j=0;j<channelValues.length;j++){shader.setFloat(13+j,channelValues[j]);}
                final maskImage=active?mask!.toImage():null;
                ui.Image? curveImage;
                try{curveImage=recipe.mode=='lookup'?cubeAtlas415(recipe.a,recipe.lookup!):recipe.mode=='selective_color'?selectiveImage414(recipe.selective!):recipe.mode=='color_balance'?balanceImage412(recipe):recipe.points==null?null:curveImage411(recipe.points!);shader.setImageSampler(1,maskImage??lower);shader.setImageSampler(2,curveImage??lower);canvas.drawRect(bounds,ui.Paint()..shader=shader);}finally{curveImage?.dispose();maskImage?.dispose();}
              }finally{shader.dispose();lower.dispose();}
            }
          }else{
            canvas.saveLayer(bounds,ui.Paint()..colorFilter=ui.ColorFilter.matrix(recipe.matrix(l.opacity)));
            drawRange(start,i,depth,canvas);canvas.restore();
          }
          drawRange(i+1,end,depth,canvas);return;
        }
      }
      var i=start;
      while(i<end){
        final l=layers[i];if(l.groupScopes.length>depth){
          final scope=l.groupScopes[depth];var j=i+1;
          while(j<end&&layers[j].groupScopes.length>depth&&layers[j].groupScopes[depth]==scope){j++;}
          canvas.saveLayer(bounds,ui.Paint()..color=Colors.white.withAlpha((scope.$2.clamp(0.0,1.0)*255).round()));
          drawRange(i,j,depth+1,canvas);canvas.restore();i=j;
        }else{drawLeaf(canvas,l);i++;}
      }
    }
    drawRange(0,layers.length,0,canvas);
    canvas.restore(); // artwork group
}

class ImageCanvasPainter extends CustomPainter {
  ImageCanvasPainter({required this.images, required this.layers, required this.activeId,
    required this.strokes, required this.enabled,this.toneProgram,this.documentSize,this.selectionPath,this.transformOutline,this.transformPoints=const [],this.viewZoom=1,this.retouchGuide=const [],this.pixelMovePath,this.pixelMoveDelta=Offset.zero,this.liftedPixels,this.liftedPath,this.pixelPose,this.cropRect,this.maskGuide,this.gradientGuide420=const [],this.gradientOutline422,this.gradientStops422=const [],this.selectedGradientStop425,this.angleGuide427=const [],this.gradientPose427=const PhotoLayerTransform()});
  final List<Offset> gradientGuide420,angleGuide427;
  final PhotoLayerTransform gradientPose427;
  final Path? gradientOutline422;
  final List<PhotoGradientStop422> gradientStops422;
  final PhotoGradientStop422? selectedGradientStop425;
  final PhotoTonePrograms? toneProgram;
  final Offset? maskGuide;
  final Rect? cropRect;
  final Path? pixelMovePath;final Offset pixelMoveDelta;
  final ui.Image? liftedPixels;final Path? liftedPath;final PhotoLayerTransform? pixelPose;
  final double viewZoom;
  final List<Offset> retouchGuide;
  final Path? transformOutline;final List<Offset> transformPoints;
  final Map<String, ui.Image> images;
  final List<CanvasLayer> layers;
  final String? activeId;
  final List<CanvasStroke> strokes;
  final bool enabled;final Size? documentSize;final Path? selectionPath;

  @override void paint(ui.Canvas canvas, Size size) {
    final doc=documentSize;
    if(doc!=null){final r=canvasImageRect(doc.width.round(),doc.height.round());canvas.save();canvas.clipRect(Rect.fromLTRB(r.left*size.width/960,r.top*size.height/540,r.right*size.width/960,r.bottom*size.height/540));}
    final checker = ui.Paint()..color = const Color(0xffd9d9df);
    canvas.drawRect(Offset.zero & size, checker);
    final dark = ui.Paint()..color = const Color(0xffb9bac2);
    const cell = 16.0;
    for (var y = 0.0; y < size.height; y += cell) {
      for (var x = 0.0; x < size.width; x += cell) {
        if (((x ~/ cell) + (y ~/ cell)).isOdd) canvas.drawRect(Rect.fromLTWH(x, y, cell, cell), dark);
      }
    }
    canvas.save();
    canvas.scale(size.width / 960, size.height / 540);
    drawCanvasArtwork(canvas, images, layers, activeId, strokes,pixelMovePath:pixelMovePath,pixelMoveDelta:pixelMoveDelta,liftedPixels:liftedPixels,liftedPath:liftedPath,pixelPose:pixelPose,toneProgram:toneProgram);
    final outline=selectionPath;if(outline!=null){
      final w=960/size.width;canvas.drawPath(outline,Paint()..color=Colors.black..style=PaintingStyle.stroke..strokeWidth=w*2);
      final ink=Paint()..color=Colors.white..style=PaintingStyle.stroke..strokeWidth=w;
      for(final metric in outline.computeMetrics()){for(double x=0;x<metric.length;x+=w*8){canvas.drawPath(metric.extractPath(x,math.min(x+w*4,metric.length)),ink);}}
    }
    if(retouchGuide.isNotEmpty){final p=retouchGuide.first,r=7*960/size.width/viewZoom,ink=Paint()..color=Colors.white..strokeWidth=1.5*960/size.width/viewZoom..style=PaintingStyle.stroke;canvas.drawLine(p-Offset(r,0),p+Offset(r,0),ink);canvas.drawLine(p-Offset(0,r),p+Offset(0,r),ink);if(retouchGuide.length>1)canvas.drawCircle(retouchGuide.last,r,ink);}
    if(maskGuide!=null){final r=8*960/size.width/viewZoom;canvas.drawCircle(maskGuide!,r,Paint()..color=Colors.black..style=PaintingStyle.stroke..strokeWidth=3*960/size.width/viewZoom);canvas.drawCircle(maskGuide!,r,Paint()..color=Colors.white..style=PaintingStyle.stroke..strokeWidth=960/size.width/viewZoom);}
    canvas.restore(); // source coordinate scale
    if(doc!=null)canvas.restore();
    canvas.save();canvas.scale(size.width/960,size.height/540);
    final crop=cropRect;if(crop!=null){final doc=documentSize!;final bounds=canvasImageRect(doc.width.round(),doc.height.round()),w=960/size.width/viewZoom;canvas.drawPath(Path()..fillType=PathFillType.evenOdd..addRect(bounds)..addRect(crop),Paint()..color=Colors.black54);final ink=Paint()..color=Colors.white..style=PaintingStyle.stroke..strokeWidth=w;canvas.drawRect(crop,ink);for(final f in [1/3,2/3]){canvas.drawLine(Offset(crop.left+crop.width*f,crop.top),Offset(crop.left+crop.width*f,crop.bottom),ink);canvas.drawLine(Offset(crop.left,crop.top+crop.height*f),Offset(crop.right,crop.top+crop.height*f),ink);}for(final p in photoTransformHandles(crop)){canvas.drawRect(Rect.fromCenter(center:p,width:w*7,height:w*7),Paint()..color=Colors.white);}}
    if(gradientOutline422!=null){final w=960/size.width/viewZoom;canvas.drawPath(gradientOutline422!,Paint()..color=Colors.black..style=PaintingStyle.stroke..strokeWidth=3*w);canvas.drawPath(gradientOutline422!,Paint()..color=Colors.white..style=PaintingStyle.stroke..strokeWidth=w);}
    if(gradientGuide420.length==2){final w=960/size.width/viewZoom,a=gradientGuide420[0],b=gradientGuide420[1];canvas.drawLine(a,b,Paint()..color=Colors.black..strokeWidth=3*w);canvas.drawLine(a,b,Paint()..color=Colors.white..strokeWidth=w);for(final p in gradientGuide420){canvas.drawCircle(p,6*w,Paint()..color=Colors.black);canvas.drawCircle(p,4.5*w,Paint()..color=Colors.white);}
      final isAngle=angleGuide427.length==2;
      final localUnit=isAngle?w*(angleGuide427[1]-angleGuide427[0]).distance/math.max((b-a).distance,1e-9):w;
      if(isAngle){
        final radius=(angleGuide427[1]-angleGuide427[0]).distance,gap=math.min(20*localUnit,radius*.35);
        for(final sign in [-1,1]){
          final path=(Path()..addOval(Rect.fromCircle(center:angleGuide427[0],radius:radius+sign*gap))).transform(gradientPose427.matrix);
          canvas.drawPath(path,Paint()..color=Colors.black54..style=PaintingStyle.stroke..strokeWidth=2*w);
          canvas.drawPath(path,Paint()..color=Colors.white70..style=PaintingStyle.stroke..strokeWidth=w);
        }
      }
      if(!isAngle&&gradientStops422.isNotEmpty&&(b-a).distanceSquared>1e-8){
        final d=b-a,n=Offset(-d.dy,d.dx)/d.distance;
        for(final sign in [-1,1]){final shift=n*(sign*20*w);canvas.drawLine(a+shift,b+shift,Paint()..color=Colors.black54..strokeWidth=2*w);canvas.drawLine(a+shift,b+shift,Paint()..color=Colors.white70..strokeWidth=w);}
      }
      for(final stop in gradientStops422){final p=isAngle?gradientPose427.forward(photoAngleStopPoint427(stop,angleGuide427,localUnit)):photoGradientStopPoint422(stop,gradientGuide420,w),anchor=isAngle?gradientPose427.forward(photoAngleAnchor427(angleGuide427,stop.location,0)):a+(b-a)*stop.location,r=Rect.fromCenter(center:p,width:12*w,height:12*w);canvas.drawLine(anchor,p,Paint()..color=Colors.white..strokeWidth=w);canvas.drawRect(r,Paint()..color=stop.color);canvas.drawRect(r,Paint()..color=Colors.black..style=PaintingStyle.stroke..strokeWidth=2*w);canvas.drawRect(r.inflate(w),Paint()..color=(selectedGradientStop425?.index==stop.index&&selectedGradientStop425?.alpha==stop.alpha?const Color(0xff4389e8):Colors.white)..style=PaintingStyle.stroke..strokeWidth=w);}
    }
    final box=transformOutline;if(box!=null){final w=960/size.width/viewZoom;final ink=Paint()..color=const Color(0xff4389e8)..style=PaintingStyle.stroke..strokeWidth=w;canvas.drawPath(box,ink);for(final p in transformPoints){final r=Rect.fromCenter(center:p,width:w*7,height:w*7);canvas.drawRect(r,Paint()..color=Colors.white);canvas.drawRect(r,ink);}}
    canvas.restore();
    if (!enabled) {
      final paint = ui.Paint()..color = const Color(0x99000000);
      canvas.drawRect(Offset.zero & size, paint);
    }
  }

  @override bool shouldRepaint(covariant ImageCanvasPainter oldDelegate) =>
      oldDelegate.toneProgram!=toneProgram||oldDelegate.images != images || oldDelegate.layers != layers || oldDelegate.activeId != activeId ||
      oldDelegate.strokes != strokes || oldDelegate.enabled != enabled||oldDelegate.documentSize!=documentSize||oldDelegate.selectionPath!=selectionPath||oldDelegate.transformOutline!=transformOutline||oldDelegate.transformPoints!=transformPoints||oldDelegate.retouchGuide!=retouchGuide||oldDelegate.viewZoom!=viewZoom||oldDelegate.pixelMovePath!=pixelMovePath||oldDelegate.pixelMoveDelta!=pixelMoveDelta||oldDelegate.liftedPixels!=liftedPixels||oldDelegate.liftedPath!=liftedPath||oldDelegate.pixelPose!=pixelPose||oldDelegate.cropRect!=cropRect||oldDelegate.maskGuide!=maskGuide||oldDelegate.gradientGuide420!=gradientGuide420||oldDelegate.angleGuide427!=angleGuide427||oldDelegate.gradientPose427!=gradientPose427||oldDelegate.gradientOutline422!=gradientOutline422||oldDelegate.gradientStops422!=gradientStops422||oldDelegate.selectedGradientStop425!=selectedGradientStop425;
}
