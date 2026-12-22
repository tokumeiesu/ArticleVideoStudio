import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/deck_connector573.dart';
import 'package:avs_next/deck_shapes564.dart';
import 'package:avs_next/deck_export565.dart';
import 'package:avs_next/deck_import560.dart';
void main(){
 test('image endpoint eligibility excludes background captions and absent dimensions',(){
  final asset={'kind':'image','legacy':{'width':400,'height':800}};
  expect(deckImageEndpoint581({},asset,{'kind':'text'}),isTrue);
  expect(deckImageEndpoint581({},asset,{'kind':'background'}),isFalse);
  expect(deckImageEndpoint581({'legacy':{'deckCaption568':true}},asset,null),isFalse);
  expect(deckImageEndpoint581({}, {'kind':'image','legacy':{'width':0,'height':200}},null),isFalse);
  expect(deckImageEndpoint581({}, {'kind':'image','legacy':{'width':1,'height':1,'subtitle436':{}}},null),isFalse);
 });
 test('new preset mapping and gallery',(){
  expect(deckShapeGroups564.values.expand((v)=>v).toSet().length,108);
  for(final k in ['double_wave','ribbon2','ellipse_ribbon','ellipse_ribbon2','vertical_scroll','horizontal_scroll']){final p=deckPptPreset575(k,null);expect(p,isNotNull);expect(deckPptShapes562[p],k);}
  expect(deckPptPreset575('arc',null),isNull);
 });
}
