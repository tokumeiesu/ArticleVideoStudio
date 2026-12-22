import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'core.dart';
import 'image_canvas.dart';
import 'mesh_editor.dart';
import 'mesh_texture.dart';
import 'preview_geometry.dart';
import 'photo_visible_hit.dart';

const paintViewport=Size(960,540);
/// Source-local inverse of the common compositor's fitted, rotated placement.
Offset paintSourcePoint(PreviewGeometry g,Offset point){
  final d=point-g.center,c=math.cos(g.radians),s=math.sin(g.radians);
  return Offset((.5+(d.dx*c+d.dy*s)/(g.fitted.width*g.scaleX))*g.image.width,(.5+(-d.dx*s+d.dy*c)/(g.fitted.height*g.scaleY))*g.image.height);
}
class _TargetStroke {
  _TargetStroke(this.stroke,this.mask,this.index,this.left,this.top,this.width,this.height);
  final CanvasStroke stroke;final Uint8List mask;final int index,left,top,width,height;
  final path=Path();final slots=<int>{};
  bool allowed(Offset p){final x=p.dx.floor()-left,y=p.dy.floor()-top;return x>=0&&y>=0&&x<width&&y<height&&mask[y*width+x]==index;}
}
class _PaintTarget{
  _PaintTarget(this.visual,this.geometry,{this.image,this.alpha,this.mesh,this.view});
  final Json visual;final PreviewGeometry geometry;
  final ui.Image? image;final ByteData? alpha;MeshDocument? mesh;final MeshView? view;
  late final MeshKnifeViewport? picker=mesh==null?null:MeshKnifeViewport(mesh!,view!,geometry.image);
  late final Map<(int,int),List<int>> bins=_meshBins();
  Map<(int,int),List<int>> _meshBins(){final out=<(int,int),List<int>>{};final v=picker;if(v==null)return out;var work=0;
    for(var i=0;i<v.source.faces.length;i++){final pts=v.source.faces[i].map((n)=>v.screen[n]).toList();final r=Rect.fromLTRB(pts.map((p)=>p.dx).reduce(math.min),pts.map((p)=>p.dy).reduce(math.min),pts.map((p)=>p.dx).reduce(math.max),pts.map((p)=>p.dy).reduce(math.max)).intersect(Offset.zero&geometry.image);if(r.isEmpty)continue;
      for(var y=(r.top/32).floor();y<=(r.bottom/32).floor();y++){for(var x=(r.left/32).floor();x<=(r.right/32).floor();x++){if(++work>500000)throw StateError('3D描画選択容量上限');out.putIfAbsent((x,y),()=>[]).add(i);}}}
    return out;}
  final strokes=<_TargetStroke>[];
  bool contains(Offset p)=>geometry.contains(p);
  Offset local(Offset p)=>paintSourcePoint(geometry,p);
  Offset screen(Offset p)=>geometry.center+geometry.rotate(Offset((p.dx/geometry.image.width-.5)*geometry.fitted.width*geometry.scaleX,(p.dy/geometry.image.height-.5)*geometry.fitted.height*geometry.scaleY));
  // -1 is a visible raster; null is no hit. Positive or zero is a mesh face.
  int? hit(Offset p,void Function(int) spend){
    if(!contains(p))return null;
    final q=local(p),size=geometry.image;
    if(q.dx<0||q.dy<0||q.dx>=size.width||q.dy>=size.height)return null;
    if(alpha!=null){final w=size.width.toInt(),h=size.height.toInt();
      return photoSampleAlpha(q,w,h,(x,y)=>alpha!.getUint8((y*w+x)*4+3))>0?-1:null;
    }
    if(mesh!=null){final faces=bins[((q.dx/32).floor(),(q.dy/32).floor())];if(faces==null)return null;spend(faces.length);return picker!.front(q,candidates:faces)?.$1;}
    return -1;
  }
  void dispose()=>image?.dispose();
}
Future<ui.Image> _paintImage(String path)async{
  final f=File(path);if(await f.length()>64*1024*1024)throw StateError('画像ファイル上限64 MiB');
  final buf=await ui.ImmutableBuffer.fromUint8List(await f.readAsBytes());
  try{final d=await ui.ImageDescriptor.encoded(buf);try{
    if(d.width<1||d.height<1||d.width>4096||d.height>4096||d.width*d.height>16*1024*1024)throw StateError('直接描画画像の寸法上限4096px');
    final codec=await d.instantiateCodec();try{if(codec.frameCount!=1)throw StateError('静止画像を選択してください');return (await codec.getNextFrame()).image;}finally{codec.dispose();}
  }finally{d.dispose();}}finally{buf.dispose();}
}
/// Resolve each covered logical preview pixel against the current visible stack.
/// Unknown front surfaces are a hard stop; never silently paint through them.
Future<List<Json>> preparePlacementPaint(List<Json> plan,List<CanvasStroke> strokes,Directory output,bool Function(String) editable)async{
  final targets=<_PaintTarget>[];final result=<Json>[];var totalPixels=0;
  try{
    if(plan.length>32)throw StateError('描画対象が32素材を超えています');
    for(final v in plan){
      if(v['kind']=='photo_adjustment')continue;
      final t=v['transform'] as Json;if((t['opacity'] as num)<=0)continue;
      final path=v['path'] as String,kind=v['kind'];Size? size=PreviewGeometry.sourceSize(v);
      if(kind=='video'&&v['source_time']!=null){final d=v['source_size'];if(d is List&&d.length==2&&d[0] is int&&d[1] is int&&d[0]>0&&d[1]>0&&d[0]<=4096&&d[1]<=4096&&d[0]*d[1]<=16*1024*1024)size=Size((d[0] as int).toDouble(),(d[1] as int).toDouble());}ui.Image? im;ByteData? alpha;MeshDocument? mesh;MeshView? view;
      if(kind=='image'&&!path.startsWith('avs-live://')){
        im=await _paintImage(path);size=Size(im.width.toDouble(),im.height.toDouble());totalPixels+=im.width*im.height;
        if(totalPixels>24*1024*1024){im.dispose();throw StateError('直接描画対象画像の合計容量上限');}
        alpha=await im.toByteData(format:ui.ImageByteFormat.rawStraightRgba);if(alpha==null){im.dispose();throw StateError('画像の透明度を取得できません');}
      }else if(kind=='model3d'&&path.toLowerCase().endsWith('.avsm')&&size!=null){
        final file=File(path);if(await file.length()>MeshDocument.maxBytes)throw StateError('3D素材容量上限');
        final candidate=MeshDocument.parse(jsonDecode(await file.readAsString()));final r=candidate.renderSettings;
        // Standalone orthographic native mesh only; grouped/perspective/deformed surfaces require the scene picker.
        if(!r.perspective&&!r.environmentBackground&&candidate.skin==null&&candidate.displacement==null&&candidate.modifiers.isEmpty&&candidate.faces.length<=10000&&r.opacity==1&&r.transmission==0&&candidate.slots.every((m)=>m.opacity==1&&m.transmission==0&&m.shaderGraph==null)&&candidate.shaderGraph==null){
          mesh=candidate;view=MeshView(pitch:r.pitch,yaw:r.yaw);
        }
      }
      targets.add(_PaintTarget(v,PreviewGeometry(paintViewport,size??paintViewport,t),image:im,alpha:alpha,mesh:mesh,view:view));
    }
    // Resolve the entire brush footprint, not just its centreline, at the
    // logical preview resolution. The shared mask gates both raster and UV ink.
    var work=0;void spend(int n){work+=n;if(work>16000000)throw StateError('描画判定容量上限：短く分けてください');}
    final byId={for(final t in targets)(t.visual['id'] as String):t};
    final clipBases={for(final t in targets)(t.visual['id'] as String):photoCompositeClipBase(t.visual['id'] as String,t.visual['group_scopes'])};
    bool baseHit(String id,Offset p){spend(1);final base=byId[id];
      // A zero-opacity base may be absent from targets. It cannot expose a member.
      if(base==null)return false;
      if(base.alpha==null||clipBases[id]!=null)throw StateError('クリッピングベースの透明度を取得できません');
      return base.hit(p,spend)!=null;
    }
    (int,int)? pick(Offset p){for(var i=targets.length-1;i>=0;i--){spend(1);final t=targets[i],face=t.hit(p,spend);
      if(!photoVisibleClippedHit(sourceHit:face!=null,baseId:clipBases[t.visual['id']],baseHit:(id)=>baseHit(id,p)))continue;
      final kind=t.visual['kind'];if(!editable(t.visual['id'] as String))throw StateError('最前面素材はロックされています');
      if(t.image==null&&t.mesh==null&&!(kind=='video'&&t.visual['source_time']!=null&&t.visual['source_size'] is List&&t.geometry.image.width==(t.visual['source_size'] as List)[0]&&t.geometry.image.height==(t.visual['source_size'] as List)[1]))throw StateError('最前面の $kind は直接描画未対応です');return (i+1,face!);}return null;}
    var totalArea=0;
    for(final stroke in strokes){if(stroke.samples.isEmpty)continue;
      // Scatter and irregular tips can extend past the nominal circular footprint.
      // This conservative enclosure bounds the scan; actual renderer alpha still routes each pixel.
      final radius=stroke.width*(.5+(stroke.brush.tip=='round'?0:.20)+stroke.brush.scatter/2)+2,points=stroke.samples.map((s)=>s.point);
      final l=(points.map((p)=>p.dx).reduce(math.min)-radius).floor().clamp(0,960).toInt(),r=(points.map((p)=>p.dx).reduce(math.max)+radius).ceil().clamp(0,960).toInt();
      final t=(points.map((p)=>p.dy).reduce(math.min)-radius).floor().clamp(0,540).toInt(),b=(points.map((p)=>p.dy).reduce(math.max)+radius).ceil().clamp(0,540).toInt();
      final w=r-l,h=b-t;if(w<=0||h<=0)continue;totalArea+=w*h;if(totalArea>4000000)throw StateError('描画範囲上限：短く分けてください');
      final rec=ui.PictureRecorder(),c=Canvas(rec);c.translate(-l.toDouble(),-t.toDouble());drawCanvasStroke(c,CanvasStroke(samples:stroke.samples,color:Colors.white,width:stroke.width,brush:stroke.brush,selection:stroke.selection));final picture=rec.endRecording();
      final ui.Image footprint;try{footprint=await picture.toImage(w,h);}finally{picture.dispose();}
      final ByteData? coverage;try{coverage=await footprint.toByteData(format:ui.ImageByteFormat.rawRgba);}finally{footprint.dispose();}if(coverage==null)throw StateError('描画範囲を取得できません');
      final mask=Uint8List(w*h),assigned=<int,_TargetStroke>{};
      for(var y=0;y<h;y++){for(var x=0;x<w;x++){if(coverage.getUint8((y*w+x)*4+3)==0)continue;final hit=pick(Offset(l+x+.5,t+y+.5));if(hit==null)continue;final i=hit.$1;mask[y*w+x]=i;final item=assigned.putIfAbsent(i,()=>_TargetStroke(stroke,mask,i,l,t,w,h));if(hit.$2>=0)item.slots.add(targets[i-1].mesh!.slotAt(hit.$2));}
        for(var x=0;x<w;){final i=mask[y*w+x],start=x;while(x<w&&mask[y*w+x]==i){x++;}if(i!=0)assigned[i]!.path.addRect(Rect.fromLTWH((l+start).toDouble(),(t+y).toDouble(),(x-start).toDouble(),1));}}
      for(final entry in assigned.entries){targets[entry.key-1].strokes.add(entry.value);}
    }
    for(final target in targets.where((t)=>t.strokes.isNotEmpty)){
      final v=target.visual,g=target.geometry;final kind=v['kind'];final file=File('${output.path}/target-${result.length}.${kind=='model3d'?'avsm':'png'}');
      if(target.mesh!=null){
        var doc=target.mesh!;final view=target.view!,size=g.image;
        if((g.scaleX-g.scaleY).abs()>1e-6)throw StateError('3D表面の非均等拡縮は未対応');
        final widthFactor=size.width/(g.fitted.width*g.scaleX);
        for(final routed in target.strokes){
          final stroke=routed.stroke;
          if(!stroke.brush.isClassic)throw StateError('詳細ブラシは画像・動画フレームで利用できます。3Dには通常ブラシを使ってください。');
          if(stroke.erase)throw StateError('3D材質の消しゴムは未対応です');
          final points=stroke.samples.map((p)=>(target.local(p.point),p.pressure)).toList();
          for(final slot in routed.slots){final tex=doc.ownTexture(slot)??doc.texture??MeshTexture.blank();doc=doc.withTexture(tex,slot:slot);
            final brush=MeshSurfacePaint(doc,slot,view,size);
            // Each material receives the same screen samples; the existing UV
            // painter clips each dab to the nearest visible triangle in that slot.
            final painted=brush.stroke(tex,points,diameter:(stroke.width*widthFactor).clamp(2.0,128.0).toDouble(),color:stroke.color,opacity:stroke.color.alpha/255,pressure:true,allowed:(p)=>routed.allowed(target.screen(p)));
            doc=doc.withTexture(painted,slot:slot);
          }
        }
        await file.writeAsString(jsonEncode(doc.toJson()),flush:true);
      }else{
        final w=g.image.width.toInt(),h=g.image.height.toInt();ui.Image? previous=target.image;
        final existing=v['paint_path'];if(kind=='video'&&existing is String)previous=await _paintImage(existing);
        try{
          if(previous!=null&&(previous.width!=w||previous.height!=h))throw StateError('素材画像の寸法が変わりました');
          final recorder=ui.PictureRecorder(),canvas=Canvas(recorder);final bounds=Rect.fromLTWH(0,0,w.toDouble(),h.toDouble());
          canvas.saveLayer(bounds,Paint());canvas.clipRect(bounds);if(previous!=null)canvas.drawImage(previous,Offset.zero,Paint());
          canvas.save();canvas.translate(w/2,h/2);canvas.scale(w/(g.fitted.width*g.scaleX),h/(g.fitted.height*g.scaleY));canvas.rotate(-g.radians);canvas.translate(-g.center.dx,-g.center.dy);
          for(final routed in target.strokes){canvas.save();canvas.clipPath(routed.path,doAntiAlias:false);drawCanvasStroke(canvas,routed.stroke);canvas.restore();}canvas.restore();canvas.restore();
          final picture=recorder.endRecording();final ui.Image out;try{out=await picture.toImage(w,h);}finally{picture.dispose();}
          try{final data=await out.toByteData(format:ui.ImageByteFormat.png);if(data==null)throw StateError('描画PNG生成失敗');await file.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes),flush:true);}finally{out.dispose();}
        }finally{if(previous!=target.image)previous?.dispose();}
      }
      result.add({'id':v['id'],'source_path':v['path'],'path':file.path});
    }
    if(result.isEmpty)throw StateError('描画位置に編集可能な素材がありません');return result;
  }finally{for(final t in targets){t.dispose();}}
}
