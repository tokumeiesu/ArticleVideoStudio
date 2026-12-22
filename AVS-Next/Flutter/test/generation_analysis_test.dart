import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/generation_analysis.dart';
void main(){
 test('transcript order, clipping and SRT',(){final r=parseTranscript({'segments':[{'start':1,'end':2.05,'text':'second'},{'start':0,'end':1,'text':'first'}]},2);expect(r.first['text'],'first');expect(r.last['end'],2);expect(transcriptSrt(r),contains('00:00:01,000 --> 00:00:02,000'));expect(()=>parseTranscript({'segments':[{'start':-1,'end':1,'text':'bad'}]},2),throwsFormatException);});
}
