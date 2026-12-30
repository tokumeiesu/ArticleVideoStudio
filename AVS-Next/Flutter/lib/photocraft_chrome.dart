import 'avs_language822.dart';
import 'photo_brush_picker927.dart';
import 'photocraft_gradient_handles420.dart';
import 'photocraft_effect.dart';
import 'photocraft_document_adjustment.dart';
import 'photocraft_smart_menu.dart';
import 'image_canvas.dart' show RasterControls;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core.dart';
import 'dock_services.dart';
import 'dock_tree.dart';
import 'color_circle.dart';
import 'material_context_menu.dart';
import 'raster_docks.dart' show rasterFolderLayers,photoClipBase,photoCanClip,togglePhotoClip;

/// Neutral PhotoCraft work surfaces, while preserving the app's OS-following brightness
/// and Material 3 controls. The outer AVS workspace tabs keep their normal theme.
ThemeData photoCraftTheme(ThemeData base){final dark=base.brightness==Brightness.dark;final scheme=base.colorScheme.copyWith(surface:dark?const Color(0xff252525):const Color(0xffe8e8e8),surfaceContainer:dark?const Color(0xff303030):const Color(0xffdedede),surfaceContainerHigh:dark?const Color(0xff383838):const Color(0xffd4d4d4),surfaceContainerHighest:dark?const Color(0xff444444):const Color(0xffc8c8c8),onSurface:dark?const Color(0xffeeeeee):const Color(0xff262626),onSurfaceVariant:dark?const Color(0xffbbbbbb):const Color(0xff515151));return base.copyWith(colorScheme:scheme);}
bool photoCanvasIsFront(DockNode tree)=>tree.leaf?tree.name=='画像キャンバス':photoCanvasIsFront(tree.first!)||photoCanvasIsFront(tree.second!);
String? photoCraftToolShortcut(KeyEvent event){
  final k=HardwareKeyboard.instance;
  if(k.isControlPressed||k.isMetaPressed||k.isAltPressed||k.isShiftPressed)return null;
  return {LogicalKeyboardKey.keyC:'crop',LogicalKeyboardKey.keyS:'clone',LogicalKeyboardKey.keyJ:'heal',LogicalKeyboardKey.keyV:'move',LogicalKeyboardKey.keyB:'pen',LogicalKeyboardKey.keyE:'erase',LogicalKeyboardKey.keyI:'pick',LogicalKeyboardKey.keyM:'marquee',LogicalKeyboardKey.keyL:'lasso',LogicalKeyboardKey.keyH:'hand',LogicalKeyboardKey.keyZ:'zoom',LogicalKeyboardKey.keyG:'gradient_group',LogicalKeyboardKey.keyT:'text930',LogicalKeyboardKey.keyP:'path930',LogicalKeyboardKey.keyU:'rectangle930',LogicalKeyboardKey.keyW:'subject930',LogicalKeyboardKey.keyA:'edit930'}[event.logicalKey];
}

class PhotoCraftChrome extends StatelessWidget {
  const PhotoCraftChrome({super.key,required this.onSave});
  final VoidCallback onSave;
  @override Widget build(BuildContext context){final s=DockServices.of(context),b=s.raster;if(b==null)return const SizedBox.shrink();final c=b.controls;
    return ListenableBuilder(listenable:c,builder:(context,_){
      final edit=s.writable&&!s.playing&&!c.editing&&!c.hasDraft&&!c.hasCompositeDraft,doc=s.folderFocus('image')!=null;
      Json? activeLayer;for(final l in rasterFolderLayers(s.items('nodes'),s.items('assets'),s.items('lanes'),s.folderFocus('image'))){if(l['id']==b.activeId)activeLayer=l;}
      final layer=activeLayer,smartEditable=edit&&doc&&layer?['parent']==s.folderFocus('image')&&b.activeId!=null&&s.transfers.editable(b.activeId!)&&b.smartAction!=null;
      final effectRecord420=layer?['photo_effect'];
      final effectRaw420=effectRecord420 is Map?effectRecord420['recipe']:null;
      final liveGradient420=layer?['parent']==s.folderFocus('image')&&layer?['effective_visible']==true&&layer?['photo_smart']==null&&effectRecord420 is Map&&effectRecord420['enabled']==true&&effectRaw420 is Map&&photoLiveGradient422(PhotoEffectRecipe.fromJson(Map<String,dynamic>.from(effectRaw420)))!=null;
      void dock(String name)=>s.openDock?.call(name);
      void panel(int index){c.requestPhotoPanel(index);dock('画像編集');}
      PopupMenuItem<VoidCallback> item(String title,VoidCallback? action)=>PopupMenuItem<VoidCallback>(value:action,enabled:action!=null,child:Text(avsText822(context,title)));
      Widget menu(String title,List<PopupMenuEntry<VoidCallback>> entries,{String? english})=>PopupMenuButton<VoidCallback>(tooltip:avsText822(context,title,english),onSelected:(fn)=>fn(),itemBuilder:(_)=>entries,padding:EdgeInsets.zero,child:Padding(padding:const EdgeInsets.symmetric(horizontal:7,vertical:5),child:Text(avsText822(context,title,english),style:const TextStyle(fontSize:12))));
      final undo=c.can('undo')?()=>c.run('undo'):edit&&s.snapshot['can_undo']==true?()=>s.command({'op':'undo'}):null;
      final redo=c.can('redo')?()=>c.run('redo'):edit&&s.snapshot['can_redo']==true?()=>s.command({'op':'redo'}):null;
      return Material(color:Theme.of(context).colorScheme.surfaceContainerHigh,child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:[
          menu('ファイル',[item('新規…  Ctrl+N',edit?b.newDocument:null),item('開く…  Ctrl+O',edit?b.openDocument:null),item('プロジェクトを保存  Ctrl+S',edit?onSave:null),item('別名で保存…（PSD）  Ctrl+Shift+S',edit&&doc?b.exportPsd:null),item('書き出し形式…（PNG / JPEG）',edit&&doc?b.exportFlat929:null),item('対象フォルダーを選択',edit?b.chooseFolder:null)]),
          menu('編集',[item('取り消し  Ctrl+Z',undo),item('やり直し  Ctrl+Shift+Z',redo),item('カット  Ctrl+X',edit&&c.can('cut_pixels')?()=>c.run('cut_pixels'):null),item('コピー  Ctrl+C',edit&&c.can('copy_pixels')?()=>c.run('copy_pixels'):null),item('ペースト  Ctrl+V',edit&&c.can('paste_pixels')?()=>c.run('paste_pixels'):null),item('自由変形  Ctrl+T',edit&&c.can('begin_transform')?()=>c.run('begin_transform'):null),item('水平方向に反転',s.writable&&!s.playing&&c.can('flip_horizontal')?()=>c.run('flip_horizontal'):null),item('垂直方向に反転',s.writable&&!s.playing&&c.can('flip_vertical')?()=>c.run('flip_vertical'):null)]),
          menu('イメージ',[item('明るさ・コントラスト',doc?()=>panel(1):null),item('カーブ・レベル',doc?()=>panel(2):null),item('画像サイズ…（未移植）',null)]),
          MenuAnchor(builder:(context,controller,child)=>InkWell(onTap:()=>controller.isOpen?controller.close():controller.open(),child: Padding(padding:EdgeInsets.symmetric(horizontal:7,vertical:5),child:Text(avsMessage822(context,'gui.7220b11d6e60075a'),style:TextStyle(fontSize:12)))),menuChildren:[
            MenuItemButton(onPressed:edit&&doc?b.addLayer:null,child: Text(avsMessage822(context,'gui.4e1d0c5ac63c0de3'))),
            SubmenuButton(menuChildren:[MenuItemButton(onPressed:edit&&doc&&b.addGradientLayer!=null?(){b.addGradientLayer!();dock('画像編集');}:null,child: Text(avsMessage822(context,'gui.40c41153df6ea424')))],child: Text(avsMessage822(context,'gui.91b89bfddf233e15'))),
            SubmenuButton(menuChildren:[if(!photoDocumentIsolated(s)) MenuItemButton(onPressed:null,child:Text(avsMessage822(context,'gui.8a27c4109adad188'))),for(final e in photoAdjustmentMenu)MenuItemButton(onPressed:edit&&doc&&photoDocumentIsolated(s)&&photoAdjustmentSupported(e.$1)?()=>editPhotoDocumentAdjustment(context,mode:e.$1):null,child:Text(avsText822(context,e.$2)))],child: Text(avsMessage822(context,'gui.d361c13ae4c9bf4b'))),
            SubmenuButton(menuChildren:[
               MenuItemButton(onPressed:null,child:Text(avsMessage822(context,'gui.d8279787ecf0a152'))),
              MenuItemButton(onPressed:edit&&doc&&b.activeId!=null&&layer?['kind']=='image'&&layer?['photo_smart']==null?(){c.requestPhotoFilter('bevel');dock('画像編集');}:null,child: Text(avsMessage822(context,'gui.78bb2b0f9a7a95e7'))),
              for(final entry in const [('stroke','境界線…'),('innerShadow','シャドウ（内側）…'),('innerGlow','光彩（内側）…'),('satin','サテン…'),('colorOverlay','カラーオーバーレイ…'),('gradientOverlay','グラデーションオーバーレイ…'),('patternOverlay','パターンオーバーレイ…'),('outerGlow','光彩（外側）…'),('dropShadow','ドロップシャドウ…')])
                MenuItemButton(onPressed:edit&&doc&&b.activeId!=null&&layer?['kind']=='image'&&layer?['photo_smart']==null&&(const ['stroke','innerGlow','colorOverlay','outerGlow','dropShadow','innerShadow','gradientOverlay']).contains(entry.$1)?(){c.requestPhotoFilter(entry.$1);dock('画像編集');}:null,child:Text(avsText822(context,entry.$2))),
            ],child: Text(avsMessage822(context,'gui.b42c5e18aceb7a1e'))),
            SubmenuButton(menuChildren:[if(layer?['kind']==photoAdjustmentKind)MenuItemButton(onPressed:edit&&doc&&layer?['parent']==s.folderFocus('image')&&s.transfers.editable(layer!['id'] as String)?()=>editPhotoAdjustmentMask(context,layer):null,child: Text(avsMessage822(context,'gui.78ed579be1560c56'))),MenuItemButton(onPressed:edit&&doc&&b.activeId!=null&&layer?['kind']=='image'&&layer?['photo_smart']==null?(){c.targetMask(b.activeId!);dock('画像キャンバス');}:null,child: Text(avsMessage822(context,'gui.e62034dd4c70d15f'))),MenuItemButton(onPressed:edit&&doc&&b.activeId!=null&&layer?['kind']=='image'&&layer?['photo_smart']==null?(){c.requestPhotoFilter('mask');dock('画像編集');}:null,child: Text(avsMessage822(context,'gui.7a0e406ebe298d20')))],child: Text(avsMessage822(context,'gui.8877645fa0938676'))),
            SubmenuButton(menuChildren:[for(final entry in photoSmartMenu)if(entry.$1=='')const Divider(height:8)else MenuItemButton(onPressed:smartEditable&&photoSmartAllowed(layer,entry.$1)?()=>b.smartAction!(b.activeId!,entry.$1,s.snapshot['revision'] as int):null,child:Text(avsText822(context,entry.$2)))],child: Text(avsMessage822(context,'gui.6f2424b7bb2b2fb9'))),
            MenuItemButton(onPressed:edit&&doc&&photoCanClip(s,layer)?()=>togglePhotoClip(s,layer!):null,child:Text(photoClipBase(layer)!=null?avsMessage822(context,'gui.78bbdf3fc76c5516'):avsMessage822(context,'gui.6f4159654a1e02a9'))),
            MenuItemButton(onPressed:edit&&doc&&b.mergeLayers!=null&&((s.snapshot['selection'] as List?)?.length??0)>1?()=>b.mergeLayers!(false):null,child: Text(avsMessage822(context,'gui.f7f1d0de3f64e448'))),
            MenuItemButton(onPressed:edit&&doc&&b.mergeLayers!=null?()=>b.mergeLayers!(true):null,child: Text(avsMessage822(context,'gui.86417e5d5582d533'))),
            MenuItemButton(onPressed:doc?()=>panel(4):null,child: Text(avsMessage822(context,'gui.20c9bc40180bd1dd'))),
          ]),
          menu('書式',[item('横書き文字… (T)',edit&&doc&&b.graphic930!=null?()=>b.graphic930!('text'):null),
            item('選択レイヤーの文字・パス・図形を編集…',edit&&doc&&layer?['graphic930']!=null&&b.graphic930!=null?()=>b.graphic930!('edit'):null)]),
          menu('選択範囲',[item('被写体を選択（PhotoCraft 内蔵） (W)',edit&&doc&&layer?['kind']=='image'?b.subject930:null),item('すべてを選択  Ctrl+A',edit&&b.activeId!=null?()=>c.selectAll(b.activeId!):null),item('選択を解除  Ctrl+D',edit?()=>c.setSelection(null):null),item('選択範囲を反転  Ctrl+Shift+I',edit&&b.activeId!=null?()=>c.invertSelection(b.activeId!):null),item('選択・マスク',doc?()=>panel(3):null)]),
          MenuAnchor(builder:(context,controller,child)=>InkWell(onTap:()=>controller.isOpen?controller.close():controller.open(),child: Padding(padding:EdgeInsets.symmetric(horizontal:7,vertical:5),child:Text(avsMessage822(context,'gui.ed15691555f94c92'),style:TextStyle(fontSize:12)))),menuChildren:[
             MenuItemButton(onPressed:null,child:Text(avsMessage822(context,'gui.6aae893b67cc5a26'))),
            for(final group in const [
              ('ぼかし',[('average','平均'),('boxBlur','ぼかし（ボックス）…'),('blur','ぼかし（ガウス）…'),('motionBlur','ぼかし（移動）…')]),
              ('ノイズ',[('noise','ノイズを加える…'),('median','明るさの中間値…')]),
              ('シャープ',[('sharpen','アンシャープマスク…')]),
              ('その他',[('minimum','最小値…'),('maximum','最大値…')]),
            ]) SubmenuButton(menuChildren:[
              for(final entry in group.$2)MenuItemButton(key:ValueKey('photo-filter-'+entry.$1),
                onPressed:edit&&doc&&b.activeId!=null&&layer?['kind']=='image'&&layer?['photo_smart']==null&&layer?['graphic930']==null
                  ?(){c.requestPhotoFilter(entry.$1);dock('画像編集');}:null,child:Text(avsText822(context,entry.$2))),
            ],child:Text(avsText822(context,group.$1))),
          ]),
          menu('表示',[item('画面に合わせる  Ctrl+0',doc?()=>c.view(1):null),item('拡大',doc?()=>c.view(c.zoom*1.25):null),item('縮小',doc?()=>c.view(c.zoom/1.25):null),item('ナビゲーター',()=>dock('ナビゲーター'))],english:'View'),
          menu('ウィンドウ',[for(final n in ['画像キャンバス','プレイビュー','画像編集','タイムライン','素材プール','画像レイヤー','階層・フォルダー'])item(n,()=>dock(n))]),
          menu('ヘルプ',[item('対応状況：ブラシ・選択・色調補正',null)]),
        ])),
        if(doc)SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:[
          Icon(c.erase?Icons.auto_fix_high_outlined:c.picking?Icons.colorize:Icons.brush_outlined,size:19),const SizedBox(width:6),
          Text(_photoToolLabelL10n(context,c.currentTool)??avsMessage822(context,'gui.fbb83a209932e6ac')),const SizedBox(width:12),
          if(c.currentTool=='move')...[Checkbox(value:c.moveAutoSelect,onChanged:edit?(v)=>c.change(()=>c.moveAutoSelect=v!):null), Text(avsMessage822(context,'gui.ddefe1dc4c90552c')),Checkbox(value:c.showTransformControls,onChanged:edit?(v)=>c.change(()=>c.showTransformControls=v!):null), Text(avsMessage822(context,'gui.87f3ba1fdd7b5e14'))],
          if(c.currentTool=='crop')...[ Text(avsMessage822(context,'gui.f47b3d7162cdedf9')),IconButton(tooltip:avsMessage822(context,'gui.2fa7eaddbec4f0bb'),onPressed:c.can('cancel_crop')?()=>c.run('cancel_crop'):null,icon:const Icon(Icons.close)),IconButton(tooltip:avsMessage822(context,'gui.ec4ab46bdba1f6db'),onPressed:c.can('apply_crop')?()=>c.run('apply_crop'):null,icon:const Icon(Icons.check))],
          if(c.currentTool=='transform')...[IconButton(tooltip:avsMessage822(context,'gui.b8432c3d9f7bff09'),onPressed:c.can('cancel_transform')?()=>c.run('cancel_transform'):null,icon:const Icon(Icons.close)),IconButton(tooltip:avsMessage822(context,'gui.e0c7fd2d914ca55e'),onPressed:c.can('apply_transform')?()=>c.run('apply_transform'):null,icon:const Icon(Icons.check))],
          if(c.retouchTool)...[
             Text(avsMessage822(context,'gui.b9f7a52a255a1aa3')),SizedBox(width:110,child:Slider(min:1,max:100,value:c.width.clamp(1.0,100.0).toDouble(),onChanged:edit?(v)=>c.change(()=>c.width=v):null)),
             Text(avsMessage822(context,'gui.0a6943450455cb86')),SizedBox(width:100,child:Slider(min:.05,max:1,value:c.opacity,onChanged:edit?(v)=>c.change(()=>c.opacity=v):null)),
            Checkbox(value:c.currentTool=='clone'?c.cloneAligned:c.healAligned,onChanged:edit?(v)=>c.change((){if(c.currentTool=='clone'){c.cloneAligned=v!;c.cloneOffset=null;}else{c.healAligned=v!;c.healOffset=null;}}):null), Text(avsMessage822(context,'gui.2a96688f73903675')),
            if(c.currentTool=='heal')...[ Text(avsMessage822(context,'gui.65554eeade287ca1')),DropdownButton<bool>(value:c.healReplace,items: [DropdownMenuItem(value:false,child:Text(avsMessage822(context,'gui.c794e87477e3cb85'))),DropdownMenuItem(value:true,child:Text(avsMessage822(context,'gui.3e45756aa73c9385')))],onChanged:edit?(v)=>c.change(()=>c.healReplace=v!):null)],
             Text(avsMessage822(context,'gui.bc0ff7c881a016e6')),TextButton(onPressed:edit?()=>c.change(()=>c.retouchPick=!c.retouchPick):null,child:Text(c.retouchPick?avsMessage822(context,'gui.63e302d8b858d3d6'):avsMessage822(context,'gui.04ca8ea4b6e87af4'))),
          ],
          if(c.currentTool=='maskBrush')...[IconButton(tooltip:avsMessage822(context,'gui.a0cc181476f29809'),onPressed:edit?c.targetPixels:null,icon:const Icon(Icons.image_outlined)),TextButton(onPressed:edit?()=>c.change((){c.color=Colors.black;c.backgroundColor=Colors.white;}):null,child: Text(avsMessage822(context,'gui.59ed2b29c27e0f00'))),TextButton(onPressed:edit?()=>c.change((){c.color=Colors.white;c.backgroundColor=Colors.black;}):null,child: Text(avsMessage822(context,'gui.6d791bf476755d05')))],
          if(c.currentTool=='maskBrush')...[ Text(avsMessage822(context,'gui.b9f7a52a255a1aa3')),SizedBox(width:110,child:Slider(min:1,max:96,value:c.width,onChanged:edit?(v)=>c.change(()=>c.width=v):null)),Text('${c.width.round()} px'),const SizedBox(width:12), Text(avsMessage822(context,'gui.0a6943450455cb86')),SizedBox(width:105,child:Slider(min:.05,max:1,value:c.opacity,onChanged:edit?(v)=>c.change(()=>c.opacity=v):null)),Text('${(c.opacity*100).round()}%'),Checkbox(value:c.pressure,onChanged:edit?(v)=>c.change(()=>c.pressure=v!):null), Text(avsMessage822(context,'gui.c9fdbe253fee958b'))],
          if(c.brushTool)...[
            PhotoBrushPicker927(controls:c,enabled:edit),
            const SizedBox(width:8), Text(avsMessage822(context,'gui.0a6943450455cb86')),
            SizedBox(width:85,child:Slider(min:.01,max:1,value:c.opacity.clamp(.01,1).toDouble(),onChanged:edit?(v)=>c.change(()=>c.opacity=v):null)),
            Text((c.opacity*100).round().toString()+'%'),
            IconButton(key:const ValueKey('brush-927-pressure-opacity'),tooltip:avsMessage822(context,'gui.537621bc776b6149'),isSelected:c.brush927.pressureOpacity,
              onPressed:edit?()=>c.change(()=>c.brush927=c.brush927.withSettings(pressureOpacity:!c.brush927.pressureOpacity)):null,
              icon:const Icon(Icons.opacity,size:17)),
             Text(avsMessage822(context,'gui.f70f0097ccdb6f01')),SizedBox(width:80,child:Slider(key:const ValueKey('brush-927-flow'),min:.01,max:1,value:c.brush927.flow,
              onChanged:edit?(v)=>c.change(()=>c.brush927=c.brush927.withSettings(flow:v)):null)),
            Text((c.brush927.flow*100).round().toString()+'%'),
            const SizedBox(width:8), Text(avsMessage822(context,'gui.f911a5fecd85c1b4')),SizedBox(width:80,child:Slider(key:const ValueKey('brush-927-smoothing'),min:0,max:1,value:c.brush927.smoothing,
              onChanged:edit?(v)=>c.change(()=>c.brush927=c.brush927.withSettings(smoothing:v)):null)),
            Text((c.brush927.smoothing*100).round().toString()+'%'),
            IconButton(key:const ValueKey('brush-927-pressure-size'),tooltip:avsMessage822(context,'gui.1fec6947bfa1763b'),isSelected:c.pressure,
              onPressed:edit?()=>c.change(()=>c.pressure=!c.pressure):null,icon:const Icon(Icons.gesture,size:17)),
          ],
          if(['rect','ellipse','lasso','row','column'].contains(c.currentTool))... [TextButton(onPressed:edit?()=>c.setSelection(null):null,child: Text(avsMessage822(context,'gui.41295add2251f9ec'))),TextButton(onPressed:edit?()=>panel(3):null,child: Text(avsMessage822(context,'gui.4e483a7db9272ffc')))],
          if(c.currentTool=='gradient'&&liveGradient420)...[ Text(avsMessage822(context,'gui.6f58e6fe28bb411f')), Tooltip(message:avsMessage822(context,'gui.8d7c34c0b02ceeb2'),child:Icon(Icons.info_outline,size:16)),IconButton(tooltip:avsMessage822(context,'gui.b5bae3b8bf151a4b'),onPressed:c.can('cancel_mask')?()=>c.run('cancel_mask'):null,icon:const Icon(Icons.close))],
          if(c.currentTool=='gradient'&&!liveGradient420)...[
             Text(avsMessage822(context,'gui.4ac1e66ce58ef131')),IconButton(tooltip:avsMessage822(context,'gui.f8fe9a987cf47e71'),isSelected:!c.gradientRadial,onPressed:edit?()=>c.change(()=>c.gradientRadial=false):null,icon:const Icon(Icons.gradient)),IconButton(tooltip:avsMessage822(context,'gui.cb53d5eb7945cf3c'),isSelected:c.gradientRadial,onPressed:edit?()=>c.change(()=>c.gradientRadial=true):null,icon:const Icon(Icons.radio_button_checked)),
            Checkbox(value:c.gradientTransparent,onChanged:edit?(v)=>c.change(()=>c.gradientTransparent=v!):null), Text(avsMessage822(context,'gui.31be4d4d61d03f5f')),Checkbox(value:c.gradientReverse,onChanged:edit?(v)=>c.change(()=>c.gradientReverse=v!):null), Text(avsMessage822(context,'gui.9f5e2bd93cc9fad6'))],
          if(c.currentTool=='bucket')...[ Text(avsMessage822(context,'gui.d1834048bb908906')),SizedBox(width:120,child:Slider(min:0,max:255,divisions:255,value:c.bucketTolerance.toDouble(),onChanged:edit?(v)=>c.change(()=>c.bucketTolerance=v.round()):null)),Text('${c.bucketTolerance}'),Checkbox(value:c.bucketContiguous,onChanged:edit?(v)=>c.change(()=>c.bucketContiguous=v!):null), Text(avsMessage822(context,'gui.2663fdac1a1da368'))],
          if(c.currentTool=='bucket'||c.currentTool=='gradient'&&!liveGradient420)...[ Text(avsMessage822(context,'gui.0a6943450455cb86')),SizedBox(width:105,child:Slider(min:.05,max:1,value:c.opacity,onChanged:edit?(v)=>c.change(()=>c.opacity=v):null)),Text('${(c.opacity*100).round()}%')],
          if(c.currentTool=='zoom')... [TextButton(onPressed:()=>c.view(1),child: Text(avsMessage822(context,'gui.9cf5a9fe5f2f5b2d'))),TextButton(onPressed:()=>c.view(c.zoom*1.25),child:const Text('＋')),TextButton(onPressed:()=>c.view(c.zoom/1.25),child:const Text('−'))],
          IconButton(tooltip:avsMessage822(context,'gui.f0448f6ae0a6d197'),onPressed:edit?()async{final v=await showColorCircle(context,c.color);if(context.mounted&&v!=null)c.change(()=>c.color=v);}:null,icon:Icon(Icons.square,color:c.color)),
          const SizedBox(width:6),IconButton(tooltip:'Undo',onPressed:undo,icon:const Icon(Icons.undo,size:18)),IconButton(tooltip:'Redo',onPressed:redo,icon:const Icon(Icons.redo,size:18)),
        ])),
      ]));
    });
  }
}

/// Same slot order as PhotoCraft's TOOL_SECTIONS. Disabled tools must never
/// silently invoke a brush, or claim Photoshop-equivalent behavior.
class PhotoCraftToolRail extends StatelessWidget {
  const PhotoCraftToolRail({super.key,this.localControls,this.localEditable=true});
  final RasterControls? localControls;final bool localEditable;
  @override Widget build(BuildContext context){final s=localControls==null?DockServices.of(context):null;final c=localControls??s?.raster?.controls;if(c==null)return const SizedBox.shrink();
    return ListenableBuilder(listenable:c,builder:(context,_){final edit=(s==null?localEditable:s.writable&&!s.playing)&&!c.editing&&!c.hasDraft&&!c.hasCompositeDraft&&(localControls==null||!c.can('save'));
      Widget slot(String title,IconData icon,{String? tool,VoidCallback? action})=>IconButton(tooltip:tool!=null||action!=null?avsText822(context,title):avsFormat822(context,'format.940c61594ee73f21',{'v1': avsText822(context,title)}),icon:Icon(icon,size:20),padding:EdgeInsets.zero,constraints:const BoxConstraints.tightFor(width:34,height:29),isSelected:tool!=null&&(c.currentTool==tool||tool=='pen'&&c.currentTool=='maskBrush'),onPressed:!edit?null:tool!=null?()=>c.tool(tool):action);
      Widget marquee(){
        Future<void> choose(Offset position)async{if(!edit)return;final v=await contextChoice(context,position,[contextItem('rect','長方形選択ツール (M)',Icons.crop_square),contextItem('ellipse','楕円形選択ツール (M)',Icons.circle_outlined),contextItem('row','一行選択ツール',Icons.horizontal_rule),contextItem('column','一列選択ツール',Icons.more_vert)]);if(context.mounted&&v!=null)c.tool(v);}
        const names={'rect':'長方形選択ツール (M)','ellipse':'楕円形選択ツール (M)','row':'一行選択ツール','column':'一列選択ツール'};
        const icons={'rect':Icons.crop_square,'ellipse':Icons.circle_outlined,'row':Icons.horizontal_rule,'column':Icons.more_vert};
        return GestureDetector(onSecondaryTapUp:(d)=>choose(d.globalPosition),onLongPressStart:(d)=>choose(d.globalPosition),child:Stack(alignment:Alignment.bottomRight,children:[slot(names[c.marqueeTool]!,icons[c.marqueeTool]!,tool:c.marqueeTool),const IgnorePointer(child:Icon(Icons.arrow_right,size:10))]));
      }
      Widget retouchGroup(bool healing){
        final tool=healing?'heal':'clone',title=healing?'修復ブラシ (J)':'コピースタンプ (S)',icon=healing?Icons.healing:Icons.content_copy;
        Future<void> choose(Offset pos)async{if(!edit)return;final v=await contextChoice(context,pos,healing?[
          contextItem('spot','スポット修復ブラシ（未移植）',Icons.healing,enabled:false),contextItem('remove','削除ツール（未移植）',Icons.healing,enabled:false),contextItem('heal','修復ブラシ (J)',Icons.healing),contextItem('patch','パッチツール（未移植）',Icons.healing,enabled:false),contextItem('content_move','コンテンツに応じた移動（未移植）',Icons.open_with,enabled:false),contextItem('red_eye','赤目修正（未移植）',Icons.healing,enabled:false)
        ]:[contextItem('clone','コピースタンプ (S)',Icons.content_copy),contextItem('pattern','パターンスタンプ（未移植）',Icons.content_copy,enabled:false)]);if(context.mounted&&v==tool)c.tool(tool);}
        return GestureDetector(onSecondaryTapUp:(d)=>choose(d.globalPosition),onLongPressStart:(d)=>choose(d.globalPosition),child:Stack(alignment:Alignment.bottomRight,children:[slot(title,icon,tool:tool),const IgnorePointer(child:Icon(Icons.arrow_right,size:10))]));
      }
      Widget gradientGroup(){
        Future<void> choose(Offset pos)async{if(!edit)return;final v=await contextChoice(context,pos,[contextItem('gradient','グラデーションツール (G)',Icons.gradient),contextItem('bucket','塗りつぶしツール (G)',Icons.format_color_fill)]);if(context.mounted&&v!=null)c.tool(v);}
        return GestureDetector(onSecondaryTapUp:(d)=>choose(d.globalPosition),onLongPressStart:(d)=>choose(d.globalPosition),child:Stack(alignment:Alignment.bottomRight,children:[slot(c.gradientTool=='gradient'?'グラデーション (G)':'塗りつぶし (G)',c.gradientTool=='gradient'?Icons.gradient:Icons.format_color_fill,tool:c.gradientTool),const IgnorePointer(child:Icon(Icons.arrow_right,size:10))]));
      }
      return ListView(padding:const EdgeInsets.symmetric(vertical:4),children:[
        slot('移動ツール (V)',Icons.open_with,tool:'move'),const Divider(height:5),
        marquee(),
        slot('投げ縄選択 (L)',Icons.gesture,tool:'lasso'),
        slot('被写体を選択（PhotoCraft 内蔵） (W)',Icons.select_all,action:s?.raster?.subject930),slot('切り抜き (C)',Icons.crop,tool:localControls==null?'crop':null),slot('フレーム (K)',Icons.filter_frames),slot('スポイト (I)',Icons.colorize,tool:'pick'),const Divider(height:5),
        retouchGroup(true),slot('ブラシ (B)',Icons.brush_outlined,tool:'pen'),retouchGroup(false),slot('ヒストリーブラシ (Y)',Icons.history),slot('消しゴム (E)',Icons.auto_fix_high_outlined,tool:'erase'),gradientGroup(),slot('ぼかし',Icons.blur_on),slot('調整ブラシ',Icons.tune),slot('覆い焼き (O)',Icons.brightness_6),const Divider(height:5),
        slot('ペン (P)',Icons.edit_outlined,action:s?.raster?.graphic930==null?null:()=>s!.raster!.graphic930!('path')),
        slot('文字 (T)',Icons.text_fields,action:s?.raster?.graphic930==null?null:()=>s!.raster!.graphic930!('text')),
        slot('パス選択・グラフィックを編集 (A)',Icons.near_me_outlined,action:s?.raster?.graphic930==null?null:()=>s!.raster!.graphic930!('edit')),
        if(s?.raster?.graphic930==null)slot('シェイプ (U)',Icons.crop_16_9)else GestureDetector(
          onSecondaryTapUp:(details)async{
            if(!edit)return;
            final v=await contextChoice(context,details.globalPosition,[contextItem('rectangle','長方形',Icons.crop_16_9),contextItem('ellipse','楕円',Icons.circle_outlined)]);
            if(context.mounted&&v!=null)s!.raster!.graphic930!(v);
          },
          onLongPressStart:(details)async{
            if(!edit)return;
            final v=await contextChoice(context,details.globalPosition,[contextItem('rectangle','長方形',Icons.crop_16_9),contextItem('ellipse','楕円',Icons.circle_outlined)]);
            if(context.mounted&&v!=null)s!.raster!.graphic930!(v);
          },
          child:slot('長方形 (U)・右クリックで楕円',Icons.crop_16_9,action:()=>s!.raster!.graphic930!('rectangle'))),
        const Divider(height:5),
        slot('手のひら (H)',Icons.pan_tool_outlined,tool:'hand'),slot('ズーム (Z)',Icons.zoom_in,tool:'zoom'),
        const SizedBox(height:5),IconButton(tooltip:avsMessage822(context,'gui.f0448f6ae0a6d197'),onPressed:edit?()async{final v=await showColorCircle(context,c.color);if(context.mounted&&v!=null)c.change(()=>c.color=v);}:null,icon:Stack(alignment:Alignment.center,children:[Icon(Icons.square,color:c.backgroundColor,size:23),Transform.translate(offset:const Offset(-4,-4),child:Icon(Icons.square,color:c.color,size:23))])),
        IconButton(tooltip:avsMessage822(context,'gui.88bf58cf1a3c85e3'),onPressed:edit?()async{final v=await showColorCircle(context,c.backgroundColor);if(context.mounted&&v!=null)c.change(()=>c.backgroundColor=v);}:null,icon:Icon(Icons.square,color:c.backgroundColor,size:19)),
        IconButton(tooltip:avsMessage822(context,'gui.57f75551cdaebb08'),onPressed:edit?()=>c.change((){final v=c.color;c.color=c.backgroundColor;c.backgroundColor=v;}):null,icon:const Icon(Icons.swap_horiz,size:19)),
        IconButton(tooltip:avsMessage822(context,'gui.14b69b65c2d63b4b'),onPressed:edit?()=>c.view(1):null,icon:const Icon(Icons.fit_screen,size:19)),
      ]);
    });
  }
}

class PhotoNewDocumentSpec{
 const PhotoNewDocumentSpec(this.name,this.width,this.height,this.white);
 final String name;final int width,height;final bool white;
}
Future<PhotoNewDocumentSpec?> showPhotoNewDocument(BuildContext context)=>showDialog<PhotoNewDocumentSpec>(context:context,builder:(_)=>const _PhotoNewDocumentDialog());
class _PhotoNewDocumentDialog extends StatefulWidget{
 const _PhotoNewDocumentDialog();@override State<_PhotoNewDocumentDialog> createState()=>_PhotoNewDocumentDialogState();
}
class _PhotoNewDocumentDialogState extends State<_PhotoNewDocumentDialog>{
 late final TextEditingController name=TextEditingController(text:avsText822(context,'名称未設定'));final width=TextEditingController(text:'1920'),height=TextEditingController(text:'1080');bool white=false;
 @override void dispose(){name.dispose();width.dispose();height.dispose();super.dispose();}
 @override Widget build(BuildContext context){final w=int.tryParse(width.text)??0,h=int.tryParse(height.text)??0,valid=name.text.trim().isNotEmpty&&w>0&&h>0&&w<=8192&&h<=8192&&w*h<=32*1024*1024;
  void preset(int w,int h)=>setState((){width.text='$w';height.text='$h';});
  return AlertDialog(title: Text(avsMessage822(context,'gui.2f5eb9abe2c944b7')),content:SizedBox(width:440,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(avsMessage822(context,'gui.070f4c336a4eef98')),Wrap(spacing:6,runSpacing:4,children:[ActionChip(label:const Text('Full HD'),onPressed:()=>preset(1920,1080)),ActionChip(label:const Text('4K UHD'),onPressed:()=>preset(3840,2160)),ActionChip(label: Text(avsMessage822(context,'gui.06b65b92aa7fc3b5')),onPressed:()=>preset(1080,1080)),ActionChip(label: Text(avsMessage822(context,'gui.8fca8de8dbcfdd73')),onPressed:()=>preset(1080,1920))]),
   const SizedBox(height:12),TextField(controller:name,onChanged:(_)=>setState((){}),decoration: InputDecoration(labelText:avsMessage822(context,'gui.d896e617f5cd669e'))),
   Row(children:[Expanded(child:TextField(controller:width,keyboardType:TextInputType.number,inputFormatters:[FilteringTextInputFormatter.digitsOnly],onChanged:(_)=>setState((){}),decoration: InputDecoration(labelText:avsMessage822(context,'gui.88ac71a2ceeb3dd1')))),const SizedBox(width:12),Expanded(child:TextField(controller:height,keyboardType:TextInputType.number,inputFormatters:[FilteringTextInputFormatter.digitsOnly],onChanged:(_)=>setState((){}),decoration: InputDecoration(labelText:avsMessage822(context,'gui.df8b4d525d93e3e2'))))]),
   SwitchListTile(contentPadding:EdgeInsets.zero,value:white,onChanged:(v)=>setState(()=>white=v),title: Text(avsMessage822(context,'gui.f395c915f6b912e7')),subtitle:Text(white?avsMessage822(context,'gui.6d791bf476755d05'):avsMessage822(context,'gui.1aedffd420a710fb'))),
    Text(avsMessage822(context,'gui.23973407c97074df')),
  ]))),actions:[TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),FilledButton(onPressed:valid?()=>Navigator.pop(context,PhotoNewDocumentSpec(name.text.trim(),w,h,white)):null,child: Text(avsMessage822(context,'gui.ee48df80b36cb749')))]);
 }
}

String? _photoToolLabelL10n(BuildContext context,String key)=>switch(key){'erase'=>avsText822(context,'消しゴム','Eraser'),'pick'=>avsText822(context,'スポイト','Eyedropper'),'rect'=>avsText822(context,'矩形選択','Rectangular Selection'),'ellipse'=>avsText822(context,'楕円選択','Elliptical Selection'),'lasso'=>avsText822(context,'投げ縄','Lasso'),'hand'=>avsText822(context,'手のひら','Hand'),'zoom'=>avsText822(context,'ズーム','Zoom'),'gradient'=>avsText822(context,'グラデーション','Gradient'),'bucket'=>avsText822(context,'塗りつぶし','Fill'),'move'=>avsText822(context,'移動ツール','Move Tool'),'transform'=>avsText822(context,'自由変形','Free Transform'),'clone'=>avsText822(context,'コピースタンプ','Clone Stamp'),'heal'=>avsText822(context,'修復ブラシ','Healing Brush'),'crop'=>avsText822(context,'切り抜き','Crop'),'maskBrush'=>avsText822(context,'マスクブラシ','Mask Brush'),_=>null};
