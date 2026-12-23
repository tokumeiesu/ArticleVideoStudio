import 'avs_language822.dart';
import 'platform/native_library.dart' as platform;
import 'package:flutter/material.dart';
import 'core.dart';
import 'youtube_setup.dart';
import 'live_format_probe.dart';
import 'live_capture.dart';
import 'platform/capture_adapter.dart';
import 'platform/web_capture_adapter.dart';

/// The chooser is only a filter; the Rust Core revalidates file contents and kind.
bool poolMediaSourceCandidate(Json a){
  final path=a['path'];if(path is! String||path.isEmpty||a['id'] is! String||a['name'] is! String)return false;
  final ext=path.split('.').last.toLowerCase();
  return switch(a['kind']){'video'=>const ['avi','avv','avd'].contains(ext),'audio'=>const ['wav','opus','ogg'].contains(ext),'image'=>ext=='png',_=>false};
}
Future<String?> choosePoolMediaSource(BuildContext context,List<Json> assets,{required int start,required int rate})=>showDialog<String>(context:context,builder:(ctx)=>_PoolMediaSourcePicker(assets:assets.where(poolMediaSourceCandidate).toList(),start:start,rate:rate));
class _PoolMediaSourcePicker extends StatefulWidget{
  const _PoolMediaSourcePicker({required this.assets,required this.start,required this.rate});
  final List<Json> assets;final int start,rate;
  @override State<_PoolMediaSourcePicker> createState()=>_PoolMediaSourcePickerState();
}
class _PoolMediaSourcePickerState extends State<_PoolMediaSourcePicker>{
  String query='';String? selected;
  @override Widget build(BuildContext context){
    final rows=widget.assets.where((a)=>a['name'].toString().toLowerCase().contains(query.toLowerCase())).toList();
    return AlertDialog(title: Text(avsMessage822(context,'gui.ff3833e55b844706')),content:SizedBox(width:420,height:320,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Text(avsFormat822(context,'format.d76e72dfcd9a1063',{'v1': ((widget.start / widget.rate).toStringAsFixed(2)).toString()})),
       Text(avsMessage822(context,'gui.d6a368ee12192b0a')),
      TextField(decoration: InputDecoration(hintText:avsMessage822(context,'gui.a1106e470f44dc4a'),prefixIcon:Icon(Icons.search)),onChanged:(v)=>setState((){query=v;selected=null;})),
      Expanded(child:rows.isEmpty? Center(child:Text(avsMessage822(context,'gui.4bb3de9d1cee43d7'))):ListView.builder(itemCount:rows.length,itemBuilder:(context,i){final a=rows[i];final id=a['id'] as String;return ListTile(key:ValueKey(id),selected:selected==id,leading:Icon(switch(a['kind']){'video'=>Icons.movie_outlined,'audio'=>Icons.audio_file_outlined,_=>Icons.image_outlined}),title:Text(a['name'] as String,maxLines:2,overflow:TextOverflow.ellipsis),subtitle:Text(switch(a['kind']){'video'=>avsMessage822(context,'gui.1820e38e349dc22e'),'audio'=>avsMessage822(context,'gui.83ba7da75579a640'),_=>avsMessage822(context,'gui.7d05a29d11826f55')}),trailing:selected==id?const Icon(Icons.check):null,onTap:()=>setState(()=>selected=id));})),
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:selected==null?null:()=>Navigator.pop(context,selected),child: Text(avsMessage822(context,'gui.7397ca78ac075249')))]);
  }
}

/// One list derived from the same placement/lane records used by preview and timeline.
List<Json> mediaSourceRows(List<Json> nodes,List<Json> lanes){
  final order={for(var i=0;i<lanes.length;i++)lanes[i]['id']:i};
  final rows=nodes.where((n)=>n['asset']!=null&&n['legacy'] is Map&&n['legacy']['next_media_source']==true&&order.containsKey(n['lane'])).toList();
  rows.sort((a,b){final c=order[a['lane']]!.compareTo(order[b['lane']]!);return c!=0?c:nodes.indexOf(b).compareTo(nodes.indexOf(a));});
  return rows;
}
class MediaSourceDock extends StatelessWidget{
  final List<Json> nodes,lanes,assets;final List<String> selection;final bool writable;final int revision,rate;
  final YouTubeSetupSession? youtubeSetup;
  final LiveCaptureController? capture;final Future<void> Function([String?])? onCaptureStart,onWebStart,onPuppetStart;final ValueChanged<String>? onPuppetControl;
  final bool repeatPreview,playing,monitoring,recording,recordStopping;final VoidCallback? onMonitor,onOutputProbe,onRecord,onRecoverRecording,onRecordStop,onStream,onStreamStop;final bool streaming,streamStopping;final ValueChanged<bool>? onRepeatChanged;final VoidCallback? onPlayback;
  final VoidCallback onAdd;final VoidCallback? onAddFromPool;final ValueChanged<Json> onCommand;final ValueChanged<String> onSelect;final dynamic Function(String) peakFor;
  const MediaSourceDock({super.key,required this.nodes,required this.lanes,required this.assets,required this.selection,required this.writable,required this.revision,required this.rate,required this.onAdd,required this.onCommand,required this.onSelect,required this.peakFor,this.repeatPreview=false,this.playing=false,this.onRepeatChanged,this.onPlayback,this.youtubeSetup,this.onAddFromPool,this.capture,this.onCaptureStart,this.onWebStart,this.onPuppetStart,this.onPuppetControl,this.monitoring=false,this.onMonitor,this.onOutputProbe,this.onRecord,this.onRecoverRecording,this.recording=false,this.recordStopping=false,this.onRecordStop,this.onStream,this.onStreamStop,this.streaming=false,this.streamStopping=false});
  bool editable(Json n){
    final byId={for(final item in nodes)item['id']:item};final byLane={for(final l in lanes)l['id']:l};
    Json? current=n;final seen=<Object?>{};
    while(current!=null){if(!seen.add(current['id'])||current['locked']==true||byLane[current['lane']]?['locked']==true)return false;final parent=current['parent'];if(parent==null)return writable;current=byId[parent];}
    return false;
  }
  @override Widget build(BuildContext context){
    final rows=mediaSourceRows(nodes,lanes);final byAsset={for(final a in assets)a['id']:a};final colors=Theme.of(context).colorScheme;
    return ListView(children:[
      Padding(padding:const EdgeInsets.symmetric(horizontal:8,vertical:4),child:Wrap(spacing:8,runSpacing:4,children:[
        if(capture!=null)FilledButton.tonalIcon(onPressed:writable&&!playing&&screenCaptureAvailable&&onCaptureStart!=null?()=>onCaptureStart!():null,icon:const Icon(Icons.monitor),label:Text(platform.nativeIosRecording534?avsMessage822(context,'gui.9108185e61f107f0'):avsMessage822(context,'gui.f7501753c15e4820'))),
        if(onPuppetStart!=null)FilledButton.tonalIcon(onPressed:writable&&!playing&&assets.any((a)=>a['kind']=='puppet')?()=>onPuppetStart!():null,icon:const Icon(Icons.face_retouching_natural),label: Text(avsMessage822(context,'gui.56eb7e131d42470e'))),
        if(onWebStart!=null)FilledButton.tonalIcon(onPressed:writable&&!playing&&webCapturePlatform?()=>onWebStart!():null,icon:const Icon(Icons.language),label: Text(avsMessage822(context,'gui.4df6c779048593e0'))),
        FilledButton.tonalIcon(onPressed:writable?onAdd:null,icon:const Icon(Icons.add),label: Text(avsMessage822(context,'gui.2f9c27eb61ddc629'))),
        if(onAddFromPool!=null)FilledButton.tonalIcon(onPressed:writable&&!playing&&assets.any(poolMediaSourceCandidate)?onAddFromPool:null,icon:const Icon(Icons.video_library_outlined),label: Text(avsMessage822(context,'gui.5962ee0a05f98952'))),
      ])),
      Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:4),child:Text(screenCaptureAvailable?(platform.nativeIosRecording534?avsMessage822(context,'gui.7c7e68866236d282'):avsMessage822(context,'gui.3d7fc8f23a1ce1f8')):screenCaptureUnavailableReason,style:const TextStyle(fontSize:12))),
      if(onWebStart!=null)Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:4),child:Text(webCapturePlatform?(mobileWebCapturePlatform?avsFormat822(context,'format.65f0a7240afead82',{'v1': (platform.nativeAndroidRecording534?avsMessage822(context,'gui.963bab0936cf5bbd'):avsMessage822(context,'gui.e7fac492e351e75b')).toString()}):avsMessage822(context,'gui.fc6c527c96fa24fa')):avsMessage822(context,'gui.98f2672ac6e3756b'),style:const TextStyle(fontSize:12))),
      if(capture!=null&&!platform.nativeIosRecording534)Padding(padding:const EdgeInsets.symmetric(horizontal:8,vertical:4),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        FilledButton.tonalIcon(onPressed:onMonitor,icon:Icon(monitoring?Icons.headset_off:Icons.headphones),label:Text(monitoring?avsMessage822(context,'gui.fa363d1992cdf7a9'):avsMessage822(context,'gui.28eab61e06337e84'))),
         Text(avsMessage822(context,'gui.2ae06b5605435cec'),style:TextStyle(fontSize:12)),
      ])),
      if(capture?.failure!=null)Padding(padding:const EdgeInsets.all(8),child:Text(capture!.failure!)),
      if(onPlayback!=null||onRepeatChanged!=null||playing)Padding(padding:const EdgeInsets.symmetric(horizontal:8),child:Wrap(spacing:8,runSpacing:4,crossAxisAlignment:WrapCrossAlignment.center,children:[
        FilledButton.tonalIcon(onPressed:onPlayback,icon:Icon(playing?Icons.pause:Icons.play_arrow),label:Text(playing?avsMessage822(context,'gui.c744a746f18dda1b'):avsMessage822(context,'gui.0f3f317641f355fc'))),
        FilterChip(label: Text(avsMessage822(context,'gui.ad11c1b7506b66e4')),selected:repeatPreview,onSelected:onRepeatChanged),
      ])),
        if(youtubeSetup!=null&&!streaming)Card.filled(child:ExpansionTile(title: Text(avsMessage822(context,'gui.66490521b3a3bbac')),leading:const Icon(Icons.live_tv),maintainState:false,childrenPadding:const EdgeInsets.all(8),children:[YouTubeSetupPanel(session:youtubeSetup!,onStart:writable&&!playing?onStream:null)])),
        if(streaming)Card.filled(child:ListTile(leading:const Icon(Icons.live_tv),title:Text(streamStopping?avsMessage822(context,'gui.a93d36e02507ed43'):recording?avsMessage822(context,'gui.11497b8260cea3a4'):avsMessage822(context,'gui.05f07ce4a9487ace')),subtitle:Text(recording?avsMessage822(context,'gui.e711a660a9d900f9'):avsMessage822(context,'gui.4e9cebaffeb8c7b4')),onTap:streamStopping?null:onStreamStop,trailing:IconButton(tooltip:recording?avsMessage822(context,'gui.69bdc594fddcccd7'):avsMessage822(context,'gui.0be1eb4bf5ef0ec1'),onPressed:streamStopping?null:onStreamStop,icon:const Icon(Icons.stop_circle)))),
        if(youtubeSetup!=null&&!streaming)const LiveFormatProbePanel(),
        if(onOutputProbe!=null)Card.filled(child:ListTile(leading:const Icon(Icons.av_timer),title: Text(avsMessage822(context,'gui.bb120b118d04ddc3')),subtitle: Text(avsMessage822(context,'gui.ee059617497b17d1')),enabled:writable&&!playing,onTap:writable&&!playing?onOutputProbe:null)),
        if(onRecoverRecording!=null)Card.filled(child:ListTile(leading:const Icon(Icons.restore),title: Text(avsMessage822(context,'gui.e6fcedee95eaad02')),subtitle: Text(avsMessage822(context,'gui.2a280e9d1a779058')),enabled:writable&&!playing&&!recording,onTap:writable&&!playing&&!recording?onRecoverRecording:null)),
        if(onRecord!=null)Card.filled(child:ListTile(leading:const Icon(Icons.fiber_manual_record),title:Text(platform.nativeIosRecording534?avsMessage822(context,'gui.73a64938b35fc778'):platform.nativeAndroidRecording534?avsMessage822(context,'gui.73a64938b35fc778'):avsMessage822(context,'gui.85b29b90e5a67a2b')),subtitle:Text(recording?(recordStopping?avsMessage822(context,'gui.105f33bbcead5554'):avsMessage822(context,'gui.6f1642adfe22ac58')):platform.nativeAndroidRecording534?avsMessage822(context,'gui.5d40a9ab0d6b60b5'):platform.nativeIosRecording534?avsMessage822(context,'gui.bc52aa598689da19'):avsMessage822(context,'gui.5e07cc61ede79b7e')),enabled:recording?!recordStopping:writable&&!playing,onTap:recording?(recordStopping?null:onRecordStop):writable&&!playing?onRecord:null,trailing:recording?IconButton(tooltip:streaming?avsMessage822(context,'gui.69bdc594fddcccd7'):avsMessage822(context,'gui.c166a66de01876e9'),onPressed:recordStopping?null:onRecordStop,icon:const Icon(Icons.stop_circle)):null)),
        if(rows.isEmpty) Padding(padding:EdgeInsets.all(16),child:Text(avsMessage822(context,'gui.940d553dc2111799'))),
        for(final n in rows) Builder(builder:(context){
          final index=lanes.indexWhere((l)=>l['id']==n['lane']);final l=lanes[index];final a=byAsset[n['asset']];final live=liveCapturePath(a?['path']);final captureId=live?(a!['path'] as String).substring(liveCapturePrefix.length):null;final web=live&&a?['legacy'] is Map&&a!['legacy']['live_capture_v1']=='web';final puppet=live&&a?['legacy'] is Map&&a!['legacy']['live_capture_v1']=='puppet607';final audio=a?['kind']=='audio';final hasAudio=audio||a?['kind']=='video'||(live&&!puppet&&(!web||capturePathAudioActive(a['path'])));final id=n['id'] as String;final allowed=editable(n);
          final raw=peakFor(l['id'] as String);final peak=raw is List&&raw.isNotEmpty?raw.whereType<num>().fold<double>(0,(max,v)=>v.toDouble()>max?v.toDouble():max).clamp(0.0,1.0).toDouble():0.0;
          return Card.filled(key:ValueKey(id),color:selection.contains(id)?colors.secondaryContainer:null,child:Padding(padding:const EdgeInsets.all(8),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            Row(children:[Icon(audio?Icons.music_note:a?['kind']=='video'?Icons.movie_outlined:Icons.image_outlined,size:20),const SizedBox(width:8),Expanded(child:InkWell(onTap:()=>onSelect(id),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(n['name'] as String,maxLines:2,overflow:TextOverflow.ellipsis),Text(avsFormat822(context,'format.d9307f8da6a8df20',{'v1': (l['name']).toString(), 'v2': (((n['duration'] as int) / rate).toStringAsFixed(2)).toString()}),style:Theme.of(context).textTheme.bodySmall)]))),
              PopupMenuButton<String>(tooltip:avsMessage822(context,'gui.ff07aaa001f65121'),enabled:allowed,onSelected:(value){if(value=='delete'){onCommand({'op':'delete','ids':[id]});}else{onCommand({'op':'reorder_lane','id':l['id'],'delta':value=='up'?-1:1,'expected_revision':revision});}},itemBuilder:(_)=>[
                PopupMenuItem(value:'up',enabled:index>0&&lanes[index-1]['locked']!=true,child: Text(avsMessage822(context,'gui.2b5f580e90c76fff'))),
                PopupMenuItem(value:'down',enabled:index+1<lanes.length&&lanes[index+1]['locked']!=true,child: Text(avsMessage822(context,'gui.86d0a66b1cd63aa3'))),
                 PopupMenuItem(value:'delete',child:Text(avsMessage822(context,'gui.ada16a8d8f3943c2')))])]),
            if(captureId!=null&&capture!=null)Row(children:[Expanded(child:Text(capture!.receiving(captureId)?'${puppet?avsMessage822(context,'gui.c1a8aa5689f08b29'):web?avsMessage822(context,'gui.3eb7135445598564'):avsMessage822(context,'gui.fc6be08e1a49267c')} • ${switch(capture!.audioState(captureId)){'receiving'=>avsMessage822(context,'gui.7597758a7cc5a9a8'),'starting'=>avsMessage822(context,'gui.11a248ebe8d9226f'),'waiting'=>avsMessage822(context,'gui.43b172c32fd8fddd'),'failed'=>avsMessage822(context,'gui.6b5ca198f0ddbba3'),_=>avsMessage822(context,'gui.90c2f44705665ffc')}}':capture!.active(captureId)?avsMessage822(context,'gui.ec1a37a6b3c7a3a8'):avsMessage822(context,'gui.aee92333a5d9bf15'))),TextButton(onPressed:capture!.active(captureId)?()=>capture!.stop(captureId):allowed&&!playing?(puppet?(onPuppetStart!=null?()=>onPuppetStart!(captureId):null):web?(webCapturePlatform&&onWebStart!=null?()=>onWebStart!(captureId):null):(screenCaptureAvailable&&onCaptureStart!=null?()=>onCaptureStart!(captureId):null)):null,child:Text(capture!.active(captureId)?avsMessage822(context,'gui.e34d6d6d7427dc04'):avsMessage822(context,'gui.f5c3bdbb2a5e3c5a')))]),
            if(puppet&&captureId!=null&&capture?.active(captureId)==true&&onPuppetControl!=null)TextButton.icon(onPressed:()=>onPuppetControl!(captureId),icon:const Icon(Icons.tune),label: Text(avsMessage822(context,'gui.ad0cc389afbc3e9d'))),
            if(web&&captureId!=null&&capture!=null&&capture!.audioDropped(captureId)>0)Text(avsFormat822(context,'format.a7f317bc3f54ec5c',{'v1': (capture!.audioDropped(captureId)).toString()}),style:Theme.of(context).textTheme.bodySmall),
            Wrap(spacing:4,runSpacing:4,children:[
              if(!audio)IconButton.filledTonal(isSelected:n['visible']!=false,tooltip:avsMessage822(context,'gui.7799dcddf809e635'),onPressed:allowed?()=>onCommand({'op':'set_node_visibility','id':id,'visible':n['visible']==false,'expected_revision':revision}):null,icon:const Icon(Icons.visibility_off_outlined),selectedIcon:const Icon(Icons.visibility_outlined)),
              IconButton.filledTonal(isSelected:l['loop_enabled']==true,tooltip:avsMessage822(context,'gui.63756698147d8c6d'),onPressed:allowed?()=>onCommand({'op':'set_lane_loop','id':l['id'],'enabled':l['loop_enabled']!=true,'expected_revision':revision}):null,icon:const Icon(Icons.repeat),selectedIcon:const Icon(Icons.repeat_on)),
              if(hasAudio)IconButton.filledTonal(isSelected:l['muted']==true,tooltip:avsMessage822(context,'gui.0e785254822529aa'),onPressed:allowed?()=>onCommand({'op':'set_mix','id':l['id'],'gain':l['gain'],'muted':l['muted']!=true}):null,icon:const Icon(Icons.volume_up_outlined),selectedIcon:const Icon(Icons.volume_off_outlined)),
            ]),
            if(hasAudio)...[const SizedBox(height:4),LinearProgressIndicator(value:peak), Text(avsMessage822(context,'gui.54524b5b4cabdbda'),style:TextStyle(fontSize:10))],
          ])));
        }),
      Padding(padding:const EdgeInsets.all(8),child:Text(avsMessage822(context,'gui.762a2b9bf98c8b76'),style:Theme.of(context).textTheme.bodySmall)),
    ]);
  }
}
