import 'avs_language822.dart';
import 'package:flutter/material.dart';

import 'digest_sidecar919.dart';

class DigestSidecarControl919 extends StatelessWidget{
 const DigestSidecarControl919({super.key,required this.plan,required this.rate,
   required this.subtitles,required this.chapters,required this.onSubtitles,
   required this.onChapters,this.error});
 final DigestSidecarPlan919? plan;
 final int rate;
 final bool subtitles,chapters;
 final ValueChanged<bool> onSubtitles,onChapters;
 final String? error;

 @override Widget build(BuildContext context){
   final data=plan,reason=error?.trim();
   final available=data!=null&&rate>0&&(reason==null||reason.isEmpty);
   String time(int ticks)=>formatDigestOffset919(ticks,data!.range.start,rate);
   final cueCount=available?data.cues.length:0;
   final chapterCount=available?data.chapters.length:0;
   return Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
     const Divider(),
     const Text('ダイジェストに添付するファイル'),
     const Text('必要なものだけ選んでください。動画と同じフォルダに別ファイルで保存します。時刻は書き出し先頭からの経過時間です。'),
     if(!available)Text(reason?.isNotEmpty==true?'添付ファイルを作成できません。理由：$reason':'添付ファイルの対象データを確認できません。',
       key:const ValueKey('digest-sidecars-919-error')),
     CheckboxListTile(key:const ValueKey('digest-sidecars-919-subtitles'),contentPadding:EdgeInsets.zero,
       controlAffinity:ListTileControlAffinity.leading,
       title:Text(available?'字幕ファイル（SRT）・$cueCount 件':'字幕ファイル（SRT）'),
       subtitle:available&&cueCount==0?const Text('このダイジェストには保存済みの字幕がありません。'):null,
       value:subtitles&&(cueCount>0||!available),onChanged:cueCount>0?(v)=>onSubtitles(v==true):
         subtitles?(_)=>onSubtitles(false):null),
     if(available&&cueCount>0)...[
       for(final (i,cue) in data.cues.take(2).indexed)
         Text('${time(cue.start)} ～ ${time(cue.end)}　${cue.text}',
           key:ValueKey('digest-sidecars-919-cue-$i'),maxLines:1,overflow:TextOverflow.ellipsis),
       if(cueCount>2)Text(avsFormat822(context,'format.b38dea054a577f89',{'v1': (cueCount - 2).toString()})),
     ],
     CheckboxListTile(key:const ValueKey('digest-sidecars-919-chapters'),contentPadding:EdgeInsets.zero,
       controlAffinity:ListTileControlAffinity.leading,
       title:Text(available?'チャプター一覧（UTF-8 テキスト）・$chapterCount 件':'チャプター一覧（UTF-8 テキスト）'),
       subtitle:available&&chapterCount==0?const Text('このダイジェストには保存済みのチャプター名がありません。'):null,
       value:chapters&&(chapterCount>0||!available),onChanged:chapterCount>0?(v)=>onChapters(v==true):
         chapters?(_)=>onChapters(false):null),
     if(available&&chapterCount>0)...[
       for(final (i,chapter) in data.chapters.take(2).indexed)
         Text('${time(chapter.tick)}　${chapter.title}',
           key:ValueKey('digest-sidecars-919-chapter-$i'),maxLines:1,overflow:TextOverflow.ellipsis),
       if(chapterCount>2)Text(avsFormat822(context,'format.b38dea054a577f89',{'v1': (chapterCount - 2).toString()})),
     ],
   ]);
 }
}
