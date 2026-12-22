import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/mesh_environment.dart';
void main(){
 test('tone settings persist and legacy defaults remain unchanged',(){
  const old=MeshRenderSettings();expect(old.toJson().containsKey('toneMap'),false);
  final r=old.edit(exposure:1,toneMap:1,environmentBackground:true);
  expect(MeshRenderSettings.parse(r.toJson()).toJson(),r.toJson());
  expect(r.toneDisplay(.5),closeTo(old.toneDisplay(.5),1e-12));
  expect(()=>MeshRenderSettings.parse({...r.toJson(),'toneMap':3}),throwsFormatException);
  expect(()=>MeshRenderSettings.parse({...r.toJson(),'exposure':9}),throwsFormatException);
  expect(r.edit(unlit:true).shade([0,0,1],1,[200,100,50]),[200,100,50]);
  final env=MeshEnvironment.parse({'rgbe_hex':List.filled(128*64,'80402081').join()});
  final a=r.backgroundColor(env,.5,.5);expect(a,r.backgroundColor(env,959.5,539.5));expect(a[0],greaterThan(a[1]));
 });
}
