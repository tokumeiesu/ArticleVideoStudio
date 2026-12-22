import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/project_session.dart';
import 'package:avs_next/core.dart';
void main(){
 test('transport tick keeps the same immutable project and rejects stale snapshots',(){
  var stale=false;
  final session=ProjectSession((cmd){
   if(cmd['op']=='state')return <String,dynamic>{'revision':4,'tick':0,'project':{'assets':<Json>[], 'nodes':<Json>[], 'lanes':<Json>[]},'selection':<String>[]};
   expect(cmd['op'],'seek_preview');expect(cmd['expected_revision'],4);
   return <String,dynamic>{'revision':stale?5:4,'tick':cmd['tick'],'selection_properties':<String,dynamic>{},'preview':<Json>[],'composite_preview':<Json>[],'scene_render_preview':<Json>[],'message':''};
  },(){});
  session.dispatch({'op':'state'});final project=session.project;
  for(var i=1;i<=120;i++){session.seekPreview(i);expect(identical(session.project,project),isTrue);expect(session.state['tick'],i);}
  stale=true;expect(()=>session.seekPreview(121),throwsStateError);expect(session.state['tick'],120);session.close();
 });
}
