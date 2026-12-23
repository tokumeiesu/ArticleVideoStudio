import 'avs_language822.dart';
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
        if(checking)TextButton(onPressed:()=>production.cancelAudioCheck757(provider),child: Text(avsMessage822(context,'gui.b9aa4cadbc48762e')))
        else TextButton(onPressed:enabled&&production.canCheckAudio757(provider)?()=>production.checkAudio757(provider):null,child: Text(avsMessage822(context,'gui.f148c6a5ab5c09b6'))),
      ]),
      if(state.startsWith('合成できませんでした'))TextButton(onPressed:()=>showDialog<void>(context:context,builder:(ctx)=>AlertDialog(
        title:Text(avsFormat822(context,'format.ca733de23b642b14',{'v1': (provider).toString()})),content:SingleChildScrollView(child:SelectableText(state)),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.603bc62f3f34e958')))],
      )),child: Text(avsMessage822(context,'gui.2dbdecd489771bf5'))),
      if(sample!=null)GeneratedAudioPreview470(audio:sample,enabled:enabled),
    ]);
  });
}

