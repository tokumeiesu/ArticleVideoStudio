import 'dart:convert';
import 'core.dart';

/// Model output is data only. A replacement must separately pass the existing
/// video-agent parser and Core dry run before it can be considered for apply.
class ReviewDecision447 {
  const ReviewDecision447(this.decision,this.reason,this.replacement);
  final String decision,reason;
  final Json? replacement;
}
ReviewDecision447 parseReviewDecision447(String raw,{required bool allowRevision}){
  if(raw.length>18000)throw const FormatException('評価応答の容量超過');
  final x=jsonDecode(raw);
  if(x is! Map<String,dynamic>||x.length!=3||!x.containsKey('plan')||x['reason'] is! String)throw const FormatException('評価応答形式不正');
  final decision=x['decision'],reason=(x['reason'] as String).trim(),plan=x['plan'];
  if(reason.isEmpty||reason.runes.length>400)throw const FormatException('評価理由不正');
  if(decision=='keep'||decision=='stop'){
    if(plan!=null)throw const FormatException('維持・停止に編集計画は指定できません');
    return ReviewDecision447(decision as String,reason,null);
  }
  if(decision!='revise'||!allowRevision||plan is! Map<String,dynamic>)throw const FormatException('再計画は1回までです');
  return ReviewDecision447('revise',reason,plan);
}
