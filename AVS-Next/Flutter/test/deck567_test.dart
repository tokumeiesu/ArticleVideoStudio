import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/deck_ai561.dart';
void main(){
 test('narration permission requires natural-language audio request',(){expect(deckNarrationRequested567('全スライドにナレーションを追加'),isTrue);expect(deckNarrationRequested567('文字を大きくして'),isFalse);expect(deckNarrationRequested567('ナレーションを削除して'),isFalse);});
 test('plan identifies narration in existing single, batch and new decks',(){
  expect(deckPlanHasNarration567(parseDeckPlan561('{"action":"edit","steps":[{"action":"narration"}]}')),isTrue);
  expect(deckPlanHasNarration567(parseDeckPlan561('{"action":"edit_many","batches":[{"slide":"A","steps":[{"action":"notes"}]},{"slide":"B","steps":[{"action":"narration"}]}]}')),isTrue);
  expect(deckPlanHasNarration567(parseDeckPlan561('{"action":"create","slides":[{"narration":{"text":"hello"}}]}')),isTrue);
  expect(deckPlanHasNarration567(parseDeckPlan561('{"action":"edit_many","batches":[{"steps":[{"action":"notes"}]}]}')),isFalse);
 });
}
