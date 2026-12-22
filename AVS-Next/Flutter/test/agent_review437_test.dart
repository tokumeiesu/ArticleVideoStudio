import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/project_session.dart';
import 'package:avs_next/voice_pack433.dart';

void main(){
 test('agent preview never publishes staged changes to project state',(){
  final session=ProjectSession((request){
   if(request['op']=='preview_video_agent437')return {'revision':7,'tick':0,'changes':[{'before':{'duration':1000},'after':{'duration':500}}]};
   return {'revision':7,'tick':0,'selection':<String>[],'project':{'nodes':<Map<String,dynamic>>[],'assets':<Map<String,dynamic>>[]}};
  },(){});
  session.dispatch({'op':'state'});final initial=session.state;
  expect(session.previewVideoAgent437({'expected_revision':7,'expected_tick':0})['changes'],isNotEmpty);
  expect(identical(session.state,initial),isTrue);
  expect(()=>session.previewVideoAgent437({'expected_revision':6,'expected_tick':0}),throwsStateError);session.close();
 });
 test('persisted desktop pack receipts require pin, size and timestamp',(){
  expect(desktopVoiceReceipt437('pin:42:1700000000123456789','pin',42,1700000000123),isTrue);
  expect(desktopVoiceReceipt437('pin:42:1700000000123456789','pin',43,1700000000123),isFalse);
  expect(desktopVoiceReceipt437('other:42:1700000000123456789','pin',42,1700000000123),isFalse);
  expect(desktopVoiceReceipt437('pin:42:no','pin',42,0),isFalse);
 });
}
