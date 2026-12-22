import 'package:flutter_test/flutter_test.dart';
import '../lib/core.dart';
import '../lib/project_session.dart';

void main(){
  test('caption-aware analysis uses the reviewed clip and does not dispatch an edit',(){
    final calls=<Json>[];
    final raw=<String,dynamic>{
      'ranges':[{'start':4500,'duration':900}],
      'blocked':[{'start':6000,'duration':800,'reason':'linked_caption_overlap'}],
    };
    final session=ProjectSession((request){
      calls.add(request);
      return request['op']=='state'
        ? {'project':{'nodes':[{'id':'selected'}]},'selection':['selected'],'tick':3050,'revision':7}
        : raw;
    },(){});
    session.dispatch({'op':'state'});
    final snapshot=session.state;
    final result=session.planInnerSilence906('selected');
    expect(calls.last,{'op':'plan_inner_silence908','id':'selected','expected_revision':7,'expected_tick':3050});
    expect(session.state,same(snapshot));
    expect(result['blocked'],raw['blocked']);
    expect(()=>((result['blocked'] as List).first as Map)['reason']='rewritten',throwsUnsupportedError);
    expect(()=>session.planInnerSilence906('other'),throwsStateError);
    expect(calls,hasLength(2));
    raw.remove('blocked');
    expect(()=>session.planInnerSilence906('selected'),throwsStateError);
    expect(session.state,same(snapshot));
  });
}