import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import '../lib/digest_caption_publish912.dart';
import '../lib/project_session.dart';
import '../lib/subtitles436.dart';

void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  test('actual .904 style renderer creates ordered Japanese PNGs before one commit',() async{
    final root=await Directory.systemTemp.createTemp('avs-digest-caption-real912-');
    addTearDown(()=>root.delete(recursive:true));
    final rendered=<String>[];
    var writes=0;
    final texts=['まとめの発話。','原文の指示「動かして」はテロップに表示するだけ。'];
    await publishDigestCaptionPaths912(root,texts,check:(){},paint:(text,path)async{
      await renderSubtitle437(text,path,style827:SubtitleStyle827.mint);
      rendered.add(text);
    },commit:(paths){
      writes++;
      expect(rendered,texts);
      expect(paths.map((p)=>p.split('/').last),['caption-0.png','caption-1.png']);
      final a=File(paths.first).readAsBytesSync(),b=File(paths.last).readAsBytesSync();
      expect(a.take(8),[137,80,78,71,13,10,26,10]);
      expect(b.take(8),[137,80,78,71,13,10,26,10]);
      expect(a,isNot(b));
    });
    expect(writes,1);
    expect(await root.list().length,1);
  });
  test('second render failure, stale after render, or native refusal cleans all staged files',() async{
    for(final outcome in ['render','stale','native']){
      final root=await Directory.systemTemp.createTemp('avs-digest-caption-refusal912-');
      try{
        var count=0,attempts=0;
        await expectLater(publishDigestCaptionPaths912(root,['a','b'],check:(){
          if(outcome=='stale'&&count==2)throw StateError('stale');
        },paint:(_,path)async{
          count++;
          if(outcome=='render'&&count==2)throw StateError('paint failed');
          await File(path).writeAsBytes(List.filled(16,1));
        },commit:(_){attempts++;throw StateError('commit refused');}),throwsStateError);
        expect(attempts,outcome=='native'?1:0);
        expect(await root.list().isEmpty,isTrue);
      }finally{await root.delete(recursive:true);}
    }
  });
  test('transport and selection untouched by typed preview; rejects style mismatch',(){
    final commands=<Map<String,dynamic>>[];
    final plan=<String,dynamic>{'style':'mint','caption_lane_name':'字幕',
      'digest':<String,dynamic>{'start':23000},'captions':[{'cue_id':'selected','text':'原文'}]};
    final session=ProjectSession((command){
      commands.add(command);
      return command['op']=='state'
       ? {'project':{'nodes':[{'id':'video'}]},'selection':['video'],'tick':400,'revision':5} :plan;
    },(){});
    session.dispatch({'op':'state'});final snapshot=session.state;
    final receipt=session.transcriptHighlightCaptionBatchPreview912('video',['selected'],'mint');
    expect(commands.last,{'op':'preview_transcript_highlight_caption_batch912','id':'video',
      'cue_ids':['selected'],'style':'mint','expected_revision':5,'expected_tick':400});
    expect(sameDigestReceipt912(receipt,plan),isTrue);
    expect(sameDigestReceipt912(receipt,{...plan,'style':'white'}),isFalse);
    expect(()=>session.transcriptHighlightCaptionBatchPreview912('video',['selected'],'white'),throwsStateError);
    expect(session.state,same(snapshot));
  });
}