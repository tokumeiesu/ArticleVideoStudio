import 'package:flutter/material.dart';
import 'generated_audio_preview470.dart';
import 'speech_production.dart';

/// Shared by the Windows, Linux, Android, macOS and iOS workspace shells.
class SpeechSampleCheck757 extends StatelessWidget {
  const SpeechSampleCheck757({super.key,required this.production,required this.provider,required this.enabled});
  final SpeechProduction production;
  final String provider;
  final bool enabled;
  @override Widget build(BuildContext context)=>ListenableBuilder(listenable:production,builder:(context,_){
    final checking=production.audioChecking757(provider),sample=production.checkedAudio757(provider);
    final state=production.audioCheckStatus757(provider);
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[
        Expanded(child:Text(state,maxLines:2,overflow:TextOverflow.ellipsis)),
        if(checking)TextButton(onPressed:()=>production.cancelAudioCheck757(provider),child:const Text('中止'))
        else TextButton(onPressed:enabled&&production.canCheckAudio757(provider)?()=>production.checkAudio757(provider):null,child:const Text('試し生成')),
      ]),
      if(state.startsWith('合成できませんでした'))TextButton(onPressed:()=>showDialog<void>(context:context,builder:(ctx)=>AlertDialog(
        title:Text('$provider 試し生成'),content:SingleChildScrollView(child:SelectableText(state)),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('閉じる'))],
      )),child:const Text('合成エラー詳細')),
      if(sample!=null)GeneratedAudioPreview470(audio:sample,enabled:enabled),
    ]);
  });
}

