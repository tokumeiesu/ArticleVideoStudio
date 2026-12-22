import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import '../lib/environment_transfer_recovery.dart';

void main() {
  test('transient only, with old Avalonia delay and retry cap', () async {
    var calls=0; final delays=<Duration>[]; final reports=<String>[];
    final result=await retrySetupTransfer(() async {
      if (++calls<3) throw const SetupHttpError('test',503);
      return 7;
    },check:(){},report:reports.add,delay:(d) async {delays.add(d);});
    expect(result,7); expect(calls,3); expect(reports.length,2);
    expect(delays.fold<int>(0,(a,d)=>a+d.inMilliseconds),6000);
  });
  test('permanent, integrity, disk and TLS errors do not retry', () async {
    for(final error in [const SetupHttpError('test',403),StateError('hash'),const FileSystemException('disk'),const HandshakeException('TLS')]) {
      var calls=0;
      await expectLater(retrySetupTransfer<int>(() async {calls++;throw error;},check:(){},report:(_){},delay:(_) async {}),throwsA(same(error)));
      expect(calls,1);
    }
  });
  test('cancellation during backoff stops before next attempt', () async {
    var cancelled=false,calls=0;
    await expectLater(retrySetupTransfer<int>(() async {calls++;throw const SetupHttpError('test',429);},check:(){if(cancelled)throw StateError('cancel');},report:(_){},delay:(_) async {cancelled=true;}),throwsStateError);
    expect(calls,1);
  });
  test('verified replacement preserves prior bytes and refuses links', () async {
    final root=await Directory.systemTemp.createTemp('avs-recovery-');
    try {
      final target=File('${root.path}/model'),part=File('${root.path}/model.part');
      await target.writeAsString('old');await part.writeAsString('new');
      await publishVerifiedSetupFile(part,target,check:(){});
      expect(await target.readAsString(),'new');
      final backup=(await root.list().toList()).whereType<File>().singleWhere((f)=>f.path.contains('.corrupt-'));
      expect(await backup.readAsString(),'old');
      await target.delete();await Link(target.path).create(backup.path);await part.writeAsString('other');
      await expectLater(publishVerifiedSetupFile(part,target,check:(){}),throwsStateError);
      expect(await backup.readAsString(),'old');expect(await part.readAsString(),'other');
    } finally {await root.delete(recursive:true);}
  });
}
