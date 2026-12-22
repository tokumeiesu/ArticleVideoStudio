import 'package:flutter_test/flutter_test.dart';
import '../lib/core.dart';
import '../lib/project_session.dart';

List<Json> picks()=>[{'id':'source-b','cue_id':'same-cue'},{'id':'source-a','cue_id':'same-cue'}];

void main(){
 test('native multi-source read and review keep exact order and no project mutation',(){
   final calls=<Json>[];
   final s=ProjectSession((cmd){
     calls.add(cmd);
     if(cmd['op']=='plan_multi_digest_cues920'){
       return {'sources':[for(final id in cmd['ids'] as List)
         {'id':id,'name':'試験 $id','total':1,'cues':[{'id':'same-cue','start':100,'duration':1000,'text':'本文'}]}]};
     }
     if(cmd['op']=='preview_multi_digest920'){
       return {'start':3000,'duration':2000,'end':5000,'lane':'new','lane_name':'ダイジェスト','clips':[
         {'id':'source-b','cue_id':'same-cue','start':3000,'duration':1000,'source_in':3000,'source_end':5000,'speed_start':2,'speed_end':2},
         {'id':'source-a','cue_id':'same-cue','start':4000,'duration':1000,'source_in':1000,'source_end':2000,'speed_start':1,'speed_end':1},
       ]};
     }
     return {'revision':10,'tick':100,'selection':['source-a','source-b'],'project':{'nodes':[],'assets':[]}};
   },(){});
   s.dispatch({'op':'state'});
   final original=s.state;
   expect((s.planMultiDigestCues920(['source-b','source-a'])['sources'] as List).first['id'],'source-b');
   final rows=picks();
   final approved=s.previewMultiDigest920(rows);
   expect(calls.last['op'],'preview_multi_digest920');
   expect(calls.last['expected_revision'],10);
   expect(calls.last['expected_tick'],100);
   expect(calls.last['items'],rows);
   expect((approved['clips'] as List).map((r)=>r['id']),['source-b','source-a']);
   expect(s.state,same(original));
 });
 test('requires every selected clip, repeat cue only for different sources, no fake lanes',(){
   var writes=0;
   final s=ProjectSession((cmd){
     if(cmd['op']=='preview_multi_digest920'){
       writes++;
       return {'start':3000,'duration':1,'end':3001,'lane':'existing','lane_name':'bad','clips':[]};
     }
     return {'revision':10,'tick':100,'selection':['source-a','source-b'],'project':{'nodes':[],'assets':[]}};
   },(){});
   s.dispatch({'op':'state'});
   expect(()=>s.planMultiDigestCues920(['source-a','foreign']),throwsStateError);
   expect(()=>s.previewMultiDigest920([picks().first,picks().first]),throwsFormatException);
   expect(()=>s.previewMultiDigest920([picks().first,{'id':'foreign','cue_id':'unknown'}]),throwsStateError);
   expect(writes,0);
   expect(()=>s.previewMultiDigest920(picks()),throwsStateError);
   expect(writes,1);
 });
}
