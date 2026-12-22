import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/media_analysis_metadata555.dart';
void main(){
  test('subtitle works for valid metadata and rejects malformed legacy types',(){
    for(final asset in <Map<String,dynamic>?>[null,{}, {'legacy':42}, {'legacy':{'subtitle436':'old'}}, {'legacy':{'subtitle436':{'text':123}}}]){
      expect(mediaAnalysisSubtitle555(asset),isNull);
    }
    expect(mediaAnalysisSubtitle555({'legacy':{'subtitle436':{'text':'字幕'}}}),'字幕');
    expect(mediaAnalysisLegacy555({'legacy':{'subtitle_link439':{'status':'linked'}}},'subtitle_link439'),{'status':'linked'});
  });
  test('saved analysis rejects missing and wrongly typed rows without throwing',(){
    final valid=<String,dynamic>{'duration':2.0,'peak':0.5,'segments':[<String,dynamic>{'start':0,'end':1,'text':'a'}],'silence':[<String,dynamic>{'start':1,'end':2}]};
    expect(validMediaAnalysis555(valid),same(valid));
    for(final malformed in [null,42,{}, {...valid,'peak':double.nan}, {...valid,'segments':null}, {...valid,'segments':[42]}, {...valid,'segments':[<String,dynamic>{'start':0,'end':1,'text':5}]}, {...valid,'silence':[<String,dynamic>{'start':'1','end':2}]}]){
      expect(validMediaAnalysis555(malformed),isNull);
    }
  });
}
