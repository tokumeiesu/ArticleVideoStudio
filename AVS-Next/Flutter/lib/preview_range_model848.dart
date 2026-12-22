import 'core.dart';
const maxPreviewTick848=3600000000;
class PreviewRange848{
 const PreviewRange848(this.start,this.end,this.enabled);
 final int start,end;
 final bool enabled;
 Json toJson()=>{'start':start,'end':end,'enabled':enabled};
}
PreviewRange848? readPreviewRange848(Json project){
 final l=project['legacy'],v=l is Map?l['preview_range848']:null;
 if(v is! Map)return null;final a=v['start'],b=v['end'],e=v['enabled'];
 if(a is! int||b is! int||e is! bool||a<0||b<=a||b>maxPreviewTick848)return null;
 return PreviewRange848(a,b,e);
}

