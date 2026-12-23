import 'avs_language822.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// NijiGenerate-style side rail; scrolls rather than hiding tools on touch screens.
class NijiViewportRail670 extends StatelessWidget {
  const NijiViewportRail670({super.key,required this.children});
  final List<Widget> children;
  @override Widget build(BuildContext context)=>SizedBox(width:38,child:ColoredBox(
    color:Theme.of(context).colorScheme.surfaceContainerHighest,
    child:SingleChildScrollView(child:Column(children:children))));
}

/// The viewport's existing InteractiveViewer owns the matrix. Controls do not
/// write to the puppet or project, and are disabled for independent viewports.
class NijiViewportControls670 extends StatelessWidget {
  const NijiViewportControls670({super.key,required this.controller,required this.enabled,required this.children});
  final TransformationController controller;
  final bool enabled;
  final List<Widget> children;
  static const minZoom=.2,maxZoom=8.0;
  static void setZoom(TransformationController controller,double scale){
    final m=Matrix4.copy(controller.value);
    final current=m.getMaxScaleOnAxis();
    if(!current.isFinite||current<=0||!scale.isFinite)return;
    final factor=scale.clamp(minZoom,maxZoom).toDouble()/current;
    // Scale the basis, preserve the existing screen-space translation.
    for(var col=0;col<3;col++){
      for(var row=0;row<3;row++)m.setEntry(row,col,m.entry(row,col)*factor);
    }
    controller.value=m;
  }
  /// Adapt upstream incFocusCamera's world-scale target to the existing
  /// fitted Flutter scene. No model transforms or authored positions change.
  static Matrix4? focusMatrix674(Size size,List<double> scene,List<double> target){
    if(size.isEmpty||scene.length<2||target.length<2||scene.length.isOdd||target.length.isOdd||[...scene,...target].any((v)=>!v.isFinite))return null;
    Rect bounds(List<double> xy){double x0=xy[0],x1=x0,y0=xy[1],y1=y0;for(var i=0;i<xy.length;i+=2){x0=math.min(x0,xy[i]);x1=math.max(x1,xy[i]);y0=math.min(y0,xy[i+1]);y1=math.max(y1,xy[i+1]);}return Rect.fromLTRB(x0,y0,x1,y1);}
    final frame=bounds(scene),part=bounds(target);
    final base=math.min(math.max(1.0,size.width-20)/math.max(1e-9,frame.width),math.max(1.0,size.height-20)/math.max(1e-9,frame.height));
    final desired=(.9*math.min(size.width,size.height)/math.max(1e-9,math.max(part.width,part.height))).clamp(.1,2.5).toDouble();
    final z=(desired/base).clamp(minZoom,maxZoom).toDouble();
    final center=Offset(size.width/2,size.height/2),p=center+(part.center-frame.center)*base;
    final matrix=Matrix4.diagonal3Values(z,z,z);matrix.setEntry(0,3,center.dx-p.dx*z);matrix.setEntry(1,3,center.dy-p.dy*z);
    return matrix.storage.every((v)=>v.isFinite)?matrix:null;
  }
  static void resetPosition(TransformationController controller){
    final m=Matrix4.copy(controller.value);
    m.setEntry(0,3,0);m.setEntry(1,3,0);
    controller.value=m;
  }
  @override Widget build(BuildContext context)=>ValueListenableBuilder<Matrix4>(
    valueListenable:controller,builder:(context,matrix,_){
      final zoom=matrix.getMaxScaleOnAxis().clamp(minZoom,maxZoom).toDouble();
      final x=matrix.entry(0,3),y=matrix.entry(1,3);
      return SizedBox(height:38,child:SingleChildScrollView(scrollDirection:Axis.horizontal,
        child:Row(children:[
          SizedBox(width:124,child:Slider(key:const ValueKey('niji-zoom'),min:minZoom,max:maxZoom,value:zoom,onChanged:enabled?(v)=>setZoom(controller,v):null)),
          Text('${(zoom*100).round()}%',style:const TextStyle(fontSize:11)),
          IconButton(tooltip:avsMessage822(context,'gui.ab95cb4943e1dcd6'),iconSize:16,onPressed:enabled?()=>setZoom(controller,1):null,icon:const Icon(Icons.refresh)),
          const VerticalDivider(width:8),
          Text('x = ${x.toStringAsFixed(2)}  y = ${y.toStringAsFixed(2)}',style:const TextStyle(fontSize:11)),
          IconButton(tooltip:avsMessage822(context,'gui.4c3d6edfa223da6e'),iconSize:16,onPressed:enabled?()=>resetPosition(controller):null,icon:const Icon(Icons.refresh)),
          const VerticalDivider(width:8),...children,
        ])));
    });
}

/// Model export shortcut follows nijigenerate's Ctrl-S / Ctrl-Shift-S.
/// Only the viewport that has been clicked owns the shortcut; text editors
/// and other AVS docks continue to use their existing save shortcuts.
class NijiViewportShortcut726 extends StatelessWidget {
  const NijiViewportShortcut726({super.key,required this.child,required this.onExport});
  final Widget child;
  final VoidCallback? onExport;
  @override Widget build(BuildContext context)=>Focus(
    skipTraversal:true,
    onKeyEvent:(_,event){
      final k=HardwareKeyboard.instance;
      if(event.logicalKey!=LogicalKeyboardKey.keyS||!k.isControlPressed||k.isAltPressed||k.isMetaPressed)return KeyEventResult.ignored;
      if(event is KeyDownEvent)onExport?.call();
      return KeyEventResult.handled;
    },
    child:Builder(builder:(ctx)=>Listener(behavior:HitTestBehavior.translucent,onPointerDown:(_)=>Focus.of(ctx).requestFocus(),child:child)),
  );
}
