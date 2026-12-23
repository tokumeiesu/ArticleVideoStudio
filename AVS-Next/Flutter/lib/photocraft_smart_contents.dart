import 'avs_language822.dart';
import 'workspace_shortcuts.dart';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'image_canvas.dart';
import 'photocraft_chrome.dart';

/// Session-private raster contents. No timeline nodes or parent edits are made
/// until the caller accepts the returned PNG. All paths belong to the caller's
/// temporary directory; never overwrite an existing source or history file.
class PhotoSmartContentsHistory {
  PhotoSmartContentsHistory(this.directory, String source):_paths=[source];
  final Directory directory;
  final List<String> _paths;
  int _index=0, _serial=0, _bytes=0;
  bool _writing=false;
  String get path=>_paths[_index];
  bool get changed=>_index!=0;
  bool get canUndo=>!_writing&&_index>0;
  bool get canRedo=>!_writing&&_index+1<_paths.length;
  void undo(){if(canUndo)_index--;}
  void redo(){if(canRedo)_index++;}
  Future<void> append(Uint8List png)async{
    if(_writing)throw StateError('コンテンツを保存中です');
    if(png.isEmpty||png.length>64*1024*1024)throw StateError('PNGは64 MiB以下です');
    // Bounded session history, including abandoned branches, until close.
    if(_serial>=128||_bytes+png.length>256*1024*1024)throw StateError('内部編集履歴の上限です。保存して開き直してください。');
    _writing=true;final file=File('${directory.path}/edit-${++_serial}.png');
    try{
      await file.writeAsBytes(png,flush:true);
      _bytes+=png.length;_paths.removeRange(_index+1,_paths.length);_paths.add(file.path);_index++;
    }catch(_){if(await file.exists())await file.delete();rethrow;}
    finally{_writing=false;}
  }
}
Future<String?> editPhotoSmartContents(BuildContext context,{required Directory directory,required String source,required String name,required Size size})=>showDialog<String>(context:context,barrierDismissible:false,builder:(ctx)=>Theme(data:photoCraftTheme(Theme.of(ctx)),child:_SmartContentsDialog(directory:directory,source:source,name:name,size:size)));

class _SmartContentsDialog extends StatefulWidget {
  const _SmartContentsDialog({required this.directory,required this.source,required this.name,required this.size});
  final Directory directory;final String source,name;final Size size;
  @override State<_SmartContentsDialog> createState()=>_SmartContentsDialogState();
}
class _SmartContentsDialogState extends State<_SmartContentsDialog>{
  static const layer='embedded-contents';
  final controls=RasterControls();
  late final history=PhotoSmartContentsHistory(widget.directory,widget.source);
  int revision=0;
  bool writing=false,closing=false;
  // The canvas publishes its current gesture/save state. Pending strokes after
  // a failed local write must be retried or discarded before parent commit.
  bool get ready=>!writing&&!closing&&!controls.editing&&!controls.can('save');
  @override void dispose(){controls.dispose();super.dispose();}
  Future<void> store(Uint8List png)async{
    if(writing||closing)throw StateError('内部文書を閉じています');
    setState(()=>writing=true);
    try{await history.append(png);if(mounted)setState(()=>revision++);}
    finally{if(mounted)setState(()=>writing=false);}
  }
  void undo(bool redo){
    final action=redo?'redo':'undo';
    if(!writing&&!closing&&!controls.editing&&controls.can(action)){controls.run(action);return;}
    if(!ready||!(redo?history.canRedo:history.canUndo))return;
    controls.setSelection(null);controls.clearRetouch();
    setState((){if(redo){history.redo();}else{history.undo();}revision++;});
  }
  Future<void> close({required bool save})async{
    if(!ready)return;
    if(save){Navigator.of(context).pop(history.changed?history.path:null);return;}
    if(history.changed){setState(()=>closing=true);final discard=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.1726f3b8ef5dfdfc')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.a48554922cd4464f'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.bd94165e161d5428')))]));if(!mounted)return;setState(()=>closing=false);if(discard!=true)return;}
    if(mounted)Navigator.of(context).pop();
  }
  KeyEventResult keys(FocusNode _,KeyEvent event){
    if(event is! KeyDownEvent||shortcutEventReservedForInput(event))return KeyEventResult.ignored;
    final k=HardwareKeyboard.instance,key=event.logicalKey,ctrl=k.isControlPressed||k.isMetaPressed;
    if(controls.can('cancel_transform')){if(key==LogicalKeyboardKey.escape)controls.run('cancel_transform');else if(key==LogicalKeyboardKey.enter||key==LogicalKeyboardKey.numpadEnter)controls.run('apply_transform');else return KeyEventResult.ignored;return KeyEventResult.handled;}
    if(ctrl&&!k.isAltPressed){
      if(key==LogicalKeyboardKey.keyS&&!k.isShiftPressed){close(save:true);return KeyEventResult.handled;}
      if(key==LogicalKeyboardKey.keyZ){undo(k.isShiftPressed);return KeyEventResult.handled;}
      if(!ready)return KeyEventResult.handled;
      if(key==LogicalKeyboardKey.keyT&&controls.can('begin_transform'))controls.run('begin_transform');
      else if(key==LogicalKeyboardKey.keyA)controls.selectAll(layer);
      else if(key==LogicalKeyboardKey.keyD)controls.setSelection(null);
      else if(key==LogicalKeyboardKey.keyI&&k.isShiftPressed)controls.invertSelection(layer);
      else if(key==LogicalKeyboardKey.digit0)controls.view(1);
      else if(key==LogicalKeyboardKey.keyC&&controls.can('copy_pixels'))controls.run('copy_pixels');
      else if(key==LogicalKeyboardKey.keyX&&controls.can('cut_pixels'))controls.run('cut_pixels');
      return KeyEventResult.handled;
    }
    if(!ready)return KeyEventResult.ignored;
    if(key==LogicalKeyboardKey.escape){controls.setSelection(null);return KeyEventResult.handled;}
    if(key==LogicalKeyboardKey.delete&&controls.can('clear_pixels')){controls.run('clear_pixels');return KeyEventResult.handled;}
    if(!k.isAltPressed&&!k.isShiftPressed&&(key==LogicalKeyboardKey.keyD||key==LogicalKeyboardKey.keyX)){controls.change((){if(key==LogicalKeyboardKey.keyD){controls.color=Colors.black;controls.backgroundColor=Colors.white;}else{final v=controls.color;controls.color=controls.backgroundColor;controls.backgroundColor=v;}});return KeyEventResult.handled;}
    if(k.isShiftPressed&&!k.isAltPressed&&(key==LogicalKeyboardKey.keyM||key==LogicalKeyboardKey.keyG)){controls.tool(key==LogicalKeyboardKey.keyM?(controls.marqueeTool=='rect'?'ellipse':'rect'):(controls.gradientTool=='gradient'?'bucket':'gradient'));return KeyEventResult.handled;}
    final tool=photoCraftToolShortcut(event);
    if(tool!=null&&tool!='crop'){controls.tool(tool=='marquee'?controls.marqueeTool:tool=='gradient_group'?controls.gradientTool:tool);return KeyEventResult.handled;}
    return KeyEventResult.ignored;
  }
  @override Widget build(BuildContext context)=>PopScope(canPop:false,child:Dialog.fullscreen(child:SafeArea(child:Focus(autofocus:true,onKeyEvent:keys,child:ListenableBuilder(listenable:controls,builder:(context,_)=>Column(children:[
    Row(children:[IconButton(tooltip:avsMessage822(context,'gui.38fbdb6fd79df321'),onPressed:ready?()=>close(save:false):null,icon:const Icon(Icons.close)),Expanded(child:Text(avsFormat822(context,'format.7af4a52f60c15f0f',{'v1': (widget.name).toString(), 'v2': (history.changed ? ' *' : '').toString()}),overflow:TextOverflow.ellipsis)),IconButton(tooltip:avsMessage822(context,'gui.d6b2599297179a2c'),onPressed:!writing&&!closing&&!controls.editing&&(history.canUndo||controls.can('undo'))?()=>undo(false):null,icon:const Icon(Icons.undo)),IconButton(tooltip:avsMessage822(context,'gui.a062aa9d5a4706f2'),onPressed:!writing&&!closing&&!controls.editing&&(history.canRedo||controls.can('redo'))?()=>undo(true):null,icon:const Icon(Icons.redo)),FilledButton(onPressed:ready?()=>close(save:true):null,child: Text(avsMessage822(context,'gui.6016cd004b1fd0e8')))]),
     Text(avsMessage822(context,'gui.8f6f2891eb77fec2'),style:TextStyle(fontSize:12)),
    Wrap(crossAxisAlignment:WrapCrossAlignment.center,children:[ Text(avsMessage822(context,'gui.b9f7a52a255a1aa3')),SizedBox(width:125,child:Slider(min:1,max:96,value:controls.width,onChanged:ready?(v)=>controls.change(()=>controls.width=v):null)),Text('${controls.width.round()} px'), Text(avsMessage822(context,'gui.c952839918d21547')),SizedBox(width:110,child:Slider(min:.05,max:1,value:controls.opacity,onChanged:ready?(v)=>controls.change(()=>controls.opacity=v):null)),Text('${(controls.opacity*100).round()}%'),FilterChip(label: Text(avsMessage822(context,'gui.c9fdbe253fee958b')),selected:controls.pressure,onSelected:ready?(v)=>controls.change(()=>controls.pressure=v):null),if(controls.retouchTool)FilterChip(label: Text(avsMessage822(context,'gui.3b5a79de2574c538')),selected:controls.retouchPick,onSelected:ready?(v)=>controls.change(()=>controls.retouchPick=v):null),if(controls.currentTool=='gradient')FilterChip(label: Text(avsMessage822(context,'gui.cb53d5eb7945cf3c')),selected:controls.gradientRadial,onSelected:ready?(v)=>controls.change(()=>controls.gradientRadial=v):null),if(controls.currentTool=='bucket')FilterChip(label: Text(avsMessage822(context,'gui.2663fdac1a1da368')),selected:controls.bucketContiguous,onSelected:ready?(v)=>controls.change(()=>controls.bucketContiguous=v):null),if(controls.can('save'))TextButton(onPressed:writing||controls.editing?null:()=>controls.run('save'),child: Text(avsMessage822(context,'gui.1abf1a026fa68a3b'))),if(controls.can('discard'))TextButton(onPressed:writing||controls.editing?null:()=>controls.run('discard'),child: Text(avsMessage822(context,'gui.b379e76063998d7c'))),if(controls.can('flip_horizontal'))TextButton(onPressed:()=>controls.run('flip_horizontal'),child: Text(avsMessage822(context,'gui.45abb2990fb17d75'))),if(controls.can('flip_vertical'))TextButton(onPressed:()=>controls.run('flip_vertical'),child: Text(avsMessage822(context,'gui.512bf874613b42a2'))),if(controls.can('apply_transform'))TextButton(onPressed:()=>controls.run('apply_transform'),child: Text(avsMessage822(context,'gui.ab994d925fad5c45'))),if(controls.can('cancel_transform'))TextButton(onPressed:()=>controls.run('cancel_transform'),child: Text(avsMessage822(context,'gui.9a74ad5a8c2a6fd6')))]),
    Expanded(child:Row(children:[SizedBox(width:44,child:PhotoCraftToolRail(localControls:controls,localEditable:!writing&&!closing)),const VerticalDivider(width:1),Expanded(child:ImageCanvasEditor(layerId:layer,basePath:history.path,layers:[CanvasLayer(layer,history.path,transformable:true)],enabled:!closing,controls:controls,autoCommit:true,documentSize:widget.size,revision:revision,onSave:store))])),
    Padding(padding:const EdgeInsets.all(6),child:Text(avsFormat822(context,'format.3ad48228ce9d98cc',{'v1': (widget.size.width.round()).toString(), 'v2': (widget.size.height.round()).toString()}),style:const TextStyle(fontSize:11))),
  ]))))));
}
