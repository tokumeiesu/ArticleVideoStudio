import 'project_session.dart';
import 'media_cancel455.dart';

/// One batch is tied to a document, not to a changing editing revision.
/// Cancellation stops desktop subprocesses and discards unpublished output.
/// Native channel/FFI calls still drain before cleanup.
class PoolImport454 {
  PoolImport454(this.session):epoch=session.projectEpoch454;
  final ProjectSession session;
  final int epoch;
  bool _cancelled=false;
  MediaCancel455? mediaCancel;
  void Function()? cancelPicker590;
  bool get cancelled=>_cancelled;
  set cancelled(bool value){if(!value||_cancelled)return;_cancelled=true;try{cancelPicker590?.call();}catch(_){/* picker may already have closed */}try{mediaCancel?.request();}catch(_){/* publication is still blocked; worker drains normally */}}
  bool valid(ProjectSession? current)=>!cancelled&&identical(current,session)&&session.projectEpoch454==epoch&&session.writable;
  int revisionForCommit(ProjectSession? current){
    if(!valid(current)||session.revision==null)throw StateError('素材取り込み先が変更されました');
    return session.revision!;
  }
}
