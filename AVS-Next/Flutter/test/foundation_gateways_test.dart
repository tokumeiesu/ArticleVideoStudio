import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/core.dart';
import 'package:avs_next/project_session.dart';
import 'package:avs_next/project_transfer.dart';
import 'package:avs_next/project_edits.dart';
import 'package:avs_next/project_transport.dart';
import 'package:avs_next/dock_transfer.dart';
import 'package:avs_next/dock_registry.dart';
import 'package:avs_next/dock_host.dart';
import 'package:avs_next/production_jobs.dart';

Json sample({int revision=4,bool readOnly=false,bool locked=false})=>{
  'revision':revision,'tick':0,'selection':['n'],'project':{
    'read_only':readOnly,'tick_rate':1000,
    'assets':[{'id':'a','kind':'image'},{'id':'b','kind':'audio'}],
    'folder_assets':[{'id':'fa'}],
    'lanes':[{'id':'l','locked':locked},{'id':'l2','locked':false}],
    'nodes':[
      {'id':'f','name':'Folder','lane':'l','parent':null,'asset':null,'start':0,'duration':10000},
      {'id':'n','name':'Leaf','lane':'l2','parent':'f','asset':'a','start':0,'duration':5000},
      {'id':'g','name':'Other folder','lane':'l2','parent':null,'asset':null,'start':0,'duration':10000},
      {'id':'h','name':'Child folder','lane':'l2','parent':'f','asset':null,'start':0,'duration':5000},
    ]
  }
};
void main(){
  test('session snapshot is detached and recursively immutable',(){
    final response=sample();final session=ProjectSession((_)=>response,(){});
    final snapshot=session.dispatch({'op':'state'});
    expect(()=>snapshot['tick']=50,throwsUnsupportedError);
    expect(()=>session.list('assets').first['kind']='video',throwsUnsupportedError);
    expect(()=>session.list('nodes').clear(),throwsUnsupportedError);
    (response['project']['assets'] as List).first['kind']='video';
    expect(session.list('assets').first['kind'],'image');session.close();
  });
  test('session owns asset selection, preserves seek, clears on replacement and rejects missing IDs',(){
    final session=ProjectSession((cmd)=>sample(revision:cmd['op']=='new'?5:4),(){});
    session.dispatch({'op':'state'});session.selectAsset('b');
    session.dispatch({'op':'seek'});expect(session.selectedAssetId,'b');
    session.dispatch({'op':'select'});expect(session.selectedAssetId,'a');
    session.selectAsset('missing');expect(session.selectedAssetId,isNull);
    session.selectAsset('b');session.dispatch({'op':'new'});expect(session.selectedAssetId,isNull);
    session.close();
  });
  test('common transfer preserves mixed kinds and placement identities, rejects stale IDs, cycles, locked and missing lanes',(){
    var state=sample();final session=ProjectSession((_)=>state,(){});session.dispatch({'op':'state'});
    final transfer=ProjectTransfer(session);
    expect(transfer.dropCommand(const PoolAssetDrag('b',4),'l2','f',2500),{'op':'place','asset':'b','parent':'f','lane':'l2','start':2500,'duration':5000,'expected_revision':4,'overwrite':true});
    expect(transfer.dropCommand(const FolderAssetDrag('fa',4),'l2','f',2000)?['op'],'place_folder_asset');
    expect(transfer.dropCommand(const FolderTransferDrag('f',4),'l2','g',2000),{'op':'reparent','id':'f','parent':'g','lane':'l2','tick':2000,'expand':true,'expected_revision':4,'overwrite':true});
    expect(transfer.dropCommand(const HierarchyDrag('n',4),'l2','g',2000),{'op':'reparent','id':'n','parent':'g','lane':'l2','tick':2000,'expand':true,'expected_revision':4,'overwrite':true});
    expect(transfer.dropCommand(const HierarchyDrag('n',4),'l','f',1200)?['lane'],'l');
    expect(transfer.hierarchyDropCommand(const HierarchyDrag('n',4),'g',2000),{'op':'reparent','id':'n','parent':'g','expand':true,'expected_revision':4});
    expect(transfer.hierarchyDropCommand(const PoolAssetDrag('b',4),'f',2000)?['start'],2000);
    expect(transfer.hierarchyDropCommand(const HierarchyDrag('f',4),'h',2000),isNull);
    expect(transfer.captureCommand(const FolderTransferDrag('f',4))?['id'],'f');
    expect(transfer.dropCommand(const FolderTransferDrag('f',4),'l2','h',0),isNull);
    expect(transfer.dropCommand(const PoolAssetDrag('b',3),'l2','f',0),isNull);
    expect(transfer.dropCommand(const PoolAssetDrag('b',4),'missing','f',0),isNull);
    state=sample(locked:true);session.dispatch({'op':'state'});expect(transfer.canDrop(const PoolAssetDrag('b',4),'l','f'),isFalse);
    state=sample(readOnly:true);session.dispatch({'op':'state'});expect(transfer.canDrop(const PoolAssetDrag('b',4),'l2',null),isFalse);
    session.close();
  });
  test('gateway returns one committed result even if shell notification fails',(){
    var calls=0;final session=ProjectSession((cmd){calls++;if(cmd['op']=='bad')throw StateError('bad');return sample();},(){});
    final transport=ProjectTransport(readState:()=>session.state,canPlay:()=>true,seekCore:(_){},changed:(){},reportError:(_){},createAudio:()=>throw StateError('unused'));
    final gateway=ProjectEdits(session,transport);final errors=<Object>[];
    final result=gateway.execute({'op':'select'},onCommitted:()=>throw StateError('UI'),onRefreshError:errors.add);
    expect(identical(result,session.state),isTrue);expect(calls,1);expect(errors,hasLength(1));
    expect(gateway.selectionCommand('n',true)['ids'],isEmpty);
    expect(()=>gateway.execute({'op':'select','expected_revision':3}),throwsStateError);expect(calls,1);
    expect(()=>gateway.execute({'op':'bad'}),throwsStateError);expect(calls,2);expect(identical(result,session.state),isTrue);
    final value=<String,dynamic>{'x':1};final cmd=ProjectEdits.transformCommand('n',4,value);value['x']=2;expect(cmd['transform']['x'],1);
    transport.close();session.close();
  });
  testWidgets('dock host resolves all built-in roles and aliases without workspace-dependent dispatch',(tester)async{
    final host=DockHost({for(final role in DockRole.values)role:(placement)=>Text('${role.name}:$placement',textDirection:TextDirection.ltr)});
    for(final name in registeredDockNames(['external.demo'])){
      if(dockRegistration(name,['external.demo'])!.builder!=null){expect(host.build(name,['external.demo']),isA<Widget>());continue;}
      await tester.pumpWidget(host.build(name,['external.demo']));
      expect(find.text('${dockRegistration(name,['external.demo'])!.role.name}:$name'),findsOneWidget);
    }
    expect(()=>DockHost({}),throwsStateError);
  });
  test('shared production state emits real progress and terminal result',()async{
    final jobs=ProductionJobs();final observed=<ProductionStatus>[];final gate=Completer<int>();
    jobs.addListener(()=>observed.add(jobs.get('work')!.status));
    final run=jobs.run<int>('work',(r){r.report(20);return gate.future;},onCancel:(){});
    expect(jobs.snapshots.single.percent,20);expect(jobs.cancel('work'),isTrue);
    gate.complete(2);expect(await run,2);expect(observed,[ProductionStatus.running,ProductionStatus.running,ProductionStatus.cancelling,ProductionStatus.succeeded]);
    jobs.close();jobs.close();
  });
}
