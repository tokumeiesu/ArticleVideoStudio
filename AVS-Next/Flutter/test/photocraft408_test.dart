import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/photocraft_smart_contents.dart';
import 'package:avs_next/photocraft_smart_menu.dart';

void main(){
  test('embedded contents history is independent, undo and branch never overwrite',()async{
    final dir=await Directory.systemTemp.createTemp('avs-contents-test-');
    try{
      final source=File('${dir.path}/source.png');await source.writeAsBytes([1,2,3]);
      final h=PhotoSmartContentsHistory(dir,source.path);
      expect(h.changed,false);expect(h.canUndo,false);
      await h.append(Uint8List.fromList([4,5]));final first=h.path;
      await h.append(Uint8List.fromList([6,7]));final second=h.path;
      h.undo();expect(h.path,first);h.undo();expect(h.path,source.path);expect(h.changed,false);
      h.redo();expect(h.path,first);await h.append(Uint8List.fromList([8,9]));
      expect(h.path,isNot(second));expect(h.canRedo,false);expect(await File(second).readAsBytes(),[6,7]);
      expect(await source.readAsBytes(),[1,2,3]);expect(await File(first).readAsBytes(),[4,5]);
      final last=h.path;await expectLater(h.append(Uint8List(0)),throwsStateError);expect(h.path,last);
    }finally{await dir.delete(recursive:true);}
  });
  test('edit contents action only for embedded image',(){
    expect(photoSmartAllowed({'kind':'image','photo_smart':{'width':4,'height':3},'path':'a.png'},'edit'),true);
    expect(photoSmartAllowed({'kind':'image','path':'a.png'},'edit'),false);
    expect(photoSmartAllowed({'kind':'video','path':'a.png','photo_smart':{}},'edit'),false);
  });
}
