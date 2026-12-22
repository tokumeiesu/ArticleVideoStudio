import 'package:avs_next/bundled_aivis_frontend.dart';
import 'package:flutter_test/flutter_test.dart';
void main(){
 final a='a'*64,b='b'*64;
 test('exact app-imported model goes through preparation and first synthesis',()async{
  final available={a:'existing',b:'imported'};
  final calls=<String>[];
  final ready=await admitSelectedAivis820(
   selectHash:()async{calls.add('select');return b;},
   prepare:()async{calls.add('prepare');return true;},
   verify:(hash)async{calls.add(available[hash]!);return true;});
  expect(ready,true);expect(calls,['select','prepare','imported']);
 });
 test('cancelled or invalid selection does not provision or publish',()async{
  for(final raw in [null,'invalid']){
   expect(await admitSelectedAivis820(selectHash:()async=>raw,
    prepare:()async=>throw StateError('must not prepare'),
    verify:(_)async=>throw StateError('must not verify')),false);
  }
 });
 test('refused dependency and failed first synthesis do not report ready',()async{
  expect(await admitSelectedAivis820(selectHash:()async=>a,prepare:()async=>false,
   verify:(_)async=>throw StateError('must not verify')),false);
  expect(await admitSelectedAivis820(selectHash:()async=>a,prepare:()async=>true,
   verify:(hash)async{expect(hash,a);return false;}),false);
 });
}
