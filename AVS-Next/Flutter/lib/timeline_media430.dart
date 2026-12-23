import 'avs_language822.dart';
import 'strip_cache_budget435.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'core.dart';
import 'audio_jobs.dart';
import 'platform/native_library.dart' as platform;

Map clipMedia(Json n){final l=n['legacy'];return l is Map&&l['media430'] is Map?l['media430'] as Map:const {};}
/// Separate bounded queues: a slow audio scan must never block the first image.
class ClipStripCache {
 static final _cache=<String,Future<Json>>{};
 static final _tails=<String,Future<void>>{};
 static final ready=StripMemory441();
 static Future<String> sourceStamp(String path) async {
   final file=File(path),stat=await file.stat();if(stat.type!=FileSystemEntityType.file)throw StateError('素材ファイルがありません');
   final base='${stat.size}|${stat.modified.microsecondsSinceEpoch}';
   if(!path.toLowerCase().endsWith('.avd'))return base;
   final reader=await file.open();try{
     final bytes=await reader.read(64);if(bytes.length!=64||ascii.decode(bytes.sublist(0,8),allowInvalid:true)!='AVSD244\u0000')throw const FormatException('動画索引ヘッダー不正');
     final h=ByteData.sublistView(bytes),length=h.getUint32(56,Endian.little);if(length<1||length>32768)throw const FormatException('動画索引パス不正');
     final raw=await reader.read(length);if(raw.length!=length)throw const FormatException('動画索引パス欠落');
     final original=utf8.decode(raw),originalStat=await File(original).stat();
     if(originalStat.type!=FileSystemEntityType.file||originalStat.size!=h.getUint64(40,Endian.little)||originalStat.modified.millisecondsSinceEpoch!=h.getUint64(48,Endian.little))throw StateError('元動画が変更されたため再取り込みが必要です');
     return '$base|$original|${originalStat.size}|${originalStat.modified.microsecondsSinceEpoch}';
   }finally{await reader.close();}
 }

 static DateTime? _lastSweep;
 static Future<void>? _sweep;
 static void _scheduleSweep(Directory root){final now=DateTime.now();if(_sweep!=null||_lastSweep!=null&&now.difference(_lastSweep!)<const Duration(minutes:10))return;_lastSweep=now;_sweep=trimStripCache435(root).then<void>((_){},onError:(Object _,StackTrace __){}).whenComplete((){_sweep=null;});}

 static Future<Json> get(Json request) async {
   final path=request['path'] as String;
   final stamp=await sourceStamp(path);
   final key='${jsonEncode(request)}|$stamp';
   final completed=ready.get(key);if(completed!=null)return completed;
   final root=Directory('${(await platform.applicationDataRoot()).path}/cache/strip433');
   _scheduleSweep(root);
   final hit=_cache.remove(key);if(hit!=null){_cache[key]=hit;return hit;}
   if(_cache.length>=64)_cache.remove(_cache.keys.first);
   final group=request['thumbs']==0?'wave':request['thumb_limit']==1?'first':'frames';
   final job=(_tails[group]??Future<void>.value()).then((_)=>runAudioJob({...request,'cache_dir':root.path})).then((value)async{if((value['errors'] as List? ?? const []).isNotEmpty)throw StateError((value['errors'] as List).join(' / '));
     if(await sourceStamp(path)!=stamp)throw StateError('素材が解析中に変更されました');
     final compact=<String,dynamic>{...value,'images':[for(final raw in (value['images'] as List? ?? const []))Uint8List.fromList((raw as List).cast<int>())]};
     ready.put(key,compact);return compact;});
   _tails[group]=job.then<void>((_){},onError:(Object _,StackTrace __){});
   _cache[key]=job;
   try{return await job;}finally{if(identical(_cache[key],job))_cache.remove(key);}
 }
}
/// Completed results use compact typed PNG bytes and a bounded LRU budget.
class StripMemory441 {
 StripMemory441({this.maxBytes=24*1024*1024,this.maxEntries=96});
 final int maxBytes,maxEntries;final _entries=<String,(Json,int)>{};int bytes=0;
 Json? get(String key){final v=_entries.remove(key);if(v==null)return null;_entries[key]=v;return v.$1;}
 void put(String key,Json value){
   final old=_entries.remove(key);if(old!=null)bytes-=old.$2;
   final size=1024+key.length*2+(value['images'] as List).fold<int>(0,(n,v)=>n+(v as Uint8List).length+128)+['peaks','minima','maxima'].fold<int>(0,(n,k)=>n+((value[k] as List?)?.length??0)*24);
   if(size>maxBytes||maxEntries<1)return;
   while(_entries.isNotEmpty&&(bytes+size>maxBytes||_entries.length>=maxEntries)){bytes-=_entries.remove(_entries.keys.first)!.$2;}
   _entries[key]=(value,size);bytes+=size;
 }
}
int stripBins(double width)=>((width/256).ceil()*256).clamp(256,4096).toInt();
class TimelineMediaStrip extends StatefulWidget {
 const TimelineMediaStrip({super.key,required this.node,required this.asset,required this.rate,required this.playing,required this.width});
 final Json node,asset;final int rate;final bool playing;final double width;
 @override State<TimelineMediaStrip> createState()=>_TimelineMediaStripState();
}
class _TimelineMediaStripState extends State<TimelineMediaStrip>{
 List<Uint8List?> thumbnails=const [];List<double> minima=const [],maxima=const [];
 String? requested,sourceKey,finishedFrameKey;int generation=0;String failure='';Timer? debounce;
 Json get request {final p=clipMedia(widget.node),kind=widget.asset['kind'];final mode=kind=='audio'?'wave':p['display']??'split';return {'op':'inspect_clip_strip','path':widget.asset['path'],'kind':kind,'source_in':widget.node['source_in'],'duration':widget.node['duration'],'rate':widget.rate,'thumbs':mode=='wave'?0:(widget.width/68).ceil().clamp(1,24).toInt(),'bins':mode=='frames'||p['audio_disabled']==true?0:stripBins(widget.width),'speed_start':p['speed_start']??1.0,'speed_end':p['speed_end']??1.0};}
 void refresh(){final req=request,key=jsonEncode(req),identity=jsonEncode({...req,'thumbs':0,'bins':0});if(requested==key)return;
   if(widget.playing&&requested!=null)return;requested=key;final version=++generation;debounce?.cancel();
   if(sourceKey!=identity){sourceKey=identity;finishedFrameKey=null;thumbnails=const [];minima=const [];maxima=const [];}
   if(req['thumbs']==0){thumbnails=const [];finishedFrameKey=null;}if(req['bins']==0){minima=const [];maxima=const [];}
   failure='';debounce=Timer(const Duration(milliseconds:80),(){if(!mounted||version!=generation)return;
     if(req['thumbs']!=0){unawaited(loadFrames(req,version));}
     if(req['bins']!=0)unawaited(load({...req,'thumbs':0},version,frames:false));
   });
 }
 Future<void> loadFrames(Json req,int version)async{
   final count=req['thumbs'] as int,key=jsonEncode({...req,'bins':0});
   if(!mounted||version!=generation||finishedFrameKey==key)return;
   setState(()=>thumbnails=List<Uint8List?>.filled(count,null));
   await load({...req,'bins':0,'thumb_from':0,'thumb_limit':1},version,frames:true);
   for(var from=1;from<count;from+=4){if(!mounted||version!=generation)return;await load({...req,'bins':0,'thumb_from':from,'thumb_limit':4},version,frames:true);}
   if(mounted&&version==generation&&thumbnails.every((v)=>v!=null))finishedFrameKey=key;
 }
 Future<void> load(Json req,int version,{required bool frames})async{try{final v=await ClipStripCache.get(req);if(!mounted||version!=generation)return;setState((){if(frames){final images=[for(final raw in (v['images'] as List? ?? const []))raw is Uint8List?raw:Uint8List.fromList((raw as List).cast<int>())];final from=(v['thumb_from'] as int?)??0;final updated=List<Uint8List?>.of(thumbnails);for(var i=0;i<images.length&&from+i<updated.length;i++){updated[from+i]=images[i];}thumbnails=updated;}else{minima=(v['minima'] as List).map((e)=>(e as num).toDouble()).toList();maxima=(v['maxima'] as List).map((e)=>(e as num).toDouble()).toList();}});}catch(e){if(mounted&&version==generation)setState(()=>failure=e.toString());}}
 @override void initState(){super.initState();refresh();}
 @override void didUpdateWidget(covariant TimelineMediaStrip old){super.didUpdateWidget(old);refresh();}
 @override void dispose(){debounce?.cancel();generation++;super.dispose();}
 @override Widget build(BuildContext context){final req=request,images=thumbnails;final strip=RepaintBoundary(child:Column(children:[if(req['thumbs']!=0)Expanded(child:images.isEmpty?const SizedBox.expand():Row(crossAxisAlignment:CrossAxisAlignment.stretch,children:[for(final raw in images)Expanded(child:raw==null?const SizedBox.expand():Image.memory(raw,fit:BoxFit.cover,gaplessPlayback:true,filterQuality:FilterQuality.low,errorBuilder:(_,__,___)=>const SizedBox.shrink()))])),if(req['bins']!=0)Expanded(child:CustomPaint(size:Size.infinite,painter:_Wave(minima,maxima)))]));return failure.isEmpty?strip:Tooltip(message:failure,child:strip);}
}
class _Wave extends CustomPainter {
 _Wave(this.minima,this.maxima);final List<double> minima,maxima;
 @override void paint(Canvas canvas,Size size){final p=Paint()..color=const Color(0xffe2f5e6)..strokeWidth=1;final bg=Paint()..color=const Color(0xff285d48);canvas.drawRect(Offset.zero&size,bg);final mid=size.height/2;canvas.drawLine(Offset(0,mid),Offset(size.width,mid),Paint()..color=const Color(0xff9bb9a9).withValues(alpha:.35));if(minima.isEmpty||minima.length!=maxima.length||size.width<=0)return;
   final columns=size.width.ceil().clamp(1,8192).toInt();for(var x=0;x<columns;x++){final a=(x*minima.length/columns).floor().clamp(0,minima.length-1).toInt(),b=((x+1)*minima.length/columns).ceil().clamp(a+1,minima.length).toInt();var lo=1.0,hi=-1.0;for(var i=a;i<b;i++){lo=math.min(lo,minima[i]);hi=math.max(hi,maxima[i]);}final px=(x+.5)*size.width/columns;canvas.drawLine(Offset(px,mid-hi*mid),Offset(px,mid-lo*mid),p);}}
 @override bool shouldRepaint(covariant _Wave old)=>old.minima!=minima||old.maxima!=maxima;
}
class TimelineFadeOverlay extends StatefulWidget {
 const TimelineFadeOverlay({super.key,required this.duration,required this.fadeIn,required this.fadeOut,required this.scale,required this.enabled,required this.onChange});
 final int duration,fadeIn,fadeOut;final double scale;final bool enabled;final void Function(int,int) onChange;
 @override State<TimelineFadeOverlay> createState()=>_TimelineFadeOverlayState();
}
class _TimelineFadeOverlayState extends State<TimelineFadeOverlay>{
 int? a,b;double pixels=0;int initial=0;
 @override Widget build(BuildContext context)=>LayoutBuilder(builder:(context,box){final w=box.maxWidth,h=box.maxHeight;final i=(a??widget.fadeIn).clamp(0,widget.duration).toInt(),o=(b??widget.fadeOut).clamp(0,widget.duration).toInt();
 Widget handle(bool left){final x=left?i*widget.scale:w-o*widget.scale;return Positioned(left:(x-6).clamp(0.0,math.max(0.0,w-12)).toDouble(),top:0,width:12,height:math.min(12.0,h),child:Tooltip(message:left?avsMessage822(context,'gui.ffcf6f4414babd5f'):avsMessage822(context,'gui.1c162c32a8737687'),child:GestureDetector(behavior:HitTestBehavior.opaque,onHorizontalDragStart:(_){pixels=0;initial=left?i:o;setState((){a=i;b=o;});},onHorizontalDragUpdate:(d){if(widget.scale<=0)return;pixels+=d.delta.dx;final v=(initial+(left?pixels:-pixels)/widget.scale).round().clamp(0,widget.duration).toInt();setState((){if(left){a=v;}else{b=v;}});},onHorizontalDragEnd:(_){final fi=a??i,fo=b??o;setState((){a=null;b=null;});widget.onChange(fi,fo);},onHorizontalDragCancel:()=>setState((){a=null;b=null;}),child:const Center(child:CircleAvatar(radius:3.5,backgroundColor:Colors.white)))));}
 return Stack(clipBehavior:Clip.hardEdge,children:[Positioned.fill(child:IgnorePointer(child:CustomPaint(painter:_Fade(i*widget.scale,o*widget.scale)))),if(widget.enabled&&w>=36&&h>=18)...[handle(true),handle(false)]]);
 });
}
class _Fade extends CustomPainter {
 _Fade(this.a,this.b);final double a,b;
 @override void paint(Canvas canvas,Size s){final p=Paint()..color=Colors.black.withValues(alpha:.38);if(a>0){canvas.drawPath(Path()..moveTo(0,0)..lineTo(a,0)..lineTo(0,s.height)..close(),p);}if(b>0){canvas.drawPath(Path()..moveTo(s.width-b,0)..lineTo(s.width,0)..lineTo(s.width,s.height)..close(),p);}}
 @override bool shouldRepaint(covariant _Fade old)=>a!=old.a||b!=old.b;
}
