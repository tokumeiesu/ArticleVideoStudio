// Stored projects may contain old, missing or malformed legacy metadata.
Object? mediaAnalysisLegacy555(Map<String,dynamic>? asset,String key){
  final legacy=asset?['legacy'];
  return legacy is Map ? legacy[key] : null;
}
String? mediaAnalysisSubtitle555(Map<String,dynamic>? asset){
  final subtitle=mediaAnalysisLegacy555(asset,'subtitle436');
  final text=subtitle is Map ? subtitle['text'] : null;
  return text is String ? text : null;
}
// Reject malformed saved analysis before the dock's typed casts and rendering.
Map<String,dynamic>? validMediaAnalysis555(Object? value){
  if(value is! Map<String,dynamic>)return null;
  bool finite(Object? n)=>n is num && n.isFinite;
  if(!finite(value['duration'])||!finite(value['peak']))return null;
  bool rows(Object? list,{required bool speech}){
    if(list is! List)return false;
    return list.every((row)=>row is Map<String,dynamic> && finite(row['start']) && finite(row['end']) && (!speech || row['text'] is String));
  }
  return rows(value['segments'],speech:true) && rows(value['silence'],speech:false) ? value : null;
}
