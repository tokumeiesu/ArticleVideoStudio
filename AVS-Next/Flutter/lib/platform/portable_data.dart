import 'dart:io';
import 'package:path_provider/path_provider.dart';

/// Runtime documents are not part of the canonical source or update manifest.
Future<Directory> sandboxDataRoot() async => Directory('${(await getApplicationDocumentsDirectory()).path}/AVSNext');

/// Desktop candidates under Universal Manager use the enclosing AVS root.
/// A standalone installed application falls back to the platform documents directory.
Future<Directory> portableDataRoot() async {
  var dir=File(Platform.resolvedExecutable).parent;
  for(var i=0;i<24;i++) {
    if(await Directory('${dir.path}/UniversalManager').exists() &&
       await File('${dir.path}/Next/AVS-Next/NEXT-MANIFEST.json').exists()) {
      return Directory('${dir.path}/Next/Data');
    }
    final parent=dir.parent;
    if(parent.path==dir.path)break;
    dir=parent;
  }
  return sandboxDataRoot();
}
