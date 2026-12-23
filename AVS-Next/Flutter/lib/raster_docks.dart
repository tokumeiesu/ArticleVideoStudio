import 'avs_language822.dart';
import 'dart:math' as math;
import 'photo_view937.dart';
import 'photo_canvas_warp936.dart';
import 'photo_advanced935.dart';
import 'photo_brush_picker927.dart';
import 'photo_graphic930.dart';
import 'photocraft_document_adjustment.dart';
import 'photocraft_gradient_handles420.dart';
import 'dart:typed_data';
import 'photocraft_smart_menu.dart';
import 'photocraft_chrome.dart';
import 'photo_layer_transform.dart';
import 'photocraft_tone.dart';
import 'photocraft_effect_dock.dart';
import 'photocraft_effect.dart';
import 'dart:io';
import 'photocraft_adjustments.dart';
import 'material_context_menu.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core.dart';
import 'dock_services.dart';
import 'image_canvas.dart';
import 'color_circle.dart';
import 'layer_blend.dart';
import 'timeline_folder_rows.dart';

String? photoClipBase(Json? n){final meta=n?['legacy'];final id=meta is Map?meta['photo_clip_base_v1']:null;return id is String?id:null;}
bool photoCanClip(DockServices s,Json? layer){
 if(layer==null||!s.writable||s.playing||!s.transfers.editable(layer['id'] as String)||layer['parent']!=s.folderFocus('image'))return false;
 if(photoClipBase(layer)!=null)return true;
 final nodes=s.items('nodes'),assets=s.items('assets'),lanes=s.items('lanes'),parent=s.transfers.node(layer['parent'] as String?);
 if(parent?['folder_kind']!='image'||nodes.any((n)=>photoClipBase(n)==layer['id']))return false;
 final byId={for(final n in nodes)n['id']:n},laneOrder={for(var i=0;i<lanes.length;i++)lanes[i]['id']:i},nodeOrder={for(var i=0;i<nodes.length;i++)nodes[i]['id']:i};
 final stack=nodes.where((n)=>n['parent']==layer['parent']).toList()..sort((a,b)=>compareTimelineStackPaths(timelineStackPath(a,byId,laneOrder,nodeOrder),timelineStackPath(b,byId,laneOrder,nodeOrder)));
 final i=stack.indexWhere((n)=>n['id']==layer['id']);if(i<=0)return false;
 final below=stack[i-1],base=byId[photoClipBase(below)??below['id']];if(base==null)return false;
 bool eligible(Json n,bool baseOnly){final a=assets.where((a)=>a['id']==n['asset']).firstOrNull;return a!=null&&((a['kind']=='image'&&!(a['path'] as String).startsWith('avs-live://'))||(!baseOnly&&a['kind']==photoAdjustmentKind))&&layerBlendKey((n['transform'] as Map)['blend'])=='normal'&&((n['transform_keys'] as List?)?.isEmpty??true);}
 return eligible(layer,false)&&eligible(base,true)&&base['lane']==layer['lane']&&base['start']==layer['start']&&base['duration']==layer['duration'];
}
void togglePhotoClip(DockServices s,Json layer){if(photoCanClip(s,layer))s.command({'op':'set_photo_clipping','id':layer['id'],'enabled':photoClipBase(layer)==null,'expected_revision':s.snapshot['revision']});}

/// Projection from the focused folder, independent of playhead and workspace.
/// Hidden descendants remain in the layer list; only their artwork is suppressed.
List<Json> rasterFolderLayers(List<Json> nodes,List<Json> assets,List<Json> lanes,String? folder){
  if(folder==null)return [];
  final byAsset={for(final a in assets)a['id']:a};
  final byId=<Object?,Json>{for(final n in nodes)n['id']:n};
  if(!byId.containsKey(folder)||byId[folder]!['asset']!=null)return [];
  final laneOrder=<Object?,int>{for(var i=0;i<lanes.length;i++)lanes[i]['id']:i};
  final nodeOrder=<Object?,int>{for(var i=0;i<nodes.length;i++)nodes[i]['id']:i};
  final result=<Json>[];
  final clipBases={for(final n in nodes)if(photoClipBase(n)!=null)photoClipBase(n)!};
  for(final n in nodes){
    final a=byAsset[n['asset']];if(a==null||!['image','vector',photoAdjustmentKind].contains(a['kind']))continue;
    var parent=n['parent'];final clip=photoClipBase(n);var visible=n['visible']!=false&&(clip==null||byId[clip]?['visible']!=false);final seen=<Object?>{};final groups=<List<Object>>[];
    while(parent!=null&&seen.add(parent)&&seen.length<=32){
      if(parent==folder){result.add({...n,'path':a['path'],'asset_name':a['name'],'kind':a['kind'],if(a['legacy'] is Map && a['legacy'][photoGraphicKey930]!=null)'graphic930':a['legacy'][photoGraphicKey930],if(a['legacy'] is Map && a['legacy']['photo_effect_385']!=null)'photo_effect':a['legacy']['photo_effect_385'],if(a['legacy'] is Map && a['legacy']['photo_smart_v1']!=null)'photo_smart':a['legacy']['photo_smart_v1'],'renderable':a['kind']=='image'||a['kind']==photoAdjustmentKind||(a['path'] as String).toLowerCase().endsWith('.avsv'),'effective_visible':visible,'canvas_group_scopes':[...groups.reversed,if(clip!=null||clipBases.contains(n['id']))[clip??n['id'],1.0]],'canvas_clipped':clip!=null,'canvas_clip_base':clipBases.contains(n['id'])});break;}
      final ancestor=byId[parent];if(ancestor==null)break;
      visible=visible&&ancestor['visible']!=false;final meta=ancestor['legacy'];if(meta is Map&&meta['photo_isolated_group_v1']==true){groups.add([ancestor['id'] as String,((ancestor['transform'] as Map)['opacity'] as num).toDouble()]);}parent=ancestor['parent'];
    }
  }
  result.sort((a,b)=>compareTimelineStackPaths(timelineStackPath(a,byId,laneOrder,nodeOrder),timelineStackPath(b,byId,laneOrder,nodeOrder)));
  return result;
}
List<Json> _layers(DockServices s)=>rasterFolderLayers(s.items('nodes'),s.items('assets'),s.items('lanes'),s.folderFocus('image'));
List<CanvasLayer> _artwork(List<Json> layers,{String? folder,DockServices? services})=>layers.where((l)=>l['effective_visible']==true&&l['renderable']==true).map((l){final t=l['transform'] as Map,direct=l['parent']==folder&&folder!=null;final staticLayer=(l['transform_keys'] as List?)?.isEmpty??true;return CanvasLayer(l['id'] as String,l['path'] as String,opacity:(t['opacity'] as num).toDouble(),blend:layerBlendKey(t['blend']),groupScopes:[for(final g in (l['canvas_group_scopes'] as List? ?? const []).cast<List>())(g[0] as String,(g[1] as num).toDouble())],clipped:l['canvas_clipped']==true,transform:direct?PhotoLayerTransform.fromMap(t):const PhotoLayerTransform(),transformable:direct&&staticLayer&&l['kind']=='image'&&services!=null&&services.writable&&!services.playing&&services.transfers.editable(l['id'] as String));}).toList();
PhotoEffectRecipe? _layerRecipe(Json layer){final record=layer['photo_effect'];final raw=record is Map?record['recipe']:null;return raw is Map?PhotoEffectRecipe.fromJson(Map<String,dynamic>.from(raw)):null;}
class _PhotoMaskThumb extends CustomPainter{
  _PhotoMaskThumb(this.recipe);final PhotoEffectRecipe recipe;
  @override void paint(Canvas c,Size size){const w=32,h=24;final mask=photoEffectCoverage(w,h,recipe);final p=Paint();for(var y=0;y<h;y++){for(var x=0;x<w;x++){final v=mask[y*w+x];p.color=Color.fromARGB(255,v,v,v);c.drawRect(Rect.fromLTRB(x*size.width/w,y*size.height/h,(x+1)*size.width/w,(y+1)*size.height/h),p);}}}
  @override bool shouldRepaint(covariant _PhotoMaskThumb old)=>true;
}
Widget buildRasterCanvas(String _) => const RasterCanvasDock();
Widget buildRasterLayers(String _) => const RasterLayersDock();
Widget buildRasterTools(String _) => const PhotoCraftToolRail();
Widget buildRasterSubtools(String _) => const RasterControlDock('subtools');
Widget buildRasterProperties(String _) => const RasterControlDock('properties');
Widget buildRasterColor(String _) => const RasterControlDock('color');
Widget buildRasterCommands(String _) => const RasterControlDock('commands');
Widget buildRasterNavigator(String _) => const RasterControlDock('navigator');

class RasterCanvasDock extends StatelessWidget {
  const RasterCanvasDock({super.key});
  @override Widget build(BuildContext context){
    final s=DockServices.of(context),b=s.raster;
    if(b!=null)b.controls.nativeBrush934=true;
    if(b==null)return  Center(child:Text(avsMessage822(context,'gui.066f5d14397655ef')));
    final canvasFolderId=s.folderFocus('image'),folder=s.transfers.node(canvasFolderId);
    if(folder==null||canvasFolderId==null)return Column(children:[Row(children:[TextButton(onPressed:b.chooseFolder,child: Text(avsMessage822(context,'gui.2a88d3f9e76723ec'))),TextButton(onPressed:b.newDocument,child: Text(avsMessage822(context,'gui.de600b9944951a65'))),TextButton(onPressed:b.openDocument,child: Text(avsMessage822(context,'gui.3b3a39d56026e917')))]), Expanded(child:Center(child:Text(avsMessage822(context,'gui.0c86fd4d3ee27b8d'))))]);
    final layers=_layers(s),canvasRevision=s.snapshot['revision'] as int;
    final meta=folder['legacy'],doc=meta is Map?meta['photo_document_v1']:null;final docSize=doc is Map&&doc['width'] is int&&doc['height'] is int&&(doc['width'] as int)>0&&(doc['height'] as int)>0?Size((doc['width'] as int).toDouble(),(doc['height'] as int).toDouble()):null;
    Json? active;for(final l in layers){if(l['id']==b.activeId)active=l;}
    final layer=active;final isImage=layer?['kind']=='image';final String? sourcePath=isImage?(layer?['path'] as String?):null;final isAdjustment=layer?['kind']==photoAdjustmentKind;final String? id=(isImage||isAdjustment)?(layer?['id'] as String?):null;
    final adjMask=isAdjustment?PhotoDocumentAdjustment.parse(layer!['path'] as String)?.mask:null;
    final canvasEpoch=b.controls.projectEpoch;
    final canAdjustMask=adjMask!=null&&id!=null&&layer?['parent']==canvasFolderId&&s.writable&&!s.playing&&layer?['effective_visible']==true&&s.transfers.editable(id);
    final target=jsonEncode([b.controls.projectEpoch,canvasFolderId,id,sourcePath]);
    final effect=layer==null?null:_layerRecipe(layer),record=layer?['photo_effect'];
    final effectEditable=isImage&&id!=null&&sourcePath!=null&&layer?['parent']==canvasFolderId&&layer?['photo_smart']==null&&layer?['graphic930']==null&&b.saveEffect!=null&&s.writable&&!s.playing&&layer?['effective_visible']==true&&s.transfers.editable(id)&&(record is! Map||record['enabled']==true);
    final effectOriginal=record is Map?record['original'] as String:sourcePath;
    bool effectCurrent420(){if(!context.mounted||id==null)return false;final now=DockServices.of(context);return now.writable&&!now.playing&&now.snapshot['revision']==canvasRevision&&now.folderFocus('image')==canvasFolderId&&now.raster?.controls.projectEpoch==canvasEpoch&&now.raster?.activeId==id&&now.transfers.editable(id);}
    Future<Uint8List> renderEffect420(PhotoEffectRecipe recipe,{int? side})async{
      if(!effectCurrent420())throw StateError('画像効果の編集対象が変更されました');
      final result=await photoTonePng(effectOriginal!,List.generate(3,(_)=>List.generate(256,(v)=>v)),effect:recipe.toJson(),previewSide:side);
      if(!effectCurrent420())throw StateError('画像効果の編集対象が変更されました');return result.png;
    }
    final nativeReady=effectEditable&&record==null&&!sourcePath.startsWith('avs-live://');
    return Column(children:[Row(children:[Expanded(child:Padding(padding:const EdgeInsets.all(4),child:Text(folder['name'] as String,maxLines:1,overflow:TextOverflow.ellipsis))),
      ListenableBuilder(listenable:b.controls,builder:(ctx,_)=>PopupMenuButton<String>(
        tooltip:avsMessage822(context,'gui.37bd4d90d03b49cc'),
        enabled:nativeReady&&!b.controls.editing&&!b.controls.hasDraft&&!b.controls.hasCompositeDraft,
        itemBuilder:(_)=> [PopupMenuItem(value:'mesh',child:Text(avsMessage822(context,'gui.fea815cdc11faebe'))),PopupMenuItem(value:'puppet',child:Text(avsMessage822(context,'gui.840654b31ed3cae6'))),PopupMenuItem(value:'filter',child:Text(avsMessage822(context,'gui.df61b4032b5f65a8')))],
        onSelected:(op) async{
          try{
            if(!effectCurrent420()||b.controls.editing||b.controls.hasDraft||b.controls.hasCompositeDraft)return;
            final selection=b.controls.selectionFor(id);
            if(selection!=null&&(op!='filter'||selection.mask935==null))throw StateError('選択を解除するか、被写体選択とフィルターを組み合わせてください。');
            if(op!='filter'){
              final source=await readPhoto935(sourcePath!);
              if(!effectCurrent420()||b.controls.editing||b.controls.hasDraft||b.controls.hasCompositeDraft||b.controls.selectionFor(id)!=null)return;
              bool current()=>effectCurrent420()&&!b.controls.editing&&!b.controls.hasDraft&&!b.controls.hasCompositeDraft&&b.controls.selectionFor(id)==null;
              final warp=PhotoWarp936(op,id!,sourcePath,canvasRevision,canvasEpoch,source,valid:current,
                preview:(session,png){if(png.isEmpty){b.controls.clearStylePreview421(session);}else if(current()){b.controls.setStylePreview421(PhotoStylePreview421(session,id,sourcePath,canvasRevision,canvasEpoch,png));}},
                save:(png)=>b.saveLayer(png,id,canvasFolderId,canvasRevision,sourcePath),
                close:(session){if(identical(b.controls.warp936(id,sourcePath,canvasRevision),session)||!session.live)b.controls.setWarp936(null);});
              b.controls.setWarp936(warp);
              return;
            }
            final mask=selection?.mask935;
            final png=await photoAdvancedDialog935(context,sourcePath!,op,coverage:mask==null?null:selection!.exact935(mask.w,mask.h));
            if(png==null)return;
            if(!effectCurrent420()||b.controls.editing||b.controls.hasDraft||b.controls.hasCompositeDraft||b.controls.selectionFor(id)!=selection)throw StateError('画像の編集中に対象が変わりました。');
            await b.saveLayer(png,id!,canvasFolderId,canvasRevision,sourcePath);
          }catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(avsDiagnostic822(context,e.toString()))));}
        }))]),
      Expanded(child:ImageCanvasEditor(key:ValueKey((canvasEpoch,canvasFolderId)),controls:b.controls,autoCommit:true,nativeBrush934:true,documentSize:docSize,draftKey:!isImage||id==null?null:target,layerId:id,basePath:sourcePath,layers:_artwork(layers,folder:canvasFolderId,services:s),revision:canvasRevision,adjustmentMaskCanvas:isAdjustment,effectRecipe420:effect,renderEffect420:effectEditable?(recipe)=>renderEffect420(recipe,side:640):null,commitGradient420:effectEditable&&photoLiveGradient422(effect)!=null?(recipe)async{final png=await renderEffect420(recipe);if(!effectCurrent420())throw StateError('グラデーションの編集対象が変更されました');await b.saveEffect!(png,id,canvasFolderId,canvasRevision,sourcePath,recipe.toJson());}:null,onMaskStroke:canAdjustMask?(dabs)async{
        if(!context.mounted)throw StateError('画像キャンバスが閉じられました');
        final now=DockServices.of(context);
        if(!now.writable||now.playing||now.snapshot['revision']!=canvasRevision||now.folderFocus('image')!=canvasFolderId||now.raster?.controls.projectEpoch!=canvasEpoch||now.raster?.controls.maskTarget!=id||now.raster?.activeId!=id||!now.transfers.editable(id))throw StateError('調整マスク編集対象が変更されました');
        final mask=adjMask.withDabs(dabs);
        now.execute({'op':'set_photo_adjustment_mask','id':id,'mask':mask.toJson(),'expected_revision':canvasRevision});
      }:id!=null&&sourcePath!=null&&layer!=null&&layer['photo_smart']==null&&b.saveEffect!=null&&s.writable&&!s.playing&&layer['effective_visible']==true&&s.transfers.editable(id)?(dabs)async{
        final epoch=b.controls.projectEpoch,record=layer['photo_effect'];
        if(b.controls.maskTarget!=id||b.controls.selectionFor(id)!=null)throw StateError('マスク編集対象が変更されました');
        if(record is Map&&record['enabled']!=true)throw StateError('効果を有効化してからマスクを編集してください');
        final recipe=photoMaskWithDabs(_layerRecipe(layer),dabs);
        final original=record is Map?record['original'] as String:sourcePath;
        final result=await photoTonePng(original,List.generate(3,(_)=>List.generate(256,(v)=>v)),effect:recipe.toJson());
        if(b.controls.projectEpoch!=epoch||b.controls.maskTarget!=id)throw StateError('マスク編集対象が変更されました');
        await b.saveEffect!(result.png,id,canvasFolderId,canvasRevision,sourcePath,recipe.toJson());
      }:null,onCrop:s.writable&&!s.playing&&s.transfers.editable(canvasFolderId)&&b.cropDocument!=null&&docSize!=null?(rect)=>b.cropDocument!(canvasFolderId,rect,canvasRevision):null,onPaste:s.writable&&!s.playing&&s.transfers.editable(canvasFolderId)&&b.pasteLayer!=null?(png)=>b.pasteLayer!(png,canvasFolderId,canvasRevision):null,onSelect:(id)=>s.select(id,false),onTransform:(id,t,rev){final now=DockServices.of(context);final n=now.transfers.node(id);if(!now.writable||now.playing||now.snapshot['revision']!=rev||now.folderFocus('image')!=canvasFolderId||n==null||n['parent']!=canvasFolderId||!now.transfers.editable(id))throw StateError('編集対象が変更されました');now.execute({'op':'set_transform','id':id,'transform':t.write(n['transform'] as Map),'expected_revision':rev});if(id!=b.activeId)now.select(id,false);},enabled:layer?['graphic930']==null&&isImage&&id!=null&&layer?['photo_smart']==null&&layer?['photo_effect']==null&&s.writable&&!s.playing&&layer?['effective_visible']==true&&s.transfers.editable(id),onSave:(png){if(id==null||sourcePath==null)throw StateError('レイヤーを選択してください');return b.saveLayer(png,id,canvasFolderId,canvasRevision,sourcePath);})),
      ListenableBuilder(listenable:b.controls,builder:(context,_)=>layer?['photo_smart']!=null? Text(avsMessage822(context,'gui.bfc8d360e2b57bf8')):b.controls.currentTool=='maskBrush'&&b.controls.maskTarget==id?Text(isAdjustment?avsMessage822(context,'gui.1df04028679e16d6'):avsMessage822(context,'gui.c9f1383990304c0d')):effectEditable&&photoLiveGradient422(effect)!=null&&b.controls.currentTool=='gradient'? Text(avsMessage822(context,'gui.5ea8305efccda83f')):layer?['photo_effect']!=null? Text(avsMessage822(context,'gui.4993c067a50437d1')):const SizedBox.shrink()),
      if(isAdjustment)Text(adjMask==null?avsMessage822(context,'gui.c99c9507422ac241'): avsFormat822(context,'format.d9a15b86e070c493',{'v1': (adjMask.width).toString(), 'v2': (adjMask.height).toString(), 'v3': (adjMask.enabled?'':avsMessage822(context,'gui.19ca7366d7c74550')).toString()})),
      if(layer?['kind']=='vector') Text(avsMessage822(context,'gui.241a0edb8faf0c7d')),
      ListenableBuilder(listenable:b.controls,builder:(context,_)=>PhotoZoomBar937(zoom:b.controls.zoom,
        document:docSize,layers:layers.length,change:(z)=>b.controls.view(z)))]);
  }
}

class _PhotoLayerDrag {
  const _PhotoLayerDrag(this.id,this.folder,this.revision);final String id,folder;final int revision;
}
class RasterLayersDock extends StatelessWidget {
  const RasterLayersDock({super.key});
  String? neighbor(DockServices s,Json layer,int delta){
    final list=s.items('nodes').where((n)=>n['lane']==layer['lane']).toList();final i=list.indexWhere((n)=>n['id']==layer['id']);
    if(i<0||i+delta<0||i+delta>=list.length)return null;
    final n=list[i+delta];if(n['parent']!=layer['parent']||!s.transfers.editable(n['id'] as String)||!s.items('assets').any((a)=>a['id']==n['asset']&&['image',photoAdjustmentKind].contains(a['kind'])))return null;return n['id'] as String;
  }
  Future<void> imageLayerBlend(BuildContext context,DockServices s,Json layer)async{
    final rev=s.snapshot['revision'] as int,t=Map<String,dynamic>.from(layer['transform'] as Map);final v=await showLayerBlend(context,layerBlendKey(t['blend']));
    if(!context.mounted||v==null||v==layerBlendKey(t['blend'])||DockServices.of(context).snapshot['revision']!=rev)return;
    if(v=='normal'){t.remove('blend');}else{t['blend']=v;}DockServices.of(context).commitTransform(layer['id'] as String,rev,t);
  }
  Future<void> opacity(BuildContext context,DockServices s,Json layer)async{
    final rev=s.snapshot['revision'] as int,t=Map<String,dynamic>.from(layer['transform'] as Map);var value=(t['opacity'] as num).toDouble();
    final v=await showDialog<double>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setLocal)=>AlertDialog(title: Text(avsMessage822(context,'gui.3ec46eb26d01dc2f')),content:Slider(value:value,onChanged:(v)=>setLocal(()=>value=v)),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,value),child: Text(avsMessage822(context,'gui.27c55bf4ef6632d4')))])));
    if(!context.mounted||v==null||DockServices.of(context).snapshot['revision']!=rev)return;t['opacity']=v;DockServices.of(context).commitTransform(layer['id'] as String,rev,t);
  }
  bool canReorder(DockServices s,_PhotoLayerDrag drag,Json target){
    final c=s.raster?.controls,id=target['id'];if(c==null||c.editing||c.hasDraft||c.hasCompositeDraft||!s.writable||s.playing||drag.id==id||drag.folder!=s.folderFocus('image')||drag.revision!=s.snapshot['revision'])return false;
    final nodes=s.items('nodes'),assets=s.items('assets');final a=nodes.indexWhere((n)=>n['id']==drag.id),b=nodes.indexWhere((n)=>n['id']==id);if(a<0||b<0)return false;
    final x=nodes[a],y=nodes[b];if(x['parent']==null||x['parent']!=y['parent']||x['lane']!=y['lane'])return false;
    final lo=a<b?a:b,hi=a>b?a:b;
    return nodes.sublist(lo,hi+1).where((n)=>n['lane']==x['lane']).every((n)=>n['parent']==x['parent']&&s.transfers.editable(n['id'] as String)&&assets.any((a)=>a['id']==n['asset']&&['image',photoAdjustmentKind].contains(a['kind'])));
  }
  Widget dropBand(BuildContext context,Json target,{required bool above})=>DragTarget<_PhotoLayerDrag>(
    onWillAcceptWithDetails:(d)=>canReorder(DockServices.of(context),d.data,target),
    onAcceptWithDetails:(d){final s=DockServices.of(context);if(canReorder(s,d.data,target))s.command({'op':'reorder_image_layer','id':d.data.id,'target':target['id'],'above':above,'expected_revision':d.data.revision});},
    builder:(ctx,candidates,rejected)=>GestureDetector(behavior:HitTestBehavior.translucent,onTap:above?null:(){final ss=DockServices.of(ctx);final c=ss.raster?.controls;if(HardwareKeyboard.instance.isAltPressed&&c!=null&&!c.editing&&!c.hasDraft&&!c.hasCompositeDraft)togglePhotoClip(ss,target);},child:Container(height:3,color:candidates.isNotEmpty?Theme.of(ctx).colorScheme.primary:Colors.transparent)));
  Future<void> layerMenu(BuildContext context,Json layer,Offset position)async{
    final s=DockServices.of(context),b=s.raster,id=layer['id'] as String,rev=s.snapshot['revision'];
    if(b==null||b.controls.editing||b.controls.hasDraft||b.controls.hasCompositeDraft)return;
    final edit=s.writable&&!s.playing&&s.transfers.editable(id),front=neighbor(s,layer,1),back=neighbor(s,layer,-1);
    final canLock=s.writable&&!s.playing&&['image',photoAdjustmentKind].contains(layer['kind'])&&layer['parent']!=null&&s.transfers.editable(layer['parent'] as String)&&!s.items('lanes').any((l)=>l['id']==layer['lane']&&l['locked']==true);
    final choice=await contextChoice(context,position,[
      if(layer['kind']==photoAdjustmentKind)...[contextItem('adjustment_edit','調整を編集…',Icons.tune,enabled:edit),contextItem('adjustment_mask','レイヤーマスク…',Icons.crop_square,enabled:edit&&layer['parent']==s.folderFocus('image'))],
      if(layer['graphic930']!=null)contextItem('graphic930','文字・パス・図形を編集…',Icons.edit_outlined,enabled:edit&&b.graphic930!=null),
      if(layer['kind']=='image')... [for(final entry in photoSmartMenu.where((e)=>e.$1!=''&&(layer['photo_smart']!=null||e.$1=='convert')))contextItem('smart_'+entry.$1,entry.$2,Icons.layers_outlined,enabled:edit&&layer['parent']==s.folderFocus('image')&&b.smartAction!=null&&photoSmartAllowed(layer,entry.$1)),const PopupMenuDivider()],
      contextItem('clip',photoClipBase(layer)!=null?'クリッピングマスクを解除  Ctrl+Alt+G':'クリッピングマスクを作成  Ctrl+Alt+G',Icons.subdirectory_arrow_left,enabled:edit&&photoCanClip(s,layer)),
      contextItem('merge','レイヤーを結合  Ctrl+E',Icons.layers_outlined,enabled:edit&&b.mergeLayers!=null&&((s.snapshot['selection'] as List?)?.length??0)>1),
      contextItem('merge_visible','表示レイヤーを結合',Icons.layers_outlined,enabled:edit&&b.mergeLayers!=null),
      contextItem('lock',layer['locked']==true?'レイヤーのロックを解除':'レイヤーをロック',layer['locked']==true?Icons.lock_open:Icons.lock_outline,enabled:canLock),
      contextItem('rename','レイヤー名を変更…',Icons.edit_outlined,enabled:edit),
      contextItem('duplicate','レイヤーを複製…',Icons.copy,enabled:edit&&['image',photoAdjustmentKind].contains(layer['kind'])),
      contextItem('delete','レイヤーを削除',Icons.delete_outline,enabled:edit),const PopupMenuDivider(),
      if(gradientLayer(layer))contextItem('gradient_edit','グラデーションを編集…',Icons.gradient,enabled:edit),
      contextItem('style','レイヤースタイル…',Icons.auto_awesome_outlined,enabled:edit&&layer['kind']=='image'&&layer['photo_smart']==null),
      contextItem('mask_canvas','レイヤーマスクをキャンバスで編集',Icons.brush_outlined,enabled:edit&&layer['kind']=='image'&&layer['photo_smart']==null),
      contextItem('mask','レイヤーマスク…',Icons.crop_square,enabled:edit&&layer['kind']=='image'&&layer['photo_smart']==null),
      contextItem('blend','合成モード…',Icons.layers_outlined,enabled:edit&&layer['kind']!=photoAdjustmentKind),contextItem('opacity','不透明度…',Icons.opacity,enabled:edit),
      contextItem('front','前面へ',Icons.arrow_upward,enabled:edit&&front!=null),contextItem('back','背面へ',Icons.arrow_downward,enabled:edit&&back!=null),
      contextItem('visible',layer['visible']==false?'レイヤーを表示':'レイヤーを非表示',Icons.visibility_outlined,enabled:edit)]);
    if(!context.mounted||choice==null)return;final now=DockServices.of(context);if(!now.writable||now.playing||now.snapshot['revision']!=rev)return;if(choice=='lock'&&canLock){now.command({'op':'set_photo_layer_lock','id':id,'locked':layer['locked']!=true,'expected_revision':rev});return;}if(!edit||!now.transfers.editable(id))return;
    if(choice.startsWith('smart_')){if(photoSmartAllowed(layer,choice.substring(6)))b.smartAction?.call(id,choice.substring(6),rev as int);return;}
    switch(choice){
      case 'clip':togglePhotoClip(now,layer);break;
      case 'adjustment_edit':await editPhotoDocumentAdjustment(context,layer:layer);break;
      case 'adjustment_mask':await editPhotoAdjustmentMask(context,layer);break;
      case 'graphic930': if(b.activeId!=id)now.select(id,false); b.graphic930?.call('edit'); break;
      case 'gradient_edit':editGradient(now,layer);break;
      case 'mask_canvas':now.select(id,false);b.controls.targetMask(id);now.openDock?.call('画像キャンバス');break;
      case 'style':case 'mask':now.select(id,false);b.controls.requestPhotoFilter(choice=='style'?'dropShadow':'mask');now.openDock?.call('画像編集');break;
      case 'merge':case 'merge_visible':b.mergeLayers?.call(choice=='merge_visible');break;
      case 'rename':var name=layer['name'] as String;final value=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.006d668bad0c1ddf')),content:TextFormField(initialValue:name,autofocus:true,onChanged:(v)=>name=v,onFieldSubmitted:(v)=>Navigator.pop(ctx,v)),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),FilledButton(onPressed:()=>Navigator.pop(ctx,name),child:const Text('OK'))]));if(context.mounted&&value!=null&&value.trim().isNotEmpty&&DockServices.of(context).snapshot['revision']==rev)DockServices.of(context).command({'op':'rename','id':id,'name':value.trim(),'expected_revision':rev});break;
      case 'duplicate':now.command({'op':'duplicate_clips','ids':[id],'tick':layer['start'],'expected_revision':rev});break;
      case 'delete':now.command({'op':'delete','ids':[id],'expected_revision':rev});break;
      case 'blend':await imageLayerBlend(context,now,layer);break;
      case 'opacity':await opacity(context,now,layer);break;
      case 'front':case 'back':final other=choice=='front'?front:back;if(other!=null)now.command({'op':'swap_image_layers','id':id,'other':other,'expected_revision':rev});break;
      case 'visible':now.command({'op':'set_node_visibility','id':id,'visible':layer['visible']==false,'expected_revision':rev});break;
    }
  }
  Future<void> adjustmentMaskMenu(BuildContext context,Json layer,Offset position)async{
    final m=PhotoDocumentAdjustment.parse(layer['path'] as String)?.mask;if(m==null)return;
    final s=DockServices.of(context),rev=s.snapshot['revision'];final choice=await contextChoice(context,position,[contextItem('toggle',m.enabled?'レイヤーマスクを無効化':'レイヤーマスクを有効化',Icons.visibility_outlined),const PopupMenuDivider(),contextItem('remove','レイヤーマスクを削除',Icons.delete_outline),contextItem('invert','マスクを反転',Icons.swap_horiz),const PopupMenuDivider(),contextItem('edit','マスクオプション…',Icons.tune)]);
    if(context.mounted&&choice!=null&&DockServices.of(context).snapshot['revision']==rev)await editPhotoAdjustmentMask(context,layer,action:choice);
  }
  Future<void> maskMenu(BuildContext context,Json layer,Offset position)async{
    final s=DockServices.of(context),b=s.raster,id=layer['id'] as String,rev=s.snapshot['revision'] as int;
    final record=layer['photo_effect'],recipe=_layerRecipe(layer),mask=photoFirstMask(recipe);
    if(b==null||record is! Map||recipe==null||mask==null||b.controls.editing||b.controls.hasDraft||b.controls.hasCompositeDraft)return;
    final edit=s.writable&&!s.playing&&s.transfers.editable(id)&&b.saveEffect!=null;
    final active=record['enabled']==true;
    final choice=await contextChoice(context,position,[
      contextItem('toggle',mask.strength==0?'レイヤーマスクを有効化':'レイヤーマスクを無効化',Icons.visibility_outlined,enabled:edit&&active&&(mask.strength==0||mask.strength==1)),const PopupMenuDivider(),
      contextItem('remove','レイヤーマスクを削除',Icons.delete_outline,enabled:edit&&active),
      contextItem('apply','レイヤーマスクを適用',Icons.check,enabled:false),const PopupMenuDivider(),
      contextItem('add_selection','マスクを選択範囲に追加',Icons.add,enabled:false),
      contextItem('subtract_selection','マスクを選択範囲から削除',Icons.remove,enabled:false),
      contextItem('intersect_selection','マスクと選択範囲の共通範囲',Icons.crop_square,enabled:false),const PopupMenuDivider(),
      contextItem('select_mask','選択とマスク…',Icons.crop_square,enabled:false),
      contextItem('edge','境界線を調整',Icons.tune,enabled:false),const PopupMenuDivider(),
      contextItem('options','マスクオプション…',Icons.tune,enabled:edit),
    ]);
    if(!context.mounted||choice==null||!edit)return;
    final now=DockServices.of(context);if(!now.writable||now.playing||now.snapshot['revision']!=rev||!now.transfers.editable(id))return;
    now.select(id,false);
    if(choice=='options'){b.controls.requestPhotoFilter('mask');now.openDock?.call('画像編集');return;}
    if(!active||!['toggle','remove'].contains(choice))return;
    final current=DockServices.of(context),folder=current.folderFocus('image');if(folder==null)return;
    final epoch=b.controls.projectEpoch,revision=current.snapshot['revision'] as int;
    try{
      final next=photoChangeFirstMask(recipe,remove:choice=='remove');
      if(next==null){current.execute({'op':'photo_effect_state','id':id,'action':'remove','expected_revision':revision});return;}
      final result=await photoTonePng(record['original'] as String,List.generate(3,(_)=>List.generate(256,(v)=>v)),effect:next.toJson());
      if(!context.mounted||b.controls.projectEpoch!=epoch)throw StateError('マスク編集対象が変更されました');
      await b.saveEffect!(result.png,id,folder,revision,layer['path'] as String,next.toJson());
    }catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(avsDiagnostic822(context,e.toString()))));}
  }
  bool gradientLayer(Json layer){final r=_layerRecipe(layer);return r!=null&&(r.mode=='gradientFill'||r.stages.any((stage)=>stage.mode=='gradientFill'));}
  void editGradient(DockServices s,Json layer){final b=s.raster;if(b==null)return;s.select(layer['id'] as String,false);b.controls.targetPixels();b.controls.requestPhotoFilter('gradientFill');if(photoLiveGradient422(_layerRecipe(layer))!=null)b.controls.tool('gradient');s.openDock?.call('画像編集');}
  void selectLayer(DockServices s,List<Json> layers,String id,{bool toggle=false,bool range=false}){
    final order=layers.reversed.map((l)=>l['id'] as String).toList(),old=((s.snapshot['selection'] as List?)??[]).cast<String>().where(order.contains).toList();
    if(range&&old.isNotEmpty){final a=order.indexOf(old.first),b=order.indexOf(id);s.command({'op':'select','ids':order.sublist(a<b?a:b,(a>b?a:b)+1)});}
    else if(toggle){if(old.contains(id)){old.remove(id);}else{old.add(id);}s.command({'op':'select','ids':old});}
    else{s.select(id,false);}
  }
  @override Widget build(BuildContext context){
    final s=DockServices.of(context),b=s.raster,root=s.folderFocus('image'),folder=s.transfers.node(root);if(b==null)return const SizedBox.shrink();
    final layers=_layers(s),rev=s.snapshot['revision'] as int;final selected=((s.snapshot['selection'] as List?)??[]).cast<String>();
    final enabled=root!=null&&s.writable&&!s.playing&&s.transfers.editable(root)&&!b.controls.editing&&!b.controls.hasDraft&&!b.controls.hasCompositeDraft;
    Json? active;for(final l in layers){if(l['id']==b.activeId)active=l;}final current=active;
    final editableCurrent=current!=null&&enabled&&s.transfers.editable(current['id'] as String);
    return Column(children:[Row(children:[Expanded(child:InkWell(onTap:enabled?()=>s.select(root,false):null,child:Text('${folder?['name']??avsMessage822(context,'gui.52a1258148097a85')}',overflow:TextOverflow.ellipsis))),IconButton(tooltip:avsMessage822(context,'gui.a29534eecee11d5e'),onPressed:enabled?b.addLayer:null,icon:const Icon(Icons.add_photo_alternate_outlined))]),
      if(root!=null&&selected.contains(root))Row(children:[Expanded(child:DropdownButton<String>(isExpanded:true,value:folder?['legacy'] is Map&&(folder!['legacy'] as Map)['photo_isolated_group_v1']==true?'normal':'pass',items: [DropdownMenuItem(value:'pass',child:Text(avsMessage822(context,'gui.57ba2b12d3403d77'))),DropdownMenuItem(value:'normal',child:Text(avsMessage822(context,'gui.03e479ae3df77231')))],onChanged:enabled?(v){if(v!=null)s.command({'op':'set_photo_group_isolation','folder':root,'enabled':v=='normal','expected_revision':rev});}:null)), Tooltip(message:avsMessage822(context,'gui.92101b33d032a25e'),child:Icon(Icons.layers_outlined,size:18))])
      else if(current!=null)Wrap(spacing:1,runSpacing:0,children:[TextButton(onPressed:editableCurrent&&current['kind']!=photoAdjustmentKind?()=>imageLayerBlend(context,s,current):null,child:Text(layerBlendLabels[layerBlendKey((current['transform'] as Map)['blend'])]??avsMessage822(context,'gui.c794e87477e3cb85'),overflow:TextOverflow.ellipsis)),TextButton(onPressed:editableCurrent?()=>opacity(context,s,current):null,child:Text(avsFormat822(context,'format.bc82e2b0f3f6ed18',{'v1': ((((current['transform'] as Map)['opacity'] as num) * 100).round()).toString()})))]),
      if(root!=null)DragTarget<Object>(onWillAcceptWithDetails:(d)=>enabled&&s.transfers.hierarchyDropCommand(d.data,root,s.snapshot['tick'] as int)!=null,onAcceptWithDetails:(d){final request=s.transfers.hierarchyDropCommand(d.data,root,s.snapshot['tick'] as int);if(request!=null)s.command(request);},builder:(ctx,candidates,rejected)=>Container(
        height:24,width:double.infinity,padding:const EdgeInsets.symmetric(horizontal:8,vertical:3),
        color:candidates.isEmpty?Theme.of(ctx).colorScheme.surfaceContainerLow:Theme.of(ctx).colorScheme.primaryContainer,
        child:Text(candidates.isEmpty?avsMessage822(context,'gui.cdf4a277acfd991a'):avsMessage822(context,'gui.f80c0e10a1ecfc47'),maxLines:1,overflow:TextOverflow.ellipsis,
          style:TextStyle(fontSize:11,color:Theme.of(ctx).colorScheme.onSurfaceVariant)))),
      Expanded(child:ListView(padding:const EdgeInsets.symmetric(horizontal:5),children:[
        for(final l in layers.reversed)Builder(builder:(ctx){
          final id=l['id'] as String,editable=enabled&&s.transfers.editable(id);
          final cs=Theme.of(ctx).colorScheme,chosen=selected.contains(id),focused=b.activeId==id;
          final marked=l['visible']!=false,actual=l['effective_visible']==true;
          final name=l['name'] as String;
          void select(){final k=HardwareKeyboard.instance;if(b.controls.maskTarget!=null)b.controls.targetPixels();selectLayer(s,layers,id,toggle:k.isControlPressed||k.isMetaPressed,range:k.isShiftPressed);}
          return Column(children:[dropBand(ctx,l,above:true),
            Material(color:focused?cs.primaryContainer:chosen?cs.secondaryContainer:cs.surfaceContainerLow,borderRadius:BorderRadius.circular(7),clipBehavior:Clip.antiAlias,child:InkWell(
              onTap:b.controls.editing||b.controls.hasDraft||b.controls.hasCompositeDraft?null:select,
              onSecondaryTapDown:(d)=>layerMenu(ctx,l,d.globalPosition),
              onLongPress:()=>layerMenu(ctx,l,(ctx.findRenderObject()! as RenderBox).localToGlobal(const Offset(50,28))),
              child:LayoutBuilder(builder:(ctx,box){

                final textColor=focused?cs.onPrimaryContainer:chosen?cs.onSecondaryContainer:cs.onSurface;
                Widget button(String tip,IconData icon,VoidCallback? action)=>IconButton(
                  tooltip:tip,onPressed:action,icon:Icon(icon,size:16),color:textColor,
                  padding:EdgeInsets.zero,constraints:const BoxConstraints.tightFor(width:28,height:28));
                final detail='$name · ${((l['transform'] as Map)['opacity'] as num)*100}% · ${layerBlendLabels[layerBlendKey((l['transform'] as Map)['blend'])]??'通常'}';
                return Row(children:[
                  button(marked?'非表示にする':'表示する',actual?Icons.visibility_outlined:Icons.visibility_off_outlined,
                    editable?()=>s.command({'op':'set_node_visibility','id':id,'visible':!marked,'expected_revision':rev}):null),
                  if(editable&&['image',photoAdjustmentKind].contains(l['kind']))
                    Draggable<_PhotoLayerDrag>(data:_PhotoLayerDrag(id,root,rev),maxSimultaneousDrags:1,
                      feedback:Material(elevation:4,child:Padding(padding:const EdgeInsets.all(8),child:Text(name))),
                      child: Tooltip(message:avsMessage822(context,'gui.9d5580599c2c1932'),child:Icon(Icons.drag_indicator,size:16))),
                  if(box.maxWidth>=155&&l['kind']=='image'&&!(l['path'] as String).startsWith('avs-live://'))
                    GestureDetector(onDoubleTap:!editable?null:l['photo_smart']!=null&&l['parent']==root&&b.smartAction!=null?
                      ()=>b.smartAction!(id,'edit',rev):gradientLayer(l)?()=>editGradient(s,l):null,
                      child:SizedBox(width:24,height:21,child:Image.file(File(l['path'] as String),cacheWidth:40,
                        fit:BoxFit.contain,errorBuilder:(_,__,___)=>const Icon(Icons.image_outlined,size:14)))),
                  if(photoFirstMask(_layerRecipe(l)) case final PhotoEffectRecipe mask when box.maxWidth>=182)
                    Tooltip(message:avsMessage822(context,'gui.4a8226743a1f5209'),child:GestureDetector(onSecondaryTapUp:editable?(d)=>maskMenu(ctx,l,d.globalPosition):null,
                      onTap:editable?(){s.select(id,false);b.controls.targetMask(id);s.openDock?.call('画像キャンバス');}:null,
                      child:SizedBox(width:22,height:19,child:CustomPaint(painter:_PhotoMaskThumb(mask))))),
                  Expanded(child:Tooltip(message:detail,child:GestureDetector(onDoubleTap:!editable?null:l['kind']==photoAdjustmentKind?
                    ()=>editPhotoDocumentAdjustment(ctx,layer:l):null,
                    child:Text(name,maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(fontSize:12,
                       fontWeight:focused?FontWeight.w700:FontWeight.w500,color:textColor))))),
                  if(box.maxWidth>155&&l['locked']==true)const Icon(Icons.lock_outline,size:13),
                  if(box.maxWidth>188&&enabled)button('複数選択',chosen?Icons.check_box:Icons.check_box_outline_blank,()=>selectLayer(s,layers,id,toggle:true)),
                  button('レイヤー操作',Icons.more_vert,()=>layerMenu(ctx,l,(ctx.findRenderObject()! as RenderBox).localToGlobal(Offset(box.maxWidth*.68,26)))),
                ]);
              }))),
            dropBand(ctx,l,above:false)]);
        }),
        if(layers.isEmpty) Padding(padding:EdgeInsets.all(12),child:Text(avsMessage822(context,'gui.b201b47cdcdbac0f'))),
      ])),
      Material(color:Theme.of(context).colorScheme.surfaceContainerHigh,child:LayoutBuilder(builder:(ctx,box){
        final remove=editableCurrent?()=>s.command({'op':'delete','ids':[current['id']],'expected_revision':rev}):null;
        final add=enabled?b.addLayer:null;
        return SizedBox(height:42,child:Row(mainAxisAlignment:MainAxisAlignment.end,children:box.maxWidth<173?[
          IconButton(tooltip:avsMessage822(context,'gui.4e1d0c5ac63c0de3'),onPressed:add,icon:const Icon(Icons.add_box_outlined)),
          IconButton(tooltip:avsMessage822(context,'gui.940b0b4d30d100c0'),onPressed:remove,icon:const Icon(Icons.delete_outline))
        ]:[
          TextButton.icon(onPressed:add,icon:const Icon(Icons.add_box_outlined,size:19),label: Text(avsMessage822(context,'gui.d06eb2fb46d3919c'))),
          TextButton.icon(onPressed:remove,icon:const Icon(Icons.delete_outline,size:19),label: Text(avsMessage822(context,'gui.8deafb711f09a3a2'))),
        ]));
      }))]);

  }
}

class RasterControlDock extends StatelessWidget {
  const RasterControlDock(this.kind,{super.key});final String kind;
  @override Widget build(BuildContext context){final s=DockServices.of(context),b=s.raster;if(b==null)return const SizedBox.shrink();final c=b.controls;
    return ListenableBuilder(listenable:c,builder:(context,_)=>ListView(padding:EdgeInsets.all(kind=='tools'?2:6),children:switch(kind){
      'tools'=>[Wrap(spacing:2,alignment:WrapAlignment.center,children:[for(final t in [('pen','ブラシ',Icons.brush_outlined),('erase','消しゴム',Icons.auto_fix_high_outlined),('pick','スポイト',Icons.colorize)])IconButton(tooltip:t.$2,isSelected:c.currentTool==t.$1,onPressed:()=>c.tool(t.$1),icon:Icon(t.$3)),IconButton(tooltip:avsMessage822(context,'gui.f0448f6ae0a6d197'),onPressed:()async{final v=await showColorCircle(context,c.color);if(context.mounted&&v!=null)c.change(()=>c.color=v);},icon:Icon(Icons.square,color:c.color)),IconButton(tooltip:avsMessage822(context,'gui.2a3bd9144d6dce34'),onPressed:s.openDock==null?null:()=>s.openDock!('画像編集'),icon:const Icon(Icons.tune))])],
      'subtools'=>[if(c.picking)for(final v in CanvasPickSource.values)ListTile(dense:true,selected:c.pickSource==v,title:Text(v==CanvasPickSource.artwork?avsMessage822(context,'gui.52164cb38e10b116'):avsMessage822(context,'gui.eb281fd8306e1d01')),onTap:()=>c.change(()=>c.pickSource=v))else if(c.erase)ListTile(dense:true,selected:true,leading:const Icon(Icons.auto_fix_high_outlined),title: Text(avsMessage822(context,'gui.6cbf771aa05aea0f')))else for(final preset in const [('ペン（細線）',3.0,1.0),('鉛筆（半透明）',6.0,.65),('丸ブラシ',18.0,1.0),('薄塗りブラシ',32.0,.3),('太塗りブラシ',48.0,.85)])ListTile(dense:true,selected:c.width==preset.$2&&c.opacity==preset.$3,leading:const Icon(Icons.brush_outlined),title:Text(preset.$1),onTap:()=>c.change((){c.width=preset.$2;c.opacity=preset.$3;}))],
      'properties'=>[Text(avsFormat822(context,'format.1ce90556ebed6776',{'v1': (c.erase?avsMessage822(context,'gui.1dadd5fcb627dab9'):avsMessage822(context,'gui.fbb83a209932e6ac')).toString(), 'v2': (c.width.round()).toString()})),Slider(min:1,max:96,value:c.width,onChanged:(v)=>c.change(()=>c.width=v)),Text('${c.erase?avsMessage822(context,'gui.422f70abe0f95115'):avsMessage822(context,'gui.0a6943450455cb86')} ${(c.opacity*100).round()}%'),Slider(min:.05,max:1,value:c.opacity,onChanged:(v)=>c.change(()=>c.opacity=v)),CheckboxListTile(dense:true,value:c.pressure,title: Text(avsMessage822(context,'gui.1ec33c39e0186725')),onChanged:(v)=>c.change(()=>c.pressure=v!))],
      'color'=>[ColorCircleControl(color:c.color,onChanged:(v)=>c.change(()=>c.color=v)),ListTile(dense:true,leading:CircleAvatar(backgroundColor:c.color),title:Text('#${(c.color.toARGB32()&0xffffff).toRadixString(16).padLeft(6,'0').toUpperCase()}'))],
      'commands'=>[Wrap(children:[IconButton(tooltip:'Undo',onPressed:c.can('undo')?()=>c.run('undo'):!c.editing&&!c.hasDraft&&s.writable&&!s.playing&&s.snapshot['can_undo']==true?()=>s.command({'op':'undo'}):null,icon:const Icon(Icons.undo)),IconButton(tooltip:'Redo',onPressed:c.can('redo')?()=>c.run('redo'):!c.editing&&!c.hasDraft&&s.writable&&!s.playing&&s.snapshot['can_redo']==true?()=>s.command({'op':'redo'}):null,icon:const Icon(Icons.redo)),if(c.can('save'))FilledButton.tonalIcon(onPressed:()=>c.run('save'),icon:const Icon(Icons.save_outlined),label: Text(avsMessage822(context,'gui.385917aff93106f1'))),if(c.can('discard'))IconButton(tooltip:avsMessage822(context,'gui.36bead6089e33b24'),onPressed:()async{final ticket=c.actionOwner;final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.4c89198e4b06a089')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.bd94165e161d5428')))]));if(context.mounted&&ok==true&&identical(ticket,c.actionOwner))c.run('discard');},icon:const Icon(Icons.delete_sweep_outlined))]),Text(c.editing?avsMessage822(context,'gui.49bd2af7932dad7e'):c.hasDraft?avsMessage822(context,'gui.0301c9b5addfc5cc'):avsMessage822(context,'gui.734d273bcd48ac2a'))],
      'navigator'=>[if(s.folderFocus('image')!=null)AspectRatio(aspectRatio:16/9,child:LayoutBuilder(builder:(ctx,box)=>GestureDetector(behavior:HitTestBehavior.opaque,onTapDown:(d)=>c.view(c.zoom,at:Offset((d.localPosition.dx/box.maxWidth).clamp(0.0,1.0).toDouble(),(d.localPosition.dy/box.maxHeight).clamp(0.0,1.0).toDouble())),child:Stack(fit:StackFit.expand,children:[IgnorePointer(child:ImageCanvasEditor(key:ValueKey('overview-${c.projectEpoch}-${s.folderFocus('image')}'),layerId:null,basePath:null,layers:_artwork(_layers(s),folder:s.folderFocus('image')),enabled:false,overview:true,onSave:(_)async{})),IgnorePointer(child:CustomPaint(painter:_NavigatorFrame(c.center,c.zoom)))])))), Text(avsMessage822(context,'gui.54f9e6713a9027f4')),Row(children:[IconButton(tooltip:avsMessage822(context,'gui.b99d3c9db0d517ef'),onPressed:c.zoom>photoZoomMin937?()=>c.view(c.zoom/1.25):null,icon:const Icon(Icons.remove)),IconButton(tooltip:avsMessage822(context,'gui.ef2033f3cd59b633'),onPressed:c.zoom<8?()=>c.view(c.zoom*1.25):null,icon:const Icon(Icons.add)),IconButton(tooltip:avsMessage822(context,'gui.14b69b65c2d63b4b'),onPressed:()=>c.view(1),icon:const Icon(Icons.fit_screen)),Text('${(c.zoom*100).round()}%')])],
      _=>const <Widget>[],
    }));
  }
}
class _NavigatorFrame extends CustomPainter{
  _NavigatorFrame(this.center,this.zoom);final Offset center;final double zoom;
  @override void paint(Canvas canvas,Size size){canvas.drawRect(Rect.fromCenter(center:Offset(center.dx*size.width,center.dy*size.height),width:size.width/math.max(1,zoom),height:size.height/math.max(1,zoom)),Paint()..color=Colors.amber..style=PaintingStyle.stroke..strokeWidth=1.5);}
  @override bool shouldRepaint(covariant _NavigatorFrame old)=>old.center!=center||old.zoom!=zoom;
}

/// A single global PhotoCraft-inspired editing dock, sharing AVS's real layers,
/// brush controls and history. No independent editor document or duplicate clock.
Widget buildPhotoCraftDock(String _) => const PhotoCraftDock();
class PhotoCraftDock extends StatefulWidget{
  const PhotoCraftDock({super.key});
  @override State<PhotoCraftDock> createState()=>_PhotoCraftDockState941();
}
class _PhotoCraftDockState941 extends State<PhotoCraftDock>{
  double split=.54;
  @override Widget build(BuildContext context){final b=DockServices.of(context).raster;if(b==null)return const SizedBox.shrink();final c=b.controls;
    return ListenableBuilder(listenable:c,builder:(context,_)=>LayoutBuilder(builder:(context,box){
      final compact=box.maxHeight<400;
      final panel=DefaultTabController(key:ValueKey('photo-panel-${c.photoPanelRequest}-$compact'),length:compact?5:4,initialIndex:!compact&&c.photoPanel==4?0:c.photoPanel.clamp(0,compact?4:3).toInt(),child:Column(children:[
        TabBar(isScrollable:true,tabAlignment:TabAlignment.start,labelPadding:const EdgeInsets.symmetric(horizontal:8),labelStyle:const TextStyle(fontSize:12),tabs:[const Tab(text:'プロパティ'),const Tab(text:'色調補正'),const Tab(text:'カーブ・レベル'),const Tab(text:'選択・マスク'),if(compact)const Tab(text:'レイヤー')]),
        Expanded(child:TabBarView(children:[const _PhotoCraftProperties(),const _PhotoCraftAdjustments(),const _PhotoCraftTone(),const _PhotoCraftEffect(),if(compact)const RasterLayersDock()])),
      ]));
      if(compact)return panel;
      final h=box.maxHeight-14;
      return Column(children:[SizedBox(height:h*split,child:panel),
        Semantics(label:avsMessage822(context,'gui.85ed86d5c856b1b1'),child:MouseRegion(cursor:SystemMouseCursors.resizeUpDown,
          child:GestureDetector(behavior:HitTestBehavior.opaque,onDoubleTap:()=>setState(()=>split=.54),
            onVerticalDragUpdate:(d)=>setState(()=>split=(split+d.delta.dy/h).clamp(.30,.70).toDouble()),
            child:const SizedBox(height:14,width:double.infinity,child:Icon(Icons.drag_handle,size:15))))),
        const Expanded(child:RasterLayersDock())]);
    }));
  }
}
class _PhotoCraftProperties extends StatelessWidget{
  const _PhotoCraftProperties();
  @override Widget build(BuildContext context){final s=DockServices.of(context),b=s.raster;if(b==null)return const SizedBox.shrink();final c=b.controls;
    final folder=s.transfers.node(s.folderFocus('image'));final legacy=folder?['legacy'];final doc=legacy is Map?legacy['photo_document_v1']:null;
    for(final l in _layers(s)){if(l['id']==b.activeId&&l['kind']==photoAdjustmentKind){final recipe=PhotoDocumentAdjustment.parse(l['path'] as String);if(recipe==null)break;return ListView(padding:const EdgeInsets.all(8),children:[Text(l['name'] as String,style:Theme.of(context).textTheme.titleSmall), Text(avsMessage822(context,'gui.ecefe182a8fbd581')),Text(recipe.summary),IconButton(tooltip:photoClipBase(l)!=null?avsMessage822(context,'gui.5608a84206f9aace'):avsMessage822(context,'gui.9ed2135e9698becc'),isSelected:photoClipBase(l)!=null,icon:const Icon(Icons.subdirectory_arrow_left),onPressed:!c.editing&&!c.hasDraft&&!c.hasCompositeDraft&&photoCanClip(s,l)?()=>togglePhotoClip(s,l):null),FilledButton.tonal(onPressed:s.writable&&!s.playing&&s.transfers.editable(l['id'] as String)&&!c.editing&&!c.hasDraft&&!c.hasCompositeDraft?()=>editPhotoDocumentAdjustment(context,layer:l):null,child: Text(avsMessage822(context,'gui.ce76ee95057d3a37'))),FilledButton.tonal(onPressed:s.writable&&!s.playing&&s.transfers.editable(l['id'] as String)&&!c.editing&&!c.hasDraft&&!c.hasCompositeDraft?()=>editPhotoAdjustmentMask(context,l):null,child:Text(recipe.mask==null?avsMessage822(context,'gui.cca5f9b9d27fe1d5'):avsMessage822(context,'gui.8ce1af1ffcf9fc86')))]);}}
    return ListenableBuilder(listenable:c,builder:(context,_)=>ListView(padding:const EdgeInsets.all(8),children:[
      Text(folder?['name'] as String? ?? avsMessage822(context,'gui.18f7b1e8a10658bc'),style:Theme.of(context).textTheme.titleSmall),if(doc is Map)Text(avsFormat822(context,'format.a997b4b2abc42166',{'v1': (doc['width']).toString(), 'v2': (doc['height']).toString()})),const Text('RGB / 8 bit'),const Divider(),
      Wrap(spacing:2,children:[
        IconButton(tooltip:'Undo',onPressed:c.can('undo')?()=>c.run('undo'):!c.editing&&!c.hasDraft&&s.writable&&!s.playing&&s.snapshot['can_undo']==true?()=>s.command({'op':'undo'}):null,icon:const Icon(Icons.undo)),
        IconButton(tooltip:'Redo',onPressed:c.can('redo')?()=>c.run('redo'):!c.editing&&!c.hasDraft&&s.writable&&!s.playing&&s.snapshot['can_redo']==true?()=>s.command({'op':'redo'}):null,icon:const Icon(Icons.redo)),
        IconButton(tooltip:avsMessage822(context,'gui.328e3eae45bce77f'),onPressed:s.openDock==null?null:()=>s.openDock!('画像キャンバス'),icon:const Icon(Icons.image_outlined)),
        IconButton(tooltip:avsMessage822(context,'gui.2dfec5ed61a3577c'),onPressed:s.openDock==null?null:()=>s.openDock!('プレイビュー'),icon:const Icon(Icons.ondemand_video_outlined)),
        if(c.can('save'))IconButton(tooltip:avsMessage822(context,'gui.4f87efcf0c982120'),onPressed:()=>c.run('save'),icon:const Icon(Icons.save_outlined)),
      ]),
      Text(c.erase?avsMessage822(context,'gui.6cbf771aa05aea0f'):c.picking?avsMessage822(context,'gui.6815a2d0401ffac5'):avsMessage822(context,'gui.fbb83a209932e6ac'),style:Theme.of(context).textTheme.titleSmall),
      if(c.brushTool) ...[
        Align(alignment:Alignment.centerLeft,child:PhotoBrushPicker927(key:const ValueKey('photo-properties-brush933'),controls:c,enabled:s.writable&&!s.playing&&!c.editing,showName933:true)),
        Wrap(spacing:2,children:[
          FilterChip(label: Text(avsMessage822(context,'gui.7a278d27c433432f')),selected:c.brush927.pressureOpacity,onSelected:s.writable&&!c.editing?(v)=>c.change(()=>c.brush927=c.brush927.withSettings(pressureOpacity:v)):null),
          FilterChip(label: Text(avsMessage822(context,'gui.e2e5111007d7fb0a')),selected:c.brush927.pressureFlow,onSelected:s.writable&&!c.editing?(v)=>c.change(()=>c.brush927=c.brush927.withSettings(pressureFlow:v)):null),
        ]),
        Text(avsFormat822(context,'format.5e5b1861b2797982',{'v1': ((c.brush927.flow * 100).round()).toString()})),Slider(min:.01,max:1,value:c.brush927.flow.clamp(.01,1).toDouble(),onChanged:s.writable&&!c.editing?(v)=>c.change(()=>c.brush927=c.brush927.withSettings(flow:v)):null),
      ],
      if(c.picking)for(final v in CanvasPickSource.values)ListTile(dense:true,selected:c.pickSource==v,onTap:()=>c.change(()=>c.pickSource=v),title:Text(v==CanvasPickSource.artwork?avsMessage822(context,'gui.52164cb38e10b116'):avsMessage822(context,'gui.eb281fd8306e1d01'))),
      Text(avsFormat822(context,'format.8e7bfb761a14602b',{'v1': (c.width.round()).toString()})),Slider(min:0,max:1,value:photoBrushTrackPosition933(c.width),onChanged:(v)=>c.change(()=>c.width=photoBrushSizeAtTrack933(v))),
      Text(avsFormat822(context,'format.bc82e2b0f3f6ed18',{'v1': ((c.opacity * 100).round()).toString()})),Slider(min:.05,max:1,value:c.opacity,onChanged:(v)=>c.change(()=>c.opacity=v)),
      CheckboxListTile(dense:true,value:c.pressure,title: Text(avsMessage822(context,'gui.c9fdbe253fee958b')),onChanged:(v)=>c.change(()=>c.pressure=v!)),
      ListTile(dense:true,leading:CircleAvatar(backgroundColor:c.color),title: Text(avsMessage822(context,'gui.f0448f6ae0a6d197')),onTap:()async{final v=await showColorCircle(context,c.color);if(context.mounted&&v!=null)c.change(()=>c.color=v);}),
      const Divider(),Text(avsFormat822(context,'format.030c3b255cc0a998',{'v1': ((c.zoom * 100).round()).toString()})),Slider(min:photoZoomMin937,max:photoZoomMax937,value:c.zoom,onChanged:(v)=>c.view(v)),
      if(c.hasCompositeDraft) Text(avsMessage822(context,'gui.2675f9dbb18b9e74')),
      if(c.hasDraft) Text(avsMessage822(context,'gui.97a6530147826fc9')),
    ]));
  }
}
class _PhotoCraftAdjustments extends StatefulWidget{
  const _PhotoCraftAdjustments();
  @override State<_PhotoCraftAdjustments> createState()=>_PhotoCraftAdjustmentsState();
}
class _PhotoCraftAdjustmentsState extends State<_PhotoCraftAdjustments>{
  double brightness=0,contrast=1,saturation=1;bool invert=false,saving=false;String? error;
  void reset(){brightness=0;contrast=1;saturation=1;invert=false;error=null;}
  @override Widget build(BuildContext context){final s=DockServices.of(context),b=s.raster,folder=s.folderFocus('image');if(b==null)return const SizedBox.shrink();
    final layers=_layers(s);Json? layer;for(final l in layers){if(l['id']==b.activeId&&l['kind']=='image')layer=l;}
    final id=layer?['id'] as String?,path=layer?['path'] as String?;
    final enabled=layer?['graphic930']==null&&layer?['photo_smart']==null&&layer?['photo_effect']==null&&id!=null&&path!=null&&!path.startsWith('avs-live://')&&folder!=null&&s.writable&&!s.playing&&s.transfers.editable(id)&&!saving&&!b.controls.editing&&!b.controls.hasDraft;
    final matrix=photoCraftColorMatrix(brightness,contrast,saturation,invert);
    Future<void> apply()async{if(!enabled)return;final rev=s.snapshot['revision'] as int,epoch=b.controls.projectEpoch;
      setState(()=>saving=true);try{final png=await photoCraftAdjustPng(path,matrix);if(b.controls.projectEpoch!=epoch)throw StateError('プロジェクトが変更されました');await b.saveLayer(png,id,folder,rev,path);if(mounted)setState(reset);}catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>saving=false);}}
    return ListView(padding:const EdgeInsets.all(8),children:[
      Text(layer==null?avsMessage822(context,'gui.41e7bdb5a817b6af'):layer['name'] as String,overflow:TextOverflow.ellipsis),
      if(path!=null&&!path.startsWith('avs-live://'))AspectRatio(aspectRatio:16/9,child:ColorFiltered(colorFilter:ColorFilter.matrix(matrix),child:Image.file(File(path),cacheWidth:320,fit:BoxFit.contain,errorBuilder:(_,__,___)=> Center(child:Text(avsMessage822(context,'gui.65537e5b7524916b')))))),
      Text(avsFormat822(context,'format.2cc4891098172133',{'v1': ((brightness * 100).round()).toString()})),Slider(min:-1,max:1,value:brightness,onChanged:enabled?(v)=>setState(()=>brightness=v):null),
      Text(avsFormat822(context,'format.20e957c3bf23d324',{'v1': ((contrast * 100).round()).toString()})),Slider(min:0,max:2,value:contrast,onChanged:enabled?(v)=>setState(()=>contrast=v):null),
      Text(avsFormat822(context,'format.88588b92f52cee2e',{'v1': ((saturation * 100).round()).toString()})),Slider(min:0,max:2,value:saturation,onChanged:enabled?(v)=>setState(()=>saturation=v):null),
      SwitchListTile(dense:true,value:invert,onChanged:enabled?(v)=>setState(()=>invert=v):null,title: Text(avsMessage822(context,'gui.a3e98607ac3b3c71'))),
      Wrap(spacing:6,children:[FilledButton.tonal(onPressed:enabled?apply:null,child: Text(avsMessage822(context,'gui.7ac281973053686b'))),TextButton(onPressed:saving?null:()=>setState(reset),child: Text(avsMessage822(context,'gui.1a7caec234151169')))]),
      if(saving)const LinearProgressIndicator(),if(error!=null)Text(avsDiagnostic822(context,error!),style:TextStyle(color:Theme.of(context).colorScheme.error)),
       Text(avsMessage822(context,'gui.df0f38c116b3e99e'),style:TextStyle(fontSize:11)),
    ]);
  }
}

class _PhotoCraftTone extends StatelessWidget{
  const _PhotoCraftTone();
  @override Widget build(BuildContext context){final s=DockServices.of(context),b=s.raster,folder=s.folderFocus('image');if(b==null||folder==null)return  Center(child:Text(avsMessage822(context,'gui.6911ea311c470e67')));
    Json? layer;for(final l in _layers(s)){if(l['id']==b.activeId&&l['kind']=='image')layer=l;}
    final id=layer?['id'] as String?,path=layer?['path'] as String?;if(id==null||path==null||path.startsWith('avs-live://'))return  Center(child:Text(avsMessage822(context,'gui.ca19889cbb473fc4')));
    final rev=s.snapshot['revision'] as int,epoch=b.controls.projectEpoch;
    return ListenableBuilder(listenable:b.controls,builder:(context,_)=>PhotoCraftToneEditor(key:ValueKey('$epoch/$folder/$id/$path/$rev'),path:path,enabled:layer?['photo_smart']==null&&layer?['photo_effect']==null&&s.writable&&!s.playing&&s.transfers.editable(id)&&!b.controls.editing&&!b.controls.hasDraft&&!b.controls.hasCompositeDraft,onApply:(png)async{if(b.controls.projectEpoch!=epoch)throw StateError('プロジェクトが変更されました');await b.saveLayer(png,id,folder,rev,path);}));
  }
}

class _PhotoCraftEffect extends StatelessWidget {
  const _PhotoCraftEffect();
  @override Widget build(BuildContext context){
    final s=DockServices.of(context),b=s.raster,folder=s.folderFocus('image');
    if(b==null||folder==null||b.saveEffect==null)return  Center(child:Text(avsMessage822(context,'gui.6911ea311c470e67')));
    Json? layer;for(final l in _layers(s)){if(l['id']==b.activeId&&l['kind']=='image')layer=l;}
    final id=layer?['id'] as String?,path=layer?['path'] as String?;
    if(id==null||path==null||path.startsWith('avs-live://'))return  Center(child:Text(avsMessage822(context,'gui.7a539295cea87ded')));
    if(layer?['photo_smart']!=null)return  Center(child:Text(avsMessage822(context,'gui.7a4fe3a3a82bd9a9')));
    final saved=layer?['photo_effect'];final record=saved is Map?Map<String,dynamic>.from(saved):null;
    final rev=s.snapshot['revision'] as int,epoch=b.controls.projectEpoch;
    final initialMode=b.controls.takePhotoFilterRequest();
    return ListenableBuilder(listenable:b.controls,builder:(context,_)=>PhotoCraftEffectEditor(
      key:ValueKey('$epoch/$folder/$id/$path/$rev'),path:record?['original'] as String? ?? path,record:record,initialMode:initialMode,canvasSelection:b.controls.selectionFor(id),
      enabled:s.writable&&!s.playing&&s.transfers.editable(id)&&!b.controls.editing&&!b.controls.hasDraft&&!b.controls.hasCompositeDraft,
      onCanvasPreview:(owner,png){
        if(png==null){b.controls.clearStylePreview421(owner);return;}
        if(!context.mounted||b.controls.projectEpoch!=epoch)return;
        final now=DockServices.of(context);
        if(!now.writable||now.playing||now.snapshot['revision']!=rev||now.folderFocus('image')!=folder||now.raster?.controls!=b.controls||now.raster?.activeId!=id||!now.transfers.editable(id))return;
        final current=_layers(now).where((l)=>l['id']==id).firstOrNull;
        if(current==null||current['path']!=path||current['parent']!=folder||current['effective_visible']!=true)return;
        b.controls.setStylePreview421(PhotoStylePreview421(owner,id,path,rev,epoch,png));
      },
      onSave:(png,recipe)async{if(b.controls.projectEpoch!=epoch)throw StateError('プロジェクトが変更されました');await b.saveEffect!(png,id,folder,rev,path,recipe);},
      onState:(action){if(b.controls.projectEpoch!=epoch)throw StateError('プロジェクトが変更されました');s.execute({'op':'photo_effect_state','id':id,'action':action,'expected_revision':rev});}));
  }
}
