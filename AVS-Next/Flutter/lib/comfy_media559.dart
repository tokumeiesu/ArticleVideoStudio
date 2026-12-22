import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'generation_analysis.dart';
import 'generated_audio_preview470.dart';
import 'generated_video_preview445.dart';
import 'workflow_canvas435.dart';

const videoTemplate559='{"1":{"class_type":"AVSVideoGenerate559","inputs":{"prompt":"clouds drifting over mountains","negative":"","width":256,"height":256,"steps":12,"seed":42,"frames":5,"fps":8}},"2":{"class_type":"AVSSaveVideo559","inputs":{"video":["1",0],"filename_prefix":"AVS Video"}}}';
/// A deliberately bounded native video graph. Official VIDEO graphs stay in
/// the official frontend; never reinterpret arbitrary graph nodes as a video.
(String,Map<String,dynamic>,String) videoGraph559(String text){
 final g=parseGraph435(text);checkGraph435(g);
 if(g.length!=2)throw const FormatException('AVS動画生成は生成・保存の2ノード構成のみ対応');
 final gen=g.entries.where((e)=>e.value['class_type']=='AVSVideoGenerate559').toList(),save=g.entries.where((e)=>e.value['class_type']=='AVSSaveVideo559').toList();
 if(gen.length!=1||save.length!=1)throw const FormatException('動画生成・保存ノードが必要');
 final p=gen.single.value['inputs'] as Map<String,dynamic>,s=save.single.value['inputs'] as Map<String,dynamic>;
 const keys={'prompt','negative','width','height','steps','seed','frames','fps'};
 if(p.length!=keys.length||!keys.every(p.containsKey)||s.length!=2||!s.containsKey('video')||!s.containsKey('filename_prefix'))throw const FormatException('動画ノード入力不正');
 final link=s['video'],label=s['filename_prefix'];
 if(!isLink435(link)||link[0]!=gen.single.key||link[1]!=0||label is! String||label.trim().isEmpty||label.length>80||label.contains(RegExp(r'[\\/:*?"<>|\x00-\x1f]')))throw const FormatException('動画出力設定不正');
 for(final key in ['prompt','negative']){final v=p[key];if(v is! String||utf8.encode(v).length>8192||v.contains(RegExp(r'[\x00<>\[\]]')))throw const FormatException('動画プロンプト不正');}
 if((p['prompt'] as String).trim().isEmpty)throw const FormatException('プロンプトを入力してください');
 for(final key in ['width','height','steps','seed','frames','fps']){if(p[key] is! int)throw const FormatException('整数を入力してください');}
 for(final key in ['width','height']){final v=p[key] as int;if(v<256||v>512||v%64!=0)throw const FormatException('動画寸法は256〜512、64刻み');}
 if((p['steps'] as int)<1||(p['steps'] as int)>30||(p['seed'] as int)<0||!const [5,9,17,33].contains(p['frames'])||(p['fps'] as int)<1||(p['fps'] as int)>30)throw const FormatException('動画生成パラメータ範囲不正');
 return (save.single.key,Map.of(p),label);
}

/// Rendering uses the existing checked PCM/AVI players; no fake output,
/// autoplay, or second model execution. TickerMode disables offstage playback.
class ComfyMediaPreview559 extends StatelessWidget{
 const ComfyMediaPreview559({super.key,this.audio,this.video,required this.enabled}):assert((audio==null)!=(video==null));
 final GeneratedAudio470? audio;final GeneratedVideo443? video;final bool enabled;
 @override Widget build(BuildContext context){final active=enabled&&TickerMode.of(context),a=audio,v=video;
  return Padding(padding:const EdgeInsets.all(6),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
   if(a!=null)...[Text(a.label,maxLines:1,overflow:TextOverflow.ellipsis),Text('${a.seconds.toStringAsFixed(2)} s · ${a.rate} Hz · ${a.channels}ch'),SizedBox(height:48,width:double.infinity,child:CustomPaint(painter:_Wave559(a,Theme.of(context).colorScheme.primary))),GeneratedAudioPreview470(key:ValueKey(a.promptId),audio:a,enabled:active)],
   if(v!=null)...[Text(v.label559,maxLines:1,overflow:TextOverflow.ellipsis),GeneratedVideoPreview445(key:ValueKey(v.promptId),video:v,enabled:active,compact559:true)],
  ]));
 }
}

class _Wave559 extends CustomPainter{
 const _Wave559(this.audio,this.color);final GeneratedAudio470 audio;final Color color;
 @override void paint(Canvas canvas,Size size){
  final data=ByteData.sublistView(audio.bytes,44),paint=Paint()..color=color..strokeWidth=1.5;
  const bars=80;for(var i=0;i<bars;i++){var peak=0.0;final lo=i*audio.frames~/bars,hi=(i+1)*audio.frames~/bars;final step=((hi-lo)~/16).clamp(1,audio.frames).toInt();
   for(var f=lo;f<hi;f+=step){for(var ch=0;ch<audio.channels;ch++){final v=data.getInt16((f*audio.channels+ch)*2,Endian.little).abs()/32768.0;if(v>peak)peak=v;}}
   final x=(i+.5)*size.width/bars,y=size.height/2,d=(peak*size.height/2).clamp(1.0,size.height/2).toDouble();canvas.drawLine(Offset(x,y-d),Offset(x,y+d),paint);
  }
 }
 @override bool shouldRepaint(covariant _Wave559 oldDelegate)=>!identical(audio,oldDelegate.audio)||color!=oldDelegate.color;
}
