// Faithful data-only mirror of JIZURA 0.14.0 parseLyrics/computeTiming (MIT).
// Used for responsive editor rows. JS remains the source of truth for the MV.
import 'dart:math' as math;

typedef JizuraLine839=({String text,String? note,bool impact,List<String> emphasis,
 List<String>? pieces,bool gap,int source,double? at,bool instrumental,double? seconds});
typedef JizuraDoc839=({List<JizuraLine839> lines,Map<String,String> meta});

JizuraDoc839 parseJizura839(String raw){
 final lines=<JizuraLine839>[],meta=<String,String>{};
 final metadata=RegExp(r'^\[(ti|ar|al|by|offset):(.*)\]$',caseSensitive:false);
 final stamp=RegExp(r'^\[(\d+):(\d+(?:[.:]\d+)?)\]');
 final inst=RegExp(r'^\[\s*(間奏|间奏|interlude|instrumental|inst|간주)(?:\s*[:：]?\s*(\d+(?:\.\d+)?)\s*(?:s|sec|秒|초)?)?\s*\]$',caseSensitive:false);
 final tags=RegExp(r'\*([^*]+)\*'),latin=RegExp(r'[A-Za-z]');
 final source=raw.replaceAll('\r','').split('\n');
 var gap=false;
 for(var i=0;i<source.length;i++){
  var s=source[i].trim();
  if(s.isEmpty){if(lines.isNotEmpty)gap=true;continue;}
  if(s.startsWith('#'))continue;
  final m=metadata.firstMatch(s);
  if(m!=null){meta[m[1]!.toLowerCase()]=m[2]!.trim();continue;}
  final time=<double>[];
  for(var m=stamp.firstMatch(s);m!=null;m=stamp.firstMatch(s)){
   time.add(int.parse(m[1]!)*60+double.parse(m[2]!.replaceFirst(':','.')));
   s=s.substring(m.end);
  }
  s=s.trim();
  final im=inst.firstMatch(s);
  final emph=<String>[];
  List<String>? pieces;
  String? note;
  var impact=false;
  if(im!=null){s='';}else{
   final bar=s.indexOf('|');
   if(bar>=0){final n=s.substring(bar+1).trim();if(n.isNotEmpty)note=n;s=s.substring(0,bar).trim();}
   if(s.length>1&&s.endsWith('!')){impact=true;s=s.substring(0,s.length-1).trim();}
   s=s.replaceAllMapped(tags,(m){emph.add(m[1]!);return m[1]!;});
   if(s.contains('/')){
    pieces=s.split('/').map((v)=>v.trim()).where((v)=>v.isNotEmpty).toList();
    s=pieces.join(pieces.any(latin.hasMatch)?' ':'');
   }
   if(s.isEmpty)continue;
  }
  for(final at in time.isEmpty?<double?>[null]:time){
   lines.add((text:s,note:note,impact:impact,emphasis:emph,pieces:pieces,gap:gap,source:i,at:at,
    instrumental:im!=null,seconds:im?[2]==null?null:double.parse(im![2]!)));
  }
  gap=false;
 }
 if(lines.any((l)=>l.at!=null)){
  var key=-1.0,k=0;
  final ordered=<({JizuraLine839 line,double key,int index})>[];
  for(final l in lines){
   if(l.at!=null){key=l.at!;k=0;}
   ordered.add((line:l,key:l.at??key+1e-6*++k,index:ordered.length));
  }
  ordered.sort((a,b){final q=a.key.compareTo(b.key);return q==0?a.index.compareTo(b.index):q;});
  return (lines:ordered.map((v)=>v.line).toList(),meta:meta);
 }
 return (lines:lines,meta:meta);
}

List<(double,double)> jizuraTiming839(List<JizuraLine839> lines,{double offset=.4,double bpm=0,
 double scale=1,double lastDur=0,Map<int,double> manual=const {}}){
 final beat=bpm>0?60/bpm:0.0;
 double natural(int i,{bool last=false}){
  final l=lines[i],n=l.text.runes.length;
  var d=l.instrumental?(l.seconds!=null&&l.seconds!>0?l.seconds!:4.0):(.8+n*.17).clamp(last?1.5:1.3,5.2)*scale;
  if(beat>0&&!(l.instrumental&&(l.seconds??0)>0))d=math.max(2,(d/beat).round())*beat;
  return d;
 }
 double gap(int i)=>i>0&&i<lines.length&&lines[i].gap?(beat>0?beat*2:.8):0;
 final fixed=<double?>[for(var i=0;i<lines.length;i++)manual[i]??lines[i].at];
 var last=-double.infinity;
 for(var j=0;j<fixed.length;j++){final v=fixed[j];if(v!=null){last=math.max(v,last+.05);fixed[j]=last;}}
 final starts=List<double>.filled(lines.length,0);
 var i=0,t=fixed.firstOrNull??offset;
 while(i<lines.length){
  if(fixed[i]!=null){starts[i]=fixed[i]!;t=fixed[i]!;i++;continue;}
  var j=i;while(j<lines.length&&fixed[j]==null){j++;}
  if(i==0&&j<lines.length&&t>=fixed[j]!)t=0;
  final from=i>0?starts[i-1]:t;
  for(var k=i;k<j;k++){starts[k]=k>0?starts[k-1]+natural(k-1)+gap(k):t;}
  if(j<lines.length){
   final room=fixed[j]!-from,need=starts[j-1]+natural(j-1)+gap(j)-from;
   if(need>room){final f=room>0?room/need:0;for(var k=i;k<j;k++){starts[k]=from+(starts[k]-from)*f;}}
  }
  i=j;
 }
 return [for(var i=0;i<starts.length;i++)(starts[i],i+1<starts.length
  ?math.max(starts[i]+.35,starts[i+1]):starts[i]+(lastDur>0?math.max(lastDur,.35):natural(i,last:true)))];
}


/// Upstream SRT/WebVTT import: preserve gaps as instrumental cue rows.
String? importSubtitles839(String input,{double minGap=1}){
 final time=RegExp(r'^\s*((?:\d+:)?\d+:\d+[.,]\d+)\s*-->\s*((?:\d+:)?\d+:\d+[.,]\d+)');
 final clean=RegExp(r'<[^>]*>|\{\\[^}]*\}');
 double seconds(String s){
  final p=s.replaceAll(',','.').split(':');return (p.length==3?double.parse(p[0])*3600:0)
   +double.parse(p[p.length-2])*60+double.parse(p.last);
 }
 final cues=<({double a,double b,List<String> rows})>[];
 ({double a,double b,List<String> rows})? cue;
 for(final l in input.replaceFirst('\ufeff','').replaceAll(RegExp(r'\r\n?'),'\n').split('\n')){
  final m=time.firstMatch(l);
  if(m!=null){cue=(a:seconds(m[1]!),b:seconds(m[2]!),rows:<String>[]);cues.add(cue);}
  else if(l.trim().isEmpty){cue=null;}
  else{cue?.rows.add(l);}
 }
 final lines=<({double a,double b,String text,int i})>[];
 for(final c in cues){
  var text=c.rows.map((v)=>v.replaceAll(clean,'').trim()).where((v)=>v.isNotEmpty).join(' ')
   .replaceAll(RegExp(r'^[♪♫\s]+|[♪♫\s]+$'),'');
  if(text.startsWith('#'))text='＃${text.substring(1)}';
  if(text.startsWith('['))text='［${text.substring(1)}';
  if(text.isNotEmpty)lines.add((a:c.a,b:math.max(c.a,c.b),text:text,i:lines.length));
 }
 if(lines.isEmpty)return null;
 lines.sort((a,b){final r=a.a.compareTo(b.a);return r==0?a.i.compareTo(b.i):r;});
 String ts(double t){final m=t~/60;return '[${m.toString().padLeft(2,'0')}:${(t-m*60).toStringAsFixed(2).padLeft(5,'0')}]';}
 final out=<String>[];
 for(var i=0;i<lines.length;i++){
  final l=lines[i];out.add(ts(l.a)+l.text);
  if(i+1<lines.length&&lines[i+1].a-l.b>=minGap)out.add(ts(l.b)+'[interlude]');
  else if(i+1==lines.length&&l.b-l.a>=.2)out.add(ts(l.b)+'[interlude 1]');
 }
 return out.join('\n');
}

