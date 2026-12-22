import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import '../lib/comfy_outputs510.dart';

void main(){
 test('offline session discovery, provenance and file modification check',()async{
  final tmp=await Directory.systemTemp.createTemp('avs-archive511-');
  try{
   final parent=Directory(await tmp.resolveSymbolicLinks());
   final session=Directory('${parent.path}/session-good');
   final output=Directory('${session.path}/data/output');await output.create(recursive:true);
   final file=File('${output.path}/生成.png');await file.writeAsBytes([1,2,3]);
   final result={'persistent':true,'official_backend':true,'http_verified':true,'websocket_verified':true,'commit':'fixture'};
   final row={'path':'生成.png','size':3,'modified_ms':(await file.lastModified()).millisecondsSinceEpoch};
   final archive={'schema':1,'commit':'fixture','saved_at_ms':100,'outputs':[row],'limited':false};
   await File('${session.path}/result.json').writeAsString(jsonEncode(result));
   await File('${session.path}/outputs511.json').writeAsString(jsonEncode(archive));
   await Directory('${parent.path}/session-incomplete').create();
   final list=await ComfyArchive511.list(parent);expect(list.length,1);
   final saved=list.single;
   final checked=await saved.rows.single.checkedFile(saved.outputRoot);
   // Test filesystem identity, not Windows slash spelling. The file must
   // still be the exact Unicode-named output, not a same-size neighbor.
   expect(await FileSystemEntity.identical(checked.path,file.path),isTrue);
   expect(checked.path,await file.resolveSymbolicLinks());
   expect(await checked.readAsBytes(),[1,2,3]);
   final other=File('${output.path}/other.png');await other.writeAsBytes([1,2,3]);
   expect(await FileSystemEntity.identical(checked.path,other.path),isFalse);
   await file.setLastModified(DateTime.fromMillisecondsSinceEpoch((row['modified_ms'] as int)+2000));
   await expectLater(saved.rows.single.checkedFile(saved.outputRoot),throwsStateError);
   await File('${session.path}/outputs511.json').writeAsString(jsonEncode({...archive,'commit':'wrong'}));
   expect(await ComfyArchive511.list(parent),isEmpty);
  }finally{await tmp.delete(recursive:true);}
 });
 test('archive requires modification identity',()async{
  final tmp=await Directory.systemTemp.createTemp('avs-archive511-');
  try{
   final session=Directory('${await tmp.resolveSymbolicLinks()}/session-no-mtime');await session.create();
   await File('${session.path}/result.json').writeAsString(jsonEncode({'persistent':true,'official_backend':true,'http_verified':true,'websocket_verified':true,'commit':'fixture'}));
   await File('${session.path}/outputs511.json').writeAsString(jsonEncode({'schema':1,'commit':'fixture','saved_at_ms':100,'outputs':[{'path':'image.png','size':3}],'limited':false}));
   await expectLater(ComfyArchive511.load(session),throwsFormatException);
  }finally{await tmp.delete(recursive:true);}
 });
}
