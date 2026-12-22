import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/project_session.dart';
import 'package:avs_next/pool_import454.dart';

void main(){
  ProjectSession make()=>ProjectSession((cmd){
    if(cmd['op']=='fail')throw StateError('failed command');
    return {'revision':cmd['revision']??4,'selection':<String>[],
      'project':{'read_only':cmd['read_only']??false,'assets':[],'nodes':[]}};
  },(){});
  test('ordinary edits keep a pending import and use current revision',(){
    final s=make();s.dispatch({'op':'state'});final job=PoolImport454(s);
    s.dispatch({'op':'move','revision':5});
    expect(job.valid(s),isTrue);expect(job.revisionForCommit(s),5);
    s.dispatch({'op':'undo','revision':6});expect(job.revisionForCommit(s),6);
    expect(()=>s.dispatch({'op':'fail'}),throwsStateError);expect(job.valid(s),isTrue);
    s.close();expect(job.valid(s),isFalse);
  });
  test('new, load and legacy import invalidate even if revision is unchanged',(){
    for(final op in ['new','load','import_legacy']){
      final s=make();s.dispatch({'op':'state'});final job=PoolImport454(s);
      s.dispatch({'op':op,'revision':4});expect(job.valid(s),isFalse);
      expect(()=>job.revisionForCommit(s),throwsStateError);s.close();
    }
  });
  test('cancel, read-only and another session cannot publish',(){
    final s=make(),other=make();s.dispatch({'op':'state'});other.dispatch({'op':'state'});
    final job=PoolImport454(s);expect(job.valid(other),isFalse);
    s.dispatch({'op':'state','read_only':true});expect(job.valid(s),isFalse);
    s.dispatch({'op':'state'});job.cancelled=true;expect(job.valid(s),isFalse);
    expect(()=>job.revisionForCommit(s),throwsStateError);s.close();other.close();
  });
}
