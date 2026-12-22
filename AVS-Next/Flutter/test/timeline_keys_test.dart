import 'package:flutter_test/flutter_test.dart';
import '../lib/timeline_keys.dart';
void main(){
 test('source clock, folder aggregation, clipping and navigation',(){
  final nodes=<Map<String,dynamic>>[
   {'id':'f','parent':null,'start':100,'duration':500},
   {'id':'g','parent':'f','start':0,'duration':900},
   {'id':'x','parent':'g','start':50,'duration':800,'source_in':10,'transform_keys':[{'tick':10},{'tick':100},{'tick':200},{'tick':560}]},
  ];
  final keys=timelineTransformKeys(nodes);
  expect(keys['x'],[140,240]);expect(keys['f'],keys['x']);expect(keys['g'],keys['x']);
  expect(selectedTransformKeyTicks(keys,['f','x']),[140,240]);
  expect(adjacentTransformKey(keys['f']!,140,true),240);expect(adjacentTransformKey(keys['f']!,140,false),isNull);
 });
 test('sparse channels and legacy full keys use the same clipped time axis',(){
  final n=<String,dynamic>{'id':'x','parent':null,'start':100,'duration':600,'source_in':10,'transform_keys':[{'tick':10},{'tick':110,'channels':['x']},{'tick':210,'channels':['y']},{'tick':800,'channels':['x']}]};
  final c=timelineChannelKeys([n],n);expect(c['x'],[100,200]);expect(c['y'],[100,300]);expect(c['opacity'],[100]);
 });
 test('visual bucket does not drop navigation times',(){
  final ticks=[10,11,12,800];expect(visibleTransformKeyMarkers(ticks,0,1000,100),[10,800]);expect(adjacentTransformKey(ticks,10,true),11);
 });
}
