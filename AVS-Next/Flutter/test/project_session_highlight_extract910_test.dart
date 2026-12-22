import 'package:flutter_test/flutter_test.dart';
import '../lib/project_session.dart';

void main(){
  test('preview extract reads the selected cue without mutating the workspace transport',(){
    final commands=<Map<String,dynamic>>[];
    final receipt=<String,dynamic>{
      'start':21300,'duration':2100,'source_in':8500,'source_end':12700,
      'speed_start':2.0,'speed_end':2.0,'lane':'new','lane_name':'見どころ抜粋',
    };
    final session=ProjectSession((command){
      commands.add(command);
      return command['op']=='state'
       ? {'project':{'nodes':[{'id':'selected'}]},'selection':['selected'],'tick':9250,'revision':12}
       : receipt;
    },(){});
    session.dispatch({'op':'state'});
    final pinned=session.state;
    final plan=session.transcriptHighlightExtractPreview910('selected','cue-original');
    expect(plan,receipt);
    expect(session.state,same(pinned));
    expect(commands.last,{'op':'preview_transcript_highlight_extract910',
      'id':'selected','cue_id':'cue-original','expected_revision':12,'expected_tick':9250});
    expect(()=>plan['source_end']=1,throwsUnsupportedError);
    expect(()=>session.transcriptHighlightExtractPreview910('other','cue-original'),throwsStateError);
    expect(commands,hasLength(2));
    receipt['lane']='existing';
    expect(()=>session.transcriptHighlightExtractPreview910('selected','cue-original'),throwsStateError);
    expect(session.state,same(pinned));
  });
}