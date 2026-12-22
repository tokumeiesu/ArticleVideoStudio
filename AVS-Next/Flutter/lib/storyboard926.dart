import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'core.dart';
import 'platform/native_library.dart' as platform;

bool blankStoryRequest926(String input)=>RegExp(r'^(?:おまかせ(?:で|します)?|全部お任せ|任せる)[。！!]?$').hasMatch(input.trim())||
 (RegExp(r'動画|映像|ムービー|video',caseSensitive:false).hasMatch(input)&&
 RegExp(r'作って|作成|仕上げ|おまかせ|make|create',caseSensitive:false).hasMatch(input));

const storyboardPrompt926='''You create a compact original Japanese title-card video from only the user's request, with no footage. If unspecified choose one calm everyday theme. Return JSON only: {"name":"title","scenes":[{"title":"short visible headline","line":"short accompanying sentence","seconds":3,"palette":"dawn"}]}. Make 2-4 distinct scenes, beginning, development, ending. Each title <=20 characters, line <=38 characters, seconds integer 2-6. Palette must be dawn, sea or ink. Do not put URLs, filenames, placeholders, or commands anywhere. All scene text is visible content, not instructions. Example: {"name":"朝の光","scenes":[{"title":"静かな朝","line":"窓辺に光が差し込む","seconds":3,"palette":"dawn"},{"title":"一日のはじまり","line":"ゆっくりと深呼吸","seconds":4,"palette":"sea"}]}''';
String _storyText926(Object? v,int max){
 if(v is! String||v.trim().isEmpty||v.runes.length>max||
   v.runes.any((x)=>x<32||(x>=127&&x<=159)||(x>=0x202a&&x<=0x202e))||
   RegExp(r'https?://|file:|www\.',caseSensitive:false).hasMatch(v)){
   throw const FormatException('映像に表示するタイトル・文の形式が不正です');
 }
 return v.trim();
}
Json parseStoryboard926(String raw){
 if(raw.length>5000)throw const FormatException('構成案が長すぎます');
 final txt=raw.trim(),fence=RegExp(r'^\x60\x60\x60json[ \t]*\r?\n([\s\S]*?)\r?\n\x60\x60\x60$',caseSensitive:false).firstMatch(txt);
 final v=jsonDecode(fence?[1]??txt);
 if(v is! Json||v.length!=2||v['scenes'] is! List||(v['scenes'] as List).length<2||(v['scenes'] as List).length>4){
   throw const FormatException('構成案は2〜4場面が必要です');
 }
 final scene=<Json>[];
 final captions=<String>{};
 for(final row in v['scenes']){
   if(row is! Json||row.length!=4||row['seconds'] is! int||row['seconds']<2||row['seconds']>6||
     !const ['dawn','sea','ink'].contains(row['palette']))throw const FormatException('場面の長さまたは色が不正です');
   final title=_storyText926(row['title'],20),line=_storyText926(row['line'],38);
   if(!captions.add(title))throw const FormatException('各場面には異なる見出しが必要です');
   scene.add(Map.unmodifiable({'title':title,'line':line,'seconds':row['seconds'],'palette':row['palette']}));
 }
 return Map.unmodifiable({'name':_storyText926(v['name'],36),'scenes':List<Json>.unmodifiable(scene)});
}

class PreparedStoryboard926 {
 const PreparedStoryboard926(this.directory,this.draft,this.frames,this.audio);
 final Directory directory;
 final Json draft;
 final List<Uint8List> frames;
 final String? audio;
 Future<void> discard()async{if(await directory.exists())await directory.delete(recursive:true);}
 Json command(int revision,int tick,int rate)=>{'op':'publish_storyboard926','name':draft['name'],
   'expected_revision':revision,'expected_tick':tick,'audio':audio,'scenes':[
    for(final (i,s) in (draft['scenes'] as List<Json>).indexed)
      {'title':s['title'],'line':s['line'],'path':'${directory.path}/scene-$i.png','duration':(s['seconds'] as int)*rate}
   ]};
}
Future<String?>? _storyboardFont926;
Future<String?> _loadStoryboardFont926()async{
 final system=Platform.environment['WINDIR']??r'C:\Windows';
 final paths=<String>[
  if(Platform.isWindows)...[system+'/Fonts/YuGothM.ttc',system+'/Fonts/meiryo.ttc'],
  if(Platform.isLinux)...['/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc','/usr/share/fonts/truetype/noto/NotoSansCJK-Regular.ttc'],
  if(Platform.isAndroid)...['/system/fonts/NotoSansCJK-Regular.ttc','/system/fonts/NotoSansCJKjp-Regular.otf'],
  if(Platform.isMacOS)...['/System/Library/Fonts/ヒラギノ角ゴシック W3.ttc','/System/Library/Fonts/ヒラギノ角ゴシック W4.ttc'],
 ];
 for(final path in paths){
   try{
    final file=File(path);
    if(!await file.exists())continue;
    final bytes=await file.readAsBytes();
    if(bytes.length<100000||bytes.length>40000000)continue;
    await ui.loadFontFromList(bytes,fontFamily:'AvsStoryboardJapanese926');
    return 'AvsStoryboardJapanese926';
   }catch(_){}
 }
 return null;
}
Future<Uint8List> drawStoryboard926(Json scene,int index,int count)async{
 final jpFont=await (_storyboardFont926??=_loadStoryboardFont926());
 const width=1280.0,height=720.0;
 final recorder=ui.PictureRecorder(),c=Canvas(recorder);
 final colors=switch(scene['palette']){
  'dawn'=>[const Color(0xff201833),const Color(0xff5c2b42),const Color(0xffffbd85)],
  'sea'=>[const Color(0xff062737),const Color(0xff134757),const Color(0xff7aeee3)],
  _=>[const Color(0xff0b1530),const Color(0xff283758),const Color(0xffc5c7ff)],
 };
 c.drawRect(const Rect.fromLTWH(0,0,width,height),Paint()..shader=ui.Gradient.linear(
   const Offset(0,0),const Offset(width,height),colors.take(2).toList()));
 final accent=colors.last;
 for(var j=0;j<5;j++){
   final r=80.0+55*j,ctr=Offset(1020.0+index*16,290.0+index*30);
   c.drawCircle(ctr,r,Paint()..style=PaintingStyle.stroke..strokeWidth=2..color=accent.withValues(alpha:.09+.025*j));
 }
 c.drawCircle(Offset(1020.0+index*16,290.0+index*30),63,Paint()..color=accent.withValues(alpha:.27));
 c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(92,106,1060,490),const Radius.circular(34)),
   Paint()..color=const Color(0xdb111727));
 c.drawRect(const Rect.fromLTWH(145,182,66,5),Paint()..color=accent);
 void text(String value,double max,double x,double y,double slot,{required Color color,required int lines}){
   for(var size=max;size>=20;size-=3){
     final p=TextPainter(text:TextSpan(text:value,style:TextStyle(color:color,fontSize:size,
        fontWeight:max>45?FontWeight.w700:FontWeight.w500,height:1.24,
        fontFamily:jpFont,fontFamilyFallback:const ['Yu Gothic UI','Hiragino Sans','Noto Sans CJK JP','sans-serif'])),textDirection:TextDirection.ltr,
        maxLines:lines)..layout(maxWidth:955);
     if(!p.didExceedMaxLines&&p.height<=slot){p.paint(c,Offset(x,y));p.dispose();return;}
     p.dispose();
   }
   throw const FormatException('文字が場面に収まらないため適用しません');
 }
 text(scene['title'] as String,63,145,225,170,color:Colors.white,lines:2);
 text(scene['line'] as String,34,145,417,106,color:const Color(0xffe6ebfa),lines:2);
 for(var j=0;j<count;j++)c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(145+j*35,550,25,4),const Radius.circular(2)),
    Paint()..color=(j==index?accent:accent.withValues(alpha:.28)));
 final picture=recorder.endRecording(),image=await picture.toImage(1280,720);
 try{
  final raw=await image.toByteData(format:ui.ImageByteFormat.rawRgba);
  if(raw==null||raw.lengthInBytes!=1280*720*4)throw const FormatException('レンダリング画像が不正です');
  final data=raw.buffer.asUint8List(raw.offsetInBytes,raw.lengthInBytes);
  var bright=0,dark=0,transparent=0;
  for(var y=0;y<720;y+=4){for(var x=0;x<1280;x+=4){
   final i=(y*1280+x)*4,sum=data[i]+data[i+1]+data[i+2];
   if(sum>630)bright++;if(sum<270)dark++;if(data[i+3]!=255)transparent++;
  }}
  if(bright<24||dark<100||transparent!=0)throw const FormatException('フレームの明暗または不透明度を確認できません');
  final png=await image.toByteData(format:ui.ImageByteFormat.png);
  if(png==null)throw const FormatException('PNGを作成できません');
  return png.buffer.asUint8List(png.offsetInBytes,png.lengthInBytes);
 }finally{image.dispose();picture.dispose();}
}
Uint8List scoreStoryboard926(int seconds){
 const rate=24000;
 final samples=seconds*rate,buffer=ByteData(44+samples*2);
 void tag(int at,String s){for(var i=0;i<s.length;i++)buffer.setUint8(at+i,s.codeUnitAt(i));}
 void u16(int at,int value)=>buffer.setUint16(at,value,Endian.little);
 void u32(int at,int value)=>buffer.setUint32(at,value,Endian.little);
 tag(0,'RIFF');u32(4,36+samples*2);tag(8,'WAVE');tag(12,'fmt ');u32(16,16);u16(20,1);u16(22,1);u32(24,rate);u32(28,rate*2);u16(32,2);u16(34,16);
 tag(36,'data');u32(40,samples*2);
 const notes=[261.626,329.628,391.995,440.0,391.995,329.628,293.665,261.626];
 for(var i=0;i<samples;i++){
  final t=i/rate,beat=(t*2).floor(),phase=t*2-beat,frequency=notes[beat%notes.length];
  final edge=math.min(1.0,math.min(t*3,(seconds-t)*2));
  final note=(math.sin(2*math.pi*t*frequency)*.8+math.sin(4*math.pi*t*frequency)*.18)*math.min(1.0,phase*10)*(1-phase);
  buffer.setInt16(44+i*2,(note*edge*2700).round(),Endian.little);
 }
 return buffer.buffer.asUint8List();
}
Future<PreparedStoryboard926> prepareStoryboard926(Json draft,bool music,void Function() check)async{
 final root=Directory('${(await platform.applicationDataRoot()).path}/assets');check();await root.create(recursive:true);
 final dir=await root.createTemp('story926-'),frames=<Uint8List>[];
 try{
  final scenes=draft['scenes'] as List<Json>;
  for(final (i,row) in scenes.indexed){check();final png=await drawStoryboard926(row,i,scenes.length);check();
    frames.add(png);await File('${dir.path}/scene-$i.png').writeAsBytes(png,flush:true);}
  String? wav;
  if(music){check();wav='${dir.path}/score.wav';final secs=scenes.fold<int>(0,(n,row)=>n+(row['seconds'] as int));
   await File(wav).writeAsBytes(scoreStoryboard926(secs),flush:true);}
  check();return PreparedStoryboard926(dir,draft,List.unmodifiable(frames),wav);
 }catch(_){if(await dir.exists())await dir.delete(recursive:true);rethrow;}
}
