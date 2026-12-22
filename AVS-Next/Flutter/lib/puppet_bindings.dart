import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:file_selector/file_selector.dart';
import 'puppet_document.dart';

/// Shared editor-view state only; the model asset and placement remain in Core.
class PuppetControls extends ChangeNotifier {
  String? _path; Future<PuppetDocument>? _future;
  int _part=0;
  int get part=>_part;
  void selectPart(int index){if(_part!=index){_part=index;notifyListeners();}}
  Future<PuppetDocument> load(String path){if(_path!=path||_future==null){_path=path;_future=_read(path);}return _future!;}
  Future<PuppetDocument> _read(String path)async{final f=File(path);if(await f.length()>PuppetDocument.maxBytes)throw const FormatException('INPサイズ上限');return PuppetDocument.parse(await f.readAsBytes());}
  void clear(){_path=null;_future=null;_part=0;}
}
class PuppetBindings {
  const PuppetBindings(this.controls,this.save,{this.create,this.append,this.importPsd617});
  final PuppetControls controls;
  final Future<void> Function(XFile,String,int)? importPsd617;
  final Future<void> Function(Uint8List,String,String,int,String) save;
  final Future<void> Function(Uint8List,String,String,int)? create;
  final Future<void> Function(Uint8List,String,String,int,String)? append;
}
