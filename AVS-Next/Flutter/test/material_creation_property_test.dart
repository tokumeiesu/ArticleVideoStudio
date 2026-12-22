import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/dock_registry.dart';
import 'package:avs_next/project_session.dart';
import 'package:avs_next/project_transport.dart';
import 'package:avs_next/project_edits.dart';

void main(){
 test('legacy creation identity and separate property module registration',(){
  expect(dockDisplayName('ベクター制作'),'素材を新規作成');
  expect(primaryDockCatalog([]),containsAll(['ベクター制作','プロパティ','素材・姿勢編集']));
  expect(dockRegistration('プロパティ',[])?.builder,isNotNull);
  expect(dockRegistration('素材・姿勢編集',[])?.builder,isNotNull);
 });
 test('stale selection and playhead reject before native dispatch',(){
  var calls=0;
  final session=ProjectSession((_) {calls++;return {'revision':4,'tick':200,'selection':['a'],'project':{'nodes':[{'id':'a'}]}};},(){});
  session.dispatch({'op':'state'});
  final transport=ProjectTransport(readState:()=>session.state,canPlay:()=>false,seekCore:(_){},changed:(){},reportError:(_){},createAudio:()=>throw StateError('unused'));
  final edits=ProjectEdits(session,transport);
  expect(()=>edits.execute({'op':'set_transform','expected_revision':4,'expected_tick':100,'expected_selected':'a'}),throwsStateError);
  expect(()=>edits.execute({'op':'set_transform','expected_revision':4,'expected_tick':200,'expected_selected':'b'}),throwsStateError);
  expect(calls,1);session.close();
 });
}
