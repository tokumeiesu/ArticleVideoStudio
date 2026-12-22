import 'dart:convert';

String expressionKey600(Map n)=>[n['track'],n['channel'],n['start'],n['length'],n['pitch']].join(':');
Map<String,dynamic> defaultExpression600()=>{'startCents':0,'endCents':0,'depthCents':0,'periodMs':170,'lengthPercent':0,'curve':[{'at':0,'cents':0},{'at':1000,'cents':0}]};
Map<String,dynamic>? expressionFor600(Map asset,Map note){final rows=asset['legacy']?['midi_expression600'];final v=rows is Map?rows[expressionKey600(note)]:null;return v is Map?Map<String,dynamic>.from(v):null;}
Object? vocalModelData600(Map asset){final legacy=asset['legacy'],model=legacy?['midi_voice_model592'],expr=legacy?['midi_expression600'];return expr is Map&&expr.isNotEmpty?[model,expr]:model;}
String vocalModelKey600(Map asset)=>jsonEncode(vocalModelData600(asset));
// The original phrase cache key is unchanged when no expression exists.
Map<String,dynamic> expressionCurve600(Map<String,dynamic> prior,Map<int,int> samples){
 final sorted=Map<int,int>.of(samples);if(sorted.isEmpty)return prior;
 final keys=sorted.keys.toList()..sort();sorted.putIfAbsent(0,()=>sorted[keys.first]!);sorted.putIfAbsent(1000,()=>sorted[keys.last]!);
 final all=sorted.keys.toList()..sort();return {...prior,'startCents':sorted[0],'endCents':sorted[1000],'curve':[for(final k in all){'at':k,'cents':sorted[k]}]};
}
