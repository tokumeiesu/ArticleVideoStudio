import 'package:flutter_test/flutter_test.dart';
import '../lib/core.dart';
import '../lib/digest_multi_captions921.dart';
import '../lib/project_session.dart';

final items=<Json>[{'id':'wav','cue_id':'part'},{'id':'avi','cue_id':'part'}];
final digest=<String,dynamic>{'start':3000,'duration':2200,'end':5200,'lane':'new','lane_name':'ダイジェスト','clips':[
  {'id':'wav','cue_id':'part','start':3000,'duration':1000,'source_in':2000,'source_end':4000,'speed_start':2.0,'speed_end':2.0},
  {'id':'avi','cue_id':'part','start':4000,'duration':1200,'source_in':100,'source_end':1300,'speed_start':1.0,'speed_end':1.0},
]};
Json review()=>{'digest':digest,'style':'mint','caption_lane_name':'テロップ','captions':[
  {'id':'wav','cue_id':'part','start':3000,'duration':1000,'source_start':2.0,'source_end':4.0,'text':'音声の保存済み文字'},
  {'id':'avi','cue_id':'part','start':4000,'duration':1200,'source_start':0.1,'source_end':1.3,'text':'動画の保存済み文字'},
]};
void main(){
 test('equal cue IDs still bind to separate files and approved chronological aliases',(){
  expect(multiDigestCaptionTexts921(review(),digest,items,'mint'),['音声の保存済み文字','動画の保存済み文字']);
  final wrong=review();
  (wrong['captions'] as List).last['id']='wav';
  expect(()=>multiDigestCaptionTexts921(wrong,digest,items,'mint'),throwsFormatException);
  final shift=review();
  (shift['captions'] as List).last['start']=4001;
  expect(()=>multiDigestCaptionTexts921(shift,digest,items,'mint'),throwsFormatException);
  expect(()=>multiDigestCaptionTexts921(review(),digest,items,'amber'),throwsFormatException);
 });
 test('reads caption metadata through selected read-only native endpoint',(){
  final calls=<Json>[];
  final s=ProjectSession((cmd){
    calls.add(cmd);
    if(cmd['op']=='preview_multi_digest920')return digest;
    if(cmd['op']=='preview_multi_digest_captions921')return review();
    return {'revision':10,'tick':100,'selection':['avi','wav'],'project':{'nodes':[],'assets':[]}};
  },(){});
  s.dispatch({'op':'state'});
  final before=s.state;
  final receipt=s.previewMultiDigestCaptions921(items,'mint');
  expect(receipt['style'],'mint');
  expect(calls.last,{'op':'preview_multi_digest_captions921','items':items,'style':'mint',
      'expected_revision':10,'expected_tick':100});
  expect(s.state,same(before));
  expect(()=> (receipt['captions'] as List).clear(),throwsUnsupportedError);
 });
}
