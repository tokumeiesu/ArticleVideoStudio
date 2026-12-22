import 'dart:typed_data';
import 'caption_appearance945.dart';
import 'dart:math' as math;
import 'installed_caption_fonts944.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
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

String _captionText900(BuildContext c,String ja,String en) =>
    Localizations.localeOf(c).languageCode=='ja' ? ja : en;

String _styleName900(BuildContext c,SubtitleStyle827 style) =>
    _captionText900(c,style.label,switch(style){
      SubtitleStyle827.white=>'Classic White',
      SubtitleStyle827.mint=>'Mint',
      SubtitleStyle827.amber=>'Amber',
      SubtitleStyle827.paper=>'Paper',
      SubtitleStyle827.caution=>'Caution',
       _=>style.label,
    });

SubtitleStyle827 _storedStyle900(Object? key) => SubtitleStyle827.restore(key);

bool _canCommit900(DockServices s) => s.writable&&!s.playing&&s.ai?.busy!=true;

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
    String l(String a,String b)=>_captionText900(context,a,b);
    return ListenableBuilder(listenable:d,builder:(context,_){
      final picked=selectedCaption900(services);
      final readOnly=!_canCommit900(services)||committing;
      final v=text.text.trim(),seconds=_seconds(length.text);
      final rate=(services.project['tick_rate'] as int?)??1000;
      final tick=(services.snapshot['tick'] as int?)??0;
      final valid=v.isNotEmpty&&v.length<=4000&&!v.contains('\u0000');
      return ListView(key:const ValueKey('caption-900-create'),padding:const EdgeInsets.all(10),children:[
        Text(l('テロップ作成','Create caption'),style:Theme.of(context).textTheme.titleMedium),
        const SizedBox(height:4),
        Wrap(spacing:5,runSpacing:0,crossAxisAlignment:WrapCrossAlignment.center,children:[
          SizedBox(width:155,child:TextField(decoration:InputDecoration(isDense:true,prefixIcon:const Icon(Icons.search,size:16),
            hintText:l('字幕を検索','Search captions')),onChanged:(v)=>setState(()=>search942=v.trim().toLowerCase()))),
          if(rootCaptions942(services).isNotEmpty)DropdownButton<String>(value:rootCaptions942(services).any((e)=>e.lane==lane944)?lane944:'',
            items:[DropdownMenuItem(value:'',child:Text(l('全レーン','All tracks'))),
              for(final lane in services.items('lanes').where((e)=>rootCaptions942(services).any((c)=>c.lane==e['id'])))
                DropdownMenuItem(value:lane['id'] as String,child:SizedBox(width:110,child:Text('${lane['name']}',overflow:TextOverflow.ellipsis)))],
            onChanged:(v)=>setState(()=>lane944=v==''?null:v)),
          IconButton(tooltip:'再生ヘッドに追加',icon:const Icon(Icons.add),onPressed:readOnly||!valid||seconds==null?null:
            ()=>_commit(()=>widget.create(context,v,(seconds*rate).round(),d.style),'テロップを追加しました')),
          if(picked!=null)IconButton(tooltip:'選択字幕を削除',icon:const Icon(Icons.delete_outline),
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
            IconButton(tooltip:label,icon:Icon(icon),visualDensity:VisualDensity.compact,onPressed:committing?null:(){
              final next=captionFormatSelection945(text.value,tag);
              if(next==text.value)return;
              text.value=next;d.setText(next.text);_textFocus945.requestFocus();
            }),
        ]),
        TextField(key:const ValueKey('caption-900-text'),controller:text,focusNode:_textFocus945,
          enabled:!committing,minLines:2,maxLines:5,maxLength:4000,
          decoration:InputDecoration(labelText:l('テロップの文章','Caption text'),border:const OutlineInputBorder()),
          onChanged:(value){d.setText(value);setState(()=>notice=null);}),
        Wrap(spacing:12,runSpacing:8,crossAxisAlignment:WrapCrossAlignment.center,children:[
          SizedBox(width:135,child:TextField(key:const ValueKey('caption-900-seconds'),controller:length,
            enabled:!committing,keyboardType:const TextInputType.numberWithOptions(decimal:true),
            decoration:InputDecoration(labelText:l('表示時間（秒）','Duration (s)'),border:const OutlineInputBorder(),
              errorText:seconds==null?l('0.1〜120秒','0.1–120 s'):null),
            onChanged:(value){final parsed=_seconds(value);if(parsed!=null)d.setSeconds(parsed);setState(()=>notice=null);})),
          Text(l('開始：再生ヘッド','Start: playhead')+'  ${(tick/(rate>0?rate:1000)).toStringAsFixed(3)} s',
            key:const ValueKey('caption-900-playhead')),
        ]),
        const SizedBox(height:10),
        const SizedBox(height:6),
        Row(children:[
          Expanded(child:Text(_styleName900(context,d.style),overflow:TextOverflow.ellipsis)),
          TextButton.icon(onPressed:readOnly?null:()async{
            final style=await showDialog<SubtitleStyle827>(context:context,builder:(_)=>_CaptionStyleEditor941(d.style,requireName:false));
            if(context.mounted&&style!=null)d.setStyle(style);
          },icon:const Icon(Icons.tune),label:Text(l('スタイル','Style'))),
        ]),
        if(services.openDock!=null)
          Align(alignment:Alignment.centerLeft,child:TextButton.icon(
            onPressed:()=>services.openDock!('caption_presets900'),
            icon:const Icon(Icons.style_outlined),label:Text(l('テロッププリセットを開く','Open caption presets')))),
        const SizedBox(height:8),
        Wrap(spacing:8,runSpacing:6,children:[
          FilledButton.icon(key:const ValueKey('caption-900-place'),
            onPressed:readOnly||!valid||seconds==null||rate<=0?null:()=>_commit(
              ()=>widget.create(context,v,(seconds*rate).round().clamp(1,3600000000).toInt(),d.style),
              l('再生ヘッドに追加しました','Caption added at the playhead')),
            icon:const Icon(Icons.add),label:Text(l('再生ヘッドに追加','Add at playhead'))),
          if(picked!=null)...[
            OutlinedButton(key:const ValueKey('caption-900-load-selection'),onPressed:committing?null:(){
              final value=picked['text'];
              if(value is String){d.setText(value);d.setStyle(_storedStyle900(picked['style900']));}
            },child:Text(l('選択テロップを読み込む','Load selected caption'))),
            OutlinedButton(key:const ValueKey('caption-900-replace-selection'),
              onPressed:readOnly||!valid||!services.transfers.editable(picked['id'] as String)?null:()=>_commit(
                ()=>widget.restyle(context,v,d.style),l('選択テロップを更新しました','Selected caption updated')),
              child:Text(l('選択テロップに適用','Update selected caption'))),
          ],
        ]),
        for(final cue in rootCaptions942(services).where((c)=>c.id==picked?['id']))...[
          Wrap(children:[
            if(services.openDock!=null)TextButton.icon(onPressed:committing||services.playing?null:(){
              services.transport.seek(cue.start);services.select(cue.id,false);services.openDock!('プレイビュー');
              if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content:Text('プレイビューで字幕をドラッグして移動し、ハンドルで拡大・縮小できます。')));
            },icon:const Icon(Icons.open_with),label:const Text('プレイビューで配置')),
            TextButton(onPressed:readOnly?null:()=>_commit(()=>retimeCaption942(context,cue.id,cue.start,cue.duration),
              l('字幕の時刻設定を終了','Caption time editing finished')),child:const Text('開始・終了を編集')),
            TextButton(onPressed:readOnly||tick<=cue.start||tick>=cue.start+cue.duration?null:()=>_commit(()async{
              services.execute({'op':'split','ids':[cue.id],'tick':tick,'expected_revision':services.snapshot['revision']});
            },l('字幕を分割しました','Caption split')),child:const Text('再生位置で分割')),
          ]),
        ],
        _CaptionCanvasPreview945(style:d.style,text:v.isEmpty?l('テロップ見本','Caption sample'):v),
        const Divider(),
        Wrap(spacing:6,children:[
          TextButton.icon(onPressed:readOnly?null:()=>_commit(()=>importCaptions942(context,d),l('字幕を読み込みました','Captions imported')),
            icon:const Icon(Icons.file_open_outlined),label:const Text('SRT / WebVTT 読み込み')),
          if(((services.snapshot['selection'] as List?)??[]).length>1)TextButton(onPressed:readOnly?null:()=>_commit(
            ()=>mergeCaptions942(context,d),l('選択字幕を結合しました','Selected captions merged')),child:const Text('選択字幕を結合')),
          TextButton(onPressed:committing?null:()=>_commit(()=>exportCaptions942(context,vtt:false),l('字幕書き出し処理を終了','Caption export finished')),child:const Text('SRT 書き出し')),
          TextButton(onPressed:committing?null:()=>_commit(()=>exportCaptions942(context,vtt:true),l('字幕書き出し処理を終了','Caption export finished')),child:const Text('WebVTT 書き出し')),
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
    final style=await showDialog<SubtitleStyle827>(context:context,builder:(_)=>_CaptionStyleEditor941(existing));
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
    String l(String a,String b)=>_captionText900(context,a,b);
    return ListenableBuilder(listenable:d,builder:(context,_){
      final selected=selectedCaption900(services),savedText=selected?['text'];
      return ListView(key:const ValueKey('caption-900-presets'),padding:const EdgeInsets.all(10),children:[
        Text(l('テロッププリセット','Caption presets'),style:Theme.of(context).textTheme.titleMedium),
        const SizedBox(height:4),
        Text(l('作成ドックの下書きにスタイルを選びます。クリップには「適用」を押したときだけ反映されます。',
           'Choose a style for the draft. A clip changes only when you press Apply.')),
        Align(alignment:Alignment.centerLeft,child:OutlinedButton.icon(onPressed:committing?null:()=>_create(d),
          icon:const Icon(Icons.add),label:Text(l('プリセットを作成','Create preset')))),
        if(presets.any((x)=>x.name==d.style.name))
          Wrap(children:[
            TextButton.icon(onPressed:committing?null:()=>_create(d,presets.firstWhere((x)=>x.name==d.style.name)),
              icon:const Icon(Icons.edit),label:Text(l('選択プリセットを編集','Edit selected preset'))),
            TextButton.icon(onPressed:committing?null:() async{
              final chosen=d.style.name;
              final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(l('プリセットを削除','Delete preset')),
                content:Text(l('既存のクリップは変わりません。','Existing captions remain unchanged.')),
                actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(l('取消','Cancel'))),
                  TextButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(l('削除','Delete')))]));
              if(ok!=true||!mounted)return;
              try{
                final file=await _file(),remaining=presets.where((x)=>x.name!=chosen).toList();
                final stage=File(file.path+'.tmp');
                await stage.writeAsString(jsonEncode([for(final p in remaining){'id':p.name,'name':p.label}]),flush:true);await stage.rename(file.path);
                if(mounted){setState(()=>presets.removeWhere((x)=>x.name==chosen));d.setStyle(SubtitleStyle827.white);}
              }catch(e){if(mounted)setState(()=>notice='$e');}
            },icon:const Icon(Icons.delete_outline),label:Text(l('選択プリセットを削除','Delete selected preset'))),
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
                      Expanded(child:_CaptionSample900(style:style,text:l('テロップ','Caption'))),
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
                if(mounted)setState(()=>notice=l('選択テロップにスタイルを適用しました','Style applied to the selected caption'));}
              catch(e){if(mounted)setState((){failed=true;notice=e.toString();});}
              finally{if(mounted)setState(()=>committing=false);}
            },icon:const Icon(Icons.brush_outlined),label:Text(l('選択テロップにスタイルを適用','Apply style to selected caption')))),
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
      errorText:color(ctl)==null?'6桁の16進数を指定':null,prefixIcon:Icon(Icons.circle,color:color(ctl))));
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
    return AlertDialog(title:const Text('テロッププリセットを作成'),content:SizedBox(width:420,child:ListView(shrinkWrap:true,children:[
      if(style!=null)_CaptionCanvasPreview945(style:style,text:'テロップ  Aa'),
      Wrap(spacing:6,children:[for(final (i,label) in ['文字','外観','変形'].indexed)
        ChoiceChip(label:Text(label),selected:section945==i,onSelected:(_)=>setState(()=>section945=i))]),
      if(widget.requireName)TextField(controller:name,maxLength:48,onChanged:(_)=>setState((){}),decoration:const InputDecoration(labelText:'プリセット名')),
      if(section945==0)...[
        DropdownButtonFormField<int>(initialValue:font,decoration:const InputDecoration(labelText:'フォント'),
          items:[for(final (i,s) in ['標準','ゴシック系','明朝系','等幅'].indexed)DropdownMenuItem(value:i,child:Text(s))],
          onChanged:(v)=>setState((){font=v??0;systemFace944=null;})),
        ListTile(dense:true,contentPadding:EdgeInsets.zero,leading:const Icon(Icons.font_download_outlined),
          title:Text(systemFace944??'インストール済みフォントを選ぶ',maxLines:2),trailing:systemFace944==null?null:
            IconButton(icon:const Icon(Icons.close),tooltip:'標準フォントに戻す',onPressed:()=>setState(()=>systemFace944=null)),
          onTap:()async{
            final picked=await showDialog<String>(context:context,builder:(_)=>const _CaptionFontPicker944());
            if(picked!=null&&mounted)setState(()=>systemFace944=picked);
          }),
        if(systemFace944!=null)FutureBuilder<String?>(future:loadCaptionSystemFont944(systemFace944!),builder:(_,state)=>
          state.connectionState==ConnectionState.done&&!state.hasData?const Text('フォントが見つからないため標準書体で描画します。'):const SizedBox.shrink()),
        step945('文字の太さ',weight,0,8,(v)=>weight=v),step945('文字サイズ px',size,18,120,(v)=>size=v),
        DropdownButtonFormField<int>(initialValue:align,decoration:const InputDecoration(labelText:'文字揃え'),
          items:[for(final (i,s) in ['左','中央','右'].indexed)DropdownMenuItem(value:i,child:Text(s))],onChanged:(v)=>setState(()=>align=v??1)),
        step945('字間 (1/1000 em)',tracking945,-40,40,(v)=>tracking945=v),
        step945('行間 %',spacing,80,220,(v)=>spacing=v),
      ],
      if(section945==1)...[
        SwitchListTile(title:const Text('塗り'),value:fill945,onChanged:(v)=>setState(()=>fill945=v)),
        if(fill945)...[swatch(textColor,'塗りの色'),step945('塗りの不透明度 %',textAlpha944,0,100,(v)=>textAlpha944=v),
          SwitchListTile(title:const Text('線形グラデーション'),value:hasGrad,onChanged:(v)=>setState(()=>hasGrad=v)),
          if(hasGrad)...[swatch(end,'グラデーションの終端色'),step945('角度 °',gradientAngle944,0,359,(v)=>gradientAngle944=v),
            step945('グラデーションの位置 %',rampOffset,-100,100,(v)=>rampOffset=v)]],
        step945('縁取り 1 px',line,0,12,(v)=>line=v),
        if(line>0)...[swatch(outline,'縁取り 1 色'),
          DropdownButtonFormField<int>(initialValue:edgeMode,decoration:const InputDecoration(labelText:'縁取り 1 の位置'),
            items:[for(final (i,s) in ['外側','中央','内側'].indexed)DropdownMenuItem(value:i,child:Text(s))],
            onChanged:(v)=>setState((){edgeMode=v??0;outside=edgeMode==0;}))],
        step945('縁取り 2（外側）px',second,0,18,(v)=>second=v),
        if(second>0)swatch(outlineTwo,'縁取り 2 色'),
        SwitchListTile(title:const Text('背景を付ける'),value:hasBg,onChanged:(v)=>setState(()=>hasBg=v)),
        if(hasBg)...[swatch(background,'背景色'),step945('背景の不透明度 %',opacity,0,100,(v)=>opacity=v),
          step945('背景の余白 px',padding945,0,48,(v)=>padding945=v),step945('背景の角丸 px',radius945,0,48,(v)=>radius945=v)],
        step945('影の距離 px',shadowDist,0,80,(v)=>shadowDist=v),step945('影のぼかし px',shadowBlur,0,32,(v)=>shadowBlur=v),
        if(shadowDist>0||shadowBlur>0)...[swatch(shadow,'影の色'),step945('影の角度 °',shadowAngle,0,359,(v)=>shadowAngle=v),
          step945('影の不透明度 %',shadowAlpha,0,100,(v)=>shadowAlpha=v)],
      ],
      if(section945==2)...[
        DropdownButtonFormField<int>(initialValue:anchor,decoration:const InputDecoration(labelText:'画面内の位置'),
          items:[for(final (i,s) in ['上','中央','下'].indexed)DropdownMenuItem(value:i,child:Text(s))],onChanged:(v)=>setState(()=>anchor=v??2)),
        step945('上下の余白 px',margin,0,200,(v)=>margin=v),
        step945('位置 X px',positionX,-512,512,(v)=>positionX=v),step945('位置 Y px',positionY,-512,512,(v)=>positionY=v),
        step945('拡大率 %',scale945,25,300,(v)=>scale945=v),step945('回転 °',rotation945,-180,180,(v)=>rotation945=v),
        step945('全体の不透明度 %',opacity945,0,100,(v)=>opacity945=v),
      ],
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('取消')),
      FilledButton(onPressed:style==null||widget.requireName&&n.isEmpty?null:()=>Navigator.pop(context,style),child:const Text('保存'))]);
  }
}

class _CaptionFontPicker944 extends StatefulWidget{
  const _CaptionFontPicker944();
  @override State<_CaptionFontPicker944> createState()=>_CaptionFontPickerState944();
}
class _CaptionFontPickerState944 extends State<_CaptionFontPicker944>{
  String filter='';
  @override Widget build(BuildContext context)=>AlertDialog(title:const Text('インストール済みフォント'),
    content:SizedBox(width:420,height:360,child:Column(children:[
      TextField(autofocus:true,decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'フォント名・書体'),
        onChanged:(v)=>setState(()=>filter=v.toLowerCase().trim())),
      Expanded(child:FutureBuilder<List<CaptionInstalledFace944>>(future:installedCaptionFonts944(),builder:(context,snapshot){
        if(!snapshot.hasData)return const Center(child:CircularProgressIndicator());
        final faces=snapshot.data!.where((f)=>captionFaceName944(f).toLowerCase().contains(filter)).toList();
        if(faces.isEmpty)return const Center(child:Text('読み込めるローカルフォントが見つかりません'));
        return ListView.builder(itemCount:faces.length,itemBuilder:(ctx,index){
          final f=faces[index],name=captionFaceName944(faces[index]);
          return ListTile(dense:true,title:Text(f.family),subtitle:Text(f.style),onTap:()async{
            if(await loadCaptionSystemFont944(name)!=null&&context.mounted)Navigator.pop(context,name);
          });
        });
      })),
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('閉じる'))]);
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
