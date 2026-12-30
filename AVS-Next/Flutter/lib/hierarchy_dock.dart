import 'avs_language822.dart';
import 'material_context_menu.dart';
import 'package:flutter/material.dart';
import 'core.dart';
import 'dock_services.dart';
import 'dock_transfer.dart';
import 'hierarchy_drag.dart';
import 'timeline_folder_rows.dart';

/// A focused view of one folder, never a second project or a global layer tree.
class HierarchyDock extends StatefulWidget {
  const HierarchyDock({super.key,required this.onFocusTimeline,required this.onChooseFolder,required this.onCreate,required this.onCapture});
  final ValueChanged<String> onFocusTimeline,onCreate,onCapture;
  final VoidCallback onChooseFolder;
  @override State<HierarchyDock> createState()=>_HierarchyDockState();
}
class _HierarchyDockState extends State<HierarchyDock>{
  final Set<String> collapsed={};
  String? lastScope;
  Widget drop(DockServices s,String id,Widget child)=>DragTarget<Object>(
    onWillAcceptWithDetails:(d)=>s.writable&&s.transfers.hierarchyDropCommand(d.data,id,s.snapshot['tick'] as int)!=null,
    onAcceptWithDetails:(d){if(!s.writable)return;final request=s.transfers.hierarchyDropCommand(d.data,id,s.snapshot['tick'] as int);if(request!=null){s.command(request);if(mounted)setState(()=>collapsed.remove(id));}},
    builder:(ctx,accepted,rejected)=>DecoratedBox(decoration:BoxDecoration(color:accepted.isEmpty?Colors.transparent:Theme.of(ctx).colorScheme.tertiaryContainer,borderRadius:BorderRadius.circular(8)),child:child));
  Future<void> rename(DockServices s,Json n)async{
    final c=TextEditingController(text:n['name'] as String);
    try{final name=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.4db8a26a52db99d6')),content:TextField(controller:c,autofocus:true,onSubmitted:(v)=>Navigator.pop(ctx,v)),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,c.text),child: Text(avsMessage822(context,'gui.27c55bf4ef6632d4')))]));
      if(mounted&&name!=null&&name.trim().isNotEmpty)s.command({'op':'rename','id':n['id'],'name':name.trim(),'expected_revision':s.snapshot['revision']});
    }finally{c.dispose();}
  }
  Future<void> group(DockServices s,List<String> ids)async{
    final c=TextEditingController(text:avsText822(context,'新規フォルダー'));
    try{final name=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.e9257bad33788088')),content:TextField(controller:c,autofocus:true,onSubmitted:(v)=>Navigator.pop(ctx,v)),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,c.text),child: Text(avsMessage822(context,'gui.27c55bf4ef6632d4')))]));
      if(mounted&&name!=null&&name.trim().isNotEmpty)s.command({'op':'group','ids':ids,'name':name.trim(),'expected_revision':s.snapshot['revision']});
    }finally{c.dispose();}
  }
  Future<void> remove(DockServices s,Json n)async{
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.11c51a42ea69878d')),content:Text(n['asset']==null?avsFormat822(context,'format.c1f6dfe5294fd628',{'v1': (n['name']).toString()}):avsFormat822(context,'format.66bc5adf580b81d9',{'v1': (n['name']).toString()})),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.8deafb711f09a3a2')))]));
    if(mounted&&ok==true)s.command({'op':'delete','ids':[n['id']],'expected_revision':s.snapshot['revision']});
  }
  Widget menu(DockServices s,Json n,String root){
    final id=n['id'] as String,folder=n['asset']==null,editable=s.writable&&s.transfers.editable(id);final rev=s.snapshot['revision'] as int;
    final parent=n['parent'] as String?;
    final out=parent==null?null:s.transfers.node(parent)?['parent'] as String?;
    final drag=HierarchyDrag(id,rev);
    final release=parent==null?null:s.transfers.reparentCommand(drag,out,expand:true);
    return PopupMenuButton<String>(tooltip:avsMessage822(context,'gui.0b341f90e15653d5'),icon:const Icon(Icons.more_vert,size:18),onSelected:(v){switch(v){
      case 'rename':rename(s,n);break;
      case 'focus':s.changeFolderFocus('hierarchy',id);break;
      case 'timeline':widget.onFocusTimeline(id);break;
      case 'image':if(s.changeFolderFocus('image',id))s.openDock?.call('画像キャンバス');break;
      case 'puppet':if(s.changeFolderFocus('puppet',id))s.openDock?.call('2Dモデリング');break;
      case 'scene':if(s.changeFolderFocus('scene',id))s.openDock?.call('3Dプリミティブ');break;
      case 'create':widget.onCreate(id);break;
      case 'capture':widget.onCapture(id);break;
      case 'isolate':s.command({'op':'set_photo_group_isolation','folder':id,'enabled':!(n['legacy'] is Map&&(n['legacy'] as Map)['photo_isolated_group_v1']==true),'expected_revision':rev});break;
      case 'time':s.command({'op':'set_folder_time_lock','id':id,'locked':n['time_locked']!=true,'expected_revision':rev});break;
      case 'release':if(release!=null)s.command(release);break;
      case 'ungroup':s.command({'op':'ungroup','id':id,'expected_revision':rev});break;
      case 'delete':remove(s,n);break;
    }},itemBuilder:(_)=>[
      if(folder)...[if(id!=root) PopupMenuItem(value:'focus',child:Text(avsMessage822(context,'gui.4c796962009cc535'))), PopupMenuItem(value:'timeline',child:Text(avsMessage822(context,'gui.fab72575f56acdc4'))), PopupMenuItem(value:'image',child:Text(avsMessage822(context,'gui.9a1d09d87bb4f9e3'))), PopupMenuItem(value:'puppet',child:Text(avsMessage822(context,'gui.387d7283881ddd99'))), PopupMenuItem(value:'scene',child:Text(avsMessage822(context,'gui.828a8f0d56cd54f4'))),if(id!=root)PopupMenuItem(value:'create',enabled:editable,child: Text(avsMessage822(context,'gui.79440fea7fb99ec3'))),PopupMenuItem(value:'capture',enabled:editable,child: Text(avsMessage822(context,'gui.12ba7098db319224'))),PopupMenuItem(value:'isolate',enabled:editable,child:Text(n['legacy'] is Map&&(n['legacy'] as Map)['photo_isolated_group_v1']==true?avsMessage822(context,'gui.65b3aab4de9a7a68'):avsMessage822(context,'gui.6d50cd527787cf45'))),PopupMenuItem(value:'time',enabled:editable,child:Text(n['time_locked']==true?avsMessage822(context,'gui.d48db4a8a3869ffc'):avsMessage822(context,'gui.bcaa95554f828692')))],
      PopupMenuItem(value:'rename',enabled:editable,child: Text(avsMessage822(context,'gui.4db8a26a52db99d6'))),
      if(parent!=null)PopupMenuItem(value:'release',enabled:editable&&release!=null,child: Text(avsMessage822(context,'gui.a69ab097c261d6e5'))),
      if(folder)PopupMenuItem(value:'ungroup',enabled:editable,child: Text(avsMessage822(context,'gui.2cadd7ee6b7b6aad'))),
      PopupMenuItem(value:'delete',enabled:editable,child: Text(avsMessage822(context,'gui.e7a878f2fe5703fd'))),
    ]);
  }
  @override Widget build(BuildContext context){
    final s=DockServices.of(context),scope=s.folderFocus('hierarchy');
    final root=s.transfers.node(scope);if(scope!=lastScope){collapsed.clear();lastScope=scope;}
    if(root==null||scope==null)return Center(child:FilledButton.tonalIcon(onPressed:widget.onChooseFolder,icon:const Icon(Icons.folder_open_outlined),label: Text(avsMessage822(context,'gui.bf45c1e291800d34'))));
    final nodes=s.items('nodes'),assets={for(final a in s.items('assets'))a['id']:a};
    final children=<String?,List<Json>>{};for(final n in nodes){children.putIfAbsent(n['parent'] as String?,()=>[]).add(n);}
    final selected=((s.snapshot['selection'] as List?)??[]).cast<String>();
    final rev=s.snapshot['revision'] as int,rate=(s.project['tick_rate'] as int?)??1000;
    final rows=<Widget>[];
    void visit(Json n,int depth){
      final id=n['id'] as String,folder=n['asset']==null,editable=s.writable&&s.transfers.editable(id);
      final kind=assets[n['asset']]?['kind'];
      final glyph=folder?Icons.folder_outlined:switch(kind){'image'=>Icons.image_outlined,'video'=>Icons.movie_outlined,'audio'=>Icons.audio_file_outlined,'model3d'=>Icons.view_in_ar,'vector'=>Icons.polyline_outlined,_=>Icons.insert_drive_file_outlined};
      final duration=n['duration'] as int,head=timelineClippedHead(nodes,n),tail=timelineClippedTail(nodes,n);final effective=(duration-head-tail).clamp(0,duration);
      final title=Row(children:[if(folder)InkWell(onTap:()=>setState((){if(!collapsed.add(id))collapsed.remove(id);}),child:Icon(collapsed.contains(id)?Icons.chevron_right:Icons.expand_more,size:18))else const SizedBox(width:18),Icon(glyph,size:16),const SizedBox(width:4),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[Text(n['name'] as String,maxLines:1,overflow:TextOverflow.ellipsis),Text('${(effective/rate).toStringAsFixed(2)} s${effective!=duration?' / ${(duration/rate).toStringAsFixed(2)} s':''}',style:Theme.of(context).textTheme.labelSmall)])),if(n['time_locked']==true||n['locked']==true)const Icon(Icons.lock_outline,size:14),IconButton(visualDensity:VisualDensity.compact,constraints:const BoxConstraints(minWidth:28,minHeight:32),padding:EdgeInsets.zero,tooltip:n['visible']==false?avsMessage822(context,'gui.92b0b1833a5bb8af'):avsMessage822(context,'gui.66a5fb46490f3ab1'),onPressed:editable?()=>s.command({'op':'set_node_visibility','id':id,'visible':n['visible']==false,'expected_revision':rev}):null,icon:Icon(n['visible']==false?Icons.visibility_off_outlined:Icons.visibility_outlined,size:18)),menu(s,n,scope)]);
      final tile=Material(color:selected.contains(id)?Theme.of(context).colorScheme.secondaryContainer:Colors.transparent,borderRadius:BorderRadius.circular(8),child:InkWell(onTap:()=>s.select(id,false),onDoubleTap:folder?()=>setState((){if(!collapsed.add(id))collapsed.remove(id);}):null,child:title));
      final Widget draggable=editable?LongPressDraggable<HierarchyDrag>(data:HierarchyDrag(id,rev),feedback:Material(elevation:3,child:Padding(padding:const EdgeInsets.all(8),child:Text(n['name'] as String))),child:tile):tile;
      rows.add(Padding(padding:EdgeInsets.only(left:depth.clamp(0,5).toDouble()*5.0),child:placementContextTarget(context,id,folder?drop(s,id,draggable):draggable)));
      if(folder&&!collapsed.contains(id))for(final child in children[id]??const <Json>[])visit(child,depth+1);
    }
    for(final child in children[scope]??const <Json>[])visit(child,0);
    final rootEditable=s.writable&&s.transfers.editable(scope);
    final groupable=selected.isNotEmpty&&selected.every((id)=>s.transfers.node(id)?['parent']==scope&&s.transfers.editable(id));
    return Column(children:[drop(s,scope,Row(children:[IconButton(tooltip:avsMessage822(context,'gui.bf45c1e291800d34'),onPressed:widget.onChooseFolder,icon:const Icon(Icons.folder_open_outlined,size:20)),Expanded(child:placementContextTarget(context,scope,InkWell(onTap:()=>s.select(scope,false),child:Text(root['name'] as String,maxLines:1,overflow:TextOverflow.ellipsis)))),if(rootEditable)IconButton(tooltip:avsMessage822(context,'gui.79440fea7fb99ec3'),onPressed:()=>widget.onCreate(scope),icon:const Icon(Icons.create_new_folder_outlined,size:20)),menu(s,root,scope)])),
      if(rootEditable&&groupable)Align(alignment:Alignment.centerLeft,child:TextButton.icon(onPressed:()=>group(s,selected),icon:const Icon(Icons.create_new_folder_outlined,size:18),label: Text(avsMessage822(context,'gui.e9257bad33788088')))),
      if(rootEditable&&s.openDock!=null)Align(alignment:Alignment.centerLeft,child:TextButton.icon(onPressed:(){s.select(scope,false);s.openDock!('素材・姿勢編集');},icon:const Icon(Icons.transform,size:18),label: Text(avsMessage822(context,'gui.0a4f75a5946db745')))),
      Expanded(child:ListView(children:rows.isEmpty?[drop(s,scope, Padding(padding:EdgeInsets.all(12),child:Text(avsMessage822(context,'gui.d95e6fa1079155a7'))))]:rows))]);
  }
}
