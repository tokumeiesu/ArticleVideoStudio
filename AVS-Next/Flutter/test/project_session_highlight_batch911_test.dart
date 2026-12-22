import 'package:flutter_test/flutter_test.dart';
import '../lib/project_session.dart';

void main(){
  test('digest preview preserves ordered cue IDs and never changes the workspace',(){
    final commands=<Map<String,dynamic>>[];
    final rows=<Map<String,dynamic>>[
      {'cue_id':'after','start':32000,'duration':1200,'source_in':8000,'source_end':9200,'speed_start':1.0,'speed_end':1.0},
      {'cue_id':'before','start':33200,'duration':1600,'source_in':2000,'source_end':3600,'speed_start':1.0,'speed_end':1.0},
    ];
    final receipt=<String,dynamic>{'start':32000,'duration':2800,'clips':rows,'lane':'new','lane_name':'見どころダイジェスト'};
    final session=ProjectSession((command){
      commands.add(command);
      return command['op']=='state'
          ? {'project':{'nodes':[{'id':'selected'}]},'selection':['selected'],'tick':450,'revision':9}
          : receipt;
    },(){});
    session.dispatch({'op':'state'});
    final snapshot=session.state;
    final ids=['after','before'];
    final result=session.transcriptHighlightBatchPreview911('selected',ids);
    expect(result,receipt);
    expect(commands.last,{'op':'preview_transcript_highlight_batch911','id':'selected',
      'cue_ids':['after','before'],'expected_revision':9,'expected_tick':450});
    ids.removeLast();
    expect(commands.last['cue_ids'],['after','before']);
    expect(()=>((result['clips'] as List).first as Map)['source_in']=1,throwsUnsupportedError);
    expect(session.state,same(snapshot));
    for(final bad in [<String>[],['after','after'],['1','2','3','4']]){
      expect(()=>session.transcriptHighlightBatchPreview911('selected',bad),throwsStateError);
    }
    expect(commands,hasLength(2));
    receipt['clips']=[];
    expect(()=>session.transcriptHighlightBatchPreview911('selected',['after']),throwsStateError);
    expect(session.state,same(snapshot));
  });
}