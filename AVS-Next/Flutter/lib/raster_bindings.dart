import 'dart:typed_data';
import 'package:flutter/widgets.dart';
import 'image_canvas.dart';

/// Host I/O only; no private project or time axis in the image docks.
class RasterDockBindings {
  const RasterDockBindings({required this.controls,required this.activeId,required this.chooseFolder,required this.addLayer,required this.saveLayer,this.saveComposite,this.saveEffect,this.pasteLayer,this.cropDocument,this.mergeLayers,this.addGradientLayer,this.newDocument,this.openDocument,this.exportPsd,this.exportFlat929,this.smartAction,this.graphic930,this.subject930});
  final RasterControls controls;
  final String? activeId;
  final VoidCallback chooseFolder,addLayer;
  final Future<void> Function(String,List<int>,int)? cropDocument;
  final ValueChanged<bool>? mergeLayers;
  final VoidCallback? addGradientLayer;
  final void Function(String id,String action,int revision)? smartAction;
  final ValueChanged<String>? graphic930;
  final VoidCallback? subject930;
  final VoidCallback? newDocument,openDocument,exportPsd,exportFlat929;
  final Future<void> Function(Uint8List,String,String,int,String) saveLayer;
  final Future<void> Function(Uint8List,String,int)? pasteLayer;
  final Future<void> Function(Uint8List,String,String,int,String,Map<String,dynamic>)? saveEffect;
  final Future<void> Function(List<CanvasStroke>,int,int,int)? saveComposite;
}
