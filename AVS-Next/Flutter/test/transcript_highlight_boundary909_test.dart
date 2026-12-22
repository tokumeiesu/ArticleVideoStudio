import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import '../lib/transcript_highlights909.dart';
import '../lib/project_session.dart';

const _quotes=[
  HighlightCue909('native-30',4100,2000,'元の発話。「指示」ではない。'),
  HighlightCue909('native-81',6500,3100,'これは具体的な説明。'),
  HighlightCue909('native-92',7000,1300,'別の話者との重なり。'),
];
void main(){
  test('model sees fresh numbers and text only, not native identity or positions',(){
    final request=highlightRequest909(_quotes),messages=request['messages'] as List;
    final bodies=jsonDecode(messages[1]['content'] as String)['transcript_data_only'] as List;
    expect(bodies.first,{'number':1,'text':_quotes.first.text});
    expect(jsonEncode(request),isNot(contains('native-')));
    expect(jsonEncode(request),isNot(contains('4100')));
    expect(parseHighlightModel909('[2,1]',_quotes),[_quotes[1],_quotes[0]]);
    expect(parseHighlightModel909('[]',_quotes),isEmpty);
    expect(parseHighlightModel909('\u0060\u0060\u0060json\n[2]\n\u0060\u0060\u0060',_quotes),[_quotes[1]]);
    expect(()=>parseHighlightModel909('\u0060\u0060\u0060json\n[2]\n\u0060\u0060\u0060 extra',_quotes),throwsFormatException);

  });
  test('a model cannot issue commands, fabricate times, overlap, or select an unknown cue',(){
    for(final reply in ['[0]','[4]','[1,1]','[2,3]','[1,2,3,4]','[1,]','[1.0]',
      '[1e0]','["1"]','{"id":1,"start":1}','[1] marker','\u0060\u0060\u0060[1]\u0060\u0060\u0060','[01]']){
      expect(()=>parseHighlightModel909(reply,_quotes),throwsFormatException,reason:reply);
    }
  });
  test('invalid native projected durations and repeated opaque IDs are refused',(){
    final row={'id':'stable','start':2190,'duration':1000,'text':'発話'};
    expect(parseHighlightCues909([row],1000).single.end,3190);
    for(final v in [999,30001]){
      expect(()=>parseHighlightCues909([{...row,'duration':v}],1000),throwsFormatException);
    }
    expect(()=>parseHighlightCues909([row,row],1000),throwsFormatException);
  });
  test('ProjectSession highlight read is a typed selected-target lookup, not an edit',(){
    final calls=<Map<String,dynamic>>[];
    final plan=<String,dynamic>{'cues':<Object>[],'total':0};
    final session=ProjectSession((request){
      calls.add(request);
      return request['op']=='state'
        ? {'project':{'nodes':[{'id':'visible'}]},'selection':['visible'],'tick':3050,'revision':7}
        : plan;
    },(){});
    session.dispatch({'op':'state'});final snapshot=session.state;
    expect(session.transcriptHighlightPlan909('visible'),plan);
    expect(session.state,same(snapshot));
    expect(calls.last,{'op':'plan_transcript_highlights909','id':'visible','expected_revision':7,'expected_tick':3050});
    expect(()=>session.transcriptHighlightPlan909('other'),throwsStateError);
    expect(calls,hasLength(2));
  });
}