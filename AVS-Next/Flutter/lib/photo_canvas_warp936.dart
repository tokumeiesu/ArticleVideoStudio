import 'avs_language822.dart';
import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'photo_advanced935.dart';

/// A transient editing session; only Apply may write the project.
class PhotoWarp936 extends ChangeNotifier{
 PhotoWarp936(this.op,this.layer,this.path,this.revision,this.epoch,this.source,{required this.valid,required this.preview,required this.save,required this.close});
 final String op,layer,path;final int revision,epoch;
 final PhotoSource935 source;
 final bool Function() valid;
 final void Function(PhotoWarp936,Uint8List) preview;
 final Future<void> Function(Uint8List) save;
 final void Function(PhotoWarp936) close;
 bool get puppet=>op=='puppet';
 static List<Offset> grid()=>[for(int y=0;y<4;y++)for(int x=0;x<4;x++)Offset(x/3,y/3)];
 final pins=<Offset>[],dest=<Offset>[],controls=grid();
 List<Offset> get points=>puppet?dest:controls;
 String message=''; int? selected; bool committing=false,working=false,visibleGuides=true;
 bool get changed=>puppet?pins.length>=2&&[for(int i=0;i<pins.length;i++)pins[i]!=dest[i]].contains(true):[for(int i=0;i<16;i++)controls[i]!=grid()[i]].contains(true);
 bool live=true;
 Timer? _debounce; int _seq=0; bool _running=false,_pending=false;
 Uint8List? ready; int _readySeq=-1;
 bool matches(String? id,String? src,int rev,int epoch)=>live&&layer==id&&path==src&&revision==rev&&this.epoch==epoch;
 void end(){live=false;_debounce?.cancel();close(this);}
 void toggleGuides(){visibleGuides=!visibleGuides;notifyListeners();}
 void reset(){
   pins.clear();dest.clear();controls.setAll(0,grid());selected=null;
   _moved();
 }
 void add(Offset p){if(!puppet||pins.length>=12)return;pins.add(p);dest.add(p);selected=dest.length-1;_moved();}
 void select(int? i){selected=i;notifyListeners();}
 void remove(){
   final i=selected;
   if(!puppet||i==null)return;
   pins.removeAt(i);dest.removeAt(i);selected=null;_moved();
 }
 void move(int i,Offset p){if(!live||committing||i<0||i>=points.length||points[i]==p)return;points[i]=p;_moved();}
 void _moved(){
   _seq++;ready=null;message='';notifyListeners();_debounce?.cancel();_debounce=Timer(const Duration(milliseconds:70),()=>unawaited(_render()));
 }
 Map<String,Object?> request(){
   List<double> xy(Offset o)=>[o.dx,o.dy];
   return {'op':op,if(puppet)'pins':[for(int i=0;i<pins.length;i++){'src':xy(pins[i]),'dst':xy(dest[i])}]else 'points':controls.map(xy).toList()};
 }
 Future<void> _render()async{
   if(!live||!valid()||committing)return;
   if(_running){_pending=true;return;}
   if(!changed){ready=null;preview(this,Uint8List(0));return;}
   _running=true;working=true;final token=_seq;final args=request();notifyListeners();
   try{
     final result=await processPhoto935(source,args,png:true);
     if(live&&valid()&&token==_seq){
       ready=result.changed?result.data:null;
       _readySeq=token;
       preview(this,ready??Uint8List(0));
     }
   }catch(e){if(live&&token==_seq)message=e.toString();}
   finally{_running=false;working=false;if(live){notifyListeners();if(_pending){_pending=false;unawaited(_render());}}}
 }
 Future<void> apply()async{
   if(!live||!valid()||committing||!changed)return;
   committing=true;message='';_debounce?.cancel();notifyListeners();
   try{
     Uint8List? result=_readySeq==_seq?ready:null;
     if(result==null){final frame=await processPhoto935(source,request(),png:true);if(frame.changed)result=frame.data;}
     if(!live||!valid())return;
     if(result==null){message='変更される画素はありません。';return;}
     await save(result);
     if(live)end();
   }catch(e){if(live)message=e.toString();}
   finally{if(live){committing=false;notifyListeners();}}
 }
}
class PhotoWarpBar936 extends StatelessWidget{
 const PhotoWarpBar936(this.warp,{super.key});
 final PhotoWarp936 warp;
 @override Widget build(BuildContext context)=>ListenableBuilder(listenable:warp,builder:(context,_)=>Material(
   color:Theme.of(context).colorScheme.surfaceContainerHigh,
   child:Wrap(spacing:8,crossAxisAlignment:WrapCrossAlignment.center,children:[
    Text(warp.puppet?avsMessage822(context,'gui.d4281b8815044a61'):avsMessage822(context,'gui.20c8a209c763ac55')),
    Text(warp.puppet?avsMessage822(context,'gui.3141befa8138b1e7'):avsMessage822(context,'gui.c7c33124242ecfa6')),
    IconButton(tooltip:avsMessage822(context,'gui.acda6af924d98c53'),isSelected:warp.visibleGuides,onPressed:warp.toggleGuides,icon:const Icon(Icons.grid_on)),
    if(warp.puppet)IconButton(tooltip:avsMessage822(context,'gui.b6791785d75b75d8'),onPressed:warp.selected==null||warp.committing?null:warp.remove,icon:const Icon(Icons.delete_outline)),
    TextButton(onPressed:warp.committing?null:warp.reset,child: Text(avsMessage822(context,'gui.c6fcc13426833034'))),
    TextButton(onPressed:warp.committing?null:warp.end,child: Text(avsMessage822(context,'gui.deb260969b477951'))),
    FilledButton.tonal(onPressed:warp.committing||!warp.changed?null:()=>unawaited(warp.apply()),child: Text(avsMessage822(context,'gui.404a8ea3201062f0'))),
    if(warp.working||warp.committing)const SizedBox(width:14,height:14,child:CircularProgressIndicator(strokeWidth:2)),
    if(warp.message.isNotEmpty)Text(warp.message),
 ])));
}
class PhotoWarpOverlay936 extends StatefulWidget{
 const PhotoWarpOverlay936(this.warp,this.normal,this.display,{super.key});
 final PhotoWarp936 warp;
 final Offset Function(Offset) normal,display;
 @override State<PhotoWarpOverlay936> createState()=>_PhotoWarpOverlay936State();
}
class _PhotoWarpOverlay936State extends State<PhotoWarpOverlay936>{
 final focus=FocusNode();int? drag;
 @override void dispose(){focus.dispose();super.dispose();}
 Offset clamp(Offset p)=>Offset(p.dx.clamp(0,1),p.dy.clamp(0,1));
 int? nearest(Offset p){
   int? best;double d=16;
   for(var i=0;i<widget.warp.points.length;i++){final x=(p-widget.display(widget.warp.points[i])).distance;if(x<=d){d=x;best=i;}}
   return best;
 }
 @override Widget build(BuildContext context)=>ListenableBuilder(listenable:widget.warp,builder:(context,_){
  final w=widget.warp;
  return Focus(focusNode:focus,autofocus:true,onKeyEvent:(_,e){
   if(e is! KeyDownEvent)return KeyEventResult.ignored;
   if(e.logicalKey==LogicalKeyboardKey.escape&&!w.committing){w.end();return KeyEventResult.handled;}
   if(e.logicalKey==LogicalKeyboardKey.enter){unawaited(w.apply());return KeyEventResult.handled;}
   if(e.logicalKey==LogicalKeyboardKey.delete&&w.puppet){w.remove();return KeyEventResult.handled;}
   return KeyEventResult.ignored;
  },child:GestureDetector(
   behavior:HitTestBehavior.opaque,dragStartBehavior:DragStartBehavior.down,
   onTapUp:w.committing?null:(e){focus.requestFocus();final i=nearest(e.localPosition);final q=widget.normal(e.localPosition);if(i!=null)w.select(i);else if(q.dx>=0&&q.dx<=1&&q.dy>=0&&q.dy<=1)w.add(q);},
   onPanStart:w.committing?null:(e){focus.requestFocus();drag=nearest(e.localPosition);w.select(drag);},
   onPanUpdate:w.committing?null:(e){if(drag case final i?)w.move(i,clamp(widget.normal(e.localPosition)));},
   onPanEnd:(_)=>drag=null,onPanCancel:()=>drag=null,
   child:CustomPaint(painter:_Guide936(w.puppet,List.of(w.points.map(widget.display)),w.selected,w.visibleGuides),size:Size.infinite),
  ));
 });
}
class _Guide936 extends CustomPainter{
 _Guide936(this.puppet,this.points,this.selected,this.show);
 final bool puppet,show;final List<Offset> points;final int? selected;
 @override void paint(Canvas c,Size s){
  if(!show)return;
  final p=Paint()..color=Colors.lightBlueAccent..strokeWidth=1.4,b=Paint()..color=Colors.black87;
  if(!puppet){for(var i=0;i<points.length;i++){if(i%4!=3)c.drawLine(points[i],points[i+1],p);if(i<12)c.drawLine(points[i],points[i+4],p);}}
  for(int i=0;i<points.length;i++){final q=points[i];c.drawCircle(q,6,b);c.drawCircle(q,4,i==selected? (Paint()..color=Colors.amber):p);}
 }
 @override bool shouldRepaint(_Guide936 old)=>true;
}
