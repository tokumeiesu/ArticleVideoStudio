import 'package:flutter_test/flutter_test.dart';
import '../lib/core.dart';
import '../lib/digest_isolation918.dart';
import '../lib/project_session.dart';

void main(){
 final plan=<String,dynamic>{'id':'a','start':14000,'duration':5000,'end':19000,'members':['a','b'],
   'intro':'n','captions':['c1','c2'],'headings':['h1','h2'],'unrelated_overlap_count':2};
 Json detached()=>{'nodes':[for(final id in ['a','b','n','c1','c2','h1','h2'])
   <String,dynamic>{'id':id,'parent':null}], 'assets':<Json>[],'tick_rate':1000};
 test('accepted native snapshot keeps exactly approved layers without changing source session',(){
   var invoked=<String,dynamic>{};
   final source=detached();
   (source['nodes'] as List).add({'id':'overlap','parent':null});
   final session=ProjectSession((request){
     if(request['op']=='prepare_digest_export918'){
       invoked=request;
       return {'plan':plan,'project':detached()};
     }
     (source['nodes'] as List).first['legacy']={'digest_export917':{'id':'a'}};
     return {'revision':21,'tick':13900,'project':source,'selection':['a']};
   },(){});
   session.dispatch({'op':'state'});
   final original=session.project;
   final output=session.prepareDigestExport918(plan);
   expect(invoked,{'op':'prepare_digest_export918','id':'a','expected_revision':21,'expected_tick':13900});
   expect(session.project,same(original));expect(session.node('overlap'),isNotNull);
   expect((output.project['nodes'] as List).length,7);
   expect(()=> (output.project['nodes'] as List).add({}),throwsUnsupportedError);
 });
 test('rejects leaks, absent decoration, invalid parent, and any stale receipt',(){
   final leak=detached();(leak['nodes'] as List).last['id']='external';
   final missing=detached();(missing['nodes'] as List).removeLast();
   final parent=detached();(parent['nodes'] as List).last['parent']='external';
   for(final p in [leak,missing,parent]){
     expect(()=>parseDigestIsolation918({'plan':plan,'project':p},plan),throwsFormatException);
   }
   expect(()=>parseDigestIsolation918({'plan':{...plan,'start':14001},'project':detached()},plan),
     throwsFormatException);
 });
}
