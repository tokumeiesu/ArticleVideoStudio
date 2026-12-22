import 'puppet_document.dart';
import 'puppet_physics639.dart';
import 'puppet_pose606.dart';

/// A separate transient physics session per live source. Time is monotonic
/// capture time, not the project playhead. No simulation state is serialized.
class NijiLivePhysics640 {
  NijiLivePhysics640(PuppetDocument doc):session=PuppetPhysicsSession639(doc);
  final PuppetPhysicsSession639 session;
  int? _previousUs;
  int get activeCount=>session.activeCount;
  bool get continuous=>activeCount>0;
  Set<int> get drivenParameters=>session.schedule.layers.expand((layer)=>layer).toSet();
  void validate(){
    if(session.issues.isNotEmpty)throw FormatException('実演物理設定: ${session.issues.join(" / ")}');
  }
  void reset(){_previousUs=null;session.reset();}
  /// Long capture interruptions must not be integrated as one large impulse.
  /// Ordinary late frames use the same bounded dt as the existing solver.
  static bool discontinuity(int? previous,int now)=>previous!=null&&(now<previous||now-previous>250000);
  static double delta(int? previous,int now)=>previous==null||discontinuity(previous,now)?0.0:((now-previous)/1000000).clamp(0.0,.05).toDouble();
  PuppetPose606 evaluate(Map<int,(double,double)> input,int nowUs){
    if(!continuous)return PuppetPose606.evaluate(session.doc,input);
    final previous=_previousUs;
    if(discontinuity(previous,nowUs))session.reset();
    _previousUs=nowUs;
    final pose=session.step(input,delta(previous,nowUs));
    if(session.runtimeIssues.isNotEmpty)throw FormatException('実演物理演算: ${session.runtimeIssues.join(" / ")}');
    return pose;
  }
}
