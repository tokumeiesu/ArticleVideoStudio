import 'avs_language822.dart';
import 'jizura_mv833.dart';
import 'jizura_preview829.dart';
import 'media_analysis_metadata555.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'core.dart';
import 'dock_services.dart';
import 'raster_preview.dart';
import 'workspace_profile.dart';
import 'composite_paint.dart';
import 'wide_dock_toolbar.dart';

/// The common Core currently evaluates parent poses on a 16:9 logical canvas.
/// Resize the view, never the project's logical coordinates.
Size fitPreviewCanvas(Size viewport){
  if(viewport.isEmpty||!viewport.width.isFinite||!viewport.height.isFinite)return Size.zero;
  final w=math.min(viewport.width,viewport.height*16/9);
  return Size(w,w*9/16);
}
Offset zoomPreviewPan(Offset pan,Offset pivot,Size viewport,double oldZoom,double newZoom){
  final center=viewport.center(Offset.zero);
  return pivot-center-(pivot-center-pan)*(newZoom/oldZoom);
}
/// A draft badge is shown only during the inclusive range being rendered.
@visibleForTesting
bool rigidPreviewVisible882(Json snapshot,int tick){
  final meta=snapshot['scene_rigid_preview882'];
  if(meta is! Map)return false;
  final first=meta['start_tick'],last=meta['end_tick'];
  return first is int&&last is int&&tick>=first&&tick<=last;
}
class PlayViewChrome590 extends ChangeNotifier {
  final key=GlobalKey<_PlayViewDockState>();
  bool _pending=false,_closed=false;
  void refresh(){if(_closed||_pending)return;_pending=true;WidgetsBinding.instance.addPostFrameCallback((_){_pending=false;if(!_closed)notifyListeners();});}
  Widget header()=>ListenableBuilder(listenable:this,builder:(context,_)=>key.currentState?.toolbar(context)??const SizedBox.shrink());
  @override void dispose(){_closed=true;super.dispose();}
}
class PlayViewDock extends StatefulWidget {
  const PlayViewDock({super.key,required this.settings,required this.onSettings,required this.options,this.fitGeneration=0,this.chrome,this.jizuraShared829=true});
  final PlayViewChrome590? chrome;
  final bool jizuraShared829;
  final int fitGeneration;
  final PreviewViewSettings settings;
  final ValueChanged<PreviewViewSettings> onSettings;
  final Widget options;
  @override State<PlayViewDock> createState()=>_PlayViewDockState();
}
class _PlayViewDockState extends State<PlayViewDock>{
  final _canvasFocus=FocusNode(debugLabel:'PlayView canvas');
  @override void dispose(){_canvasFocus.dispose();super.dispose();}
  double zoom=1,gestureZoom=1;
  Offset pan=Offset.zero,gesturePan=Offset.zero,gesturePivot=Offset.zero;
  Offset? pointer;
  bool inspect=false,rangeMode=false;
  @override void initState(){super.initState();widget.chrome?.refresh();}
  @override void didUpdateWidget(covariant PlayViewDock oldWidget){super.didUpdateWidget(oldWidget);if(oldWidget.fitGeneration!=widget.fitGeneration){zoom=1;pan=Offset.zero;}}
  void fit()=>setState((){zoom=1;pan=Offset.zero;});
  Offset boundPan(Offset value,Size viewport)=>Offset(value.dx.clamp(-viewport.width*zoom,viewport.width*zoom).toDouble(),value.dy.clamp(-viewport.height*zoom,viewport.height*zoom).toDouble());
  void changeZoom(double value,Offset pivot,Size viewport){final next=value.clamp(.25,8.0).toDouble();setState((){final p=zoomPreviewPan(pan,pivot,viewport,zoom,next);zoom=next;pan=boundPan(p,viewport);});}
  Widget tool(IconData icon,String tip,VoidCallback? action,{bool selected=false})=>IconButton(tooltip:avsText822(context,tip),onPressed:action,isSelected:selected,icon:Icon(icon),padding:EdgeInsets.zero,visualDensity:VisualDensity.compact);
  Widget toolbar(BuildContext context){
    final s=DockServices.of(context),controls=s.raster?.controls;
    Widget buildControls(){
      final selection=((s.snapshot['selection'] as List?)??[]).cast<String>();
      final editable=s.writable&&!s.playing,selected=selection.length==1?selection.single:null;
      final assets={for(final a in s.items('assets'))a['id']:a};
      final resetIds=<String>[for(final n in s.items('nodes'))if(selection.contains(n['id'])&&['image','video'].contains(assets[n['asset']]?['kind']))n['id'] as String];
      final canReset=editable&&resetIds.isNotEmpty&&resetIds.every(s.transfers.editable);
      final painting=!inspect&&s.raster?.saveComposite!=null&&controls?.brushTool==true&&!s.playing;
      void changeMode(VoidCallback fn){if(!mounted)return;setState(fn);widget.chrome?.refresh();}
      return WideDockToolbar(controls:[
        tool(Icons.skip_previous,'先頭へ',s.busy?null:()=>s.transport.seek(0)),
        tool(s.playing?Icons.pause:Icons.play_arrow,s.playing?'停止':'再生',s.busy&&!s.playing?null:(){_canvasFocus.requestFocus();s.transport.toggle();}),
        tool(Icons.fit_screen,'表示倍率100%',fit),
        tool(Icons.restore,'素材の位置・拡大率と対応キーを初期化',canReset?()=>s.command({'op':'reset_preview_position_scale','ids':resetIds,'expected_revision':s.snapshot['revision']}):null),
        tool(Icons.repeat,'全体リピート',editable?()=>s.transport.setRepeat(!s.repeat):null,selected:s.repeat),
        tool(Icons.open_with,'自由視点：素材を変更せず表示を移動・拡大',()=>changeMode(()=>inspect=!inspect),selected:inspect),
        tool(Icons.select_all,'範囲選択：ドラッグで複数素材を選択',editable&&!inspect&&!painting?()=>changeMode(()=>rangeMode=!rangeMode):null,selected:rangeMode),
        tool(Icons.transform,'素材・姿勢編集',selected==null||s.openDock==null?null:()=>s.openDock!('素材・姿勢編集')),
        widget.options,
        SizedBox(width:96,child:Text(s.transport.preparingAudio?avsMessage822(context,'gui.18f4aa3c2b75228b'):'${(s.transport.tick/s.transport.rate).toStringAsFixed(3)} s',maxLines:1,overflow:TextOverflow.ellipsis,style:Theme.of(context).textTheme.bodySmall)),
      ]);
    }
    return controls==null?buildControls():ListenableBuilder(listenable:controls,builder:(_,__)=>buildControls());
  }
  @override Widget build(BuildContext context){
    final controls=DockServices.of(context).raster?.controls;
    if(controls==null)return buildPreview(context);
    return ListenableBuilder(listenable:controls,builder:(context,_)=>buildPreview(context));
  }
  Widget buildPreview(BuildContext context){
    final s=DockServices.of(context);
    final visualPlan=(((s.snapshot['composite_preview']??s.snapshot['preview']) as List?)??[]).cast<Json>();
    final motionIds={for(final node in s.items('nodes'))
      if(node['legacy'] is Map&&node['legacy']['jizura833'] is Map&&node['legacy']['jizura833']['role']=='background')node['id']};
    final plan=[for(final layer in visualPlan)
      if(layer['source_time']!=null&&motionIds.contains(layer['id'])){...layer,'indexed_jizura841':true}else layer];
    final selection=((s.snapshot['selection'] as List?)??[]).cast<String>();
    final selected=selection.length==1?selection.single:null;
    final editable=s.writable&&!s.playing;
    bool additive()=>HardwareKeyboard.instance.isControlPressed||HardwareKeyboard.instance.isMetaPressed||HardwareKeyboard.instance.isShiftPressed;
    void pick(List<String> ids,{bool toggle=false}){final result=additive()?selection.toSet():<String>{};for(final id in ids){if(toggle&&additive()&&result.contains(id)){result.remove(id);}else{result.add(id);}}s.command({'op':'select','ids':result.toList()});}
    final paintBindings=s.raster;
    final painting=!inspect&&paintBindings?.saveComposite!=null&&paintBindings!.controls.brushTool&&!s.playing;
    final revision=(s.snapshot['revision'] as int?)??0;
    final movable=editable&&selected!=null&&s.transfers.editable(selected)&&plan.any((v)=>v['id']==selected&&(v['kind']=='image'||v['source_size']!=null))?selected:null;
    return Column(children:[
      if(widget.chrome==null)SizedBox(height:42,child:toolbar(context)),
      Expanded(child:Focus(focusNode:_canvasFocus,child:LayoutBuilder(builder:(context,c){
        final viewport=Size(c.maxWidth,c.maxHeight),canvas=fitPreviewCanvas(viewport);
        if(canvas.isEmpty)return const SizedBox.shrink();
        final topLeft=viewport.center(Offset.zero)+pan-Offset(canvas.width*zoom/2,canvas.height*zoom/2);
        final local=pointer==null?null:(pointer!-topLeft)/zoom;
        final inside=local!=null&&(Offset.zero&canvas).contains(local);
        return MouseRegion(onHover:(e)=>setState(()=>pointer=e.localPosition),onExit:(_)=>setState(()=>pointer=null),child:Listener(
          onPointerSignal:(e){if(e is PointerScrollEvent){GestureBinding.instance.pointerSignalResolver.register(e,(_)=>changeZoom(zoom*math.pow(1.0015,-e.scrollDelta.dy).toDouble(),e.localPosition,viewport));}},
          onPointerDown:(e){_canvasFocus.requestFocus();setState(()=>pointer=e.localPosition);},onPointerMove:(e)=>setState(()=>pointer=e.localPosition),
          child:ClipRect(child:Stack(fit:StackFit.expand,children:[
            ColoredBox(color:Theme.of(context).colorScheme.surface),
            Positioned(left:topLeft.dx,top:topLeft.dy,width:canvas.width*zoom,height:canvas.height*zoom,child:RasterPreview(renderViewport:canvas,key:ValueKey(s.raster?.controls.projectEpoch),visuals:plan,playing:s.playing,preferGpu:widget.settings.preferGpu,showHints:widget.settings.showHints,showDebugControls:false,onPreferGpuChanged:(v)=>widget.onSettings(widget.settings.copyWith(preferGpu:v)),onSelect:editable&&!inspect&&!painting?(id)=>pick(id==null?<String>[]:[id],toggle:true):null,selectionIds:inspect||painting?const []:selection,rangeMode:rangeMode&&!inspect&&!painting,onSelectRange:editable&&!inspect&&!painting?(ids)=>pick(ids):null,moveId:inspect||painting||rangeMode?null:movable,revision:revision,onMove:(id,rev,t)=>s.commitTransform(id,rev,t,worldSpace:true))),
            if(widget.jizuraShared829&&!painting&&s.jizuraDraft829!=null&&s.jizuraPlaced830)
              Positioned(left:topLeft.dx,top:topLeft.dy,width:canvas.width*zoom,height:canvas.height*zoom,
                child:IgnorePointer(child:ListenableBuilder(listenable:Listenable.merge([s.jizuraDraft829!,s.jizuraDraft829!.manual,s.jizuraDraft829!.mv]),
                  builder:(context,_){
                    final d=s.jizuraDraft829!;
                    if(!d.enabled)return const SizedBox.shrink();
                    if(d.mv.enabled){
                      final cuts=planJizura833(d.manual.cues,s.transport.rate,d.mv);
                      final c=currentJizura833(cuts,s.transport.tick);
                      return c==null?const SizedBox.shrink():CustomPaint(
                        key:const ValueKey('jizura-mv-preview833'),painter:JizuraMvPainter833(c,s.transport.tick));
                    }
                    String? text;
                    if(!d.manual.whisper){
                      final rows=d.manual.cues,index=jizuraCue827(rows,s.transport.tick);
                      if(index>=0){
                        final cue=rows[index],ids=plan.map((v)=>v['id']).toSet();
                        final assets={for(final a in s.items('assets'))a['id']:a};
                        final installed=s.items('nodes').any((n){
                          if(!ids.contains(n['id'])||n['start']!=cue['start']||n['duration']!=cue['duration'])return false;
                          final a=assets[n['asset']];
                          return mediaAnalysisLegacy555(a,'jizura_manual831')==true&&mediaAnalysisSubtitle555(a)==cue['text'];
                        });
                        if(!installed)text=cue['text'] as String;
                      }
                    }else if(selected!=null&&s.subtitlePlan827!=null){
                      final source=s.items('nodes').where((v)=>v['id']==selected).firstOrNull;
                      final asset=s.items('assets').where((a)=>a['id']==source?['asset']).firstOrNull;
                      final analysis=validMediaAnalysis555(mediaAnalysisLegacy555(asset,'MediaAnalysis'));
                      if(analysis!=null&&(analysis['segments'] as List).isNotEmpty){
                        text=jizuraDraftCaption829(d,placed:s.jizuraPlaced830,project:s.snapshot['project'],
                          revision:s.snapshot['revision'] as int?,clip:selected,tick:s.transport.tick,
                          plan:s.subtitlePlan827!,nodes:s.items('nodes'),displayed:plan);
                      }
                    }
                    if(text==null)return const SizedBox.shrink();
                    return FittedBox(fit:BoxFit.contain,child:SizedBox(width:1280,height:720,
                      child:Stack(children:[Positioned(left:62,right:62,top:d.style.centered?0:null,bottom:d.style.centered?0:70,child:Center(
                        child:DecoratedBox(decoration:BoxDecoration(color:d.style.background,
                          borderRadius:BorderRadius.circular(8)),child:Padding(
                          padding:const EdgeInsets.symmetric(horizontal:14,vertical:8),
                          child:Text(text,key:const ValueKey('jizura-shared-caption829'),
                            textAlign:TextAlign.center,maxLines:5,overflow:TextOverflow.ellipsis,
                            style:TextStyle(color:d.style.foreground,fontSize:42,
                              fontWeight:FontWeight.w600,height:1.2))))))])));
                  }))),
            if(painting)Positioned(left:topLeft.dx,top:topLeft.dy,width:canvas.width*zoom,height:canvas.height*zoom,child:CompositePaintSurface(controls:paintBindings.controls,revision:revision,tick:s.transport.tick,frameDuration:math.max(1,(s.transport.rate/30).round()),enabled:editable,save:paintBindings.saveComposite!,onError:(message){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(message)));})),
            if(inspect)Positioned.fill(child:GestureDetector(behavior:HitTestBehavior.opaque,onScaleStart:(d){gestureZoom=zoom;gesturePan=pan;gesturePivot=d.localFocalPoint;},onScaleUpdate:(d){final next=(gestureZoom*d.scale).clamp(.25,8.0).toDouble();setState((){final p=zoomPreviewPan(gesturePan,gesturePivot,viewport,gestureZoom,next)+d.localFocalPoint-gesturePivot;zoom=next;pan=boundPan(p,viewport);});})),
            if(s.snapshot['scene_rigid_preview882'] is Map)
              Positioned(top:8,left:8,child:Material(
                key:const ValueKey('play-rigid-draft882'),
                color:Theme.of(context).colorScheme.inverseSurface,
                borderRadius:BorderRadius.circular(8),
                child:Row(mainAxisSize:MainAxisSize.min,children:[
                  Padding(padding:const EdgeInsets.only(left:9),
                    child:Text(rigidPreviewVisible882(s.snapshot,s.transport.tick)
                        ?avsMessage822(context,'gui.39e41b353116112b'):avsMessage822(context,'gui.a31f30897981e0a9'),
                      style:TextStyle(color:Theme.of(context).colorScheme.onInverseSurface))),
                  IconButton(
                    key:const ValueKey('play-rigid-draft-clear882'),
                    iconSize:16,
                    tooltip:avsMessage822(context,'gui.7c613d93d776b0da'),
                    color:Theme.of(context).colorScheme.onInverseSurface,
                    visualDensity:VisualDensity.compact,
                    onPressed:s.busy?null:()=>s.command({'op':'clear_scene_rigid_preview882'}),
                    icon:const Icon(Icons.close)),
                ]))),
            Positioned(right:4,bottom:4,child:IgnorePointer(child:Container(color:Colors.black54,padding:const EdgeInsets.symmetric(horizontal:4,vertical:2),child:Text('${(zoom*100).round()}%  X: ${inside?((local.dx/canvas.width)*1920).toStringAsFixed(1):'--'}  Y: ${inside?((local.dy/canvas.height)*1080).toStringAsFixed(1):'--'}',style:const TextStyle(color:Colors.white,fontSize:11))))),
          ]))));
      }))),
    ]);
  }
}
