import 'avs_language822.dart';
import 'modeling_scene.dart' as pose846 show scenePose;
import 'scene_key_track846.dart';
import 'blender_mesh842.dart';
import 'material_context_menu.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core.dart';
import 'dock_services.dart';
import 'mesh_editor.dart';
import 'mesh_texture.dart';
import 'modeling_scene.dart';
import 'modeling_chrome.dart';
import 'workspace_contract.dart' show insideFolder,isFolderNode;

/// View state and file loading are separate from the project-owned mesh data.
class ModelingBindings {
  const ModelingBindings({required this.save,this.saveNomad,required this.createPrimitive,required this.create,required this.importObj,required this.importGltf,required this.export,this.sceneTree});
  final Widget Function(List<Widget>)? sceneTree;
  final Future<void> Function(MeshDocument,String,String,int,String) save;
  final Future<void> Function(MeshDocument,String,String,int,String)? saveNomad;
  final ValueChanged<String> createPrimitive;
  final VoidCallback create,importObj,importGltf;
  final void Function(String,String) export;
}
List<Json> modelingFolderMeshes(List<Json> nodes,List<Json> assets,String? folder){
  if(folder==null||!nodes.any((n)=>n['id']==folder&&isFolderNode(n)))return [];
  final byId={for(final a in assets)a['id']:a};
  return [for(final n in nodes)if(insideFolder(nodes,n['id'] as String,folder)&&byId[n['asset']]?['kind']=='model3d'&&byId[n['asset']]?['legacy'] is Map&&byId[n['asset']]!['legacy']['mesh_profile']==true) {...n,'path':byId[n['asset']]!['path']}];
}
Widget buildModelingViewport(String _) => const ModelingDock('viewport');
Widget buildModelingProperties(String _) => const ModelingDock('properties');
Widget buildModelingMaterial(String _) => const ModelingDock('material');
Widget buildModelingUv(String _) => const ModelingDock('uv');
Widget buildModelingSculpt(String _) => const ModelingDock('sculpt');
Widget buildModelingRig(String _) => const ModelingDock('rig');
class ModelingDock extends StatefulWidget {
  const ModelingDock(this.kind,{super.key});final String kind;
  @override State<ModelingDock> createState()=>_ModelingDockState();
}
class _ModelingDockState extends State<ModelingDock>{
  String? _path;Future<MeshDocument>? _future;MeshView _view=const MeshView();bool _saving=false,_sceneFile932=false;String? _aux,_auxFolder,_auxCameraName;
  Future<MeshDocument> load(String path){if(_path!=path||_future==null){_path=path;_future=read(path);}return _future!;}
  Future<MeshDocument> read(String path)async{final f=File(path);if(await f.length()>MeshDocument.maxBytes)throw const FormatException('AVSMサイズ上限');return MeshDocument.parse(jsonDecode(await f.readAsString()));}
  Future<void> choose(DockServices s)async{final revision=s.snapshot['revision'];final id=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.9da686fa5b4073e2')),content:SizedBox(width:320,child:ListView(shrinkWrap:true,children:[for(final n in s.items('nodes').where(isFolderNode))ListTile(leading:const Icon(Icons.folder_outlined),title:Text('${n['name']}'),onTap:()=>Navigator.pop(ctx,n['id'] as String))])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e')))]));if(!mounted||id==null)return;final current=DockServices.of(context);if(current.snapshot['revision']==revision)current.changeFolderFocus('scene',id);}
  Future<void> apply(DockServices s,Json model,String folder,Future<MeshDocument?> Function() change)async{
    if(_saving)return;setState(()=>_saving=true);
    try{final next=await change();if(next!=null&&mounted)await s.modeling!.save(next,model['id'] as String,folder,s.snapshot['revision'] as int,model['path'] as String);}
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}
    finally{if(mounted)setState(()=>_saving=false);}
  }
  Future<void> objectCommand(String op,Json model,String folder)async{
    final s=DockServices.of(context),id=model['id'] as String;if(!s.writable||s.playing)return;
    final sceneIds=modelingFolderMeshes(s.items('nodes'),s.items('assets'),folder).map((n)=>n['id'] as String).toSet();
    if(op=='selectAll'||op=='deselectAll'){s.command({'op':'select','ids':op=='selectAll'?sceneIds.toList():<String>[]});return;}
    if(op.startsWith('add:')){addSceneItem(s,folder,op.substring(4));return;}
    final selected=((s.snapshot['selection'] as List?)??[]).cast<String>();
    final ids=contextTargets(selected,id).where(sceneIds.contains).toList();
    if(ids.isEmpty||!ids.every(s.transfers.editable))return;
    final revision=s.snapshot['revision'] as int;
    if(op.startsWith('clear:')){sceneClearSelected879(s,folder,op.substring(6),targets:ids);return;}
    if(op=='rename'){
      var name=model['name'] as String;final result=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.1bb8c322d228ac9c')),content:TextFormField(initialValue:name,autofocus:true,onChanged:(v)=>name=v,onFieldSubmitted:(v)=>Navigator.pop(ctx,v)),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,name),child: Text(avsMessage822(context,'gui.27c55bf4ef6632d4')))]));
      if(!mounted||result==null||result.trim().isEmpty)return;final current=DockServices.of(context);if(current.snapshot['revision']==revision&&current.folderFocus('scene')==folder)current.command({'op':'rename','id':id,'name':result.trim()});return;
    }
    if(op=='delete'||op=='deleteDirect'){
      final yes=op=='deleteDirect'?true:await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.bf90a5122cc82b0e')),content:Text(avsFormat822(context,'format.7a3a79cf985030f8',{'v1': (ids.length).toString()})),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.8deafb711f09a3a2')))]));
      if(!mounted||yes!=true)return;final current=DockServices.of(context);if(current.snapshot['revision']==revision&&current.folderFocus('scene')==folder)current.command({'op':'delete','ids':ids,'expected_revision':revision});return;
    }
    if(op=='undo'||op=='redo'){s.command({'op':op});}
    else if(op=='copy'||op=='cut'){s.command({'op':'select','ids':ids});s.command({'op':op=='copy'?'copy_selection':'cut_selection'});}
    else if(op=='paste'){s.command({'op':'paste_selection','parent':folder,'tick':s.transfers.node(folder)?['start']??0,'expected_revision':revision});}
    else if(op=='duplicate'){s.command({'op':'duplicate_clips','ids':ids,'tick':ids.map((v)=>s.transfers.node(v)!['start'] as int).reduce((a,b)=>a<b?a:b),'expected_revision':revision});}
  }
  void addSceneItem(DockServices s,String? folder,String kind){
    if(!s.writable||s.playing)return;
    if(kind=='camera'&&folder!=null){final names=folderSceneCameras(s.transfers.node(folder)).map((c)=>c['name']).toSet();var i=1;while(names.contains('Camera.${i.toString().padLeft(3,'0')}')){i++;}s.command({'op':'edit_scene_camera','folder':folder,'name':'Camera.${i.toString().padLeft(3,'0')}','action':'add','expected_revision':s.snapshot['revision']});return;}
    if(blenderShapes842.containsKey(kind)||kind=='pyramid'){s.modeling?.createPrimitive(kind);return;}
    if(folder==null||!s.transfers.editable(folder)||!const ['point','area','directional'].contains(kind))return;
    final settings=folderSceneRender(s.transfers.node(folder)),lights=List<Json>.from(settings['extra_lights'] as List);
    final slot=lights.indexWhere((l)=>(l['strength'] as num)==0);
    if(slot<0){ScaffoldMessenger.of(context).showSnackBar( SnackBar(content:Text(avsMessage822(context,'gui.704c8b4ace0ada17'))));return;}
    lights[slot]={...defaultExtraLights()[slot],'kind':kind,'strength':1.0,'location':folderSceneCursor(s.transfers.node(folder))};
    s.command({'op':'set_scene_render','folder':folder,'settings':{...settings,'extra_lights':lights},'expected_revision':s.snapshot['revision']});
  }
  Widget number(String label,double value,double min,double max,bool enabled,ValueChanged<double> change)=>TextFormField(key:ValueKey('$label:$value'),initialValue:value.toStringAsFixed(3),enabled:enabled,keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true),decoration:InputDecoration(labelText:label,filled:true,border:InputBorder.none),onFieldSubmitted:(v){final n=double.tryParse(v);if(n!=null&&n.isFinite&&n>=min&&n<=max&&n!=value)change(n);});
  @override Widget build(BuildContext context){
    final s=DockServices.of(context),b=s.modeling,folder=s.folderFocus('scene'),root=s.transfers.node(folder);
    if(b==null)return  Center(child:Text(avsMessage822(context,'gui.9372310be26fa0cb')));
    final models=modelingFolderMeshes(s.items('nodes'),s.items('assets'),folder),selection=(s.snapshot['selection'] as List?)??[];
    final nomad=widget.kind=='nomad893';
    final noNomadSelection=nomad&&(selection.length!=1||!models.any((n)=>n['id']==selection.single));
    final model=models.isEmpty?null:models.firstWhere((n)=>selection.contains(n['id']),orElse:()=>models.first);
    final heading=Row(children:[IconButton(tooltip:avsMessage822(context,'gui.9da686fa5b4073e2'),onPressed:()=>choose(s),icon:const Icon(Icons.folder_open_outlined)),Expanded(child:Text('${root?['name']??avsMessage822(context,'gui.083dc248f9be9f2d')}',overflow:TextOverflow.ellipsis))]);
    final writable=s.writable&&!s.playing&&!_saving;
    final isViewport=widget.kind=='viewport';
    if(_auxFolder!=folder||selection.isNotEmpty){_aux=null;_auxCameraName=null;_auxFolder=folder;}
    final settings=folderSceneRender(root),cursor=folderSceneCursor(root),cameras=folderSceneCameras(root);
    final cameraName=cameras.firstWhere((c)=>c['active']==true)['name'] as String;
    if(_auxCameraName!=null&&!cameras.any((c)=>c['name']==_auxCameraName))_auxCameraName=cameraName;
    final outputSize=SceneOutputSettings.fromNode(root).dimensions(preview:true);
    final guideSettings={'output_aspect':outputSize.$1/outputSize.$2,...settings,'camera_guides':cameras,'selected_camera':_auxCameraName??cameraName};
    void cameraCommand(String name,String action,{String? newName}){final now=DockServices.of(context);if(folder==null||now.folderFocus('scene')!=folder||now.snapshot['revision']!=s.snapshot['revision']||!now.writable||now.playing||now.busy||!now.transfers.editable(folder))return;now.command({'op':'edit_scene_camera','folder':folder,'name':name,'action':action,if(newName!=null)'new_name':newName,'expected_revision':now.snapshot['revision']});}
    Future<void> cameraContext(String name,Offset at)async{final op=await contextChoice(context,at,[ PopupMenuItem(value:'activate',child:Text(avsMessage822(context,'gui.e692b8cb8300479d'))), PopupMenuItem(value:'view',child:Text(avsMessage822(context,'gui.c13fae7732370e36'))), PopupMenuItem(value:'rename',child:Text(avsMessage822(context,'gui.4db8a26a52db99d6'))),if(cameras.length>1) PopupMenuItem(value:'delete',child:Text(avsMessage822(context,'gui.8deafb711f09a3a2')))]);if(!mounted||op==null)return;if(op=='rename'){var value=name;final result=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.2f2378c6de960b80')),content:TextFormField(initialValue:name,autofocus:true,onChanged:(v)=>value=v,onFieldSubmitted:(v)=>Navigator.pop(ctx,v)),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,value),child: Text(avsMessage822(context,'gui.27c55bf4ef6632d4')))]));if(mounted&&result!=null&&result.trim()!=name&&result.trim().isNotEmpty){cameraCommand(name,'rename',newName:result.trim());if(_auxCameraName==name)setState(()=>_auxCameraName=result.trim());}}else if(op=='delete'){cameraCommand(name,'delete');}else if(op=='view'){final current=DockServices.of(context);if(current.folderFocus('scene')!=folder)return;final target=folderSceneCameras(current.transfers.node(folder)).where((v)=>v['name']==name).firstOrNull;if(target!=null&&!current.playing&&!current.busy)previewSceneCamera932(context,current.snapshot,folder,camera:target['settings'] as Json);}else{cameraCommand(name,'activate');if(mounted)setState((){_aux='camera';_auxCameraName=name;});}}

    if(_aux=='light'&&(settings['light_strength'] as num)==0)_aux=null;
    if(_aux?.startsWith('light:')==true&&(settings['extra_lights'][int.parse(_aux!.substring(6))]['strength'] as num)==0)_aux=null;
    void selectAux(String id,[String? name]){if(folder==null||!writable)return;FocusScope.of(context).unfocus();s.command({'op':'select','ids':<String>[]});if(mounted)setState((){_aux=id;_auxCameraName=id=='camera'?name??cameraName:null;});}
    Widget cameraRow(Json camera)=>GestureDetector(onSecondaryTapUp:(d)=>cameraContext(camera['name'] as String,d.globalPosition),onLongPressStart:(d)=>cameraContext(camera['name'] as String,d.globalPosition),child:ListTile(dense:true,visualDensity:VisualDensity.compact,contentPadding:const EdgeInsets.only(left:22,right:4),leading:const Icon(Icons.videocam_outlined,size:16),title:Text('${camera['name']}',overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:12)),selected:_aux=='camera'&&camera['name']==(_auxCameraName??cameraName),trailing:camera['active']==true?const Icon(Icons.check_circle_outline,size:14):null,onTap:()=>selectAux('camera',camera['name'] as String)));
    void cameraView932(){final current=DockServices.of(context);if(folder!=null&&current.folderFocus('scene')==folder&&!current.playing&&!current.busy)previewSceneCamera932(context,current.snapshot,folder);}
    Future<void> sceneFile932(bool importing)async{
      if(folder==null||_sceneFile932||s.busy||s.playing||importing&&!writable)return;
      setState(()=>_sceneFile932=true);
      try{if(importing){await importFolderScene932(context,s,folder);}else{await exportFolderScene932(context,s,folder);}}
      finally{if(mounted)setState(()=>_sceneFile932=false);}
    }
    Future<void> auxContext(String id,Offset at)async{
      if(folder==null||!writable)return;final rev=s.snapshot['revision'];
      selectAux(id);final op=await contextChoice(context,at,[ PopupMenuItem(value:'properties',child:Text(avsMessage822(context,'gui.735d8de5a085a742'))),if(id=='camera') PopupMenuItem(value:'camera',child:Text(avsMessage822(context,'gui.54320ae5d3f67cfb')))else  PopupMenuItem(value:'disable',child:Text(avsMessage822(context,'gui.f90e43c45cafe267')))]);
      if(!mounted||op==null)return;final now=DockServices.of(context);if(now.folderFocus('scene')!=folder||now.snapshot['revision']!=rev||!now.writable)return;
      if(op=='camera'){cameraView932();return;}
      if(op=='disable'){final r=folderSceneRender(now.transfers.node(folder));if(id=='light'){r['light_strength']=0.0;}else{final lights=List<Json>.from(r['extra_lights'] as List),i=int.parse(id.substring(6));lights[i]={...lights[i],'strength':0.0};r['extra_lights']=lights;}now.command({'op':'set_scene_render','folder':folder,'settings':r,'expected_revision':rev});}
    }
    Widget auxiliary(String id,String title,IconData icon)=>GestureDetector(onSecondaryTapUp:(d)=>auxContext(id,d.globalPosition),onLongPressStart:(d)=>auxContext(id,d.globalPosition),child:SizedBox(height:25,child:Material(color:_aux==id?Theme.of(context).colorScheme.primaryContainer:Colors.transparent,child:InkWell(onTap:()=>selectAux(id),child:Row(children:[const SizedBox(width:22),Icon(icon,size:15),const SizedBox(width:6),Expanded(child:Text(title,style:const TextStyle(fontSize:12),overflow:TextOverflow.ellipsis))])))));
    List<Widget> auxRows()=>folder==null?[]:[for(final camera in cameras)cameraRow(camera),if((settings['light_strength'] as num)>0)auxiliary('light',avsText822(context,'Light（平行光）'),Icons.lightbulb_outline),for(var i=0;i<(settings['extra_lights'] as List).length;i++)if((settings['extra_lights'][i]['strength'] as num)>0)auxiliary('light:$i',i==0?'Light':'Light ${i+1}',Icons.lightbulb_outline)];
    Widget outliner()=>b.sceneTree?.call(auxRows())??Column(children:[modelingPanelTitle(context,'シーンコレクション',Icons.account_tree_outlined),heading,Expanded(child:ListView(children:[...auxRows(),for(final n in models)placementContextTarget(context,n['id'] as String,ListTile(dense:true,selected:selection.contains(n['id']),leading:const Icon(Icons.view_in_ar,size:16),title:Text('${n['name']}'),onTap:()=>s.select(n['id'] as String,false)))]))]);
    Widget scenePose()=>folder==null? Text(avsMessage822(context,'gui.3c4c532f3739606f')):ScenePosePanel(folder:folder,models:models,compact:true);
    Widget sceneRender()=>folder==null? Text(avsMessage822(context,'gui.3c4c532f3739606f')):SceneRenderPanel(key:ValueKey((_aux,_auxCameraName)),folder:folder,section:_aux,cameraName:_aux=='camera'?_auxCameraName??cameraName:null);
    List<PopupMenuEntry<String>> primitives()=>[for(final entry in blenderShapes842.entries)PopupMenuItem(value:entry.key,child:Text(avsFormat822(context,'format.cffedcbd0962bcde',{'v1': avsText822(context,entry.value.$2)}))),if(folder!=null)...[const PopupMenuDivider(),for(final item in const [('point','ライト › ポイント'),('area','ライト › エリア'),('directional','ライト › サン'),('camera','カメラ')])PopupMenuItem(value:item.$1,child:Text(avsText822(context,item.$2)))]];
    Widget addMenu()=>modelingMenu<String>('追加',primitives(),(v)=>addSceneItem(s,folder,v),enabled:writable);
    List<Widget> sceneMenus()=>[
      modelingMenu<String>('レンダー',[ PopupMenuItem(value:'render',child:Text(avsMessage822(context,'gui.25b02d7b34549a53')))],(_)=>renderSceneCamera(context,s.snapshot,folder),enabled:folder!=null&&!s.playing&&!s.busy),
      modelingMenu<String>('シーン',[ PopupMenuItem(value:'folder',child:Text(avsMessage822(context,'gui.9da686fa5b4073e2'))), PopupMenuItem(value:'pool',child:Text(avsMessage822(context,'gui.cd9cf963b52305f1'))), PopupMenuItem(value:'obj',child:Text(avsMessage822(context,'gui.0599a8bb7b1cd5e7'))), PopupMenuItem(value:'gltf',child:Text(avsMessage822(context,'gui.61cb7ca7e005d591'))),if(folder!=null)...[PopupMenuItem(value:'scene-in',enabled:!_sceneFile932,child: Text(avsMessage822(context,'gui.c94b65da61dd3c2b'))),PopupMenuItem(value:'scene-out',enabled:!_sceneFile932,child: Text(avsMessage822(context,'gui.7844fa0cfd7a6d7a')))],if(model!=null)for(final f in ['GLB','glTF','OBJ'])PopupMenuItem(value:f,child:Text(avsFormat822(context,'format.a59621d6f5256caa',{'v1': (f).toString()})))],(v){if(v=='folder'){choose(s);}else if(v=='pool'){b.create();}else if(v=='obj'){b.importObj();}else if(v=='gltf'){b.importGltf();}else if(v=='scene-in'||v=='scene-out'){sceneFile932(v=='scene-in');}else if(model!=null){b.export(model['id'] as String,v);}},enabled:writable),
      if(folder!=null)DragTarget<Object>(onWillAcceptWithDetails:(d)=>writable&&s.transfers.hierarchyDropCommand(d.data,folder,s.snapshot['tick'] as int)!=null,onAcceptWithDetails:(d){final cmd=s.transfers.hierarchyDropCommand(d.data,folder,s.snapshot['tick'] as int);if(cmd!=null)s.command(cmd);},builder:(ctx,a,r)=>Tooltip(message:avsMessage822(context,'gui.4c231c091df1cde2'),child:Padding(padding:const EdgeInsets.symmetric(horizontal:5),child:Icon(Icons.folder_open_outlined,size:16,color:a.isEmpty?null:Theme.of(ctx).colorScheme.primary))))];
    Future<void> emptyAdd(Offset at)async{if(!writable)return;final v=await contextChoice(context,at,primitives());if(mounted&&v!=null)addSceneItem(DockServices.of(context),folder,v);}
    Widget emptyViewport()=>EmptySceneViewport(settings:folder==null?null:guideSettings,cursor:cursor,selected:_aux,onAdd:writable?emptyAdd:null,onCamera:folder!=null?cameraView932:null);
    if(isViewport&&(model==null||folder==null))return Column(children:[modelingHeader(context,[ Padding(padding:EdgeInsets.symmetric(horizontal:8),child:Text(avsMessage822(context,'gui.4b45039737f91f24'),style:TextStyle(fontSize:12))),modelingMenu<String>('ビュー',[ PopupMenuItem(value:'camera',child:Text(avsMessage822(context,'gui.54320ae5d3f67cfb')))],(_)=>cameraView932(),enabled:folder!=null),addMenu(),...sceneMenus()]),Expanded(child:ModelingWorkbench(viewport:emptyViewport(),outliner:outliner(),properties:Column(children:[modelingPanelTitle(context,_aux=='camera'?'カメラ':_aux!=null?'ライト':'プロパティ',Icons.tune),Expanded(child:ListView(padding:const EdgeInsets.all(6),children:[if(_aux==null)scenePose(),sceneRender(),if(folder!=null)SceneOutputPanel(folder:folder)]))]))) ]);
    return Column(children:[if(!isViewport)heading,
      if(widget.kind=='properties'&&folder!=null&&model==null)Expanded(child:ListView(children:[SceneRenderPanel(folder:folder),ScenePosePanel(folder:folder,models:models)]))else if(model==null||folder==null) Expanded(child:Center(child:Text(avsMessage822(context,'gui.cd17a9fba35d4137'))))else ...[
      if(!isViewport)DropdownButton<String>(isExpanded:true,value:model['id'] as String,items:[for(final n in models)DropdownMenuItem(value:n['id'] as String,child:Text('${n['name']}',overflow:TextOverflow.ellipsis))],onChanged:(id){if(id!=null)s.select(id,false);}),
      if(noNomadSelection) Expanded(child:Center(child:Text(avsMessage822(context,'gui.57160bb9754f3d81')))) else
      Expanded(child:FutureBuilder<MeshDocument>(key:ValueKey(nomad?model['id']:model['path']),future:load(model['path'] as String),builder:(ctx,snap){if(snap.hasError)return Center(child:Text('${snap.error}'));if(!snap.hasData)return const Center(child:CircularProgressIndicator());final doc=snap.data!,enabled=writable&&s.transfers.editable(model['id'] as String);Future<void> commit(MeshDocument Function() fn)=>apply(s,model,folder,()async=>fn());
        switch(widget.kind){
          case 'material':final r=doc.renderSettings;return ListView(children:[SwitchListTile(title: Text(avsMessage822(context,'gui.9d15f7bf01512340')),value:r.pbr,onChanged:enabled?(v)=>commit(()=>doc.withRender(r.edit(pbr:v))):null),number('メタリック',r.metallic,0,1,enabled,(v)=>commit(()=>doc.withRender(r.edit(metallic:v)))),number('粗さ',r.roughness,0,1,enabled,(v)=>commit(()=>doc.withRender(r.edit(roughness:v)))),number('スペキュラ',r.specular,0,1,enabled,(v)=>commit(()=>doc.withRender(r.edit(specular:v)))),number('発光',r.emission,0,1,enabled,(v)=>commit(()=>doc.withRender(r.edit(emission:v)))),number('不透明度',r.opacity,0,1,enabled,(v)=>commit(()=>doc.withRender(r.edit(opacity:v)))),for(var i=0;i<3;i++)number(['赤','緑','青'][i],doc.rgb[i].toDouble(),0,255,enabled,(v)=>commit((){final rgb=List<int>.of(doc.rgb);rgb[i]=v.round();return doc.edit(rgb:rgb);})),Text(avsFormat822(context,'format.63866d18e18e4269',{'v1': (doc.slots.length).toString()}))]);
          case 'uv':return ListView(children:[AspectRatio(aspectRatio:1,child:MeshTextureImage(texture:doc.texture,builder:(image)=>CustomPaint(painter:_UvPainter(doc.uv??const [],image)))),Text(avsFormat822(context,'format.4ab17e8d42619012',{'v1': (doc.uv?.length ?? 0).toString()})),OutlinedButton(onPressed:enabled?()=>commit(()=>doc.withUv(doc.defaultUv())):null,child:Text(doc.uv==null?avsMessage822(context,'gui.20c9100d446387da'):avsMessage822(context,'gui.85d7f8e13e19ae8a'))),OutlinedButton(onPressed:enabled?()=>apply(s,model,folder,()async{final f=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'画像',extensions:['png','jpg','jpeg','webp','bmp'],uniformTypeIdentifiers:['public.image'])]);if(f==null)return null;if(await f.length()>MeshTexture.maxInputBytes)throw const FormatException('画像サイズ上限');return doc.withTexture(await MeshTexture.fromEncoded(await f.readAsBytes()));}):null,child: Text(avsMessage822(context,'gui.f190a4b95acc5e62'))),if(doc.texture!=null)OutlinedButton(onPressed:enabled?()=>commit(()=>doc.withTexture(null)):null,child: Text(avsMessage822(context,'gui.ae506856ed44c894')))]);
          case 'nomad893':
            if(doc.hasModifiers||doc.skin!=null||doc.hasDeformation855||doc.curveRecipe!=null){
              return  Center(child:Text(avsMessage822(context,'gui.c72dcfafb93c9127')));
            }
            return NomadSculptWorkspace893(key:ValueKey(('nomad893',model['id'])),
              source:doc,initialView:_view,enabled:enabled&&snap.connectionState==ConnectionState.done,
              guard:(s.snapshot['revision'],s.snapshot['tick']),
              onUndo:s.snapshot['can_undo']==true?()=>s.command({'op':'undo'}):null,
              onRedo:s.snapshot['can_redo']==true?()=>s.command({'op':'redo'}):null,onApply:(next) async{
                final current=DockServices.of(context),id=model['id'] as String;
                final selected=(current.snapshot['selection'] as List?)??[];
                final currentModel=modelingFolderMeshes(current.items('nodes'),current.items('assets'),folder)
                    .where((m)=>m['id']==id).firstOrNull;
                if(!mounted||_saving||!current.writable||current.playing||current.folderFocus('scene')!=folder||
                    selected.length!=1||selected.single!=id||!current.transfers.editable(id)||
                    currentModel?['path']!=model['path']){
                  throw StateError('編集対象が変わりました。適用せず終了します。');
                }
                setState(()=>_saving=true);
                try{
                  await (b.saveNomad??b.save)(next,id,folder,current.snapshot['revision'] as int,model['path'] as String);
                }finally{if(mounted)setState(()=>_saving=false);}
              });
          case 'sculpt':return ListView(children:[Text(avsFormat822(context,'format.d281f084a5aa2fd7',{'v1': (doc.vertices.length).toString(), 'v2': (doc.faces.length).toString()})),FilledButton.icon(onPressed:enabled&&!doc.hasModifiers&&doc.skin==null?()=>apply(s,model,folder,()=>openMeshSculpt(context,doc,_view)):null,icon:const Icon(Icons.brush_outlined),label: Text(avsMessage822(context,'gui.2a7183d4beb667ec')))]);
          case 'rig':return ListView(children:[for(final j in doc.armature?.joints??const <MeshJoint>[])ListTile(dense:true,leading:const Icon(Icons.account_tree_outlined),title:Text(j.name),subtitle:Text(avsFormat822(context,'format.c452029803f0d404',{'v1': (j.parent ?? "—").toString()}))),FilledButton(onPressed:enabled&&doc.skin==null?()=>apply(s,model,folder,()=>openMeshArmature(context,doc,_view)):null,child: Text(avsMessage822(context,'gui.107a4ed0c41419e9'))),if(doc.armature!=null&&doc.skin==null)OutlinedButton(onPressed:enabled&&doc.canBind855?()=>commit(()=>doc.withSkin(MeshSkin.bind(doc))):null,child: Text(avsMessage822(context,'gui.4bf0ed2b32435d6f'))),if(doc.skin!=null)...[OutlinedButton(onPressed:enabled?()=>apply(s,model,folder,()=>openMeshSkin(context,doc,_view,clock857:ShapeClock853.from(s.snapshot,model,seek:(t)=>s.command({'op':'seek','tick':t})))):null,child: Text(avsMessage822(context,'gui.c9d06cd1444b9e6e'))),OutlinedButton(onPressed:enabled?()=>commit(()=>doc.withSkin(null)):null,child: Text(avsMessage822(context,'gui.1f026608ddec8ad5')))]]);
          case 'properties':return ListView(padding:const EdgeInsets.all(8),children:[
            SceneRenderPanel(folder:folder),
            ScenePosePanel(folder:folder,models:models),
            Text('${model['name']}',style:Theme.of(context).textTheme.titleMedium),Text(avsFormat822(context,'format.00de4569c51c3b9c',{'v1': (doc.vertices.length).toString(), 'v2': (doc.faces.length).toString()})),
            ExpansionTile(title: Text(avsMessage822(context,'gui.05062770b6edf1b4')),initiallyExpanded:true,children:[
              for(var i=0;i<3;i++)number('回転 ${'XYZ'[i]}',doc.rotation[i],-180,180,enabled,(v)=>commit((){final a=List<double>.of(doc.rotation);a[i]=v;return doc.edit(rotation:a);})),
              for(var i=0;i<3;i++)number('拡縮 ${'XYZ'[i]}',doc.scale[i],.25,1.5,enabled,(v)=>commit((){final a=List<double>.of(doc.scale);a[i]=v;return doc.edit(scale:a);})),
              OutlinedButton(onPressed:enabled?()=>commit(()=>doc.edit(rotation:[0,0,0],scale:[1,1,1])):null,child: Text(avsMessage822(context,'gui.331c9777a3bcfa56'))),
              if(s.openDock!=null)TextButton(onPressed:()=>s.openDock!('素材・姿勢編集'),child: Text(avsMessage822(context,'gui.ea60a0633a1b92a1')))]),
            ExpansionTile(title: Text(avsMessage822(context,'gui.1c005e127d321f8d')),children:[Text(avsFormat822(context,'format.c069e435cca7b3cd',{'v1': (doc.slots.length + 1).toString(), 'v2': (doc.uv?.length ?? 0).toString()})),Text(avsFormat822(context,'format.14c35e48c23e8b59',{'v1': (doc.modifiers.length).toString(), 'v2': (doc.armature?.joints.length ?? 0).toString()})),for(final dock in ['PBRマテリアル','UV・テクスチャ','スカルプト','骨格・リグ'])if(s.openDock!=null)TextButton(onPressed:()=>s.openDock!(dock),child:Text(dock))]),
            if(s.openDock!=null)TextButton(onPressed:()=>s.openDock!('3Dプリミティブ'),child: Text(avsMessage822(context,'gui.b7a4eecd8cab019b')))]);
          default:
            return MeshEditor(shapeClock853:ShapeClock853.from(s.snapshot,model,seek:(t)=>DockServices.of(context).command({'op':'seek','tick':t})),workbenchAddMenu:addMenu(),workbenchSceneMenus:sceneMenus(),workbenchAuxiliary:_aux,workbenchSceneSettings:guideSettings,workbenchCursor:cursor,onWorkbenchCursor931:writable&&s.transfers.editable(folder)?(point){
                final now=DockServices.of(context);
                if(!mounted||!now.writable||now.playing||now.busy||now.folderFocus('scene')!=folder||
                  now.snapshot['revision']!=s.snapshot['revision']||now.snapshot['tick']!=s.snapshot['tick']||!now.transfers.editable(folder))return;
                if(point.length!=3||point.any((v)=>!v.isFinite||v.abs()>1000))return;
                final old=folderSceneCursor(now.transfers.node(folder));
                if(List.generate(3,(i)=>(old[i]-point[i]).abs()).every((v)=>v<1e-7))return;
                now.command({'op':'set_scene_cursor','folder':folder,'cursor':point,'expected_revision':now.snapshot['revision']});
              }:null,onCameraView:cameraView932,workbenchOutliner:outliner(),workbenchPose:scenePose(),workbenchPhysics:ScenePosePanel(folder:folder,models:models,compact:true,physicsOnly:true),workbenchRender:sceneRender(),workbenchWorld:SceneRenderPanel(folder:folder,section:'world'),workbenchOutput:SceneOutputPanel(folder:folder),objectName:'${model['name']}',enabled:enabled,key:ValueKey((model['id'],model['path'])),initial:doc,onObjectFocus:(){if(_aux!=null)setState(()=>_aux=null);if(!selection.contains(model['id']))s.select(model['id'] as String,false);},onObjectCommand:(op){
                if(op!='pose-key-delete846'&&op!='pose-key-insert846'){objectCommand(op,model,folder);return;}
                final now=DockServices.of(context);
                if(!now.writable||now.playing||now.busy||now.folderFocus('scene')!=folder||!now.transfers.editable(model['id'] as String))return;
                final row=sceneKeyTrack846(now.snapshot['project'] as Json? ?? const {},model['id'] as String);
                final cmd=sceneKeyCommand846(now.snapshot,row,row==null?null:pose846.scenePose(row.node),remove:op=='pose-key-delete846');
                if(cmd!=null)now.command(cmd);
              },pathSources:[for(final a in s.items('assets').where((a)=>a['kind']=='model3d'&&a['legacy'] is Map&&a['legacy']['mesh_profile']==true))(name:a['name'] as String,load:()=>read(a['path'] as String))],onApply:(next)async{
              final current=DockServices.of(context);if(current.folderFocus('scene')!=folder||!current.writable||current.playing||!current.transfers.editable(model['id'] as String))throw StateError('3D編集対象が変更されました');
              await b.save(next,model['id'] as String,folder,current.snapshot['revision'] as int,model['path'] as String);
            });
        }
      }))]]);
  }
}
class _UvPainter extends CustomPainter{
  const _UvPainter(this.uv,this.image);final List<Offset> uv;final ui.Image? image;
  @override void paint(Canvas c,Size s){final square=Rect.fromLTWH(8,8,(s.width-16).clamp(0,double.infinity).toDouble(),(s.height-16).clamp(0,double.infinity).toDouble());final paint=Paint()..color=Colors.blueGrey..style=PaintingStyle.stroke;if(image!=null)c.drawImageRect(image!,Rect.fromLTWH(0,0,image!.width.toDouble(),image!.height.toDouble()),square,Paint());c.drawRect(square,paint);Offset point(Offset p)=>Offset(square.left+p.dx*square.width,square.bottom-p.dy*square.height);for(var i=0;i+2<uv.length;i+=3){final path=Path()..moveTo(point(uv[i]).dx,point(uv[i]).dy)..lineTo(point(uv[i+1]).dx,point(uv[i+1]).dy)..lineTo(point(uv[i+2]).dx,point(uv[i+2]).dy)..close();c.drawPath(path,paint);}}
  @override bool shouldRepaint(covariant _UvPainter old)=>old.uv!=uv||old.image!=image;
}
