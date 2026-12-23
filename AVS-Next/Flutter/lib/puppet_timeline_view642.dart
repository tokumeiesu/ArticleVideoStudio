import 'avs_language822.dart';
import 'package:flutter/material.dart';
import 'core.dart';
import 'puppet_document.dart';
import 'puppet_pose606.dart';
import 'puppet_timeline642.dart';
import 'puppet_animation_choice648.dart';
import 'puppet_docks.dart' show PuppetTextureCanvas;

class PuppetTimelineView642 extends StatefulWidget {
  const PuppetTimelineView642({super.key,required this.doc,required this.clip,required this.tick,required this.rate,required this.nodes,this.onAnimationChanged});
  final PuppetDocument doc;final Json clip;final int tick,rate;final List<Json> nodes;final ValueChanged<String?>? onAnimationChanged;
  @override State<PuppetTimelineView642> createState()=>_PuppetTimelineView642State();
}
class _PuppetTimelineView642State extends State<PuppetTimelineView642>{
  String? issue;double? seconds;PuppetTimeline642? runtime;PuppetPose606? pose;
  bool busy650=false,pending650=false;int generation650=0;
  void setup(){generation650++;runtime=null;pose=null;issue=null;try{runtime=PuppetTimeline642(widget.doc,PuppetAnimationChoice648.animation(widget.doc,PuppetAnimationChoice648.choice(widget.clip)));}catch(e){issue='$e';}}
  void sample(){
    generation650++;pending650=true;
    if(!busy650)drain650();
  }
  Future<void> drain650()async{
    busy650=true;
    try{
      while(mounted&&pending650){
        pending650=false;final generation=generation650,session=runtime;
        bool stale()=>!mounted||generation!=generation650;
        try{
          seconds=PuppetTimeline642.sourceSeconds(widget.clip,widget.tick,widget.rate,nodes:widget.nodes);
          if(session==null)continue;
          issue=null;
          if(seconds==null){pose=null;continue;}
          final result=await session.evaluateAsync650(seconds!,cancelled:stale);
          if(!stale()){pose=result;}
        }catch(e){if(!stale()){pose=null;issue='$e';}}
        finally{if(!stale())setState((){});}
      }
    }finally{busy650=false;if(mounted)setState((){});}
  }
  @override void initState(){super.initState();setup();sample();}
  @override void didUpdateWidget(covariant PuppetTimelineView642 old){
    super.didUpdateWidget(old);
    if(!identical(old.doc,widget.doc)||old.clip['id']!=widget.clip['id']||PuppetAnimationChoice648.choice(old.clip)!=PuppetAnimationChoice648.choice(widget.clip)){setup();sample();return;}
    // Parent rebuilds alone must not cancel an in-progress seek.
    try{
      final before=PuppetTimeline642.sourceSeconds(old.clip,old.tick,old.rate,nodes:old.nodes);
      final after=PuppetTimeline642.sourceSeconds(widget.clip,widget.tick,widget.rate,nodes:widget.nodes);
      if(before==after)return;
    }catch(_){/* Let sample report invalid source time. */}
    sample();
  }
  @override void dispose(){generation650++;pending650=false;super.dispose();}
  @override Widget build(BuildContext context)=>Column(children:[
    Row(children:[const Text('Timeline / '),Expanded(child:PuppetAnimationPicker648(doc:widget.doc,choice:PuppetAnimationChoice648.choice(widget.clip),onChanged:widget.onAnimationChanged)),IconButton(tooltip:avsMessage822(context,'gui.eafe31302e10454a'),onPressed:()=>setState((){setup();sample();}),icon:const Icon(Icons.refresh,size:18))]),
    Text(seconds==null?avsMessage822(context,'gui.56cbc1c5442f420f'):avsFormat822(context,'format.a09f0de0943a76c2',{'v1': (seconds!.toStringAsFixed(3)).toString()}),style:const TextStyle(fontSize:11)),
    if(busy650)...[const LinearProgressIndicator(minHeight:2), Text(avsMessage822(context,'gui.e293260ad50269be'),style:TextStyle(fontSize:10))],
    if(issue!=null)Text(issue!,maxLines:3,overflow:TextOverflow.ellipsis),
    Expanded(child:pose==null?Center(child:Text(issue!=null?avsMessage822(context,'gui.194b1488a76685e6'):avsMessage822(context,'gui.0b742bae901247ee'))):PuppetTextureCanvas(doc:pose!.document,framing:widget.doc,selected:-1)),
     Text(avsMessage822(context,'gui.148c94c59cbfdabd'),style:TextStyle(fontSize:10)),
  ]);
}
