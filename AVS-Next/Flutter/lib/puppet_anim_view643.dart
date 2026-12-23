import 'avs_language822.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'puppet_document.dart';
import 'puppet_pose606.dart';
import 'puppet_timeline642.dart';
import 'puppet_anim_edit643.dart';
import 'puppet_anim_tracks644.dart';
import 'puppet_anim_curve645.dart';
import 'puppet_anim_batch646.dart';
import 'niji_session607.dart';
import 'puppet_docks.dart' show PuppetTextureCanvas;

/// Draft editor: no model writes until Apply. Frame scrub is local to the animation.
class PuppetAnimView643 extends StatefulWidget {
  const PuppetAnimView643({super.key,required this.doc});final PuppetDocument doc;
  @override State<PuppetAnimView643> createState()=>_PuppetAnimView643State();
}
class _PuppetAnimView643State extends State<PuppetAnimView643>{
  late PuppetDocument draft=widget.doc;String? name,error;int parameter=0,axis=0,frame=0;int? selected;bool replace=false;double zoom644=1;List<({int axis,double value,double tension})> clipboard644=[];
  bool batchMode646=false;Set<PuppetKey646> batch646={};
  final value=TextEditingController(),tension=TextEditingController(text:'0.5');
  Timer? timer645;final clock645=Stopwatch();bool loop645=false,curve645=false;
  void stop645(){timer645?.cancel();timer645=null;clock645.stop();}
  void play645(PuppetAnimation642 a){
    if(timer645!=null){setState(stop645);return;}
    if(frame==a.length-1)frame=0;final start=frame;clock645..reset()..start();
    setState((){selected=null;timer645=Timer.periodic(const Duration(milliseconds:33),(_){if(!mounted){stop645();return;}final next=PuppetAnimClock645.frameAt(start,clock645.elapsedMicroseconds/1e6,a.timestep,a.length,loop:loop645);if(next!=frame||!loop645&&next==a.length-1)setState((){frame=next;if(!loop645&&next==a.length-1)stop645();});});});
  }
  @override void dispose(){stop645();value.dispose();tension.dispose();super.dispose();}
  void action(PuppetDocument Function() fn,{bool keepBatch=false}){stop645();try{final next=fn();setState((){draft=next;error=null;if(!keepBatch)batch646={};});}catch(e){setState(()=>error='$e');}}
  Future<void> create()async{setState(stop645);final n=TextEditingController(text:'Animation'),l=TextEditingController(text:'100');int fps=60;try{final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,update)=>AlertDialog(title:const Text('New Animation'),content:Column(mainAxisSize:MainAxisSize.min,children:[TextField(controller:n,decoration:const InputDecoration(labelText:'Name')),TextField(controller:l,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Frames')),DropdownButton<int>(value:fps,items:[for(final f in [25,30,60,120])DropdownMenuItem(value:f,child:Text('$f FPS'))],onChanged:(v)=>update(()=>fps=v!))]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Create'))])));if(ok!=true||!mounted)return;action((){final next=PuppetAnimEdit643.create(draft,n.text,fps,int.tryParse(l.text)??0);name=n.text.trim();frame=0;selected=null;return next;});}finally{n.dispose();l.dispose();}}
  Future<void> jump644(int length)async{setState(stop645);
    final input=TextEditingController(text:'$frame');
    try{final target=await showDialog<int>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Go to Frame'),content:TextField(controller:input,keyboardType:TextInputType.number,decoration:InputDecoration(labelText:'0 – ${length-1}')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,int.tryParse(input.text)??-1),child:const Text('Go'))]));
      if(!mounted||target==null)return;setState((){if(target<0||target>=length){error='Frame range';}else{frame=target;error=null;}});
    }finally{input.dispose();}
  }
  Future<void> range646(String current,int length,int uuid)async{
    setState(stop645);
    final first=TextEditingController(text:'$frame'),last=TextEditingController(text:'${length-1}');bool all=true;
    try{final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,update)=>AlertDialog(title:const Text('Select Frame Range'),content:Column(mainAxisSize:MainAxisSize.min,children:[TextField(controller:first,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'First frame')),TextField(controller:last,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Last frame')),CheckboxListTile(value:all,onChanged:(v)=>update(()=>all=v!),title:const Text('All lanes'))]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Select'))])));
      if(!mounted||ok!=true)return;
      try{final next=PuppetAnimBatch646.range(draft,current,int.tryParse(first.text)??-1,int.tryParse(last.text)??-1,uuid:all?null:uuid,axis:all?null:axis);setState((){batch646=next;selected=null;error=null;});}catch(e){setState(()=>error='$e');}
    }finally{first.dispose();last.dispose();}
  }
  void move646(String current,Set<PuppetKey646> group,int delta,int target){
    action((){final next=PuppetAnimBatch646.move(draft,current,group,delta);batch646=PuppetAnimBatch646.shifted(group,delta);selected=null;frame=target;return next;},keepBatch:true);
  }
  @override Widget build(BuildContext context){
    final names=PuppetAnimation642.names(draft);final current=name;PuppetAnimation642? animation;String? issue;try{if(current!=null)animation=PuppetAnimation642.read(draft,current);}catch(e){issue='$e';}
    final a=animation;final valid=parameter<draft.parameters.length;final p=valid?draft.parameters[parameter]:null;final uuid=p?['uuid'];final active=a!=null&&current!=null&&uuid is int;final ks=active?PuppetAnimEdit643.keys(draft,current,uuid,axis):<Map<String,dynamic>>[];final lane=active?PuppetAnimEdit643.lanes(draft,current).where((l)=>l['uuid']==uuid&&l['target']==axis).firstOrNull:null;
    PuppetPose606? preview;try{if(a!=null){final pose=PuppetPose606.evaluate(draft,a.sample(NijiSession607(draft).defaults(),frame*a.timestep));if(pose.unsupported==0)preview=pose;else issue='未対応のモデル変形';}}catch(e){issue='$e';}
    void selectKey(int f){stop645();final k=ks.firstWhere((k)=>k['frame']==f);setState((){selected=f;frame=f;value.text='${k['value']}';tension.text='${k['tension']??.5}';});}
    return AlertDialog(title:const Text('Animation Edit'),content:SizedBox(width:760,height:620,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Row(children:[Expanded(child:DropdownButton<String>(isExpanded:true,value:current,hint:const Text('Animation List'),items:[for(final n in names)DropdownMenuItem(value:n,child:Text(n,overflow:TextOverflow.ellipsis))],onChanged:(v)=>setState((){stop645();name=v;frame=0;selected=null;batch646={};error=null;}))),IconButton(onPressed:create,tooltip:'New Animation',icon:const Icon(Icons.add))]),
      Expanded(child:preview==null?Center(child:Text(issue??avsMessage822(context,'gui.7ab7c92ee8ea1d53'))):PuppetTextureCanvas(doc:preview.document,framing:draft,selected:-1)),
      if(a!=null)Flexible(flex:2,child:SingleChildScrollView(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Row(children:[Expanded(child:Text('Frame $frame / ${a.length-1}   ${(frame*a.timestep).toStringAsFixed(3)} s   ${(1/a.timestep).toStringAsFixed(2)} FPS')),TextButton(onPressed:()=>jump644(a.length),child:const Text('Go to Frame'))]),Row(children:[IconButton(tooltip:timer645==null?'Play':'Pause',onPressed:()=>play645(a),icon:Icon(timer645==null?Icons.play_arrow:Icons.pause)),IconButton(tooltip:'Stop',onPressed:()=>setState((){stop645();frame=0;selected=null;}),icon:const Icon(Icons.stop)),FilterChip(label:const Text('Loop'),selected:loop645,onSelected:(v)=>setState(()=>loop645=v))]),Slider(min:0,max:(a.length-1).clamp(1,1000000).toDouble(),value:frame.toDouble(),onChanged:a.length==1?null:(v)=>setState((){stop645();frame=v.round();})),
        if(valid)Row(children:[Expanded(child:DropdownButton<int>(isExpanded:true,value:parameter,items:[for(var i=0;i<draft.parameters.length;i++)DropdownMenuItem(value:i,child:Text('${draft.parameters[i]['name']??i}',overflow:TextOverflow.ellipsis))],onChanged:(v)=>setState((){parameter=v!;axis=0;selected=null;value.clear();}))),DropdownButton<int>(value:axis,items:[const DropdownMenuItem(value:0,child:Text('X')),if(p?['is_vec2']==true)const DropdownMenuItem(value:1,child:Text('Y'))],onChanged:(v)=>setState((){axis=v!;selected=null;value.clear();}))]),
        if(active)...[
          Row(children:[const Text('Timeline'),const Spacer(),const Text('Zoom'),DropdownButton<double>(value:zoom644,items:[for(final z in [1.0,2.0,4.0,8.0])DropdownMenuItem(value:z,child:Text('${z.toInt()}×'))],onChanged:(v)=>setState(()=>zoom644=v!))]),
          Wrap(spacing:6,runSpacing:4,crossAxisAlignment:WrapCrossAlignment.center,children:[
            FilterChip(label:const Text('Multi-select'),selected:batchMode646,onSelected:(v)=>setState((){stop645();batchMode646=v;batch646={};selected=null;})),
            if(batchMode646)...[
              Text('${batch646.length} keys selected'),
              OutlinedButton(onPressed:()=>range646(current,a.length,uuid),child:const Text('Range')),
              OutlinedButton(onPressed:()=>setState((){stop645();batch646=PuppetAnimBatch646.range(draft,current,0,a.length-1);selected=null;}),child:const Text('All')),
              OutlinedButton(onPressed:batch646.isEmpty?null:()=>setState(()=>batch646={}),child:const Text('Clear')),
              OutlinedButton(onPressed:batch646.isEmpty?null:()=>move646(current,batch646,frame-batch646.map((k)=>k.$3).reduce((x,y)=>x<y?x:y),frame),child:const Text('Move first to Frame')),
              OutlinedButton(onPressed:batch646.isEmpty?null:()=>action(()=>PuppetAnimBatch646.remove(draft,current,batch646)),child:const Text('Delete Selected')),
            ],
          ]),
          if(batchMode646) Text(avsMessage822(context,'gui.2412f55d93e0bfd5'),style:TextStyle(fontSize:11)),
          PuppetAnimTracks644(key:ValueKey(current),lanes:PuppetAnimEdit643.lanes(draft,current),parameters:draft.parameters,length:a.length,frame:frame,parameter:parameter,axis:axis,selected:selected,zoom:zoom644,batch:batch646,batchMode:batchMode646,
            onSelect:(pi,ax,f,isKey){final id=draft.parameters[pi]['uuid'] as int;if(batchMode646){setState((){stop645();parameter=pi;axis=ax;frame=f;selected=null;error=null;if(isKey){final key=(id,ax,f);batch646=Set<PuppetKey646>.of(batch646);if(!batch646.add(key))batch646.remove(key);}});return;}final k=isKey?PuppetAnimEdit643.keys(draft,current,id,ax).firstWhere((k)=>k['frame']==f):null;setState((){stop645();parameter=pi;axis=ax;frame=f;selected=k==null?null:f;value.text=k==null?'':'${k['value']}';tension.text='${k?['tension']??.5}';error=null;});},
            onMove:(pi,ax,from,to){final id=draft.parameters[pi]['uuid'] as int;if(batchMode646){final key=(id,ax,from);move646(current,batch646.contains(key)?batch646:{key},to-from,to);return;}action((){final next=PuppetAnimEdit643.move(draft,current,id,ax,from,to);final k=PuppetAnimEdit643.keys(next,current,id,ax).firstWhere((k)=>k['frame']==to);parameter=pi;axis=ax;selected=to;frame=to;value.text='${k['value']}';tension.text='${k['tension']??.5}';return next;});}),
          if(lane!=null)...[
            Row(children:[FilterChip(label:const Text('Curve'),selected:curve645,onSelected:(v)=>setState(()=>curve645=v)),const SizedBox(width:8),Text('${lane['interpolation']}  /  Value')]),
            if(curve645) ...[
              if(ks.length>2000) Text(avsMessage822(context,'gui.80a6e070efb32922'))
              else PuppetAnimCurve645(key:ValueKey((current,uuid,axis)),keys:ks,length:a.length,range:PuppetAxis606.read(p!,axis),frame:frame,selected:selected,sample:(f)=>a.laneValue645(parameter,axis,f),onSelect:selectKey,onCommit:(f,v)=>action((){final next=PuppetAnimEdit643.setKey(draft,current,uuid,axis,f,v,replace:true);selected=f;frame=f;value.text=v.toString();return next;})),
               Text(avsMessage822(context,'gui.53296b5865f39f13'),style:TextStyle(fontSize:11)),
            ],
          ],
          Wrap(spacing:6,children:[OutlinedButton(onPressed:(){try{final copied=PuppetAnimEdit643.copyFrame644(draft,current,uuid,frame);setState((){clipboard644=copied;error=null;});}catch(e){setState(()=>error='$e');}},child:const Text('Copy X / Y at Frame')),OutlinedButton(onPressed:clipboard644.isEmpty?null:()=>action((){final next=PuppetAnimEdit643.pasteFrame644(draft,current,uuid,frame,clipboard644,replace:replace);selected=null;return next;}),child:Text('Paste (${clipboard644.length})'))]),
          Row(children:[Expanded(child:TextField(controller:value,keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true),decoration:const InputDecoration(labelText:'Value'))),const SizedBox(width:8),Expanded(child:TextField(controller:tension,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Tension (0–1)'))),IconButton(tooltip:'Sample current value',onPressed:(){try{final r=PuppetAxis606.read(p!,axis),v=a.sample(NijiSession607(draft).defaults(),frame*a.timestep)[parameter]!;value.text=r.value(axis==0?v.$1:v.$2).toString();}catch(e){setState(()=>error='$e');}},icon:const Icon(Icons.colorize))]),
          CheckboxListTile(dense:true,contentPadding:EdgeInsets.zero,value:replace,onChanged:(v)=>setState(()=>replace=v!),title: Text(avsMessage822(context,'gui.98d89a7609005cb8'))),
          Wrap(spacing:6,runSpacing:4,children:[OutlinedButton(onPressed:ks.any((k)=>k['frame']==frame)?()=>selectKey(frame):null,child:const Text('Select Key at Frame')),OutlinedButton(onPressed:()=>action(()=>PuppetAnimEdit643.setKey(draft,current,uuid,axis,frame,double.tryParse(value.text)??double.nan,tension:double.tryParse(tension.text)??double.nan,replace:replace)),child:const Text('Add / Set Key')),OutlinedButton(onPressed:selected==null?null:()=>action((){final next=PuppetAnimEdit643.move(draft,current,uuid,axis,selected!,frame);selected=frame;return next;}),child:const Text('Move to Frame')),OutlinedButton(onPressed:selected==null?null:()=>action((){final next=PuppetAnimEdit643.remove(draft,current,uuid,axis,selected!);selected=null;return next;}),child:const Text('Delete Key')),if(lane!=null)DropdownButton<String>(value:lane['interpolation'] as String,items:[for(final m in PuppetAnimEdit643.modes)DropdownMenuItem(value:m,child:Text(m))],onChanged:(v)=>action(()=>PuppetAnimEdit643.interpolation(draft,current,uuid,axis,v!)))]),
        ]else  Text(avsMessage822(context,'gui.8b98537399daaa58')),
      ]))),
      if(error!=null)Text(error!,maxLines:2,overflow:TextOverflow.ellipsis,style:TextStyle(color:Theme.of(context).colorScheme.error)), Text(avsMessage822(context,'gui.7b1ab94ec58317a8'),style:TextStyle(fontSize:10)),
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Cancel')),FilledButton(onPressed:identical(draft,widget.doc)?null:()=>Navigator.pop(context,draft),child:const Text('Apply'))]);
  }
}
