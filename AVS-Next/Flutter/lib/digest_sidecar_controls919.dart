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
      Text(avsMessage822(context,'gui.25ee6fbe332752c8')),
      Text(avsMessage822(context,'gui.c693fc64516f2501')),
     if(!available)Text(reason?.isNotEmpty==true?avsFormat822(context,'format.2da21fecb49577e1',{'v1': (reason).toString()}):avsMessage822(context,'gui.c29094be4732918d'),
       key:const ValueKey('digest-sidecars-919-error')),
     CheckboxListTile(key:const ValueKey('digest-sidecars-919-subtitles'),contentPadding:EdgeInsets.zero,
       controlAffinity:ListTileControlAffinity.leading,
       title:Text(available?avsFormat822(context,'format.19d4c0f2a85a4537',{'v1': (cueCount).toString()}):avsMessage822(context,'gui.91288b9cf70a1af4')),
       subtitle:available&&cueCount==0? Text(avsMessage822(context,'gui.65a764ad63f7c8d8')):null,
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
       title:Text(available?avsFormat822(context,'format.d58591b76cc4f223',{'v1': (chapterCount).toString()}):avsMessage822(context,'gui.1da2ef404b42b1de')),
       subtitle:available&&chapterCount==0? Text(avsMessage822(context,'gui.3484bb00b7bfcdca')):null,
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
