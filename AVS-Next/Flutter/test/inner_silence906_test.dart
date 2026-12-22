import 'package:avs_next/inner_silence906.dart';
import 'package:flutter_test/flutter_test.dart';
void main(){
 final source={'id':'selected','name':'素材','start':1000,'duration':4000};
 InnerSilence906 read(List<Map<String,int>> ranges)=>InnerSilence906.fromPlan({'ranges':ranges},source,7,2400,0);
 test('receipts keep absolute ranges and bind only selected operation to native revalidation',(){
  final d=read([{'start':1500,'duration':500},{'start':3000,'duration':650}]);
  expect(d.ranges.map((r)=>r.end),[2000,3650]);
  expect(d.duration-d.ranges[1].duration,3350);
  expect(d.commit(1),{'op':'apply_inner_silence906','id':'selected','start':3000,'duration':650,'expected_revision':7,'expected_tick':2400});
  expect(read([]).ranges,isEmpty);
 });
 test('reject edges, overlap, and malformed output without a typed commit',(){
  for(final r in [
    [{'start':1000,'duration':500}],[{'start':4500,'duration':500}],
    [{'start':1500,'duration':500},{'start':1800,'duration':700}],
    [{'start':1900,'duration':0}],List.generate(9,(i)=>{'start':1010+i*100,'duration':50}),
  ]){
   expect(()=>read(r),throwsFormatException);
  }
 });
}
