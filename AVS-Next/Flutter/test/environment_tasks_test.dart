import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/environment_tasks.dart';

void main(){
  test('late success or failure after accepted cancellation never becomes ready',()async{
    for(final fail in [false,true]){
      final tasks=EnvironmentTasks(),pending=Completer<bool?>();
      final work=tasks.run<bool>('setup',(_){tasks.setCancellation('setup',(){});return pending.future;});
      tasks.cancelActive('setup');if(fail){pending.completeError(StateError('cancelled worker'));}else{pending.complete(true);}
      expect(await work,isNull);expect(tasks.state('setup')!.phase,EnvironmentPhase.cancelled);expect(tasks.active,isNull);tasks.dispose();
    }
  });
  test('shared gate serializes setup and publishes only verified result',()async{
    final tasks=EnvironmentTasks(),pending=Completer<String?>();
    final work=tasks.run<String>('media',(report){report('install');return pending.future;});
    expect(tasks.active,'media');expect(tasks.state('media')!.phase,EnvironmentPhase.installing);
    await expectLater(tasks.run<bool>('daw',(_)async=>true),throwsStateError);
    expect(tasks.state('daw'),isNull);pending.complete('verified');expect(await work,'verified');
    expect(tasks.active,isNull);expect(tasks.state('media')!.phase,EnvironmentPhase.ready);tasks.dispose();
  });
  test('late progress cannot overwrite terminal state or another setup',()async{
    final tasks=EnvironmentTasks();late void Function(String) stale;
    await tasks.run<bool>('old',(report)async{stale=report;return true;});
    stale('late');expect(tasks.state('old')!.phase,EnvironmentPhase.ready);
    final next=Completer<bool>();final work=tasks.run<bool>('new',(_)=>next.future);
    stale('old output');expect(tasks.state('old')!.phase,EnvironmentPhase.ready);expect(tasks.active,'new');
    next.complete(true);await work;tasks.dispose();
  });
  test('failure and cancellation are not ready, and retry works',()async{
    final tasks=EnvironmentTasks();
    await expectLater(tasks.run<bool>('daw',(_)async=>throw StateError('probe')),throwsStateError);
    expect(tasks.state('daw')!.phase,EnvironmentPhase.failed);expect(tasks.active,isNull);
    expect(await tasks.run<bool>('daw',(_)async=>null),isNull);expect(tasks.state('daw')!.phase,EnvironmentPhase.cancelled);
    expect(await tasks.run<bool>('daw',(_)async=>true),true);expect(tasks.state('daw')!.phase,EnvironmentPhase.ready);tasks.dispose();
  });
  test('cancellable job retains gate until worker stops and ignores late progress',()async{
    final tasks=EnvironmentTasks(),pending=Completer<bool?>();late void Function(String) progress;var requests=0;
    final work=tasks.run<bool>('whisper.model',(report){progress=report;tasks.setCancellation('whisper.model',(){requests++;});return pending.future;});
    expect(tasks.canCancel('whisper.model'),true);tasks.cancelActive('other');expect(requests,0);
    tasks.cancelActive('whisper.model');tasks.cancelActive('whisper.model');expect(requests,1);expect(tasks.canCancel('whisper.model'),false);
    progress('late download');expect(tasks.state('whisper.model')!.message,'中断要求・処理終了待ち');expect(tasks.active,'whisper.model');
    await expectLater(tasks.run<bool>('other',(_)async=>true),throwsStateError);
    pending.complete(null);expect(await work,isNull);expect(tasks.state('whisper.model')!.phase,EnvironmentPhase.cancelled);expect(tasks.active,isNull);tasks.dispose();
  });
}
