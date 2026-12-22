import 'dart:convert';
import 'midi_docks.dart' show MidiClock;
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'core.dart';
import 'dock_services.dart';
import 'dock_transfer.dart';
import 'platform/native_library.dart' as platform;

enum JizuraTheme833 { paper, kinetic, caution, noir, crimson, blueprint }
enum JizuraTechnique833 { auto, slide, zoom, still, hinge, shutter }
enum JizuraLayout835 { keySplit, center, justify, tile, cross, pill, orbit, lowerThird, manuscript, squeeze, keyFirst, vertical }
const sourceSeed835=20260922;
// JIZURA v0.14.0 J.h (MIT, hakoniwa). Keep unsigned 32-bit lanes,
// avoiding per-process object hash codes and wall-clock random seeds.
int upstreamHash835(int a,int b,[int c=0,int d=0,int e=0]){
 int u(int x)=>x&0xffffffff;
 int h=u(0x9e3779b9^a);
 h=u((h^(h>>16))*0x85ebca6b);h=u(h+(b+0x632be5ab)*0xc2b2ae35);
 h=u((h^(h>>13))*0xc2b2ae35);h=u(h+(c+0x5bd1e995)*0x27d4eb2f);
 h=u((h^(h>>15))*0x165667b1);h=u(h+(d+0x1b873593)*0x85ebca6b);
 h=u((h^(h>>16))*0x27d4eb2f);h=u(h+(e+0x68e31da4)*0x9e3779b1);
 h=u((h^(h>>15))*0x2c1b3c6d);h=u((h^(h>>12))*0x297a2d39);return u(h^(h>>15));
}
({String text,List<String> manual,List<String> emphasis,bool impact}) jizuraNotation835(String row){
 var text=row.split('|').first.trim();
 final bang=text.endsWith('!')&&text.length>1;
 if(bang)text=text.substring(0,text.length-1).trim();
 final emph=<String>[];
 text=text.replaceAllMapped(RegExp(r'\*([^*]+)\*'),(m){emph.add(m[1]!);return m[1]!;});
 final manual=text.contains('/')?text.split('/').map((v)=>v.trim()).where((v)=>v.isNotEmpty).toList():<String>[];
 if(manual.isNotEmpty)text=manual.join(manual.any((m)=>RegExp('[A-Za-z]').hasMatch(m))?' ':'');
 return (text:text,manual:manual,emphasis:emph,impact:bang);
}
const _colors=[
 [Color(0xffeeeae2),Color(0xff202027),Color(0xff137c77)],
 [Color(0xff101325),Color(0xffecfff7),Color(0xff48e8b6)],
 [Color(0xffffd344),Color(0xff241917),Color(0xffcb3b29)],
 [Color(0xff101014),Color(0xfff7f3e9),Color(0xffffb300)],
 [Color(0xffb01437),Color(0xfffff3f5),Color(0xffffb6bc)],
 [Color(0xff2620b8),Color(0xfffbfafa),Color(0xff83dfff)],
];

class JizuraMvState833 extends ChangeNotifier {
 bool enabled=false,restoring835=false,suppressSync835=false;
 String? folder835;
 String status835="";
 void report835(String value){status835=value;notifyListeners();}
 int version=0, variant=0,density=0;
 double motion=1;
 JizuraTechnique833 technique=JizuraTechnique833.auto;
 final cutCounts=<int,int>{};
 JizuraTheme833 theme=JizuraTheme833.paper;
 String recommend837='',style837='';
 Json overrides839={};
 List<Json> cuts839=[];
 void editLine839(int i,Json patch){
  final key=i.toString(),o=overrides839[key];
  overrides839={...overrides839,key:{if(o is Map)...o,...patch}};touch();
 }
 void batchLines839(Iterable<int> lines,Json Function(Json,int) update){
  final next={...overrides839};
  for(final i in lines){final k=i.toString(),old=next[k];next[k]=update(old is Map?Map<String,dynamic>.from(old):{},i);}
  overrides839=next;touch();
 }
 Json? look837;
 int? roll837;
 void recommendOriginal837(){roll837=sourceSeed835+(++variant);touch();}
 void chooseStyle837(String id){
  style837=id;
  theme=JizuraTheme833.values.where((t)=>t.name==id).firstOrNull??theme;
  if(look837!=null){
   look837={...look837!,'style':id,'colors':{...(look837!['colors'] as Map? ?? {}),'enabled':false}};
  }
  roll837=null;touch();
 }

 String? asset,clip;
 int anchor=0;
 ValueChanged<DockTransferReference>? acceptDrag;
 String language='auto';
 void source(String a,String? p,int tick) {asset=a;clip=p;anchor=tick;touch();}
 void setTheme(JizuraTheme833 t) {theme=t; touch();}
 void variation([int direction=1]) {variant=(variant+direction).clamp(0,100000); theme=JizuraTheme833.values[variant%JizuraTheme833.values.length];touch();}
 void setMotion(double value){motion=value;touch();}
 void setDensity(int value){density=value;touch();}
 void setTechnique(JizuraTechnique833 value){technique=value;touch();}
 void setCutCount(int start,int count){if(count==0){cutCounts.remove(start);}else{cutCounts[start]=count;}touch();}
 void touch(){version++;notifyListeners();}
 void reset(){cuts839=[];overrides839={};recommend837="";style837="";look837=null;roll837=null;folder835=null;status835="";asset=null;clip=null;variant=0;density=0;motion=1;technique=JizuraTechnique833.auto;cutCounts.clear();theme=JizuraTheme833.paper;touch();}
}

/// Existing Pool/Timeline payload: never re-target a stale placement/asset,
/// never interpret a whole folder as a sound source.
({Json asset,Json? clip})? jizuraAudioDrop833(DockServices s,DockTransferReference d){
 if(!d.validIn(s.snapshot)||d.referenceKind==TransferReferenceKind.folderAsset)return null;
 final clip=d.referenceKind==TransferReferenceKind.placement?s.items('nodes').where((n)=>n['id']==d.id).firstOrNull:null;
 final id=d.referenceKind==TransferReferenceKind.placement ? (clip?['asset']) : d.id;
 final asset=s.items('assets').where((a)=>a['id']==id).firstOrNull;
 if(asset==null||!['audio','video','midi'].contains(asset['kind']))return null;
 return (asset:asset,clip:clip);
}

class JizuraCut833 {
 const JizuraCut833(this.start,this.duration,this.text,this.index,this.theme,this.pattern,this.motion,this.technique,this.layout,this.seed,this.emphasis,{this.originalPng837});
 final String? originalPng837;
 final int start,duration,index,pattern;
 final String text;
 final JizuraTheme833 theme;
 final double motion;
 final JizuraTechnique833 technique;
 final JizuraLayout835 layout;final int seed;final List<String> emphasis;
 List<Color> get palette=>_colors[theme.index];
 int get settle=>math.max(1,(duration*.26).round()).clamp(1,duration).toInt();
 Json transform(int elapsed){
  final f=(elapsed/settle).clamp(0.0,1.0);
  final p=switch(technique){JizuraTechnique833.auto=>pattern,JizuraTechnique833.slide=>pattern%2,
   JizuraTechnique833.zoom=>2,JizuraTechnique833.still=>3,JizuraTechnique833.hinge=>4,JizuraTechnique833.shutter=>5};
  final x=switch(p){0=>-.17,1=>.17,_=>0.0};
  final y=p==2 ? .2:p==4?-.25:0.0, zoom=p==2 ? .72:p==5?1.20:1.0,spin=p==0?-5.0:p==1?5.0:p==4?-17.0:0.0;
  final amount=p==3?0.0:motion*(1-f);
  return {'x':x*amount,'y':y*amount,'scale':1+(zoom-1)*amount,'rotation':spin*amount,'opacity':1-.85*amount};
 }
 List<Json> get keys=>[{'tick':0,'transform':transform(0)},{'tick':settle,'transform':transform(settle)}];
}

/// Native counterpart to makeCut/splitCut + the omakase theme/motion choice:
/// deterministic timed phrase cuts, coordinated layout, palette, and motion.
/// Track positions remain the user's song/lyrics positions, not a second clock.
List<JizuraCut833> planJizura833(List<Json> rows,int rate,JizuraMvState833 mv){
 if(rate<=0)return const [];
 final cuts=<JizuraCut833>[];
 for(final r in rows.take(200)){
  final note=jizuraNotation835(r['text'] as String),text=note.text,start=r['start'] as int,d=r['duration'] as int;
  if(text.isEmpty||d<1)continue;
  final pieces=note.manual.isNotEmpty?note.manual:text.split(RegExp(r'(?<=[、。！？!?])\s*|\s+')).where((e)=>e.isNotEmpty).toList();
  final groups=<String>[];
  final limit=math.max(1,math.min(3,d~/math.max(1,rate~/3)));
  final fixed=mv.cutCounts[start]??mv.density;
  final n=fixed>0?math.min(fixed,limit):math.min(limit,math.max(1,pieces.length));
  if(n>1&&pieces.length>=n){
   for(var i=0;i<n;i++){groups.add(pieces.sublist(i*pieces.length~/n,(i+1)*pieces.length~/n).join(' '));}
  }else{for(var i=0;i<n;i++){groups.add(text);}}
  for(var i=0;i<groups.length;i++){
   final n=cuts.length,a=d*i~/groups.length,b=d*(i+1)~/groups.length;
   final seed=upstreamHash835(sourceSeed835,mv.variant,n+1,mv.theme.index);
   final layout=JizuraLayout835.values[seed%JizuraLayout835.values.length];
   cuts.add(JizuraCut833(start+a,b-a,groups[i],n,mv.theme,(n+mv.variant)%3,mv.motion,mv.technique,layout,seed,note.emphasis));

  }
 }
 return cuts;
}

/// Preserve the upstream identifiers and seconds in metadata; the native renderer
/// maps supported layouts explicitly and still quantizes time to the AVS clock.
List<JizuraCut833> originalCuts836(Json plan,int rate,JizuraMvState833 mv){
 final out=<JizuraCut833>[];
 final frames=plan['_frames'] as List?;
 for(final raw in (plan['cuts'] as List).take(600)){
  if(raw is! Map||raw['start'] is! num||raw['end'] is! num||raw['text'] is! String)continue;
  final a=(raw['start'] as num)*rate,b=(raw['end'] as num)*rate,t=(raw['text'] as String).trim();
  if(!a.isFinite||!b.isFinite||a<0||b<=a||t.isEmpty)continue;
  final start=a.round(),duration=b.round()-start;
  if(duration<1)continue;
  final layout=switch(raw['layout']){
   'tyKeySplit'=>JizuraLayout835.keySplit,'tyJustify'=>JizuraLayout835.justify,
   'tile'=>JizuraLayout835.tile,'tyCross'=>JizuraLayout835.cross,
   'pill'=>JizuraLayout835.pill,'orbit'=>JizuraLayout835.orbit,
   'lowerThird'=>JizuraLayout835.lowerThird,'genkou'=>JizuraLayout835.manuscript,
   'condensed'=>JizuraLayout835.squeeze,'dropCap'=>JizuraLayout835.keyFirst,
   'vcols'=>JizuraLayout835.vertical,_=>JizuraLayout835.center,
  };
  final technique=switch(raw['enter']){
   'cut'=>JizuraTechnique833.still,'knHingeDrop'=>JizuraTechnique833.hinge,
   'shutter'=>JizuraTechnique833.shutter,'slideL'||'slideR'=>JizuraTechnique833.slide,
   _=>JizuraTechnique833.auto,
  };
  final index=out.length,seed=upstreamHash835(sourceSeed835,mv.variant,index,mv.theme.index);
  out.add(JizuraCut833(start,duration,t,index,mv.theme,index%3,mv.motion,technique,layout,seed,const [],
   originalPng837:frames!=null&&raw['index'] is int&&raw['index']<frames.length?frames[raw['index']] as String?:null));
 }
 return out..sort((a,b)=>a.start.compareTo(b.start));
}

JizuraCut833? currentJizura833(List<JizuraCut833> cuts,int tick){
 var a=0,b=cuts.length;
 while(a<b){final m=(a+b)~/2;if(cuts[m].start<=tick){a=m+1;}else{b=m;}}
 if(a==0)return null;final c=cuts[a-1];return tick<c.start+c.duration?c:null;
}

void _background833(Canvas c,JizuraCut833 s){
 final p=s.palette,pick=Paint()..color=p[0];c.drawRect(const Rect.fromLTWH(0,0,1280,720),pick);
 pick.color=p[2].withValues(alpha:.19);
 if(s.theme==JizuraTheme833.kinetic){
  for(var i=0;i<5;i++){c.drawCircle(Offset(1050+i*32.0,110.0+i*30),138-i*12.0,pick);}
 }else if(s.theme==JizuraTheme833.caution){
  c.save();c.translate(945,15);c.rotate(.31);for(var i=0;i<6;i++){c.drawRect(Rect.fromLTWH(i*42.0,-120,20,960),pick);}c.restore();
 }else{
  for(var i=0;i<5;i++){c.drawLine(Offset(40,135+i*110),Offset(1240,135+i*110),pick..strokeWidth=1.5);}
 }
 if(s.theme==JizuraTheme833.noir||s.theme==JizuraTheme833.kinetic){
  for(var i=0;i<36;i++){
   final u=upstreamHash835(s.seed,i,14),v=upstreamHash835(s.seed,i,31);
   final x=60.0+(u%1160),y=30.0+(v%660);
   c.drawCircle(Offset(x,y),2+(u%5)*.36,Paint()..color=p[2].withValues(alpha:.2+(v%50)/100));
   final line=Paint()..strokeWidth=.7..color=p[2].withValues(alpha:.19);
   c.drawLine(Offset(x,y),Offset(x-1.0,y+12.0+(v%11)),line);
  }
 }
 final accent=Paint()..color=p[2];c.drawRect(const Rect.fromLTWH(52,54,180,7),accent);
 c.drawRect(Rect.fromLTWH(52,660,70.0*(1+s.index%8),6),accent);
}

void _foreground833(Canvas c,JizuraCut833 s){
 final p=s.palette, glyphs=s.text.runes.map(String.fromCharCode).toList();
 void text(String t,double x,double y,double font,{Color? color,double width=1080,
   TextAlign align=TextAlign.center,bool stripes=false}){
   if(t.isEmpty)return;
   final q=TextPainter(textDirection:TextDirection.ltr,textAlign:align,maxLines:3,ellipsis:'…');
   try{
    q.text=TextSpan(text:t,style:TextStyle(fontSize:font,fontWeight:FontWeight.w900,height:1.02,color:color??p[1]));
    q.layout(maxWidth:width);
    final left=align==TextAlign.center?x-q.width/2:align==TextAlign.right?x-q.width:x;
    if(!stripes)q.paint(c,Offset(left,y));
    if(stripes){
     final r=Rect.fromLTWH(left,y,q.width,q.height);
     c.saveLayer(r,Paint());
     q.paint(c,Offset(left,y));
     final mask=Paint()..blendMode=BlendMode.dstOut..color=Colors.black.withValues(alpha:.75);
     for(double i=r.top+6;i<r.bottom;i+=12){c.drawRect(Rect.fromLTWH(r.left,i,r.width,4),mask);}
     c.restore();
     // A second pass is used for a color edge; this layer stays within the clip.
     final edge=TextPainter(textDirection:TextDirection.ltr,textAlign:align,maxLines:3,
      text:TextSpan(text:t,style:TextStyle(fontSize:font,fontWeight:FontWeight.w900,height:1.02,
       foreground:Paint()..style=PaintingStyle.stroke..strokeWidth=1.4..color=p[2])));
     try{edge.layout(maxWidth:width);edge.paint(c,Offset(left-2,y-2));}finally{edge.dispose();}
    }
   }finally{q.dispose();}
 }
 final layout=s.layout,fg=p[1],accent=p[2];
 final ink=Paint()..color=accent.withValues(alpha:.26)..strokeWidth=2;
 final short=glyphs.take(10).join();
 switch(layout){
  case JizuraLayout835.keySplit:
   final i=glyphs.length~/2,key=glyphs[i];
   c.drawLine(const Offset(85,350),const Offset(1195,350),ink);
   text(glyphs.take(i).join(),128,144,58,align:TextAlign.left,width:410);
   text(key,640,118,326,stripes:true,width:410);
   text(glyphs.skip(i+1).join(),1100,492,74,align:TextAlign.right,width:390);
  case JizuraLayout835.center:
   text(s.text,640,235,glyphs.length<9?126:83);
  case JizuraLayout835.justify:
   final cells=glyphs.take(12).toList(),gap=1100.0/math.max(1,cells.length);
   for(var i=0;i<cells.length;i++){text(cells[i],90+gap*(i+.5),280,math.min(100.0,gap*.86));}
  case JizuraLayout835.tile:
   for(var y=0;y<4;y++)for(var x=0;x<3;x++){text(short,250.0+x*390,90.0+y*140,40,color:accent.withValues(alpha:.29),width:375);}
   text(s.text,640,286,88);
  case JizuraLayout835.cross:
   c.drawLine(const Offset(640,105),const Offset(640,615),ink);
   c.drawLine(const Offset(120,360),const Offset(1160,360),ink);
   text(glyphs.take((glyphs.length+1)~/2).join(),585,190,77,align:TextAlign.right,width:500);
   text(glyphs.skip((glyphs.length+1)~/2).join(),697,381,77,align:TextAlign.left,width:500);
  case JizuraLayout835.pill:
   c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(112,226,1056,254),const Radius.circular(127)),ink);
   text(s.text,640,289,96,width:960);
  case JizuraLayout835.orbit:
   final cells=glyphs.take(14).toList();
   for(var i=0;i<cells.length;i++){
    final a=2*math.pi*i/math.max(1,cells.length)-math.pi/2;
    text(cells[i],640+400*math.cos(a),331+214*math.sin(a),66,color:i.isEven?fg:accent,width:110);
   }
  case JizuraLayout835.lowerThird:
   c.drawRect(const Rect.fromLTWH(80,472,1120,169),ink);
   c.drawRect(const Rect.fromLTWH(80,472,8,169),Paint()..color=accent);
   text(s.text,119,520,72,align:TextAlign.left);
  case JizuraLayout835.manuscript:
   for(var i=0;i<13;i++){c.drawLine(Offset(100.0+i*90,137),Offset(100.0+i*90,585),ink);}
   for(var i=0;i<5;i++){c.drawLine(Offset(100,137.0+i*112),Offset(1180,137.0+i*112),ink);}
   text(s.text,640,291,87);
  case JizuraLayout835.squeeze:
   c.save();c.translate(640,365);c.scale(.78,1.48);c.translate(-640,-365);
   text(s.text,640,282,97);c.restore();
  case JizuraLayout835.keyFirst:
   final key=s.emphasis.firstOrNull??glyphs.first;
   text(key,245,181,237,color:accent,width:490);
   text(s.text,724,311,79,width:760);
  case JizuraLayout835.vertical:
   final columns=(glyphs.length/7).ceil().clamp(1,4);
   for(var i=0;i<math.min(28,glyphs.length);i++){
    text(glyphs[i],640+(columns-1)*56.0-i~/7*112.0,82+i%7*79.0,69,width:88);
   }
 }
}


class JizuraMvPainter833 extends CustomPainter{
 const JizuraMvPainter833(this.cut,this.tick);
 final JizuraCut833 cut;
 final int tick;
 @override void paint(Canvas c,Size size){
  c.save();c.scale(size.width/1280,size.height/720);
  _background833(c,cut);
  final t=cut.transform(tick-cut.start),a=(t['opacity'] as double).clamp(0.0,1.0).toDouble();
  c.saveLayer(const Rect.fromLTWH(0,0,1280,720),Paint()..color=Color.fromRGBO(255,255,255,a));
  c.translate(640+(t['x'] as double)*1280,360+(t['y'] as double)*720);
  c.rotate((t['rotation'] as double)*math.pi/180);
  c.scale(t['scale'] as double);c.translate(-640,-360);_foreground833(c,cut);
  c.restore();c.restore();
 }
 @override bool shouldRepaint(JizuraMvPainter833 old)=>old.cut!=cut||old.tick!=tick;
}

Future<void> jizuraPng833(JizuraCut833 cut,String path,bool foreground)async{
 final recorder=ui.PictureRecorder(), canvas=Canvas(recorder);
 if(foreground){_foreground833(canvas,cut);}else{_background833(canvas,cut);}
 final picture=recorder.endRecording();
 try{final image=await picture.toImage(1280,720);
  try{final bytes=await image.toByteData(format:ui.ImageByteFormat.png);
   if(bytes==null)throw StateError('JIZURA PNG');
   await File(path).writeAsBytes(bytes.buffer.asUint8List(bytes.offsetInBytes,bytes.lengthInBytes),flush:true);
  }finally{image.dispose();}
 }finally{picture.dispose();}
}

Future<String?> syncMvFiles835(BuildContext context,List<JizuraCut833> cuts,{required String? folder,
 required Json config,required bool Function() alive,required String? soundAsset})async{
 final s=DockServices.of(context),revision=s.snapshot['revision'];
 bool valid()=>context.mounted&&DockServices.of(context).writable&&
   !DockServices.of(context).transport.running&&!DockServices.of(context).transport.monitoring&&
   DockServices.of(context).snapshot['revision']==revision&&alive();
 if(!valid())throw StateError('歌詞と再生状態を確認してください。');
 final root=Directory((await platform.applicationDataRoot()).path+'/assets');
 await root.create(recursive:true);
 final movie=config['_movie838'];
 final dir=cuts.isNotEmpty&&movie==null?await root.createTemp('jizura835-'):null;
 var committed=false;
 try{
  final rows=<Json>[];
  for(final cut in movie==null?cuts:const <JizuraCut833>[]){
   if(!valid())throw StateError('作成中に設定またはプロジェクトが変わりました。');
   final bg=dir!.path+'/bg-'+cut.index.toString()+'.png',fg=dir.path+'/fg-'+cut.index.toString()+'.png';
   final original=cut.originalPng837;
   if(original==null){
    await jizuraPng833(cut,bg,false);await jizuraPng833(cut,fg,true);
   }else{
    await File(bg).writeAsBytes(base64Decode(original),flush:true);
    final pic=ui.PictureRecorder();Canvas(pic, const Rect.fromLTWH(0,0,1280,720));
    final drawing=pic.endRecording();
    try{final image=await drawing.toImage(1280,720);
     try{final bytes=(await image.toByteData(format:ui.ImageByteFormat.png))!;
      await File(fg).writeAsBytes(bytes.buffer.asUint8List(bytes.offsetInBytes,bytes.lengthInBytes),flush:true);
     }finally{image.dispose();}
    }finally{drawing.dispose();}
   }
   rows.add({'start':cut.start,'duration':cut.duration,'text':cut.text,'background':bg,'foreground':fg,'keys':cut.keys});
  }
  if(!valid())throw StateError('作成中に設定またはプロジェクトが変わりました。');
  final result=DockServices.of(context).execute({'op':'sync_jizura835','folder':folder,'cuts':rows,
    'sound_asset':soundAsset,if(movie!=null)'movie':movie,'config':{...config}..remove('_movie838'),'expected_revision':revision});
  committed=true;
  return result['jizura_folder835'] as String?;
 }finally{if(!committed&&dir!=null&&await dir.exists())await dir.delete(recursive:true);}
}

/// MIDI lyrics (including DAW singer clips) are authoritative. MIDI PPQ is
/// mapped through its own tempo events before placement trims/rate mapping.
List<Json> jizuraSourceRows833(Json asset,Json? clip,Object? analysis,int rate,int anchor){
 if(rate<=0)return const [];
 final source=<({double start,double end,String text})>[];
 if(asset['kind']=='midi'){
  final score=asset['legacy']?['midi_score'];
  if(score is! Map||score['ppq'] is! int||score['ppq']<=0||score['tempos'] is! List||score['notes'] is! List)return const [];
  final clock=MidiClock.fromScore(Map<String,dynamic>.from(score));
  for(final n in (score['notes'] as List).take(12000)){
   if(n is! Map||n['lyric'] is! String||(n['lyric'] as String).trim().isEmpty||n['start'] is! int||n['length'] is! int)continue;
   final a=n['start'] as int,b=a+(n['length'] as int);
   if(a>=0&&b>a)source.add((start:clock.seconds(a.toDouble()),end:clock.seconds(b.toDouble()),text:(n['lyric'] as String).trim()));
  }
 }else if(analysis is Map&&analysis['segments'] is List){
  for(final s in (analysis['segments'] as List).take(6000)){
   if(s is! Map||s['start'] is! num||s['end'] is! num||s['text'] is! String)continue;
   final a=(s['start'] as num).toDouble(),b=(s['end'] as num).toDouble(),text=(s['text'] as String).trim();
   if(a.isFinite&&b.isFinite&&a>=0&&b>a&&text.isNotEmpty)source.add((start:a,end:b,text:text));
  }
 }
 source.sort((a,b)=>a.start.compareTo(b.start));
 final from=(clip?['source_in'] as int?)??0, length=(clip?['duration'] as int?)??3600000000;
 final at=(clip?['start'] as int?)??anchor;
 if(length<=0)return const [];
 final params=clip?['legacy']?['media430'];
 double speed(String k)=>((params is Map?params[k]:null) as num? ?? 1).clamp(.125,8).toDouble();
 final s0=speed('speed_start'),s1=speed('speed_end');
 int local(double source){
  final target=(source*rate-from).clamp(0.0, length*(s0+s1)/2);
  if(s0==s1)return (target/s0).round();
  var a=0.0,b=length.toDouble();
  for(var i=0;i<40;i++){final m=(a+b)/2;if(m*(s0+(s1-s0)*m/(2*length))<target){a=m;}else{b=m;}}
  return ((a+b)/2).round();
 }
 final out=<Json>[];var previous=math.max(0,at);
 for(var i=0;i<source.length&&out.length<200;i++){
  final s=source[i];
  // Simultaneous note lyrics are one timed phrase, rather than stacked captions.
  var text=s.text,end=s.end;
  while(i+1<source.length&&source[i+1].start==s.start){
   final n=source[++i];if(!text.split(' / ').contains(n.text)&&text.length+n.text.length<3980)text+=' / '+n.text;
   end=math.max(end,n.end);
  }
  final a=math.max(previous,at+local(s.start)),b=math.min(3600000000,at+local(end));
  if(b<=a||text.length>4000||text.contains('\u0000'))continue;
  out.add({'start':a,'duration':b-a,'text':text});previous=b;
 }
 return out;
}

