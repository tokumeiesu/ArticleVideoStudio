import 'package:flutter/foundation.dart';

// Shared application lifetime coordinator, independent of project/dock lifetime.
// Port of StudioSetupRecovery445: verified completion only, failed work retryable.
enum EnvironmentPhase { checking, installing, ready, failed, cancelled }
class EnvironmentState {
  const EnvironmentState(this.phase,this.message);
  final EnvironmentPhase phase; final String message;
  bool get active=>phase==EnvironmentPhase.checking||phase==EnvironmentPhase.installing;
}
class EnvironmentTasks extends ChangeNotifier {
  final Map<String,EnvironmentState> _states={};
  String? _active;
  String? _target;
  String? get target=>_target;
  void setTarget(String id,String name){if(_active!=id)throw StateError('環境導入の識別子不一致');_target=name;notifyListeners();}
  VoidCallback? _cancel;bool _cancelRequested=false;
  bool canCancel(String id)=>_active==id&&_cancel!=null&&!_cancelRequested;
  void setCancellation(String id,VoidCallback? callback){if(_active!=id)throw StateError("環境導入の識別子不一致");_cancel=callback;notifyListeners();}
  void cancelActive(String id){if(!canCancel(id))return;final stop=_cancel!;_cancel=null;_cancelRequested=true;_set(id,EnvironmentPhase.installing,"中断要求・処理終了待ち");stop();}
  String? get active=>_active;
  EnvironmentState? state(String id)=>_states[id];
  void _set(String id,EnvironmentPhase phase,String message){_states[id]=EnvironmentState(phase,message);notifyListeners();}
  Future<T?> run<T>(String id,Future<T?> Function(void Function(String) report) work,{String readyMessage='実行検査成功'}) async {
    if(_active!=null)throw StateError('別の環境準備が実行中です: $_active');
    _active=id;_target=null;_cancel=null;_cancelRequested=false;var accepting=true;_set(id,EnvironmentPhase.checking,'確認中');
    try{
      final result=await work((message){if(accepting&&!_cancelRequested)_set(id,EnvironmentPhase.installing,message);});
      accepting=false;
      if(_cancelRequested||result==null){_set(id,EnvironmentPhase.cancelled,'取り消し');return null;}
      _set(id,EnvironmentPhase.ready,readyMessage);return result;
    }catch(e){accepting=false;if(_cancelRequested){_set(id,EnvironmentPhase.cancelled,'取り消し');return null;}_set(id,EnvironmentPhase.failed,'$e');rethrow;}
    finally{accepting=false;_cancel=null;_cancelRequested=false;_active=null;_target=null;notifyListeners();}
  }
}
final environmentTasks=EnvironmentTasks();
const pythonEnvironment='runtime.python.desktop';
const dawEnvironment='daw.worker',soundfontEnvironment='daw.soundfont',mediaEnvironment='media.ffmpeg',workflowEnvironment='ai.workflow';
