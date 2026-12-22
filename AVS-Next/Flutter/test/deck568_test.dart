import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/deck_ai561.dart';
void main(){
 test('explicit single total duration only',(){expect(deckFitSeconds568('動画全体を3分にして'),180);expect(deckFitSeconds568('全体を45.5秒にして'),45.5);expect(deckFitSeconds568('各スライドを5秒にして'),isNull);expect(deckFitSeconds568('全体を3分、各スライドを5秒'),isNull);expect(deckFitSeconds568('全体を0秒'),isNull);});
 test('caption and motion permissions',(){expect(deckCaptionsRequested568('字幕を追加'),isTrue);expect(deckCaptionsRequested568('字幕を削除'),isFalse);expect(deckMotionRequested568('タイトルをフェードイン'),isTrue);expect(deckMotionRequested568('文章を短くして'),isFalse);expect(deckPlanCaptions568(parseDeckPlan561('{"action":"edit_many","batches":[{"steps":[{"action":"captions"}]}]}')),isTrue);});
}
