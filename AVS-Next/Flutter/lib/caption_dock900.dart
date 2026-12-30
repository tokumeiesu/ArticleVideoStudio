import 'dart:typed_data';
import 'caption_appearance945.dart';
import 'dart:math' as math;
import 'installed_caption_fonts944.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'avs_language822.dart';
import 'platform/native_library.dart' as platform;

import 'caption_flow900.dart';
import 'caption_interchange942.dart';
import 'dock_services.dart';
import 'subtitles436.dart';

/// Two independently movable docks; both edit the one project draft.
Widget buildCaptionCreate900(String _) => const CaptionCreateDock900();
Widget buildCaptionPresets900(String _) => const CaptionPresetDock900();

typedef CaptionCreateAction900 = Future<void> Function(BuildContext,String,int,SubtitleStyle827);
typedef CaptionRestyleAction900 = Future<void> Function(BuildContext,String,SubtitleStyle827);

String _styleName900(BuildContext c,SubtitleStyle827 style) =>
    switch (style) {
      SubtitleStyle827.white => avsMessage822(c,'caption.preset.white'),
      SubtitleStyle827.mint => avsMessage822(c,'caption.preset.mint'),
      SubtitleStyle827.amber => avsMessage822(c,'caption.preset.amber'),
      SubtitleStyle827.paper => avsMessage822(c,'caption.preset.paper'),
      SubtitleStyle827.caution => avsMessage822(c,'caption.preset.caution'),
      _ => style.label, // User-defined preset names are not translatable.
    };

SubtitleStyle827 _storedStyle900(Object? key) => SubtitleStyle827.restore(key);

bool _canCommit900(DockServices s) => s.writable&&!s.playing&&s.ai?.busy!=true;

const captionOpenPresetsKey900=ValueKey<String>('caption-900-open-presets');

class CaptionCreateDock900 extends StatefulWidget {
  const CaptionCreateDock900({super.key,this.create=createCaption900,this.restyle=restyleCaption900});
  final CaptionCreateAction900 create;
  final CaptionRestyleAction900 restyle;
  @override State<CaptionCreateDock900> createState()=>_CaptionCreateState900();
}

class _CaptionCreateState900 extends State<CaptionCreateDock900> {
  final text=TextEditingController(),length=TextEditingController();
  CaptionDraft900? draft;
  double? observedSeconds;
  final _textFocus945=FocusNode();
  String search942='';
  String? lane944;
  bool committing=false;
  String? notice;
  bool failed=false;

  String _number(double v)=>v.toStringAsFixed(3)
      .replaceFirst(RegExp(r'0+$'),'').replaceFirst(RegExp(r'\.$'),'');
  double? _seconds(String v){
    final n=double.tryParse(v.trim().replaceAll('．','.'));
    return n!=null&&n.isFinite&&n>=0.1&&n<=120?n:null;
  }

  void _sync(){
    final d=draft;if(d==null)return;
    if(text.text!=d.text){
      text.value=TextEditingValue(text:d.text,selection:TextSelection.collapsed(offset:d.text.length));
    }
    if(observedSeconds!=d.seconds){
      observedSeconds=d.seconds;
      if(_seconds(length.text)!=d.seconds){
        final formatted=_number(d.seconds.toDouble());
        length.value=TextEditingValue(text:formatted,selection:TextSelection.collapsed(offset:formatted.length));
      }
    }
  }

  @override void didChangeDependencies(){
    super.didChangeDependencies();
    final next=DockServices.of(context).caption900;
    if(identical(next,draft))return;
    draft?.removeListener(_sync);
    draft=next;observedSeconds=null;
    draft?.addListener(_sync);_sync();
  }

  @override void dispose(){draft?.removeListener(_sync);text.dispose();length.dispose();_textFocus945.dispose();super.dispose();}

  Future<void> _commit(Future<void> Function() operation,String success)async{
    if(committing)return;
    setState((){committing=true;failed=false;notice=null;});
    try{await operation();if(mounted)setState(()=>notice=success);}
    catch(e){if(mounted)setState((){failed=true;notice=e.toString();});}
    finally{if(mounted)setState(()=>committing=false);}
  }

  @override Widget build(BuildContext context){
    final services=DockServices.of(context),d=draft;
    if(d==null)return const SizedBox.shrink();
    return ListenableBuilder(listenable:d,builder:(context,_){
      final picked=selectedCaption900(services);
      final readOnly=!_canCommit900(services)||committing;
      final v=text.text.trim(),seconds=_seconds(length.text);
      final rate=(services.project['tick_rate'] as int?)??1000;
      final tick=(services.snapshot['tick'] as int?)??0;
      final valid=v.isNotEmpty&&v.length<=4000&&!v.contains('\u0000');
      return ListView(key:const ValueKey('caption-900-create'),padding:const EdgeInsets.all(10),children:[
        Text(avsMessage822(context,'gui.1f2411a31c18b47d'),style:Theme.of(context).textTheme.titleMedium),
        const SizedBox(height:4),
        Wrap(spacing:5,runSpacing:0,crossAxisAlignment:WrapCrossAlignment.center,children:[
          SizedBox(width:155,child:TextField(decoration:InputDecoration(isDense:true,prefixIcon:const Icon(Icons.search,size:16),
            hintText:avsMessage822(context,'gui.ffc7401a43a48508')),onChanged:(v)=>setState(()=>search942=v.trim().toLowerCase()))),
          if(rootCaptions942(services).isNotEmpty)DropdownButton<String>(value:rootCaptions942(services).any((e)=>e.lane==lane944)?lane944:'',
            items:[DropdownMenuItem(value:'',child:Text(avsMessage822(context,'gui.e56fff66259cef6f'))),
              for(final lane in services.items('lanes').where((e)=>rootCaptions942(services).any((c)=>c.lane==e['id'])))
                DropdownMenuItem(value:lane['id'] as String,child:SizedBox(width:110,child:Text('${lane['name']}',overflow:TextOverflow.ellipsis)))],
            onChanged:(v)=>setState(()=>lane944=v==''?null:v)),
          IconButton(tooltip:avsMessage822(context,'gui.6bca3e83366071c6'),icon:const Icon(Icons.add),onPressed:readOnly||!valid||seconds==null?null:
            ()=>_commit(()=>widget.create(context,v,(seconds*rate).round(),d.style),'テロップを追加しました')),
          if(picked!=null)IconButton(tooltip:avsMessage822(context,'gui.65642db7e6a38cf6'),icon:const Icon(Icons.delete_outline),
            onPressed:readOnly||!services.transfers.editable(picked['id'] as String)?null:()=>_commit(()async{
              services.execute({'op':'delete','ids':[picked['id']]});
            },'選択字幕を削除しました')),
        ]),
        if(rootCaptions942(services).isNotEmpty)Material(color:Theme.of(context).colorScheme.surfaceContainerHighest,
          child:SizedBox(height:160,child:ListView(shrinkWrap:true,children:[
            for(final (index,cue) in rootCaptions942(services)
                .where((c)=>(!rootCaptions942(services).any((e)=>e.lane==lane944)||c.lane==lane944)&&(search942.isEmpty||c.text.toLowerCase().contains(search942))).take(400).indexed)
              ListTile(dense:true,leading:Text('${index+1}'),selected:cue.id==picked?['id']||tick>=cue.start&&tick<cue.start+cue.duration,
                title:Text(captionPlain945(cue.text),maxLines:2,overflow:TextOverflow.ellipsis),
                subtitle:Text('${captionTime942((cue.start*1000/rate).round(),vtt:true)} → ${captionTime942(((cue.start+cue.duration)*1000/rate).round(),vtt:true)}'),
                onTap:committing||services.playing?null:(){
                  services.transport.seek(cue.start);services.select(cue.id,false);
                  d.setText(cue.text);d.setStyle(_storedStyle900(cue.style));d.setSeconds(cue.duration/rate);
                }),
          ]))),
        const SizedBox(height:8),
        Wrap(spacing:2,children:[
          for(final (tag,label,icon) in [('b','太字',Icons.format_bold),('i','斜体',Icons.format_italic),
            ('u','下線',Icons.format_underlined),('s','取り消し線',Icons.format_strikethrough)])
            IconButton(tooltip:avsText822(context,label),icon:Icon(icon),visualDensity:VisualDensity.compact,onPressed:committing?null:(){
              final next=captionFormatSelection945(text.value,tag);
              if(next==text.value)return;
              text.value=next;d.setText(next.text);_textFocus945.requestFocus();
            }),
        ]),
        TextField(key:const ValueKey('caption-900-text'),controller:text,focusNode:_textFocus945,
          enabled:!committing,minLines:2,maxLines:5,maxLength:4000,
          decoration:InputDecoration(labelText:avsMessage822(context,'gui.789355bc30962c4d'),border:const OutlineInputBorder()),
          onChanged:(value){d.setText(value);setState(()=>notice=null);}),
        Wrap(spacing:12,runSpacing:8,crossAxisAlignment:WrapCrossAlignment.center,children:[
          SizedBox(width:135,child:TextField(key:const ValueKey('caption-900-seconds'),controller:length,
            enabled:!committing,keyboardType:const TextInputType.numberWithOptions(decimal:true),
            decoration:InputDecoration(labelText:avsMessage822(context,'gui.c1c6f837d04f21fb'),border:const OutlineInputBorder(),
              errorText:seconds==null?avsMessage822(context,'gui.343202dfec0a0383'):null),
            onChanged:(value){final parsed=_seconds(value);if(parsed!=null)d.setSeconds(parsed);setState(()=>notice=null);})),
          Text(avsMessage822(context,'gui.914b128964b85da7')+'  ${(tick/(rate>0?rate:1000)).toStringAsFixed(3)} s',
            key:const ValueKey('caption-900-playhead')),
        ]),
        const SizedBox(height:10),
        const SizedBox(height:6),
        Row(children:[
          Expanded(child:Text(_styleName900(context,d.style),overflow:TextOverflow.ellipsis)),
          TextButton.icon(onPressed:readOnly?null:()async{
            final style=await showCaptionStyleEditor941(context,d.style,requireName:false);
            if(context.mounted&&style!=null)d.setStyle(style);
          },icon:const Icon(Icons.tune),label:Text(avsMessage822(context,'gui.a004b71d9815de59'))),
        ]),
        if(services.openDock!=null)
          Align(alignment:Alignment.centerLeft,child:TextButton.icon(
            key:captionOpenPresetsKey900,
            onPressed:()=>services.openDestination(DockDestination.captionPresets),
            icon:const Icon(Icons.style_outlined),label:Text(avsMessage822(context,'gui.59d0fa11816e0119')))),
        const SizedBox(height:8),
        Wrap(spacing:8,runSpacing:6,children:[
          FilledButton.icon(key:const ValueKey('caption-900-place'),
            onPressed:readOnly||!valid||seconds==null||rate<=0?null:()=>_commit(
              ()=>widget.create(context,v,(seconds*rate).round().clamp(1,3600000000).toInt(),d.style),
              avsMessage822(context,'gui.2f76e0b07cc4f0b8')),
            icon:const Icon(Icons.add),label:Text(avsMessage822(context,'gui.6bca3e83366071c6'))),
          if(picked!=null)...[
            OutlinedButton(key:const ValueKey('caption-900-load-selection'),onPressed:committing?null:(){
              final value=picked['text'];
              if(value is String){d.setText(value);d.setStyle(_storedStyle900(picked['style900']));}
            },child:Text(avsMessage822(context,'gui.69bc54bcbcf0e1e6'))),
            OutlinedButton(key:const ValueKey('caption-900-replace-selection'),
              onPressed:readOnly||!valid||!services.transfers.editable(picked['id'] as String)?null:()=>_commit(
                ()=>widget.restyle(context,v,d.style),avsMessage822(context,'gui.a7c4d5e4f368fede')),
              child:Text(avsMessage822(context,'gui.2d78a4e72c553d5f'))),
          ],
        ]),
        for(final cue in rootCaptions942(services).where((c)=>c.id==picked?['id']))...[
          Wrap(children:[
            if(services.openDock!=null)TextButton.icon(onPressed:committing||services.playing?null:(){
              services.transport.seek(cue.start);services.select(cue.id,false);services.openDestination(DockDestination.playView);
              if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content:Text(avsMessage822(context,'gui.261aed7bd7553125'))));
            },icon:const Icon(Icons.open_with),label:Text(avsMessage822(context,'gui.ee473fa34e5efc6c'))),
            TextButton(onPressed:readOnly?null:()=>_commit(()=>retimeCaption942(context,cue.id,cue.start,cue.duration),
              avsMessage822(context,'gui.194a3e69a7564788')),child:Text(avsMessage822(context,'gui.8c277dc4617b82af'))),
            TextButton(onPressed:readOnly||tick<=cue.start||tick>=cue.start+cue.duration?null:()=>_commit(()async{
              services.execute({'op':'split','ids':[cue.id],'tick':tick,'expected_revision':services.snapshot['revision']});
            },avsMessage822(context,'gui.ac3bf0ec5f8abbfa')),child:Text(avsMessage822(context,'gui.b37c1e94a102e3e9'))),
          ]),
        ],
        _CaptionCanvasPreview945(style:d.style,text:v.isEmpty?avsMessage822(context,'gui.762fab6c5c5d2f69'):v),
        const Divider(),
        Wrap(spacing:6,children:[
          TextButton.icon(onPressed:readOnly?null:()=>_commit(()=>importCaptions942(context,d),avsMessage822(context,'gui.45256eee784c76e0')),
            icon:const Icon(Icons.file_open_outlined),label:Text(avsMessage822(context,'gui.885263527b9e79c0'))),
          if(((services.snapshot['selection'] as List?)??[]).length>1)TextButton(onPressed:readOnly?null:()=>_commit(
            ()=>mergeCaptions942(context,d),avsMessage822(context,'gui.1ad95e6892fada92')),child:Text(avsMessage822(context,'gui.48b8328bc4cd03e6'))),
          TextButton(onPressed:committing?null:()=>_commit(()=>exportCaptions942(context,vtt:false),avsMessage822(context,'gui.786213c0e331da3a')),child:Text(avsMessage822(context,'gui.81570f8907a95011'))),
          TextButton(onPressed:committing?null:()=>_commit(()=>exportCaptions942(context,vtt:true),avsMessage822(context,'gui.786213c0e331da3a')),child:Text(avsMessage822(context,'gui.8e5c3292376e34a7'))),
        ]),
        if(notice case final value?) Padding(padding:const EdgeInsets.only(top:8),child:
          Text(value,key:const ValueKey('caption-900-notice'),
            style:failed?TextStyle(color:Theme.of(context).colorScheme.error):null)),
        if(committing)const LinearProgressIndicator(),
      ]);
    });
  }
}

class CaptionPresetDock900 extends StatefulWidget {
  const CaptionPresetDock900({super.key,this.restyle=restyleCaption900});
  final CaptionRestyleAction900 restyle;
  @override State<CaptionPresetDock900> createState()=>_CaptionPresetState900();
}

class _CaptionPresetState900 extends State<CaptionPresetDock900> {

  final presets=<SubtitleStyle827>[];
  Future<File> _file()async=>File('${(await platform.applicationDataRoot()).path}/caption-presets-941.json');
  @override void initState(){super.initState();_load();}
  Future<void> _load()async{
    try{
      final file=await _file();if(!await file.exists()||await file.length()>65536)return;
      final items=jsonDecode(await file.readAsString());
      if(items is! List||!mounted)return;
      final ready=<SubtitleStyle827>[];
      for(final row in items.take(100)){
        if(row is! Map||row['name'] is! String)continue;
        final name=row['name'] as String;if(name.isEmpty||name.length>48)continue;
        final style=SubtitleStyle827.restore(row['id'],label:name);
        if(style.name.startsWith('c94'))ready.add(style);
      }
      setState(()=>presets.addAll(ready.where((x)=>!presets.any((a)=>a.name==x.name))));
    }catch(e){if(mounted)setState(()=>notice='プリセットを読み込めません: $e');}
  }
  Future<void> _create(CaptionDraft900 draft,[SubtitleStyle827? existing])async{
    final style=await showCaptionStyleEditor941(context,existing);
    if(style==null||!mounted)return;
    try{
      final updated=[...presets.where((x)=>x.name!=style.name&&x.name!=existing?.name),style];if(updated.length>100)throw StateError('プリセットは最大100件です');
      final file=await _file();await file.parent.create(recursive:true);final stage=File(file.path+'.tmp');
      await stage.writeAsString(jsonEncode([for(final p in updated){'id':p.name,'name':p.label}]),flush:true);await stage.rename(file.path);
      if(!mounted)return;
      setState((){presets..clear()..addAll(updated);notice=null;});draft.setStyle(style);
    }catch(e){if(mounted)setState((){failed=true;notice='保存できません: $e';});}
  }
  bool committing=false;
  String? notice;
  bool failed=false;

  @override Widget build(BuildContext context){
    final services=DockServices.of(context),d=services.caption900;
    if(d==null)return const SizedBox.shrink();
    return ListenableBuilder(listenable:d,builder:(context,_){
      final selected=selectedCaption900(services),savedText=selected?['text'];
      return ListView(key:const ValueKey('caption-900-presets'),padding:const EdgeInsets.all(10),children:[
        Text(avsMessage822(context,'gui.650aa015ad9b106e'),style:Theme.of(context).textTheme.titleMedium),
        const SizedBox(height:4),
        Text(avsMessage822(context,'gui.fc9268c2546a80ae')),
        Align(alignment:Alignment.centerLeft,child:OutlinedButton.icon(onPressed:committing?null:()=>_create(d),
          icon:const Icon(Icons.add),label:Text(avsMessage822(context,'gui.285828fd8dce1918')))),
        if(presets.any((x)=>x.name==d.style.name))
          Wrap(children:[
            TextButton.icon(onPressed:committing?null:()=>_create(d,presets.firstWhere((x)=>x.name==d.style.name)),
              icon:const Icon(Icons.edit),label:Text(avsMessage822(context,'gui.58f975e76b7f2442'))),
            TextButton.icon(onPressed:committing?null:() async{
              final chosen=d.style.name;
              final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(avsMessage822(context,'gui.67bae5648e055dbb')),
                content:Text(avsMessage822(context,'gui.23803f85cc7b6092')),
                actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(avsMessage822(context,'gui.68f563da140e772e'))),
                  TextButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(avsMessage822(context,'gui.8deafb711f09a3a2')))]));
              if(ok!=true||!mounted)return;
              try{
                final file=await _file(),remaining=presets.where((x)=>x.name!=chosen).toList();
                final stage=File(file.path+'.tmp');
                await stage.writeAsString(jsonEncode([for(final p in remaining){'id':p.name,'name':p.label}]),flush:true);await stage.rename(file.path);
                if(mounted){setState(()=>presets.removeWhere((x)=>x.name==chosen));d.setStyle(SubtitleStyle827.white);}
              }catch(e){if(mounted)setState(()=>notice='$e');}
            },icon:const Icon(Icons.delete_outline),label:Text(avsMessage822(context,'gui.178c5475f87ee5c9'))),
          ]),
        const SizedBox(height:8),
        LayoutBuilder(builder:(c,box){
          final cols=(box.maxWidth/135).floor().clamp(1,4).toInt();
          return GridView.count(crossAxisCount:cols,mainAxisExtent:102,mainAxisSpacing:8,crossAxisSpacing:8,
            shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),children:[
              for(final style in [...SubtitleStyle827.values,...presets])
                Semantics(selected:style==d.style,button:true,child:Card(
                  color:style==d.style?Theme.of(context).colorScheme.primaryContainer:null,
                  margin:EdgeInsets.zero,
                  child:InkWell(key:ValueKey('caption-900-preset-${style.name}'),
                    onTap:committing?null:(){d.setStyle(style);setState(()=>notice=null);},
                    child:Padding(padding:const EdgeInsets.all(6),child:Column(children:[
                      Expanded(child:_CaptionSample900(style:style,text:avsMessage822(context,'gui.a0960ed21c2ce9cc'))),
                      const SizedBox(height:4),
                      Text(_styleName900(context,style),maxLines:1,overflow:TextOverflow.ellipsis),
                    ]))),
                )),
            ]);
        }),
        const SizedBox(height:8),
        if(savedText is String&&savedText.trim().isNotEmpty)
          Align(alignment:Alignment.centerLeft,child:FilledButton.tonalIcon(
            key:const ValueKey('caption-900-preset-apply'),
            onPressed:!_canCommit900(services)||committing||!services.transfers.editable(selected!['id'] as String)?null:() async{
              final style=d.style;
              setState((){failed=false;committing=true;notice=null;});
              try{await widget.restyle(context,savedText,style);
                if(mounted)setState(()=>notice=avsMessage822(context,'gui.a5f18954ad428f6b'));}
              catch(e){if(mounted)setState((){failed=true;notice=e.toString();});}
              finally{if(mounted)setState(()=>committing=false);}
            },icon:const Icon(Icons.brush_outlined),label:Text(avsMessage822(context,'gui.a9ee8f3da1baef07')))),
        if(notice case final value?) Text(value,style:failed?TextStyle(color:Theme.of(context).colorScheme.error):null),
        if(committing)const LinearProgressIndicator(),
      ]);
    });
  }
}

/// Style swatch, not the main PlayView (that view shows the actual clip after commit).
class _CaptionSample900 extends StatelessWidget {
  const _CaptionSample900({required this.style,required this.text});
  final SubtitleStyle827 style;
  final String text;

  @override Widget build(BuildContext context)=>FutureBuilder<String?>(
    future:style.systemFace944==null?null:loadCaptionSystemFont944(style.systemFace944!),builder:(context,font){
      final grad=style.gradient,angle=style.gradientAngle944*math.pi/180;
      final label=Text(text,maxLines:2,overflow:TextOverflow.ellipsis,textAlign:[TextAlign.left,TextAlign.center,TextAlign.right][style.align],
        style:TextStyle(color:style.foreground,fontFamily:font.data??style.fontFamily,fontWeight:FontWeight.values[font.hasData?3:style.weight]));
      return Container(width:double.infinity,height:82,padding:const EdgeInsets.all(5),clipBehavior:Clip.antiAlias,
        decoration:BoxDecoration(color:const Color(0xff303640),borderRadius:BorderRadius.circular(8)),
        alignment:style.centered||style.anchor==1?Alignment.center:style.anchor==0?Alignment.topCenter:Alignment.bottomCenter,
        child:Container(padding:const EdgeInsets.symmetric(horizontal:8,vertical:3),decoration:BoxDecoration(color:style.background,borderRadius:BorderRadius.circular(5)),
          child:grad==null?label:ShaderMask(blendMode:BlendMode.srcIn,
            shaderCallback:(rect)=>LinearGradient(begin:Alignment(-math.cos(angle),-math.sin(angle)),end:Alignment(math.cos(angle),math.sin(angle)),
              colors:[style.foreground,grad]).createShader(rect),child:label)));
    });
}

Future<SubtitleStyle827?> showCaptionStyleEditor941(BuildContext context,SubtitleStyle827? style,{bool requireName=true}) =>
  showDialog<SubtitleStyle827>(context:context,builder:(_)=>_CaptionStyleEditor941(style,requireName:requireName));

class _CaptionStyleEditor941 extends StatefulWidget{
  const _CaptionStyleEditor941(this.start,{this.requireName=true});
  final SubtitleStyle827? start;
  final bool requireName;
  @override State<_CaptionStyleEditor941> createState()=>_CaptionStyleEditorState941();
}
class _CaptionStyleEditorState941 extends State<_CaptionStyleEditor941>{
  final name=TextEditingController(),textColor=TextEditingController(text:'FFFFFF'),
    background=TextEditingController(text:'000000'),end=TextEditingController(text:'FFB34D'),outline=TextEditingController(text:'000000'),shadow=TextEditingController(text:'000000'),outlineTwo=TextEditingController(text:'FFFFFF');
  bool hasBg=true,hasGrad=false,outside=true;
  String? systemFace944;
  int gradientAngle944=90,textAlpha944=100;
  int section945=0,edgeMode=0,second=0,shadowBlur=0,shadowDist=0,shadowAngle=135,shadowAlpha=60,
    padding945=10,radius945=8,positionX=0,positionY=0,scale945=100,rotation945=0,
    opacity945=100,rampOffset=0,tracking945=0;
  bool fill945=true;
  int font=0,weight=5,line=0,size=42,align=1,anchor=2,margin=70,spacing=120,opacity=100;
  @override void initState(){
    super.initState();final s=widget.start;if(s==null)return;
    String h(Color c)=>(c.toARGB32()&0xffffff).toRadixString(16).padLeft(6,'0');
    name.text=s.label;textAlpha944=(s.foreground.a*100).round();textColor.text=h(s.foreground);background.text=h(s.background);outline.text=h(s.strokeColor);
    hasBg=s.background.a>0;opacity=(s.background.a*100).round();hasGrad=s.gradient!=null;
    final fx=s.appearance945;
    if(fx!=null){
      edgeMode=fx.edgeMode;second=fx.secondStroke;outlineTwo.text=h(fx.secondColor);
      shadow.text=h(fx.shadowColor);shadowBlur=fx.shadowBlur;shadowDist=fx.shadowDistance;
      shadowAngle=fx.shadowAngle;shadowAlpha=(fx.shadowColor.a*100).round();
      padding945=fx.backgroundPadding;radius945=fx.backgroundRadius;positionX=fx.positionX;positionY=fx.positionY;
      scale945=fx.scale;rotation945=fx.rotation;opacity945=fx.opacity;rampOffset=fx.gradientOffset;tracking945=fx.tracking;fill945=fx.fill;
    }else{edgeMode=s.outside?0:1;}
    if(s.gradient!=null)end.text=h(s.gradient!);
    font=SubtitleStyle827.fontChoices.indexOf(s.fontFamily).clamp(0,3).toInt();systemFace944=s.systemFace944;gradientAngle944=s.gradientAngle944;
    weight=s.weight;line=s.stroke.toInt();outside=s.outside;size=s.size;align=s.align;anchor=s.anchor;margin=s.margin;spacing=s.spacing;
  }
  @override void dispose(){name.dispose();textColor.dispose();background.dispose();end.dispose();outline.dispose();outlineTwo.dispose();shadow.dispose();super.dispose();}
  Color? color(TextEditingController ctl){
    final s=ctl.text.trim().replaceFirst('#','');
    if(!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(s))return null;
    return Color(0xff000000|int.parse(s,radix:16));
  }
  Widget swatch(TextEditingController ctl,String title)=>TextField(controller:ctl,onChanged:(_)=>setState((){}),
    maxLength:7,decoration:InputDecoration(labelText:title,hintText:'RRGGBB',counterText:'',
      errorText:color(ctl)==null?avsMessage822(context,'gui.47d0baa6c688eff5'):null,prefixIcon:Icon(Icons.circle,color:color(ctl))));
  Widget step945(String label,int val,int min,int max,void Function(int) assign)=>Column(
    crossAxisAlignment:CrossAxisAlignment.start,children:[Text('$label：$val'),Slider(value:val.toDouble(),min:min.toDouble(),
      max:max.toDouble(),onChanged:(v)=>setState(()=>assign(v.round())))]);
  @override Widget build(BuildContext context){
    final fg=color(textColor)?.withValues(alpha:textAlpha944/100),bg=hasBg?color(background)?.withValues(alpha:opacity/100):Colors.transparent,grad=hasGrad?color(end):null,n=name.text.trim(),edge=color(outline);
    final other=color(outlineTwo),drop=color(shadow);
    final fx=other==null||drop==null?null:CaptionAppearance945(secondStroke:second,secondColor:other,edgeMode:edgeMode,
      shadowColor:drop.withValues(alpha:shadowAlpha/100),shadowBlur:shadowBlur,shadowDistance:shadowDist,shadowAngle:shadowAngle,
      backgroundPadding:padding945,backgroundRadius:radius945,positionX:positionX,positionY:positionY,scale:scale945,
      rotation:rotation945,opacity:opacity945,gradientOffset:rampOffset,tracking:tracking945,fill:fill945);
    final style=fg!=null&&bg!=null&&edge!=null&&fx!=null&&(!hasGrad||grad!=null)?SubtitleStyle827.extended942(n,fg,bg,font,weight,line,outside,grad,size:size,align:align,anchor:anchor,margin:margin,spacing:spacing,strokeColor:edge,systemFace944:systemFace944,gradientAngle944:gradientAngle944,appearance945:fx):null;
    return AlertDialog(title:Text(avsMessage822(context,'gui.7f0ec775cb22b36e')),content:SizedBox(width:420,child:ListView(shrinkWrap:true,children:[
      if(style!=null)_CaptionCanvasPreview945(style:style,text:'テロップ  Aa'),
      Wrap(spacing:6,children:[for(final (i,label) in ['caption.tab.text','caption.tab.appearance','caption.tab.transform'].indexed)
        ChoiceChip(label:Text(avsMessage822(context,label)),selected:section945==i,onSelected:(_)=>setState(()=>section945=i))]),
      if(widget.requireName)TextField(controller:name,maxLength:48,onChanged:(_)=>setState((){}),decoration:InputDecoration(labelText:avsMessage822(context,'gui.d6aefeaa394a723e'))),
      if(section945==0)...[
        DropdownButtonFormField<int>(initialValue:font,decoration:InputDecoration(labelText:avsMessage822(context,'gui.07b118e422a94d2a')),
          items:[for(final (i,s) in [avsMessage822(context,'gui.1beaa9fd9186f32d'),avsMessage822(context,'gui.68fb7c955359fe72'),avsMessage822(context,'gui.dbdac1e9cc8a023b'),avsMessage822(context,'gui.df81016a40726b20')].indexed)DropdownMenuItem(value:i,child:Text(s))],
          onChanged:(v)=>setState((){font=v??0;systemFace944=null;})),
        ListTile(dense:true,contentPadding:EdgeInsets.zero,leading:const Icon(Icons.font_download_outlined),
          title:Text(systemFace944??avsMessage822(context,'gui.e7f8bae1034bbaff'),maxLines:2),trailing:systemFace944==null?null:
            IconButton(icon:const Icon(Icons.close),tooltip:avsMessage822(context,'gui.7d0b65b06f536c27'),onPressed:()=>setState(()=>systemFace944=null)),
          onTap:()async{
            final picked=await showDialog<String>(context:context,builder:(_)=>const _CaptionFontPicker944());
            if(picked!=null&&mounted)setState(()=>systemFace944=picked);
          }),
        if(systemFace944!=null)FutureBuilder<String?>(future:loadCaptionSystemFont944(systemFace944!),builder:(_,state)=>
          state.connectionState==ConnectionState.done&&!state.hasData?Text(avsMessage822(context,'gui.ad7d4ec56247cc5f')):const SizedBox.shrink()),
        step945(avsMessage822(context,'gui.d5fb66b928f501a9'),weight,0,8,(v)=>weight=v),step945(avsMessage822(context,'gui.f7463a8dedec613d'),size,18,120,(v)=>size=v),
        DropdownButtonFormField<int>(initialValue:align,decoration:InputDecoration(labelText:avsMessage822(context,'gui.39e065c7c3af37db')),
          items:[for(final (i,s) in [avsMessage822(context,'gui.eaaadf729fa7f2d2'),avsMessage822(context,'gui.f80edaae1bcce256'),avsMessage822(context,'gui.4aa0e41f00c58bda')].indexed)DropdownMenuItem(value:i,child:Text(s))],onChanged:(v)=>setState(()=>align=v??1)),
        step945(avsMessage822(context,'gui.4ac3ecfdc8c07531'),tracking945,-40,40,(v)=>tracking945=v),
        step945(avsMessage822(context,'gui.eeb2ebe6de8cff44'),spacing,80,220,(v)=>spacing=v),
      ],
      if(section945==1)...[
        SwitchListTile(title:Text(avsMessage822(context,'gui.5a6e29c37f760bc3')),value:fill945,onChanged:(v)=>setState(()=>fill945=v)),
        if(fill945)...[swatch(textColor,avsMessage822(context,'gui.e7ad70fd7c40b58f')),step945(avsMessage822(context,'gui.4c190f8926ba2c8c'),textAlpha944,0,100,(v)=>textAlpha944=v),
          SwitchListTile(title:Text(avsMessage822(context,'gui.5b8552ba178fadd6')),value:hasGrad,onChanged:(v)=>setState(()=>hasGrad=v)),
          if(hasGrad)...[swatch(end,avsMessage822(context,'gui.b52b5572097a591c')),step945(avsMessage822(context,'gui.dd99e807ffcccd26'),gradientAngle944,0,359,(v)=>gradientAngle944=v),
            step945(avsMessage822(context,'gui.670ec04d815a94c4'),rampOffset,-100,100,(v)=>rampOffset=v)]],
        step945(avsMessage822(context,'gui.2ff9d239f2d6972d'),line,0,12,(v)=>line=v),
        if(line>0)...[swatch(outline,avsMessage822(context,'gui.87675ecb9698906a')),
          DropdownButtonFormField<int>(initialValue:edgeMode,decoration:InputDecoration(labelText:avsMessage822(context,'gui.54efdb5832762192')),
            items:[for(final (i,s) in [avsMessage822(context,'gui.180debd44276a199'),avsMessage822(context,'gui.f80edaae1bcce256'),avsMessage822(context,'gui.6d6d7c4a8d724dff')].indexed)DropdownMenuItem(value:i,child:Text(s))],
            onChanged:(v)=>setState((){edgeMode=v??0;outside=edgeMode==0;}))],
        step945(avsMessage822(context,'gui.509448256d7e6cd8'),second,0,18,(v)=>second=v),
        if(second>0)swatch(outlineTwo,avsMessage822(context,'gui.8780605b3e23d1ce')),
        SwitchListTile(title:Text(avsMessage822(context,'gui.a8606a2a412680e4')),value:hasBg,onChanged:(v)=>setState(()=>hasBg=v)),
        if(hasBg)...[swatch(background,avsMessage822(context,'gui.ef17a8a4c301e80d')),step945(avsMessage822(context,'gui.4ee8335940090d35'),opacity,0,100,(v)=>opacity=v),
          step945(avsMessage822(context,'gui.841344c28f3b3e26'),padding945,0,48,(v)=>padding945=v),step945(avsMessage822(context,'gui.a3709017397c4c1c'),radius945,0,48,(v)=>radius945=v)],
        step945(avsMessage822(context,'gui.19c2d6bb2a10d320'),shadowDist,0,80,(v)=>shadowDist=v),step945(avsMessage822(context,'gui.de27e838583d500a'),shadowBlur,0,32,(v)=>shadowBlur=v),
        if(shadowDist>0||shadowBlur>0)...[swatch(shadow,avsMessage822(context,'gui.ef2fb47d63e1aff7')),step945(avsMessage822(context,'gui.70b3a87cfe2d51cf'),shadowAngle,0,359,(v)=>shadowAngle=v),
          step945(avsMessage822(context,'gui.567c4b619f22a8d2'),shadowAlpha,0,100,(v)=>shadowAlpha=v)],
      ],
      if(section945==2)...[
        DropdownButtonFormField<int>(initialValue:anchor,decoration:InputDecoration(labelText:avsMessage822(context,'gui.f3263d0a78a07857')),
          items:[for(final (i,s) in [avsMessage822(context,'gui.815f1795fa7a1fc1'),avsMessage822(context,'gui.f80edaae1bcce256'),avsMessage822(context,'gui.647c57cad1a5ebec')].indexed)DropdownMenuItem(value:i,child:Text(s))],onChanged:(v)=>setState(()=>anchor=v??2)),
        step945(avsMessage822(context,'gui.f55446bc7c0745e6'),margin,0,200,(v)=>margin=v),
        step945(avsMessage822(context,'gui.11ab58bae372ee9f'),positionX,-512,512,(v)=>positionX=v),step945(avsMessage822(context,'gui.c37c03e3d653ae9c'),positionY,-512,512,(v)=>positionY=v),
        step945(avsMessage822(context,'gui.74daf008e2f25392'),scale945,25,300,(v)=>scale945=v),step945(avsMessage822(context,'gui.c4e62a05ad248d83'),rotation945,-180,180,(v)=>rotation945=v),
        step945(avsMessage822(context,'gui.59a7955fb580e781'),opacity945,0,100,(v)=>opacity945=v),
      ],
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:Text(avsMessage822(context,'gui.68f563da140e772e'))),
      FilledButton(onPressed:style==null||widget.requireName&&n.isEmpty?null:()=>Navigator.pop(context,style),child:Text(avsMessage822(context,'gui.80b89d5ebaad6bbf')))]);
  }
}

class _CaptionFontPicker944 extends StatefulWidget{
  const _CaptionFontPicker944();
  @override State<_CaptionFontPicker944> createState()=>_CaptionFontPickerState944();
}
class _CaptionFontPickerState944 extends State<_CaptionFontPicker944>{
  String filter='';
  @override Widget build(BuildContext context){return AlertDialog(title:Text(avsMessage822(context,'gui.20b3700fee7353b8')),
    content:SizedBox(width:420,height:360,child:Column(children:[
      TextField(autofocus:true,decoration:InputDecoration(prefixIcon:const Icon(Icons.search),hintText:avsMessage822(context,'gui.4886d7f3a0bc88ae')),
        onChanged:(v)=>setState(()=>filter=v.toLowerCase().trim())),
      Expanded(child:FutureBuilder<List<CaptionInstalledFace944>>(future:installedCaptionFonts944(),builder:(context,snapshot){
        if(!snapshot.hasData)return const Center(child:CircularProgressIndicator());
        final faces=snapshot.data!.where((f)=>captionFaceName944(f).toLowerCase().contains(filter)).toList();
        if(faces.isEmpty)return Center(child:Text(avsMessage822(context,'gui.d58e50e85c6d8a4a')));
        return ListView.builder(itemCount:faces.length,itemBuilder:(ctx,index){
          final f=faces[index],name=captionFaceName944(faces[index]);
          return ListTile(dense:true,title:Text(f.family),subtitle:Text(f.style),onTap:()async{
            if(await loadCaptionSystemFont944(name)!=null&&context.mounted)Navigator.pop(context,name);
          });
        });
      })),
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:Text(avsMessage822(context,'gui.603bc62f3f34e958')))]);}
}

class _CaptionCanvasPreview945 extends StatefulWidget {
 const _CaptionCanvasPreview945({required this.style,required this.text});
 final SubtitleStyle827 style;final String text;
 @override State<_CaptionCanvasPreview945> createState()=>_CaptionCanvasPreviewState945();
}
class _CaptionCanvasPreviewState945 extends State<_CaptionCanvasPreview945> {
 Uint8List? image;
 int generation=0;
 @override void initState(){super.initState();render();}
 @override void didUpdateWidget(covariant _CaptionCanvasPreview945 old){
   super.didUpdateWidget(old);if(old.style.name!=widget.style.name||old.text!=widget.text)render();
 }
 Future<void> render()async{
   final ticket=++generation;
   await Future<void>.delayed(const Duration(milliseconds:90));
   if(!mounted||ticket!=generation)return;
   try{
     final result=await rasterCaption945(widget.text,style827:widget.style,compact:true);
     if(mounted&&ticket==generation)setState(()=>image=result);
   }catch(_){if(mounted&&ticket==generation)setState(()=>image=null);}
 }
 @override Widget build(BuildContext context)=>ColoredBox(color:const Color(0xff262932),
   child:SizedBox(height:120,width:double.infinity,
     child:image==null?const Center(child:Icon(Icons.subtitles_outlined,color:Colors.white54)):Image.memory(image!,gaplessPlayback:true,fit:BoxFit.contain)));
}
