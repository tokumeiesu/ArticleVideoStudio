import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/core.dart';
import 'package:avs_next/project_session.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:avs_next/dock_transfer.dart';
import 'package:avs_next/dock_identity.dart';

void main(){
  test('project focus shares arbitrary consumers, rejects leaf and clears on project replacement',(){
    var nodes=<Json>[{'id':'f','asset':null},{'id':'g','asset':null},{'id':'a','asset':'asset'}];
    final session=ProjectSession((r){if(r['op']=='bad')throw StateError('rejected');return {'project':{'nodes':nodes},'selection':[]};},(){});
    session.dispatch({'op':'state'});final focus=session.focus;
    expect(focus.setFolder('hierarchy','f'),isTrue);expect(focus.setFolder('image','f'),isTrue);expect(focus.setFolder('third-party','g'),isTrue);
    final generation=focus.generation;expect(focus.setFolder('hierarchy','a'),isFalse);expect(focus.generation,generation);
    expect(()=>session.dispatch({'op':'bad'}),throwsStateError);expect(focus.folder('hierarchy'),'f');
    nodes=[{'id':'g','asset':null}];session.dispatch({'op':'state'});expect(focus.folder('hierarchy'),isNull);expect(focus.folder('image'),isNull);expect(focus.folder('third-party'),'g');
    session.dispatch({'op':'load'});expect(focus.folder('third-party'),isNull);session.close();
  });
  test('live placement cache does not parse names or impose a slot limit',(){
    final cache=DockPlacementCache<Object>();final first=cache.obtain('a','タイムライン 2',Object.new);final other=cache.obtain('a','plugin/id:32',Object.new);
    expect(first, isNot(same(other)));expect(cache.obtain('a','タイムライン 2',Object.new),same(first));
    cache.retainPlacements({'a':['plugin/id:32']});expect(cache.length,1);expect(cache.obtain('a','plugin/id:32',Object.new),same(other));
  });
  test('single session updates only after successful native reply and closes once',(){
    var count=0,closed=0;
    final session=ProjectSession((request){if(request['op']=='bad')throw StateError('rejected');return {'revision':++count,'selection':['n'],'project':{'nodes':[{'id':'n'}]}};},()=>closed++);
    final first=session.dispatch({'op':'state'});
    expect(session.node('n')?['id'],'n');expect(session.selection,['n']);
    expect(()=>session.dispatch({'op':'bad'}),throwsStateError);expect(identical(session.state,first),isTrue);
    expect(session.dispatch({'op':'seek'})['revision'],2);session.close();session.close();expect(closed,1);
    expect(()=>session.dispatch({'op':'state'}),throwsStateError);
  });
  test('typed transfer references reject missing or stale IDs and preserve context',(){
    final Json state={'revision':4,'project':{'assets':[{'id':'a'}],'nodes':[{'id':'n'}],'folder_assets':[{'id':'f'}]}};
    expect(const PoolAssetDrag('a',4).validIn(state),isTrue);
    expect(const FolderAssetDrag('f',4).validIn(state),isTrue);
    expect(const FolderTransferDrag('n',4).validIn(state),isTrue);
    expect(const PoolAssetDrag('n',4).validIn(state),isFalse);
    expect(const HierarchyDrag('n',3).validIn(state),isFalse);
    final manifest={'inputs':['image'],'permissions':['asset.read']};final asset={'id':'a','kind':'image'};
    expect(acceptsWholeAsset(manifest,asset),isTrue);
    expect(acceptsWholeAsset(manifest,asset,hasPlacement:true),isFalse);
    expect(acceptsWholeAsset(manifest,asset,hasRange:true),isFalse);
    expect(acceptsWholeAsset({'inputs':['image'],'permissions':[]},asset),isFalse);
  });
  test('jobs remain active until worker confirms outcome, late cancel cannot erase commit',()async{
    final jobs=ProductionJobs();final gate=Completer<int>();var requests=0;
    final running=jobs.run<int>('export',(r){r.report(30);r.report(10);return gate.future;},onCancel:()=>requests++);
    expect(jobs.get('export')?.percent,30);
    await expectLater(jobs.run<int>('export',(_)async=>0),throwsStateError);
    expect(jobs.cancel('export'),isTrue);expect(requests,1);expect(jobs.hasActive,isTrue);
    expect(jobs.get('export')?.status,ProductionStatus.cancelling);
    gate.complete(7);expect(await running,7);expect(jobs.get('export')?.status,ProductionStatus.succeeded);
    expect(jobs.get('export')?.percent,100);expect(jobs.hasActive,isFalse);
  });
  test('failure and worker cancellation recorded, closed manager rejects work',()async{
    final jobs=ProductionJobs();
    await expectLater(jobs.run<int>('x',(_)async=>throw StateError('failed')),throwsStateError);
    expect(jobs.get('x')?.status,ProductionStatus.failed);
    await expectLater(jobs.run<int>('x',(_)async=>throw const ProductionCancelled()),throwsA(isA<ProductionCancelled>()));
    expect(jobs.get('x')?.status,ProductionStatus.cancelled);
    jobs.close();await expectLater(jobs.run<int>('x',(_)async=>1),throwsStateError);
  });
}
