import 'caption_flow900.dart';
import 'core.dart';
import 'narration_plan901.dart';
import 'subtitles436.dart';
import 'video_agent435.dart';

bool isBatchRequest902(String input)=>RegExp(r'^\s*まとめて[:：]?[ \t]*(?:\r?\n|$)').hasMatch(input);

class EditBatch902 {
 const EditBatch902({required this.video,required this.caption,required this.speech,required this.style,
    required this.captionDuration,required this.folder,required this.epoch});
 final VideoAgentPlan435 video;
 final String? caption,speech,folder;
 final SubtitleStyle827 style;
 final int captionDuration;
 final Object? epoch;
 int get count=>1+(caption!=null?1:0)+(speech!=null?1:0);
}

EditBatch902 parseEditBatch902(String input,List<Json> selected,int rev,int tick,int rate,
    {required SubtitleStyle827 style,required double captionSeconds,required String? folder,required Object? epoch}){
 if(!isBatchRequest902(input)||input.length>2000||selected.length!=1||rate<=0)throw const FormatException('動画を1つ選び、まとめて指示を入力してください');
 final lines=input.trim().split(RegExp(r'\r?\n')).skip(1).map((s)=>s.trim()).where((s)=>s.isNotEmpty).toList();
 if(lines.length<2||lines.length>3)throw const FormatException('カットと、テロップまたは読み上げを1行ずつ指定してください');
 VideoAgentPlan435? video;
 String? caption,speech;
 for(final line in lines){
  final c=captionInstruction900(line),n=narrationInstruction901(line);
  if(c!=null&&caption==null){caption=c;continue;}
  if(n!=null&&speech==null){speech=n;continue;}
  final cut=quickVideoEdit899(line,selected,rev,tick,rate);
  if(cut==null||video!=null)throw const FormatException('重複または未対応の指示があるため、何も変更していません');
  video=cut;
 }
 if(video==null||(caption==null&&speech==null))throw const FormatException('カットと、テロップまたは読み上げが必要です');
 final length=(captionSeconds*rate).round();
 if(caption!=null&&(length<=0||length>rate*120))throw const FormatException('テロップの表示時間が範囲外です');
 return EditBatch902(video:video,caption:caption,speech:speech,style:style,captionDuration:length,folder:folder,epoch:epoch);
}
