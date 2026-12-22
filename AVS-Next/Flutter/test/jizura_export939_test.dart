import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/jizura_export939.dart';

void main(){
 test('selected animation preserves timing and excludes unrelated clips',(){
  final data={'tick_rate':1000,'nodes':[
   {'id':'folder','asset':null,'start':100,'duration':800,'legacy':{'jizura835':{}}},
   {'id':'two','asset':'x','parent':'folder','start':500,'duration':300},
   {'id':'one','asset':'y','parent':'folder','start':120,'duration':200},
   {'id':'other','asset':'z','start':100,'duration':900}
  ]};
  final plan=jizuraExportPlan939(data,['two','one'])!;
  expect(plan.start,120);expect(plan.end,800);
  expect((plan.project['nodes'] as List).map((n)=>n['id']).toSet(),{'folder','one','two'});
  expect((data['nodes'] as List).length,4);
  expect(jizuraExportPlan939(data,['one','other']),isNull);
 });
}
