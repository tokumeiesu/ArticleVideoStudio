import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/core.dart';
import 'package:avs_next/dock_services.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:avs_next/project_session.dart';
import 'package:avs_next/project_transfer.dart';
import 'package:avs_next/project_transport.dart';
import 'package:avs_next/puppet_bindings.dart';
import 'package:avs_next/puppet_docks.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/workspace_contract.dart';

void main(){
  test('folder selection is automatic, stable and never guesses between multiple folders',(){
    final nodes=<Json>[{'id':'a','asset':null},{'id':'b','asset':null},{'id':'sub','asset':null,'parent':'a'},{'id':'p','asset':'model','parent':'sub'},{'id':'image','asset':'photo','parent':'b'}];
    final assets=<Json>[{'id':'model','kind':'puppet'},{'id':'photo','kind':'image'}];
    expect(resolvePuppetFolder608(nodes,assets,[],null),isNull);
    expect(resolvePuppetFolder608(nodes,assets,['b'],'a'),'b');
    expect(resolvePuppetFolder608(nodes,assets,['p'],null),'sub');
    expect(resolvePuppetFolder608(nodes,assets,['p'],'a'),'a');
    expect(resolvePuppetFolder608(nodes,assets,['image'],'a'),'a');
    expect(resolvePuppetFolder608(nodes,assets,['a','b'],null),isNull);
    expect(resolvePuppetFolder608([nodes.first],assets,[],null),'a');
    expect(resolvePuppetFolder608([],assets,[],'a'),isNull);
    expect(isStockPuppetGrid608(['2Dモデリング','素材プール','タイムライン'],null),isTrue);
    expect(isStockPuppetGrid608(['2Dモデリング','素材プール','タイムライン'],defaultWorkspaceTree('2Dモデリング')),isFalse);
  });
  test('resource parameter creation preserves tail, uses normalized key grid and unique ids',(){
    final a=PuppetDocument.empty('rig').editRoot((r)=>r['groups']=[{'groupUUID':2,'name':'Group'}]);
    final b=a.addParameter608(xy:true,signed:true).addParameter608(xy:false,signed:false);
    expect(b.parameters[0]['uuid'],3);expect(b.parameters[1]['uuid'],4);
    expect(PuppetAxis606.read(b.parameters[0],1).points,[0,.5,1]);
    expect(PuppetAxis606.read(b.parameters[1],0).points,[0,1]);
    expect(b.tail,a.tail);expect(PuppetDocument.parse(b.encode()).parameters.length,2);expect(b.addNode(0,'node').parts.last.raw['uuid'],5);
  });
  test('viewport picks visible frontmost triangles and respects fixed model frame',(){
    final png=Uint8List.fromList([137,80,78,71,13,10,26,10]);
    final a=PuppetDocument.empty('rig').appendImage(0,'A',png,10,10).appendImage(0,'B',png,10,10).changed(2,(n)=>n['zsort']=5.0);
    expect(hitPuppetPart608(a,a,const Size(200,200),const Offset(100,100)),2);
    final b=a.changed(2,(n)=>n['enabled']=false);
    expect(hitPuppetPart608(b,a,const Size(200,200),const Offset(100,100)),1);
    expect(hitPuppetPart608(b,a,const Size(200,200),const Offset(0,0)),isNull);
  });
  testWidgets('empty editor shows Resources and canvas without folder selection button', (tester)async{
    final jobs=ProductionJobs(), controls=PuppetControls();
    final session=ProjectSession((_)=> <String,dynamic>{},(){});
    final transport=ProjectTransport(readState:()=>session.state,canPlay:()=>false,seekCore:(_){},changed:(){},reportError:(_){},createAudio:()=>throw StateError('not playing'));
    Future<void> show(Size size)async{
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(MaterialApp(home:Scaffold(body:DockServices(puppet:PuppetBindings(controls,(_,__,___,____,_____)async{}),registerExternalDock:(){},jobs:jobs,transport:transport,transfers:ProjectTransfer(session),focus:session.focus,changeFolderFocus:session.focus.setFolder,snapshot:<String,dynamic>{'revision':1,'tick':0,'selection':[],'project':{'nodes':[],'assets':[]}},selectedAssetId:null,busy:false,selectAsset:(_){},execute:(_)=><String,dynamic>{},command:(_){},select:(_,__){},child:const PuppetModeling606()))));
      await tester.pump();
      expect(find.text('Resources'),findsOneWidget);expect(find.text('Parameters'),findsOneWidget);expect(find.text('Nodes'),findsOneWidget);expect(find.byTooltip('対象フォルダーを選択'),findsNothing);expect(tester.takeException(),isNull);
    }
    await show(const Size(900,600));await show(const Size(380,600));
    await tester.pumpWidget(const SizedBox.shrink());await tester.binding.setSurfaceSize(null);controls.dispose();jobs.close();transport.close();session.close();
  });
}
