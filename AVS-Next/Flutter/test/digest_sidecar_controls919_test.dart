import 'package:avs_next/digest_export_range917.dart';
import 'package:avs_next/digest_sidecar919.dart';
import 'package:avs_next/digest_sidecar_controls919.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Finder k(String key)=>find.byKey(ValueKey(key));
void main(){
 for(final scenario in ['choose-separately','empty-subtitles','unavailable','stale']){
  testWidgets('digest sidecar choices: $scenario',(t)async{
   bool srt=false,chapter=false;
   String? error=scenario=='unavailable'?'確認後に対象のダイジェストが変更されました。':null;
   final plan=scenario=='unavailable'?null:DigestSidecarPlan919(const DigestExportRange917(7200,10900),
     scenario=='empty-subtitles'?const []:const [
       DigestSidecarCue919(7200,8400,'冒頭の原文'),
       DigestSidecarCue919(8400,9600,'次の字幕'),
       DigestSidecarCue919(9700,10900,'最後の字幕'),
     ],const [DigestSidecarChapter919(7200,'最初の章'),DigestSidecarChapter919(9700,'次の章')]);
   final writes=<String>[];
   late StateSetter update;
   await t.binding.setSurfaceSize(const Size(900,1150));
   addTearDown(()=>t.binding.setSurfaceSize(null));
   await t.pumpWidget(MaterialApp(home:Scaffold(body:StatefulBuilder(builder:(context,setState){
      update=setState;
      return Column(children:[
        DigestSidecarControl919(plan:plan,rate:1000,subtitles:srt,chapters:chapter,error:error,
          onSubtitles:(value)=>setState(()=>srt=value),onChapters:(value)=>setState(()=>chapter=value)),
        ElevatedButton(onPressed:()=>writes.add('$srt:$chapter'),child:const Text('保存確認')),
      ]);
   }))));
   final sub=k('digest-sidecars-919-subtitles'),chap=k('digest-sidecars-919-chapters');
   expect(t.widget<CheckboxListTile>(sub).value,false);
   expect(t.widget<CheckboxListTile>(chap).value,false);
   expect(writes,isEmpty);
   if(scenario=='unavailable'){
     expect(t.widget<Text>(k('digest-sidecars-919-error')).data,contains(error));
     expect(t.widget<CheckboxListTile>(sub).onChanged,isNull);
     expect(t.widget<CheckboxListTile>(chap).onChanged,isNull);
     return;
   }
   expect(find.text('チャプター一覧（UTF-8 テキスト）・2 件'),findsOneWidget);
   expect(t.widget<Text>(k('digest-sidecars-919-chapter-1')).data,contains('00:00:02.500　次の章'));
   if(scenario=='empty-subtitles'){
     expect(t.widget<CheckboxListTile>(sub).onChanged,isNull);
     expect(t.widget<CheckboxListTile>(chap).onChanged,isNotNull);
     expect(k('digest-sidecars-919-cue-0'),findsNothing);
     return;
   }
   expect(find.text('字幕ファイル（SRT）・3 件'),findsOneWidget);
   expect(t.widget<Text>(k('digest-sidecars-919-cue-0')).data,
     contains('00:00:00.000 ～ 00:00:01.200　冒頭の原文'));
   expect(k('digest-sidecars-919-cue-2'),findsNothing);
   expect(find.text('ほか 1 件'),findsOneWidget);
   await t.tap(sub);await t.pumpAndSettle();
   expect((srt,chapter),(true,false));expect(writes,isEmpty);
   if(scenario=='stale'){
     update(()=>error='素材の配置が変わりました。');await t.pumpAndSettle();
     expect(k('digest-sidecars-919-error'),findsOneWidget);
     expect(k('digest-sidecars-919-cue-0'),findsNothing);
     await t.tap(sub);await t.pumpAndSettle();
     expect(srt,false);expect(writes,isEmpty);return;
   }
   await t.tap(chap);await t.pumpAndSettle();
   expect((srt,chapter),(true,true));expect(writes,isEmpty);
   await t.tap(find.text('保存確認'));await t.pumpAndSettle();
   expect(writes,['true:true']);
  });
 }
}
