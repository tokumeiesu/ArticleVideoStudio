import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import '../lib/digest_intro_stage913.dart';
import '../lib/project_session.dart';

List<int> wavSeed(){
  final value=List<int>.filled(50,0);
  value.setAll(0,'RIFF'.codeUnits);
  value.setAll(8,'WAVE'.codeUnits);
  return value;
}
void main(){
  test('literal editable script is not a command and is bounded for speech model',(){
    expect(literalDigestIntro913('  今日の見どころをご紹介します。  '),'今日の見どころをご紹介します。');
    expect(literalDigestIntro913('「再生してください」という発話です。'),'「再生してください」という発話です。');
    for(final bad in ['', 'a\nb',List.filled(241,'字').join()]){
      expect(()=>literalDigestIntro913(bad),throwsFormatException);
    }
  });
  test('prepared WAV is privately staged, independently cleaned, and stale write removes all files',()async{
    final root=await Directory.systemTemp.createTemp('avs-intro913-stage-test-');
    addTearDown(()=>root.delete(recursive:true));
    final bytes=wavSeed();
    final wav=await stageDigestIntro913(root,bytes,(){});
    expect(await File(wav.path).readAsBytes(),bytes);
    var checks=0;
    await expectLater(stageDigestIntro913(root,bytes,(){
      if(++checks>=3)throw StateError('stale');
    }),throwsStateError);
    expect(await root.list().length,1);
    await wav.discard();
    expect(await root.list().isEmpty,isTrue);
    await expectLater(stageDigestIntro913(root,List.filled(64,0),(){}),throwsFormatException);
    expect(await root.list().isEmpty,isTrue);
  });
  test('ProjectSession uses native measured intro receipt without changing transport',(){
    final calls=<Map<String,dynamic>>[];
    final proof=<String,dynamic>{'intro':{'start':28000,'duration':1860,'end':29860},
      'digest':{'start':29860},'captions':null};
    final session=ProjectSession((request){
      calls.add(request);
      return request['op']=='state'
        ? {'project':{'nodes':[{'id':'selected'}]},'selection':['selected'],'tick':3000,'revision':7}
        : proof;
    },(){});
    session.dispatch({'op':'state'});final before=session.state;
    final narration=<String,dynamic>{'path':'owned.wav','text':'確認用','provider':'VOICEVOX','style_id':3};
    expect(session.transcriptHighlightIntroPreview913('selected',['first','second'],narration,null),proof);
    expect(calls.last,{'op':'preview_transcript_highlight_intro913','id':'selected',
      'cue_ids':['first','second'],'caption_style':null,'narration':narration,'expected_revision':7,'expected_tick':3000});
    expect(session.state,same(before));
    expect(()=>session.transcriptHighlightIntroPreview913('other',['first','second'],narration,null),throwsStateError);
    expect(()=>session.transcriptHighlightIntroPreview913('selected',['first','second'],narration,'white'),throwsStateError);
  });
}