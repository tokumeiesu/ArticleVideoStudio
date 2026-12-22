// Foundation StudioSetupRecovery445: three attempts, 2s/4s cancellable delay.
// Only transport failures are retried. Integrity, disk, TLS and consent errors
// are not retried. Each attempt owns and closes its own network resources.
import 'dart:async';
import 'dart:io';

class SetupHttpError implements Exception {
  const SetupHttpError(this.label, this.status);
  final String label;
  final int status;
  @override String toString() => '$label HTTP $status';
}
class SetupIncompleteTransfer implements Exception {
  const SetupIncompleteTransfer(this.message);
  final String message;
  @override String toString() => message;
}
bool transientSetupTransfer(Object error) {
  if (error is SetupHttpError) {
    return error.status == 408 || error.status == 429 ||
        (error.status >= 500 && error.status <= 599);
  }
  return error is SocketException || error is TimeoutException ||
      error is HttpException || error is SetupIncompleteTransfer;
}
Future<T> retrySetupTransfer<T>(Future<T> Function() work, {
  required void Function() check,
  required void Function(String) report,
  Future<void> Function(Duration)? delay,
}) async {
  final sleep = delay ?? ((Duration d) => Future<void>.delayed(d));
  for (var attempt = 0; ; attempt++) {
    check();
    try {
      final result = await work();
      check();
      return result;
    } catch (e) {
      check();
      if (attempt >= 2 || !transientSetupTransfer(e)) rethrow;
      report('通信エラー・自動再試行 ${attempt+1}/2');
      for (var tick = 0; tick < 20*(attempt+1); tick++) {
        check();
        await sleep(const Duration(milliseconds:100));
      }
    }
  }
}

// Called ONLY after the caller validates the complete .part file. Preserve the
// old bytes until the replacement is ready, and restore on rename failure.
// If killed between renames, a verified .part remains for the next setup.
Future<File> publishVerifiedSetupFile(File part, File target, {
  required void Function() check,
  bool localStaged=false,
}) async {
  check();
  final staged=localStaged&&part.parent.parent.absolute.uri==target.parent.absolute.uri&&part.parent.uri.pathSegments.where((v)=>v.isNotEmpty).last.startsWith('.local-ai-')&&part.uri.pathSegments.last=='model.part'&&await FileSystemEntity.type(part.parent.path,followLinks:false)==FileSystemEntityType.directory;
  if ((!staged&&part.path != '${target.path}.part') ||
      await FileSystemEntity.type(part.path, followLinks:false) != FileSystemEntityType.file) {
    throw StateError('不正な途中ファイル');
  }
  final type = await FileSystemEntity.type(target.path, followLinks:false);
  if (type != FileSystemEntityType.file && type != FileSystemEntityType.notFound) {
    throw StateError('不正なモデル保存先');
  }
  File? backup;
  if (type == FileSystemEntityType.file) {
    final name = '${target.path}.corrupt-${DateTime.now().microsecondsSinceEpoch}';
    if (await FileSystemEntity.type(name, followLinks:false) != FileSystemEntityType.notFound) {
      throw StateError('復旧退避先が既に存在します');
    }
    check();
    backup = await target.rename(name);
  }
  try {
    check();
    return await part.rename(target.path);
  } catch (_) {
    if (backup != null && await FileSystemEntity.type(target.path, followLinks:false) == FileSystemEntityType.notFound) {
      await backup.rename(target.path);
    }
    rethrow;
  }
}
