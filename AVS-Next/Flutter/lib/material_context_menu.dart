import 'avs_language822.dart';
import 'package:flutter/material.dart';
import 'core.dart';
import 'dock_services.dart';
import 'jizura_export939.dart';

/// Shared placement menu: use the hit item, not a stale global selection.
Future<String?> contextChoice(BuildContext context,Offset global,List<PopupMenuEntry<String>> items){
  final overlay=Overlay.of(context).context.findRenderObject() as RenderBox;
  final p=overlay.globalToLocal(global);
  return showMenu<String>(context:context,position:RelativeRect.fromSize(Rect.fromLTWH(p.dx,p.dy,1,1),overlay.size),items:items);
}
PopupMenuItem<String> contextItem(String value,String label,IconData icon,{bool enabled=true})=>PopupMenuItem(value:value,enabled:enabled,child:Row(children:[Icon(icon,size:18),const SizedBox(width:10),Flexible(child:Text(label))]));
List<String> contextTargets(List<String> selection,String hit)=>selection.contains(hit)?List<String>.of(selection):[hit];

Future<void> placementContextMenu(BuildContext context,String id,Offset global,{List<PopupMenuEntry<String>> extra=const [],ValueChanged<String>? onExtra}) async {
  final s=DockServices.of(context),rev=s.snapshot['revision'],n=s.transfers.node(id),epoch=s.raster?.controls.projectEpoch;
  if(n==null)return;
  final ids=contextTargets(((s.snapshot['selection'] as List?)??[]).cast<String>(),id);
  final editable=s.writable&&ids.every(s.transfers.editable);
  bool descendantOf(Json node,String root){var parent=node['parent'];final visited=<Object?>{};while(parent is String&&visited.add(parent)){if(parent==root)return true;parent=s.transfers.node(parent)?['parent'];}return false;}
  final deletable=editable&&s.items('nodes').where((node)=>ids.any((id)=>descendantOf(node,id))).every((node)=>s.transfers.editable(node['id'] as String));
  final mp4=ids.length>1?jizuraExportPlan939(s.project,ids):null;
  final clips=ids.every((v)=>s.transfers.node(v)?['asset']!=null);
  if(!((s.snapshot['selection'] as List?)??[]).contains(id))s.select(id,false);
  final action=await contextChoice(context,global,[
    contextItem('rename','名前変更 (F2)',Icons.edit_outlined,enabled:editable&&ids.length==1),
    contextItem('copy','コピー (Ctrl+C)',Icons.copy,enabled:s.writable),
    contextItem('duplicate','複製 (Shift+D)',Icons.copy_all_outlined,enabled:editable&&clips),
    contextItem('visible',n['visible']==false?'表示':'非表示',Icons.visibility_outlined,enabled:editable&&ids.length==1),
    if(mp4!=null) contextItem('jizuraMp4','選択したJIZURA素材をMP4に書き出す',Icons.movie_creation_outlined,enabled:!s.playing&&s.jobs.get('export.video')?.active!=true),
    if(ids.length==1&&extra.isNotEmpty)...[const PopupMenuDivider(),...extra],
    const PopupMenuDivider(),contextItem('delete','配置削除 (Delete)',Icons.delete_outline,enabled:deletable),
  ]);
  if(!context.mounted||action==null)return;
  DockServices now()=>DockServices.of(context);
  bool valid()=>context.mounted&&now().writable&&identical(now().focus,s.focus)&&now().raster?.controls.projectEpoch==epoch&&now().snapshot['revision']==rev&&ids.every((v)=>now().transfers.node(v)!=null);
  if(!valid())return;
  switch(action){
    case 'jizuraMp4':if(mp4!=null)await saveJizuraMp4939(context,mp4);break;
    case 'rename':
      var name=n['name'] as String;
      final value=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.4db8a26a52db99d6')),content:TextFormField(initialValue:name,autofocus:true,onChanged:(v)=>name=v,onFieldSubmitted:(v)=>Navigator.pop(ctx,v)),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,name),child: Text(avsMessage822(context,'gui.27c55bf4ef6632d4')))]));
      if(value!=null&&value.trim().isNotEmpty&&valid()&&editable)now().command({'op':'rename','id':id,'name':value.trim(),'expected_revision':rev});break;
    case 'copy':now().command({'op':'select','ids':ids});now().command({'op':'copy_selection'});break;
    case 'duplicate':if(editable&&clips)now().command({'op':'duplicate_clips','ids':ids,'tick':ids.map((v)=>now().transfers.node(v)!['start'] as int).reduce((a,b)=>a<b?a:b),'expected_revision':rev});break;
    case 'visible':if(editable&&ids.length==1)now().command({'op':'set_node_visibility','id':id,'visible':n['visible']==false,'expected_revision':rev});break;
    case 'delete':if(deletable)now().command({'op':'delete','ids':ids,'expected_revision':rev});break;
    default:onExtra?.call(action);
  }
}
/// Used only for actual project placements; never wraps unrelated dock controls.
Widget placementContextTarget(BuildContext context,String id,Widget child)=>GestureDetector(behavior:HitTestBehavior.deferToChild,onSecondaryTapUp:(d)=>placementContextMenu(context,id,d.globalPosition),onLongPressStart:(d)=>placementContextMenu(context,id,d.globalPosition),child:child);
