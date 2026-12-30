import 'avs_language822.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'puppet_document.dart';
import 'puppet_animation_choice648.dart';
import 'core.dart';
import 'dock_services.dart';
import 'timeline_keys.dart';
import 'timeline_folder_rows.dart';
import 'layer_blend.dart';
import 'platform/native_library.dart' as platform;
import 'video_interpolation468.dart';

Widget buildPropertiesDock(String placement)=>const PropertiesDock();
Widget buildPoseDock(String placement)=>const PoseDock();
List<Json> selectedPlacements(DockServices s){
  final ids=((s.snapshot['selection'] as List?)??[]).toSet();
  return s.items('nodes').where((n)=>ids.contains(n['id'])).toList();
}
Json? placementAsset(DockServices s,Json n){for(final a in s.items('assets')){if(a['id']==n['asset'])return a;}return null;}
Json localPose(DockServices s,Json n)=>((s.snapshot['selection_properties'] as Map?)?[n['id']] as Json?)??(n['transform'] as Json);
String seconds(int ticks,int rate)=>(ticks/rate).toStringAsFixed(3);

/// The legacy inspector is deliberately read-only; it never owns edit state.
class PropertiesDock extends StatelessWidget {
  const PropertiesDock({super.key});
  @override Widget build(BuildContext context){
    final s=DockServices.of(context),selected=selectedPlacements(s),rate=(s.project['tick_rate'] as int?)??1000;
    return ListView(padding:const EdgeInsets.all(8),children:[
      Text(avsFormat822(context,'format.e217ef88b7a0220a',{'v1': (seconds(s.snapshot['tick'] as int, rate)).toString()})),
      Text(avsFormat822(context,'format.9a97617deef35e91',{'v1': (selected.length).toString()})),
      if(selected.isEmpty) Text(avsMessage822(context,'gui.1fe098845029572b')),
      for(final n in selected.take(32))Card(child:Padding(padding:const EdgeInsets.all(10),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(n['name'] as String,style:Theme.of(context).textTheme.titleSmall),
        Text('${placementAsset(s,n)?['kind']??avsMessage822(context,'gui.541308c0ed0efca8')}  /  ${s.items('lanes').where((l)=>l['id']==n['lane']).map((l)=>l['name']).join()}'),
        Text(avsFormat822(context,'format.534f81457c7a930e',{'v1': (seconds(n['start'] as int, rate)).toString(), 'v2': (seconds(n['duration'] as int, rate)).toString()})),
        if(placementAsset(s,n)?['legacy'] is Map&&placementAsset(s,n)!['legacy']['Label'] is String)Text(placementAsset(s,n)!['legacy']['Label'] as String),
        Text(avsFormat822(context,'format.4fa8c0c79b8106f9',{'v1': (localPose(s, n)['x']).toString(), 'v2': (localPose(s, n)['y']).toString(), 'v3': (localPose(s, n)['rotation']).toString()})),
        Text(avsFormat822(context,'format.bc82e2b0f3f6ed18',{'v1': (((localPose(s, n)['opacity'] as num) * 100).toStringAsFixed(1)).toString()})),
      ]))),
      if(selected.length==1&&placementAsset(s,selected.single)?['kind']=='puppet')ListTile(
        title: Text(avsMessage822(context,'gui.487fd35f7d711555')),subtitle:Text(avsText822(context,PuppetAnimationChoice648.label(PuppetAnimationChoice648.choice(selected.single)))),
        trailing:const Icon(Icons.edit),enabled:s.writable&&!s.playing&&s.transfers.editable(selected.single['id'] as String),
        onTap:!s.writable||s.playing||!s.transfers.editable(selected.single['id'] as String)?null:()async{
          final n=selected.single,id=n['id'] as String,rev=s.snapshot['revision'],path=placementAsset(s,n)!['path'] as String;
          try{final file=File(path);if(await file.length()>PuppetDocument.maxBytes)throw const FormatException('INPサイズ上限');final doc=PuppetDocument.parse(await file.readAsBytes());if(!context.mounted)return;
            final result=await showDialog<(String?,)>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.069b7e619fd89b18')),content:SizedBox(width:320,child:PuppetAnimationPicker648(doc:doc,choice:PuppetAnimationChoice648.choice(n),onChanged:(v)=>Navigator.pop(ctx,(v,)))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e')))]));
            if(result==null||!context.mounted)return;final current=DockServices.of(context);if(current.writable&&!current.playing&&current.snapshot['revision']==rev&&selectedPlacements(current).length==1&&selectedPlacements(current).single['id']==id)current.command({'op':'set_puppet_animation648','id':id,'animation':result.$1,'expected_revision':rev});
          }catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}
        }),
      if(selected.length==1&&placementAsset(s,selected.single)?['kind']=='video')...[
         Text(avsMessage822(context,'gui.4c6695cc2db3a684')),
         Text(avsMessage822(context,'gui.8bc8024eb705d69f')),
        if(platform.mediaFfmpegCandidates().isNotEmpty)Wrap(spacing:6,children:[for(final fps in interpolationFps468)TextButton(onPressed:s.writable&&s.poolActions?.importActive!=true&&s.poolActions?.interpolateVideo468!=null?()async{final asset=placementAsset(s,selected.single)!;final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(avsFormat822(context,'format.5f0c1334304afe46',{'v1': (fps).toString()})),content: Text(avsMessage822(context,'gui.9b5f0ac302c4bde9')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.d421152ad55c6882')))]));if(ok==true&&context.mounted){final current=DockServices.of(context);if(current.snapshot['revision']==s.snapshot['revision']&&current.writable)current.poolActions?.interpolateVideo468?.call(asset,fps);}}:null,child:Text('$fps fps'))])else  Text(avsMessage822(context,'gui.79f7868be476c3b2')),
      ],
      if(selected.length>32) Text(avsMessage822(context,'gui.e6dcfadb283585c5')),
      if(selected.isNotEmpty&&s.openDock!=null)TextButton.icon(onPressed:()=>s.openDock!('素材・姿勢編集'),icon:const Icon(Icons.transform),label: Text(avsMessage822(context,'gui.1461939bc6eadcad'))),
      if(s.openDock!=null)TextButton.icon(onPressed:()=>s.openDock!('階層・フォルダー'),icon:const Icon(Icons.account_tree_outlined),label: Text(avsMessage822(context,'gui.febe6992d120941a'))),
    ]);
  }
}

/// Static placement transform and explicit channel-key editing share the
/// same native command history. Numeric input never edits the snapshot.
class PoseDock extends StatelessWidget {
  const PoseDock({super.key});
  @override Widget build(BuildContext context){
    final s=DockServices.of(context),selected=selectedPlacements(s);
    if(selected.length!=1)return  Center(child:Text(avsMessage822(context,'gui.7ec012ed19699d98')));
    final n=selected.single,id=n['id'] as String,folder=n['asset']==null,a=placementAsset(s,n),meta=a?['legacy'];
    final supported=folder||a?['kind']=='puppet'||a?['kind']=='image'||a?['kind']=='video'&&meta is Map&&meta['avi_profile']==true||a?['kind']=='vector'&&meta is Map&&meta['vector_profile']==true||a?['kind']=='model3d'&&meta is Map&&meta['mesh_profile']==true;
    final rev=s.snapshot['revision'] as int,at=s.snapshot['tick'] as int;
    final enabled=supported&&s.writable&&!s.playing&&s.transfers.editable(id);
    final base=n['transform'] as Json,pose=localPose(s,n);
    final channelTicks=timelineChannelKeys(s.items('nodes'),n);
    final canKey=enabled&&!folder&&at>=timelineEffectiveStart(s.items('nodes'),n)&&at<(n['start'] as int)+(n['duration'] as int)-timelineClippedTail(s.items('nodes'),n);
    return ListView(padding:const EdgeInsets.all(8),children:[Text(n['name'] as String,style:Theme.of(context).textTheme.titleMedium),
      if(!supported) Text(avsMessage822(context,'gui.d7ee571de0f8da37')),
      if(supported)for(final f in (folder?const [('x','位置 X',-4.0,4.0),('y','位置 Y',-4.0,4.0),('scale','拡大',.1,10.0),('rotation','回転',-360.0,360.0),('opacity','不透明度',0.0,1.0)]:transformChannels))
        Builder(builder:(context){
          final key=f.$1,animated=(channelTicks[key]??const <int>[]).isNotEmpty||((n['transform_keys'] as List?)??[]).any((k)=>k['channels']==null||(k['channels'] as List).contains(key));
          final value=((pose[key]??pose['scale']) as num).toDouble();
          final hasKey=channelTicks[key]?.contains(at)==true;
          void write(double v){if(animated){if(canKey)s.command({'op':'set_transform_channel','id':id,'tick':at,'channel':key,'value':v,'expected_revision':rev,'expected_tick':at,'expected_selected':id});}else{s.command({'op':'set_transform','id':id,'transform':{...base,key:v},'expected_revision':rev,'expected_tick':at,'expected_selected':id});}}
          return Row(children:[Expanded(child:_PoseNumber(key:ValueKey((id,rev,at,key)),label:f.$2,value:value,min:f.$3,max:f.$4,enabled:enabled&&(!animated||canKey),onSubmit:write)),if(!folder)IconButton(tooltip:hasKey?avsMessage822(context,'gui.b3fbdc9752973735'):avsMessage822(context,'gui.c75aa8124ab5c572'),onPressed:!canKey?null:()=>s.command({'op':hasKey?'delete_transform_channel':'set_transform_channel','id':id,'tick':at,'channel':key,if(!hasKey)'value':value,'expected_revision':rev,'expected_tick':at,'expected_selected':id}),icon:Icon(hasKey?Icons.diamond:Icons.diamond_outlined,size:18))]);
        }),
      if(supported&&!folder)ListTile(dense:true,title: Text(avsMessage822(context,'gui.36d70119b58da6e5')),subtitle:Text(avsText822(context,layerBlendLabels[layerBlendKey(base['blend'])]!)),onTap:!enabled?null:()async{final blend=await showLayerBlend(context,layerBlendKey(base['blend']));if(context.mounted&&blend!=null)s.command({'op':'set_transform','id':id,'transform':{...base,'blend':blend},'expected_revision':rev,'expected_tick':at,'expected_selected':id});}),
    ]);
  }
}
class _PoseNumber extends StatefulWidget {
  const _PoseNumber({super.key,required this.label,required this.value,required this.min,required this.max,required this.enabled,required this.onSubmit});
  final String label;final double value,min,max;final bool enabled;final ValueChanged<double> onSubmit;
  @override State<_PoseNumber> createState()=>_PoseNumberState();
}
class _PoseNumberState extends State<_PoseNumber>{
  late final TextEditingController controller=TextEditingController(text:widget.value.toStringAsFixed(4));
  bool invalid=false;
  @override void dispose(){controller.dispose();super.dispose();}
  void submit(String text){final n=double.tryParse(text);if(n==null||!n.isFinite||n<widget.min||n>widget.max){setState(()=>invalid=true);return;}setState(()=>invalid=false);widget.onSubmit(n);}
  @override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.symmetric(vertical:3),child:TextField(controller:controller,enabled:widget.enabled,keyboardType:const TextInputType.numberWithOptions(signed:true,decimal:true),textInputAction:TextInputAction.done,onSubmitted:submit,decoration:InputDecoration(labelText:avsText822(context,widget.label),filled:true,border:InputBorder.none,errorText:invalid?'${widget.min} ～ ${widget.max}':null)));
}
