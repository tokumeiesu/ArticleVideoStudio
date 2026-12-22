import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/vocal_expression600.dart';
import 'package:avs_next/vocal_openutau587.dart';
import 'package:avs_next/vocal_segments586.dart';

void main(){
 test('drawn points include bounded endpoints and vibrato remains independent',(){
  final expr=expressionCurve600({...defaultExpression600(),'depthCents':35},{250:-50,500:120,750:20});
  expect(expr['startCents'],-50);expect(expr['endCents'],20);expect(expr['depthCents'],35);expect((expr['curve'] as List).length,5);
 });
 test('expression survives segmentation and changes only its phrase key',(){
  final note={'id':1,'track':0,'channel':0,'start':0,'length':480,'pitch':60,'velocity':90,'lyric':'あ'};
  final score={'ppq':480,'end':960,'tempos':[{'tick':0,'us':500000}],'notes':[note]};
  final plain=openUtauParts587(splitVocalScore586(score,0,0)).single.score;
  final value=expressionCurve600(defaultExpression600(),{0:50,1000:-30});
  final changed=openUtauParts587(splitVocalScore586({...score,'notes':[{...note,'expression600':value}]},0,0)).single.score;
  expect(openUtauMidi587(changed)['notes'][0]['expression600'],value);
  final cache=VocalPhraseCache587();expect(cache.key('test',{},plain),isNot(cache.key('test',{},changed)));
 });
}
