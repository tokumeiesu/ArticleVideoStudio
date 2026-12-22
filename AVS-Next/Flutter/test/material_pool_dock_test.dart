import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/material_pool_dock.dart';
import 'package:avs_next/dock_registry.dart';
import 'package:avs_next/core.dart';
void main(){
 test('old semantic labels and membership use the common asset record',(){
  final Json asset={'id':'a','name':'素材','kind':'image','path':'/tmp/coast.png','legacy':{'Label':'海','Description':'夕景','Mood':'静か','Usage':'背景','Tags':'海岸','Source':'自作','Labeled':true,'GeneralPurpose':true}};
  expect(semanticPoolMatch(asset,'夕景 背景'),isTrue);expect(semanticPoolMatch(asset,'coast.png'),isTrue);expect(semanticPoolMatch(asset,'海 音声'),isFalse);expect(poolIsGeneral(asset),isTrue);
  expect(poolIsGeneral({...asset,'legacy':{'Labeled':false,'GeneralPurpose':true}}),isFalse);
  expect(poolAssetVisible({...asset,'legacy':{'Origin':'telop-preset'}}),isFalse);
 });
 test('live folder leaves are hidden only when exclusively nested',(){
  expect(nestedOnlyAssetIds([{'asset':'a','parent':'f'},{'asset':'b','parent':'f'},{'asset':'b','parent':null},{'asset':null,'parent':null}]),{'a'});
 });
 test('both original docks register independently without workspace restrictions',(){
  for(final id in ['素材プール','汎用素材プール']){expect(dockRegistration(id,[])?.builder,isNotNull);expect(primaryDockCatalog([]),contains(id));}
 });
}
