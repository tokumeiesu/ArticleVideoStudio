import 'package:avs_next/edge_silence905.dart';
import 'package:flutter_test/flutter_test.dart';
void main(){
 final node={'id':'one-clip','name':'試験素材','start':3000,'duration':8000};
 test('review shows both trims and unchanged kept middle; commit binds target revision/tick',(){
  final p=EdgeSilence905.fromPlan({'head':340,'tail':540},node,2,3500,0);
  expect(p.keepStart,3340);expect(p.keepEnd,10460);expect(p.editable,true);
  expect(p.commit(),{'op':'apply_edge_silence905','id':'one-clip','head':340,'tail':540,'expected_revision':2,'expected_tick':3500});
 });
 test('zero, all silence and corrupt receipt cannot be applied as trim',(){
  final p=EdgeSilence905.fromPlan({'head':0,'tail':0,'status':'all_zero'},node,2,3500,0);
  expect(p.editable,false);expect(p.status,'all_zero');
  for(final m in [{'head':8000,'tail':0},{'head':4500,'tail':3500},{'head':-1,'tail':0},{'head':3.2,'tail':0}]){
   expect(()=>EdgeSilence905.fromPlan(m,node,2,3500,0),throwsFormatException);
  }
 });
}
