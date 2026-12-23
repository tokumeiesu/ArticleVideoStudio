import 'avs_language822.dart';
import 'scene_rigid_bake872.dart';
import 'scene_rigid_properties883.dart';
import 'scene_key_track846.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:file_selector/file_selector.dart';
import 'mesh_editor.dart';
import 'platform/native_library.dart' show applicationDataRoot;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'scene_glb.dart';
import 'core.dart';
import 'dock_services.dart';
import 'gpu_frame.dart';
import 'modeling_docks.dart' show modelingFolderMeshes;

/// A placement's 3D pose is separate from both asset-local geometry and 2D composition.
Json scenePose(Json node){
  final legacy=node['legacy'];final value=legacy is Map?legacy['scene_pose_v1']:null;
  return {for(final entry in const {'location':[0.0,0.0,0.0],'rotation':[0.0,0.0,0.0],'scale':[1.0,1.0,1.0]}.entries)entry.key:List<double>.of(value is Map&&value[entry.key] is List?(value[entry.key] as List).map((v)=>(v as num).toDouble()):entry.value)};
}
Json scenePoseCommand(String folder,int revision,List<Json> selected,String field,int axis,double value,{bool relative=false}){
  if(selected.isEmpty||!const ['location','rotation','scale'].contains(field)||axis<0||axis>2||!value.isFinite)throw ArgumentError('invalid scene edit');
  final edits=<Json>[];
  for(final n in selected){final pose=scenePose(n);final values=pose[field] as List<double>;values[axis]=relative?values[axis]+value:value;final v=values[axis];final valid=switch(field){'location'=>v>=-1000&&v<=1000,'rotation'=>v>=-360&&v<=360,_=>v>=.001&&v<=100};if(!valid)throw ArgumentError('3D姿勢が範囲外です');edits.add({'id':n['id'],'pose':pose});}
  return {'op':'set_scene_poses','folder':folder,'expected_revision':revision,'edits':edits};
}
int sceneManualLockMask880(Json n){
 final l=n['legacy'],m=l is Map?l['scene_manual_locks880']:null;
 return m is int&&m>=0&&m<=511?m:0;
}
bool sceneManualLock880(Json n,String field,int axis){
 final offset=switch(field){'location'=>0,'rotation'=>3,'scale'=>6,_=>throw ArgumentError('field')};
 return (sceneManualLockMask880(n)&(1<<(offset+axis)))!=0;
}
const sceneClearItems879=[
 ('location','位置をクリア (Alt+G)',Icons.open_with),
 ('rotation','回転をクリア (Alt+R)',Icons.rotate_right),
 ('scale','拡縮をクリア (Alt+S)',Icons.aspect_ratio),
];
String? sceneClearField879(LogicalKeyboardKey key)=>switch(key){
 LogicalKeyboardKey.keyG=>'location',LogicalKeyboardKey.keyR=>'rotation',LogicalKeyboardKey.keyS=>'scale',_=>null,
};
Json? sceneClearCommand879(String folder,int revision,List<Json> nodes,String field){
 if(nodes.isEmpty||!sceneClearItems879.any((e)=>e.$1==field))return null;
 final neutral=field=='scale'?1.0:0.0;
 final edits=<Json>[];
 for(final n in nodes){
   final pose=scenePose(n);
   if((pose[field] as List<double>).every((v)=>v==neutral))continue;
   edits.add({'id':n['id'],'pose':{...pose,field:[neutral,neutral,neutral]}});
 }
 return edits.isEmpty?null:{'op':'set_scene_poses','folder':folder,'expected_revision':revision,'edits':edits};
}
void sceneClearSelected879(DockServices s,String folder,String field,{List<String>? targets}){
 if(!s.writable||s.playing||s.busy||s.folderFocus('scene')!=folder)return;
 final ids=targets??((s.snapshot['selection'] as List?)??const []).cast<String>();
 if(ids.isEmpty||!ids.every(s.transfers.editable))return;
 final within={for(final n in modelingFolderMeshes(s.items('nodes'),s.items('assets'),folder))n['id']:n};
 if(!ids.every(within.containsKey))return;
 final command=sceneClearCommand879(folder,s.snapshot['revision'] as int,[for(final id in ids)within[id]!],field);
 if(command!=null)s.command(command);
}
double sceneMeasureDistance879(List<double> a,List<double> b)=>
 math.sqrt(List.generate(3,(i)=>math.pow(a[i]-b[i],2).toDouble()).reduce((x,y)=>x+y));
String? sceneParentId(Json node){final legacy=node['legacy'];final id=legacy is Map?legacy['scene_parent_v1']:null;return id is String?id:null;}
Json? sceneParentCommand(String folder,int revision,List<Json> models,List ids,{required bool clear}){
  final byId={for(final n in models)n['id']:n};if(ids.isEmpty||ids.toSet().length!=ids.length||!ids.every(byId.containsKey))return null;
  final target=clear?null:ids.last;final children=clear?ids:ids.take(ids.length-1).toList();
  if(children.isEmpty||!clear&&(byId[target]?['parent']==null||children.any((id)=>byId[id]?['parent']!=byId[target]?['parent'])))return null;
  return {'op':'set_scene_parent','folder':folder,'ids':children,'parent':target,'expected_revision':revision};
}
/// Common placement selection; never changes timeline folder or asset identity.
class SceneParentControls extends StatelessWidget{
  const SceneParentControls({super.key,required this.folder});final String folder;
  @override Widget build(BuildContext context){
    final s=DockServices.of(context),ids=(s.snapshot['selection'] as List?)??[],models=modelingFolderMeshes(s.items('nodes'),s.items('assets'),folder);
    final enabled=s.writable&&!s.playing&&ids.every((id)=>s.transfers.editable(id as String));
    final set=enabled?sceneParentCommand(folder,s.snapshot['revision'] as int,models,ids,clear:false):null;
    final clear=enabled?sceneParentCommand(folder,s.snapshot['revision'] as int,models,ids,clear:true):null;
    final byId={for(final n in models)n['id']:n};final parent=ids.length==1&&byId[ids.single]!=null?sceneParentId(byId[ids.single]!):null;
    final children=ids.length==1?[for(final n in models)if(sceneParentId(n)==ids.single)n['id']]:const [];
    return Wrap(crossAxisAlignment:WrapCrossAlignment.center,children:[
      IconButton(tooltip:avsMessage822(context,'gui.5549d88baf0cfc4c'),onPressed:set==null?null:()=>s.command(set),icon:const Icon(Icons.link)),
      IconButton(tooltip:avsMessage822(context,'gui.d9156ef4ff9279b5'),onPressed:clear==null?null:()=>s.command(clear),icon:const Icon(Icons.link_off)),
      IconButton(tooltip:avsMessage822(context,'gui.fa4becaebb955e7d'),onPressed:parent==null?null:()=>s.select(parent,false),icon:const Icon(Icons.arrow_upward)),
      IconButton(tooltip:avsMessage822(context,'gui.bdd5aadf2f510f0f'),onPressed:children.isEmpty?null:()=>s.command({'op':'select','ids':children}),icon:const Icon(Icons.arrow_downward)),
      if(parent!=null)Text(avsFormat822(context,'format.c452029803f0d404',{'v1': (byId[parent]?['name'] ?? parent).toString()}),style:Theme.of(context).textTheme.labelSmall),
    ]);
  }
}
/// Existing project selection, revision, visibility, history and file references.
class ScenePosePanel extends StatefulWidget{
  const ScenePosePanel({super.key,required this.folder,required this.models,this.compact=false,this.physicsOnly=false});
  final String folder;final List<Json> models;final bool compact,physicsOnly;
  @override State<ScenePosePanel> createState()=>_ScenePosePanelState();
}
class _ScenePosePanelState extends State<ScenePosePanel>{
  bool relative=false, keyFields846=false;
  Future<void> group(DockServices s,List<Json> selected)async{
    final revision=s.snapshot['revision'],folder=widget.folder,ids=[for(final n in selected)n['id']];
    var operation='move_x',amount='1',pivot='median';var local=false;final cursor=folderSceneCursor(s.transfers.node(folder)).map((v)=>v.toString()).toList();
    final result=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,change)=>AlertDialog(title: Text(avsMessage822(context,'gui.0bc4c0e7653eaebe')),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
      DropdownButton<String>(isExpanded:true,value:operation,items:[for(final item in const [('move_x','X移動'),('move_y','Y移動'),('move_z','Z移動'),('rotate_x','X軸回転 (°)'),('rotate_y','Y軸回転 (°)'),('rotate_z','Z軸回転 (°)'),('scale_x','X軸拡縮 (倍率)'),('scale_y','Y軸拡縮 (倍率)'),('scale_z','Z軸拡縮 (倍率)'),('scale_uniform','均等拡縮 (倍率)')])DropdownMenuItem(value:item.$1,child:Text(item.$2))],onChanged:(v){if(v!=null)change(()=>operation=v);}),
      DropdownButton<String>(isExpanded:true,value:pivot,items:[for(final item in const [('median','中央値'),('bounds','バウンディングボックス中心'),('individual','個別原点'),('cursor','3Dカーソル座標')])DropdownMenuItem(value:item.$1,child:Text(item.$2))],onChanged:(v){if(v!=null)change(()=>pivot=v);}),
      if(pivot=='cursor')Row(children:[for(var i=0;i<3;i++)Expanded(child:Builder(builder:(_){final axis=i;return TextFormField(key:ValueKey('cursor$axis'),initialValue:cursor[axis],decoration:InputDecoration(labelText:'XYZ'[axis]),keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true),onChanged:(v)=>cursor[axis]=v);}))]),
      SwitchListTile(dense:true,title: Text(avsMessage822(context,'gui.9a57c84cb3509781')),value:local,onChanged:(v)=>change(()=>local=v)),
      TextFormField(initialValue:amount,decoration: InputDecoration(labelText:avsMessage822(context,'gui.f808261b0143e215')),keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true),onChanged:(v)=>amount=v),
       Text(avsMessage822(context,'gui.fb4f135127f3ea13'),style:TextStyle(fontSize:11))])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.27c55bf4ef6632d4')))])));
    if(!mounted||result!=true)return;final current=DockServices.of(context),n=double.tryParse(amount),c=cursor.map(double.tryParse).toList();
    if(current.snapshot['revision']!=revision||current.folderFocus('scene')!=folder||!current.writable||current.playing||jsonEncode(current.snapshot['selection'])!=jsonEncode(s.snapshot['selection']))return;
    if(n==null||!n.isFinite||c.any((v)=>v==null||!v.isFinite)){ScaffoldMessenger.of(context).showSnackBar( SnackBar(content:Text(avsMessage822(context,'gui.6c7b43b08f065af9'))));return;}
    current.command({'op':'transform_scene_group','folder':folder,'ids':ids,'operation':operation,'amount':n,'pivot':pivot,'cursor':c.cast<double>(),'local':local,'expected_revision':revision});
  }
  @override Widget build(BuildContext context){
    final s=DockServices.of(context),ids=(s.snapshot['selection'] as List?)??[],selected=[for(final id in ids) ...widget.models.where((n)=>n['id']==id)];
    final editable=selected.isNotEmpty&&s.writable&&!s.playing&&!s.busy&&selected.every((n)=>s.transfers.editable(n['id'] as String));
    final keyTrack=selected.length==1?sceneKeyTrack846(s.snapshot['project'] as Json? ?? const {},selected.single['id'] as String):null;
    final evaluated=selected.length==1?scenePose(evaluatedSceneModels(s.snapshot,selected).single):null;
    final keyed=editable&&sceneKeyCommand846(s.snapshot,keyTrack,evaluated,remove:false)!=null;
    final editKey=keyFields846&&keyed;
    final physicsBodies=<RigidSubject877>[];
    if(selected.isNotEmpty&&selected.length<=16){
      for(final item in evaluatedSceneModels(s.snapshot,selected)){
        final id=item['id'] as String;
        final track=sceneKeyTrack846(s.snapshot['project'] as Json? ?? const {},id);
        if(track!=null&&track.sourceAt(s.snapshot['tick'] as int)!=null&&
            ((s.snapshot['preview'] as List?)??[]).any((p)=>p['id']==id)){
          physicsBodies.add(RigidSubject877(selected.firstWhere((n)=>n['id']==id),track,scenePose(item)));
        }
      }
    }

    void setLock(String field,int axis){
      final now=DockServices.of(context);
      if(!editable||now.snapshot['revision']!=s.snapshot['revision']||now.folderFocus('scene')!=widget.folder||
          !now.writable||now.playing||now.busy||jsonEncode(now.snapshot['selection'])!=jsonEncode(ids))return;
      now.command({'op':'set_scene_manual_lock880','folder':widget.folder,'ids':ids,'channel':field,'axis':axis,
        'locked':!selected.every((n)=>sceneManualLock880(n,field,axis)),'expected_revision':s.snapshot['revision']});
    }
    void commit(String field,int axis,String text){final v=double.tryParse(text);
      if(v==null||!editable||!editKey&&selected.every((n)=>sceneManualLock880(n,field,axis)))return;try{final current=DockServices.of(context);if(current.snapshot['revision']!=s.snapshot['revision']||current.folderFocus('scene')!=widget.folder||jsonEncode(current.snapshot['selection'])!=jsonEncode(ids))throw StateError('選択・編集対象が変更されました');if(editKey){
      if(current.snapshot['tick']!=s.snapshot['tick'])throw StateError('再生位置が変更されました');
      final vec=List<double>.of(evaluated![field] as List<double>);vec[axis]=v;
      final cmd=sceneKeyCommand846(current.snapshot,keyTrack,{...evaluated,field:vec},remove:false);
      if(cmd!=null)current.command(cmd);
    }else{current.command(scenePoseCommand(widget.folder,s.snapshot['revision'] as int,selected,field,axis,v,relative:relative));}}catch(e){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}}
    final canShowBake=physicsBodies.isNotEmpty&&physicsBodies.length==selected.length;
    Widget bakePanel()=>SceneRigidBakePanel872(folder:widget.folder,
        node:physicsBodies.first.node,track:physicsBodies.first.track,pose:physicsBodies.first.pose,
        enabled:editable,models:widget.models,worldVertex:sceneVertexWorld,extraBodies:physicsBodies.skip(1).toList());
    if(widget.physicsOnly)return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      if(selected.length==1&&keyTrack!=null)
        SceneRigidProperties883(folder:widget.folder,node:selected.single,enabled:editable),
      if(canShowBake)bakePanel() else  Padding(padding:EdgeInsets.all(10),
        child:Text(avsMessage822(context,'gui.d88483f2c9947237'))),
    ]);
    return ExpansionTile(title: Text(avsMessage822(context,'gui.bd98a56c6b9cf0f3')),initiallyExpanded:true,children:[Text(avsFormat822(context,'format.e1a4c836c0b57610',{'v1': (selected.length).toString()})), Text(avsMessage822(context,'gui.70c38cadc3b0eb25'),style:TextStyle(fontSize:11)),if(!widget.compact)...[SceneParentControls(folder:widget.folder),SceneSnapCollectionPanel(folder:widget.folder,models:widget.models,selected:selected),if(selected.length>1)BatchMeshPanel(folder:widget.folder,models:selected)],if(selected.length==1)SwitchListTile(dense:true,key:const ValueKey('scene-key-fields-846'),title: Text(avsMessage822(context,'gui.ca160ef02714679f')),subtitle: Text(avsMessage822(context,'gui.9c0022d301a72e1b')),value:editKey,onChanged:keyed?(v)=>setState(()=>keyFields846=v):null),
      if(!editKey)SwitchListTile(dense:true,title: Text(avsMessage822(context,'gui.a947e772f03d4eea')),value:relative,onChanged:(v)=>setState(()=>relative=v)),for(final field in ['location','rotation','scale'])...[
      Align(alignment:Alignment.centerLeft,child:Text(switch(field){'location'=>avsMessage822(context,'gui.7f48581461d06a60'),'rotation'=>avsMessage822(context,'gui.38f62df4ca60969f'),_=>avsMessage822(context,'gui.b6d780e2c6873ab3')})),
      Row(children:[for(var i=0;i<3;i++)Expanded(child:Builder(builder:(ctx){
       final axis=i,locked=selected.isNotEmpty&&selected.every((n)=>sceneManualLock880(n,field,axis));
       final some=selected.any((n)=>sceneManualLock880(n,field,axis));
       final value=selected.isEmpty?null:((editKey?evaluated!:scenePose(selected.first))[field] as List<double>)[axis];final mixed=selected.length>1&&value!=null&&selected.any((n)=>(scenePose(n)[field] as List<double>)[axis]!=value);return Row(children:[Expanded(child:TextFormField(key:ValueKey((field,axis,s.snapshot['revision'],jsonEncode(ids),relative,editKey?s.snapshot['tick']:null)),enabled:editable&&(editKey||!locked),initialValue:relative&&!editKey?'0':mixed||value==null?'':value.toStringAsFixed(3),decoration:InputDecoration(labelText:'XYZ'[axis],hintText:mixed?avsMessage822(context,'gui.363ab9dab381a80d'):null,filled:true,border:InputBorder.none),keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true),onFieldSubmitted:(v)=>commit(field,axis,v))),
       SizedBox(width:30,child:IconButton(key:ValueKey(('axis-lock880',field,axis)),padding:EdgeInsets.zero,
        tooltip:'${'XYZ'[axis]} ${locked?avsMessage822(context,'gui.95f17aa318612597'):some?avsMessage822(context,'gui.c5c52ccba87a91a6'):avsMessage822(context,'gui.9ae2746898fe80a0')}',
        onPressed:editable?()=>setLock(field,axis):null,
        icon:Icon(locked?Icons.lock_outline:some?Icons.lock_clock:Icons.lock_open_outlined,size:15)))]);
      }))])],
      if(!widget.compact&&canShowBake)bakePanel(),
      if(selected.any((n)=>sceneManualLockMask880(n)!=0)) Text(avsMessage822(context,'gui.afcd29e673b9a808'),style:TextStyle(fontSize:11)),
      ExpansionTile(title: Text(avsMessage822(context,'gui.27106db9f27b2f0c')),children:[
         Text(avsMessage822(context,'gui.47f4aa096b353457')),
        for(final (field,label,icon) in sceneClearItems879)ListTile(key:ValueKey(('scene-clear879',field)),dense:true,
          leading:Icon(icon),title:Text(label),enabled:editable,onTap:editable?()=>sceneClearSelected879(s,widget.folder,field):null),
      ]),
      FilledButton.tonal(onPressed:editable?()=>group(s,selected):null,child: Text(avsMessage822(context,'gui.7ac649626219b968'))),
      if(widget.compact)...[SceneParentControls(folder:widget.folder),SceneSnapCollectionPanel(folder:widget.folder,models:widget.models,selected:selected),if(selected.length>1)BatchMeshPanel(folder:widget.folder,models:selected)],
      if(selected.length==1)...[SceneRelativeKeyControl(node:selected.single,enabled:editable),if(sceneParentId(selected.single)!=null&&!sceneRelativeKeys(selected.single))SwitchListTile(dense:true,title: Text(avsMessage822(context,'gui.e722d0df07fadc01')),subtitle: Text(avsMessage822(context,'gui.26134e9a5e07c035')),value:selected.single['legacy'] is Map&&selected.single['legacy']['scene_parent_animation_v1']==true,onChanged:editable?(v)=>s.command({'op':'set_scene_parent_animation','id':selected.single['id'],'enabled':v,'expected_revision':s.snapshot['revision']}):null),SceneEaseControl(node:selected.single,enabled:editable),ScenePoseCurveEditor(node:selected.single,enabled:editable),Text(avsMessage822(context,'gui.515bfb697a00933a'),style:Theme.of(context).textTheme.labelSmall),Text(avsFormat822(context,'format.2955116b9a57ecc1',{'v1': ((scenePose(evaluatedSceneModels(s.snapshot, selected).single)['location'] as List).map((v) => (v as num).toStringAsFixed(2)).join(', ')).toString()})),Wrap(children:[FilledButton.tonal(onPressed:editable&&((s.snapshot['preview'] as List?)??[]).any((v)=>v['id']==selected.single['id'])?()=>s.command({'op':'set_scene_pose_key','id':selected.single['id'],'pose':scenePose(selected.single),'expected_revision':s.snapshot['revision'],'expected_tick':s.snapshot['tick']}):null,child: Text(avsMessage822(context,'gui.eed776ba031063c1'))),TextButton(onPressed:editable&&((s.snapshot['preview'] as List?)??[]).any((v)=>v['id']==selected.single['id'])?()=>s.command({'op':'set_scene_pose_key','id':selected.single['id'],'pose':null,'expected_revision':s.snapshot['revision'],'expected_tick':s.snapshot['tick']}):null,child: Text(avsMessage822(context,'gui.11bb82797c772958')))])],OutlinedButton(onPressed:editable?(){s.command({'op':'set_scene_poses','folder':widget.folder,'expected_revision':s.snapshot['revision'],'edits':[for(final n in selected){'id':n['id'],'pose':scenePose({})}]});}:null,child: Text(avsMessage822(context,'gui.6b71bbde0c93053b')))]);
  }
}

/// The existing placement is referenced by all collection paths. No new media or clips.
List<String> sceneMemberships(Json node){final legacy=node['legacy'];final raw=legacy is Map?legacy['scene_collections_v1']:null;return raw is List?raw.cast<String>().toList():['Collection'];}
List<String> sceneHidden(Json? node){final legacy=node?['legacy'];final raw=legacy is Map?legacy['scene_hidden_collections_v1']:null;return raw is List?raw.cast<String>().toList():[];}
class SceneCollectionDrag{const SceneCollectionDrag(this.folder,this.revision,this.id);final String folder,id;final int revision;}
Json sceneViewLayers(Json? root){final legacy=root?['legacy'],raw=legacy is Map?legacy['scene_view_layers_v1']:null;return raw is Map?Map<String,dynamic>.from(raw):{'active':0,'layers':[{'name':'View Layer','hidden':sceneHidden(root),'render_hidden':sceneHidden(root)}]};}
class SceneSnapCollectionPanel extends StatelessWidget{
 const SceneSnapCollectionPanel({super.key,required this.folder,required this.models,required this.selected});
 final String folder;final List<Json> models,selected;
 @override Widget build(BuildContext context){
  final s=DockServices.of(context),rev=s.snapshot['revision'],ids=selected.map((n)=>n['id']).toList(),root=s.transfers.node(folder);
  final writable=s.writable&&!s.playing&&!s.busy&&s.transfers.editable(folder),editable=writable&&selected.isNotEmpty&&selected.every((n)=>s.transfers.editable(n['id'] as String));
  final view=sceneViewLayers(root),layers=(view['layers'] as List).cast<Json>(),index=view['active'] as int,layer=layers[index];final hidden=(layer['hidden'] as List).cast<String>(),renderHidden=(layer['render_hidden'] as List).cast<String>(),paths=<String>{...hidden,...renderHidden};final registry=root?['legacy'];final explicit=registry is Map&&registry['scene_collections_registry_v1'] is List?(registry['scene_collections_registry_v1'] as List).cast<String>():<String>[];for(final path in [...explicit,...models.expand(sceneMemberships)]){final parts=path.split('/');for(var i=1;i<=parts.length;i++)paths.add(parts.take(i).join('/'));}
  final sorted=paths.toList()..sort();
  void send(Json command){final current=DockServices.of(context);if(current.snapshot['revision']==rev&&current.folderFocus('scene')==folder&&current.writable&&!current.playing&&!current.busy)current.command({...command,'folder':folder,'expected_revision':rev});}
  Future<void> editPaths([String mode='replace'])async{
   var value=mode=='replace'?(selected.isEmpty?'Collection':sceneMemberships(selected.first).join('\n')):'';
   final next=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.d0c66908b104c495')),content:TextFormField(initialValue:value,maxLines:5,decoration: InputDecoration(helperText:avsMessage822(context,'gui.93c998b460a36572')),onChanged:(v)=>value=v),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,value),child: Text(avsMessage822(context,'gui.26f3161d96c7ddfc')))]));
   if(!context.mounted||next==null)return;
   final list=next.split('\n').map((v)=>v.trim()).where((v)=>v.isNotEmpty).toSet().toList();if(list.isEmpty)return;send({'op':'set_scene_memberships','ids':ids,'paths':list,'mode':mode});
  }
  Future<void> nameLayer(String action)async{var name=action=='rename'?layer['name'] as String:'View Layer ${layers.length+1}';final result=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title:Text(action=='add'?avsMessage822(context,'gui.ccf2713fbb5f3fb1'):avsMessage822(context,'gui.360fd02d88462703')),content:TextFormField(initialValue:name,onChanged:(v)=>name=v),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,name),child: Text(avsMessage822(context,'gui.26f3161d96c7ddfc')))]));if(context.mounted&&result!=null)send({'op':'edit_scene_view_layer','action':action,'name':result});}
  Future<void> editCollection(String action,[String path=''])async{
   var value=action=='rename'?path:'';
   final next=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title:Text(action=='create'?avsMessage822(context,'gui.75f7a267c38fcb32'):avsMessage822(context,'gui.78033fd14c1969dd')),content:TextFormField(initialValue:value,autofocus:true,onChanged:(v)=>value=v),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,value.trim()),child: Text(avsMessage822(context,'gui.26f3161d96c7ddfc')))]));
   if(context.mounted&&next!=null&&next.isNotEmpty)send({'op':'edit_scene_collection','action':action,'path':action=='create'?next:path,'next':next});
  }
  bool objectHidden(Json n,bool render){final legacy=n['legacy'];return legacy is Map&&legacy[render?'scene_object_render_hidden_v1':'scene_object_view_hidden_v1']==true;}
  Widget objectVisibility(Json n,bool render)=>IconButton(tooltip:render?avsMessage822(context,'gui.49c8ad400eba3a19'):avsMessage822(context,'gui.f80570ead5f45faa'),onPressed:writable&&s.transfers.editable(n['id'] as String)?()=>send({'op':'set_scene_object_visibility','ids':[n['id']],'visible':objectHidden(n,render),'render':render}):null,icon:Icon(render?(objectHidden(n,render)?Icons.videocam_off_outlined:Icons.videocam_outlined):(objectHidden(n,render)?Icons.visibility_off_outlined:Icons.visibility_outlined)));
  Widget collectionRow(String path)=>DragTarget<SceneCollectionDrag>(onWillAcceptWithDetails:(d)=>writable&&d.data.folder==folder&&d.data.revision==rev&&s.transfers.editable(d.data.id),onAcceptWithDetails:(d)=>send({'op':'set_scene_memberships','ids':[d.data.id],'paths':[path],'mode':'add'}),builder:(ctx,candidates,rejected)=>ColoredBox(color:candidates.isEmpty?Colors.transparent:Theme.of(ctx).colorScheme.primaryContainer,child:Row(children:[Expanded(child:CheckboxListTile(dense:true,title:Text(path),value:!hidden.contains(path),onChanged:writable?(v){final next=hidden.toSet();if(v==true){next.remove(path);}else{next.add(path);}send({'op':'set_scene_layer_mask','paths':next.toList(),'render':false});}:null)),IconButton(tooltip:renderHidden.contains(path)?avsMessage822(context,'gui.75a9bd7713d0174e'):avsMessage822(context,'gui.af0824e095eb4fd3'),onPressed:writable?(){final next=renderHidden.toSet();if(!next.remove(path))next.add(path);send({'op':'set_scene_layer_mask','paths':next.toList(),'render':true});}:null,icon:Icon(renderHidden.contains(path)?Icons.videocam_off_outlined:Icons.videocam_outlined)),IconButton(tooltip:avsMessage822(context,'gui.c11678927602f635'),onPressed:editable?()=>send({'op':'set_scene_memberships','ids':ids,'paths':[path],'mode':'add'}):null,icon:const Icon(Icons.link)),IconButton(tooltip:avsMessage822(context,'gui.395ed0be7f2496d8'),onPressed:editable?()=>send({'op':'set_scene_memberships','ids':ids,'paths':[path],'mode':'remove'}):null,icon:const Icon(Icons.link_off)),PopupMenuButton<String>(enabled:writable,onSelected:(v){if(v=='rename'){editCollection('rename',path);}else{send({'op':'edit_scene_collection','action':'delete','path':path});}},itemBuilder:(_)=> [PopupMenuItem(value:'rename',child:Text(avsMessage822(context,'gui.435583ce7beb29b4'))),PopupMenuItem(value:'delete',child:Text(avsMessage822(context,'gui.9e76ddd33ef9424d')))])])));
  return Column(children:[ExpansionTile(title: Text(avsMessage822(context,'gui.c5a5c7f326ef3815')),children:[for(final item in const [('cursor_origin','カーソル → 原点'),('cursor_selection','カーソル → 選択物の中心'),('cursor_active','カーソル → アクティブ'),('selection_cursor','選択物 → カーソル'),('selection_cursor_offset','選択物 → カーソル（間隔維持）')])ListTile(dense:true,title:Text(item.$2),enabled:writable&&(item.$1=='cursor_origin'||editable),onTap:writable&&(item.$1=='cursor_origin'||editable)?()=>send({'op':'set_scene_snap','ids':ids,'operation':item.$1}):null)]),ExpansionTile(title: Text(avsMessage822(context,'gui.ea896189a41bc45e')),children:[Wrap(crossAxisAlignment:WrapCrossAlignment.center,children:[DropdownButton<int>(value:index,items:[for(var i=0;i<layers.length;i++)DropdownMenuItem(value:i,child:Text(layers[i]['name'] as String))],onChanged:writable?(v){if(v!=null)send({'op':'edit_scene_view_layer','action':'switch','index':v});}:null),IconButton(tooltip:avsMessage822(context,'gui.ccf2713fbb5f3fb1'),onPressed:writable?()=>nameLayer('add'):null,icon:const Icon(Icons.add)),IconButton(tooltip:avsMessage822(context,'gui.95148ed21f9e6423'),onPressed:writable?()=>nameLayer('rename'):null,icon:const Icon(Icons.edit)),IconButton(tooltip:avsMessage822(context,'gui.3f930e76389f7190'),onPressed:writable&&layers.length>1?()=>send({'op':'edit_scene_view_layer','action':'remove'}):null,icon:const Icon(Icons.delete_outline))]),for(final n in models)Draggable<SceneCollectionDrag>(data:SceneCollectionDrag(folder,rev as int,n['id'] as String),maxSimultaneousDrags:writable&&s.transfers.editable(n['id'] as String)?1:0,feedback:Material(child:Chip(label:Text('${n['name']}'))),child:ListTile(dense:true,leading:const Icon(Icons.drag_indicator),title:Text('${n['name']}'),subtitle:Text(sceneMemberships(n).join(' / ')),trailing:Row(mainAxisSize:MainAxisSize.min,children:[objectVisibility(n,false),objectVisibility(n,true)]),onTap:()=>s.select(n['id'] as String,false))),Wrap(children:[TextButton(onPressed:writable?()=>editCollection('create'):null,child: Text(avsMessage822(context,'gui.53245325762eb8bc'))),TextButton(onPressed:editable?()=>editPaths():null,child: Text(avsMessage822(context,'gui.863d2f8f8cfc452a'))),TextButton(onPressed:editable?()=>editPaths('add'):null,child: Text(avsMessage822(context,'gui.3006f78261c816fd'))),TextButton(onPressed:editable?()=>editPaths('remove'):null,child: Text(avsMessage822(context,'gui.64edc4d60d4b226b')))]),for(final path in sorted)collectionRow(path), Text(avsMessage822(context,'gui.58276dfe0f97f7ee'),style:TextStyle(fontSize:11))])]);
 }
}
bool sceneRelativeKeys(Json n)=>n['legacy'] is Map&&n['legacy']['scene_relative_bind_v1'] is Map;
class SceneRelativeKeyControl extends StatelessWidget{const SceneRelativeKeyControl({super.key,required this.node,required this.enabled});final Json node;final bool enabled;
 @override Widget build(BuildContext context){final s=DockServices.of(context),relative=sceneRelativeKeys(node),legacy=node['legacy'],keys=legacy is Map?legacy['scene_pose_keys_v1']:null;return SwitchListTile(dense:true,title: Text(avsMessage822(context,'gui.e2520f68ec5bf437')),subtitle:Text(relative?avsMessage822(context,'gui.2b4cc8091feaddac'):avsMessage822(context,'gui.ce216d67f3e9ebdb')),value:relative,onChanged:enabled&&(sceneParentId(node)!=null||relative)&&(keys is! List||keys.isEmpty)?(v)=>s.command({'op':'set_scene_relative_key_space','id':node['id'],'enabled':v,'expected_revision':s.snapshot['revision']}):null);}
}
double sceneBezierProgress(List<double> h,double t){if(t<=0)return 0;if(t>=1)return 1;double cubic(double a,double b,double u){final v=1-u;return 3*v*v*u*a+3*v*u*u*b+u*u*u;}double lo=0,hi=1;for(var i=0;i<32;i++){final u=(lo+hi)*.5;if(cubic(h[0],h[2],u)<t){lo=u;}else{hi=u;}}return cubic(h[1],h[3],(lo+hi)*.5);}
class SceneBezierPainter extends CustomPainter{SceneBezierPainter(this.h,this.color);final List<double> h;final Color color;
 @override void paint(Canvas c,Size s){Offset at(double x,double y)=>Offset(10+x*(s.width-20),s.height-10-y*(s.height-20));final a=at(0,0),b=at(h[0],h[1]),d=at(h[2],h[3]),e=at(1,1);c.drawLine(a,b,Paint()..color=color.withValues(alpha:.5));c.drawLine(e,d,Paint()..color=color.withValues(alpha:.5));c.drawPath(Path()..moveTo(a.dx,a.dy)..cubicTo(b.dx,b.dy,d.dx,d.dy,e.dx,e.dy),Paint()..color=color..strokeWidth=2..style=PaintingStyle.stroke);for(final p in [b,d])c.drawCircle(p,6,Paint()..color=color);}
 @override bool shouldRepaint(covariant SceneBezierPainter old)=>old.h!=h||old.color!=color;
}
class SceneEaseControl extends StatelessWidget{
 const SceneEaseControl({super.key,required this.node,required this.enabled});final Json node;final bool enabled;
 @override Widget build(BuildContext context){final s=DockServices.of(context),legacy=node['legacy'];final keys=legacy is Map&&legacy['scene_pose_keys_v1'] is List?legacy['scene_pose_keys_v1'] as List:const [];return Column(children:[if(keys.isNotEmpty)Text(avsFormat822(context,'format.4379f8fc0aa1d1f0',{'v1': (keys.length).toString()})),Wrap(children:[for(final item in const [('linear','直線'),('step','ステップ'),('ease-in','加速'),('ease-out','減速'),('ease-in-out','滑らか')])TextButton(onPressed:enabled&&keys.isNotEmpty?()=>s.command({'op':'set_scene_pose_ease','id':node['id'],'ease':item.$1,'expected_revision':s.snapshot['revision'],'expected_tick':s.snapshot['tick']}):null,child:Text(item.$2))])]);}
}

class PoseCurvePainter extends CustomPainter{
 PoseCurvePainter(this.keys,this.field,this.axis,this.color);final List<Json> keys;final String field;final int axis;final Color color;
 double progress(String ease,double t)=>switch(ease){'step'=>t>=1?1:0,'ease-in'=>t*t,'ease-out'=>1-(1-t)*(1-t),'ease-in-out'=>t*t*(3-2*t),_=>t};
 double value(Json key)=>(key['pose'][field][axis] as num).toDouble();
 @override void paint(Canvas canvas,Size size){if(keys.isEmpty||size.width<=16||size.height<=16)return;final low=field=='rotation'?-360.0:keys.map(value).reduce(math.min),high=field=='rotation'?360.0:keys.map(value).reduce(math.max),start=(keys.first['tick'] as num).toDouble(),end=(keys.last['tick'] as num).toDouble();
 Offset point(double tick,double v)=>Offset(8+(tick-start)/math.max(1.0,end-start)*(size.width-16),size.height-8-(v-low)/math.max(1e-8,high-low)*(size.height-16));
 final line=Paint()..color=color..strokeWidth=2..style=PaintingStyle.stroke;for(var i=0;i+1<keys.length;i++){final a=keys[i],b=keys[i+1],t0=(a['tick'] as num).toDouble(),t1=(b['tick'] as num).toDouble(),v0=value(a),v1=value(b);final path=Path();for(var j=0;j<=48;j++){final t=j/48,e=a['bezier'] is List?sceneBezierProgress((a['bezier'] as List).map((v)=>(v as num).toDouble()).toList(),t):progress(a['ease'] as String? ??'linear',t);final d=field=='rotation'?((v1-v0+180)%360)-180:v1-v0;final v=field=='rotation'?((v0+d*e+180)%360)-180:v0+d*e;final p=point(t0+(t1-t0)*t,v);if(j==0){path.moveTo(p.dx,p.dy);}else{path.lineTo(p.dx,p.dy);}}canvas.drawPath(path,line);}
 for(final k in keys){canvas.drawCircle(point((k['tick'] as num).toDouble(),value(k)),3,Paint()..color=color);}}
 @override bool shouldRepaint(covariant PoseCurvePainter old)=>old.keys!=keys||old.field!=field||old.axis!=axis||old.color!=color;
}
class ScenePoseCurveEditor extends StatefulWidget{const ScenePoseCurveEditor({super.key,required this.node,required this.enabled});final Json node;final bool enabled;@override State<ScenePoseCurveEditor> createState()=>_ScenePoseCurveEditorState();}
class _ScenePoseCurveEditorState extends State<ScenePoseCurveEditor>{String field='location';int axis=0;
 Future<void> editKey(Json key)async{final s=DockServices.of(context),rev=s.snapshot['revision'],id=widget.node['id'];var tick='${key['tick']}',ease=key['bezier'] is List?'bezier':key['ease'] as String? ??'linear';var h=key['bezier'] is List?(key['bezier'] as List).map((v)=>(v as num).toDouble()).toList():<double>[.25,.1,.75,.9];var handle=0;final pose=Map<String,dynamic>.from(jsonDecode(jsonEncode(key['pose'])) as Map);final text={for(final f in ['location','rotation','scale'])f:List<String>.generate(3,(i)=>'${pose[f][i]}')};
 final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,change)=>AlertDialog(title: Text(avsMessage822(context,'gui.4ff050523792317a')),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[TextFormField(initialValue:tick,decoration: InputDecoration(labelText:avsMessage822(context,'gui.3e2c0d293dbeeea7')),keyboardType:TextInputType.number,onChanged:(v)=>tick=v),for(final f in ['location','rotation','scale'])Row(children:[for(var i=0;i<3;i++)Expanded(child:Builder(builder:(_){final j=i;return TextFormField(initialValue:text[f]![j],decoration:InputDecoration(labelText:'$f ${'XYZ'[j]}'),keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true),onChanged:(v)=>text[f]![j]=v);}))]),DropdownButton<String>(value:ease,items:[for(final e in ['linear','step','ease-in','ease-out','ease-in-out','bezier'])DropdownMenuItem(value:e,child:Text(e))],onChanged:(v){if(v!=null)change(()=>ease=v);}),if(ease=='bezier')... [ Text(avsMessage822(context,'gui.b202837d780e6526')),SizedBox(height:140,width:300,child:LayoutBuilder(builder:(ctx,limits){Offset at(int i)=>Offset(10+h[i*2]*(limits.maxWidth-20),limits.maxHeight-10-h[i*2+1]*(limits.maxHeight-20));return GestureDetector(behavior:HitTestBehavior.opaque,onPanStart:(d){handle=(d.localPosition-at(0)).distance<=(d.localPosition-at(1)).distance?0:1;},onPanUpdate:(d){final x=((d.localPosition.dx-10)/math.max(1.0,limits.maxWidth-20)).clamp(0.0,1.0).toDouble(),y=((limits.maxHeight-10-d.localPosition.dy)/math.max(1.0,limits.maxHeight-20)).clamp(0.0,1.0).toDouble();change((){final next=List<double>.of(h);next[handle*2]=handle==0?math.min(x,h[2]):math.max(x,h[0]);next[handle*2+1]=y;h=next;});},child:CustomPaint(painter:SceneBezierPainter(h,Theme.of(ctx).colorScheme.primary)));})),Text('(${h[0].toStringAsFixed(2)}, ${h[1].toStringAsFixed(2)}) / (${h[2].toStringAsFixed(2)}, ${h[3].toStringAsFixed(2)})')]])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.26f3161d96c7ddfc')))])));
 if(!mounted||ok!=true)return;final now=DockServices.of(context),t=int.tryParse(tick);if(now.snapshot['revision']!=rev||widget.node['id']!=id||!widget.enabled||!now.writable||now.playing||now.busy)return;try{if(t==null)throw const FormatException('時刻不正');for(final f in text.keys){final list=text[f]!.map(double.parse).toList();if(list.any((v)=>!v.isFinite))throw const FormatException('数値不正');pose[f]=list;}now.command({'op':'edit_scene_pose_key','id':id,'old_tick':key['tick'],'new_tick':t,'pose':pose,'ease':ease=='bezier'?'linear':ease,'bezier':ease=='bezier'?h:null,'expected_revision':rev});}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}}
 @override Widget build(BuildContext context){final legacy=widget.node['legacy'],raw=legacy is Map?legacy['scene_pose_keys_v1']:null;final keys=raw is List?raw.cast<Json>():<Json>[];return ExpansionTile(title: Text(avsMessage822(context,'gui.73a1d7b407a616ee')),children:[Wrap(children:[DropdownButton<String>(value:field,items: [DropdownMenuItem(value:'location',child:Text(avsMessage822(context,'gui.7f48581461d06a60'))),DropdownMenuItem(value:'rotation',child:Text(avsMessage822(context,'gui.cef4c03cb8fd26ec'))),DropdownMenuItem(value:'scale',child:Text(avsMessage822(context,'gui.b6d780e2c6873ab3')))],onChanged:(v){if(v!=null)setState(()=>field=v);}),DropdownButton<int>(value:axis,items:[for(var i=0;i<3;i++)DropdownMenuItem(value:i,child:Text('XYZ'[i]))],onChanged:(v){if(v!=null)setState(()=>axis=v);})]),SizedBox(height:110,width:double.infinity,child:ClipRect(child:CustomPaint(painter:PoseCurvePainter(keys,field,axis,Theme.of(context).colorScheme.primary)))),if(keys.isEmpty) Text(avsMessage822(context,'gui.248a0b3097731ed8')),for(final key in keys)ListTile(dense:true,title:Text('${key['tick']} tick'),subtitle:Text('${(key['pose'][field][axis] as num).toStringAsFixed(3)} / ${key['bezier']!=null?'bezier':key['ease']??'linear'}'),trailing:IconButton(tooltip:avsMessage822(context,'gui.e84e46eaa217c7fa'),onPressed:widget.enabled?()=>editKey(key):null,icon:const Icon(Icons.edit))) ]);}
}

/// Scene render settings live on the common timeline folder, not a new project.
List<double> folderSceneCursor(Json? root){final legacy=root?['legacy'];final value=legacy is Map?legacy['scene_cursor_v1']:null;return value is List&&value.length==3?value.map((v)=>(v as num).toDouble()).toList():[0.0,0.0,0.0];}
List<Json> defaultExtraLights()=>List.generate(7,(_)=>{'rotation':[0.0,0.0,0.0],'strength':0.0,'color':[1.0,1.0,1.0],'kind':'directional','location':[0.0,0.0,0.0],'size':4.0,'power':700.0});
Json defaultSceneRender()=>{'location':[0.0,-6.0,3.0],'rotation':[63.434948822922,0.0,0.0],'perspective':true,'fov':60.0,'ortho_scale':6.0,'near':.05,'far':1000.0,'light_rotation':[35.0,-25.0,0.0],'light_strength':1.0,'ambient':.25,'shadow_strength':0.0,'hdr_strength':0.0,'hdr_yaw':0.0,'extra_lights':defaultExtraLights()};
List<Json> evaluatedSceneModels(Json snapshot,List<Json> models,{bool render=false}){final poses={for(final v in ((snapshot[render?'scene_render_preview':'preview'] as List?)??[]))if(v['scene_pose'] is Map)v['id']:v};return [for(final n in models)if(poses.containsKey(n['id'])){...n,if(poses[n['id']]['source_time']!=null)'shape_time853':poses[n['id']]['source_time'],'legacy':{...(n['legacy'] is Map? n['legacy'] as Map : const {}),'scene_pose_v1':poses[n['id']]['scene_pose']}}else n];}
List<Json> folderSceneCameras(Json? root){
 final bank=root?['legacy'] is Map?(root!['legacy'] as Map)['scene_camera_bank_v1']:null;
 final current=folderSceneRender(root);
 if(bank is! Map||bank['cameras'] is! List)return [{'name':'Camera','settings':current,'active':true}];
 return [for(final v in bank['cameras'] as List) if(v is Map) {'name':v['name'],'settings':v['name']==bank['active']?current:v['settings'],'active':v['name']==bank['active']}];
}
Json folderSceneRender(Json? root){final legacy=root?['legacy'];final value=legacy is Map?legacy['scene_render_v1']:null;return value is Map?{...defaultSceneRender(),...Map<String,dynamic>.from(jsonDecode(jsonEncode(value)) as Map)}:defaultSceneRender();}
/// Output properties belong to the scene folder, never the selected camera.
class SceneOutputSettings {
 const SceneOutputSettings(this.width,this.height,this.percentage);
 final int width,height,percentage;
 static const defaults=SceneOutputSettings(960,540,100);
 static SceneOutputSettings fromNode(Json? root){final legacy=root?['legacy'];final raw=legacy is Map?legacy['scene_output_v1']:null;
  if(raw is! Map)return defaults;final w=raw['width'],h=raw['height'],p=raw['percentage'];
  if(w is! int||h is! int||p is! int||w<1||w>1920||h<1||h>1920||p<1||p>100)return defaults;return SceneOutputSettings(w,h,p);}
 (int,int) dimensions({bool preview=false}){final w=math.max(1,(width*percentage+50)~/100),h=math.max(1,(height*percentage+50)~/100),m=math.max(w,h);return preview&&m>960?(math.max(1,(w*960+m~/2)~/m),math.max(1,(h*960+m~/2)~/m)):(w,h);}
 Json toJson()=>{'width':width,'height':height,'percentage':percentage};
}
class SceneOutputPanel extends StatelessWidget {
 const SceneOutputPanel({super.key,required this.folder});final String folder;
 @override Widget build(BuildContext context){final s=DockServices.of(context),value=SceneOutputSettings.fromNode(s.transfers.node(folder)),rev=s.snapshot['revision'],size=value.dimensions();final enabled=s.writable&&!s.playing&&!s.busy&&s.transfers.editable(folder);
  void commit(SceneOutputSettings next){final now=DockServices.of(context);if(!enabled||!now.writable||now.playing||now.busy||now.folderFocus('scene')!=folder||now.snapshot['revision']!=rev||!now.transfers.editable(folder))return;now.command({'op':'set_scene_output','folder':folder,'settings':next.toJson(),'expected_revision':rev});}
  Widget field(String label,int v,int max,ValueChanged<int> update)=>TextFormField(key:ValueKey((label,folder,rev,v)),initialValue:'$v',enabled:enabled,keyboardType:TextInputType.number,decoration:InputDecoration(labelText:label,filled:true,border:InputBorder.none),onFieldSubmitted:(text){final n=int.tryParse(text);if(n==null||n<1||n>max){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(avsFormat822(context,'format.3aec8f5ca5e8f239',{'v1': (max).toString()}))));return;}update(n);});
  return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Row(children:[ Expanded(child:Text(avsMessage822(context,'gui.6279a0692695a566'),style:TextStyle(fontWeight:FontWeight.bold))),PopupMenuButton<(int,int)>(tooltip:avsMessage822(context,'gui.5bb21a4192d92fdd'),enabled:enabled,icon:const Icon(Icons.list,size:18),onSelected:(v)=>commit(SceneOutputSettings(v.$1,v.$2,value.percentage)),itemBuilder:(_)=>[for(final p in const [(960,540),(1280,720),(1920,1080),(1080,1080),(1080,1920)])PopupMenuItem(value:p,child:Text('${p.$1} × ${p.$2}'))])]),
   field('解像度 X',value.width,1920,(v)=>commit(SceneOutputSettings(v,value.height,value.percentage))),field('解像度 Y',value.height,1920,(v)=>commit(SceneOutputSettings(value.width,v,value.percentage))),field('倍率 (%)',value.percentage,100,(v)=>commit(SceneOutputSettings(value.width,value.height,v))),Text(avsFormat822(context,'format.25d205bbf64179e3',{'v1': (size.$1).toString(), 'v2': (size.$2).toString()})),const Divider(), Text(avsMessage822(context,'gui.c005071407da49c7')),FilledButton.tonalIcon(onPressed:enabled?()=>renderSceneCamera(context,s.snapshot,folder):null,icon:const Icon(Icons.image_outlined),label: Text(avsMessage822(context,'gui.25b02d7b34549a53')))]);
 }
}
GpuFrameSpec? cameraSceneSpec(Json snapshot,String? folder,{bool render=false,Json? cameraOverride}){
 if(folder==null)return null;final p=(snapshot['project'] as Json?) ?? {};final nodes=((p['nodes'] as List?)??[]).cast<Json>(),assets=((p['assets'] as List?)??[]).cast<Json>();
 final roots=nodes.where((n)=>n['id']==folder);if(roots.isEmpty)return null;
 final active=((snapshot[render?'scene_render_preview':'preview'] as List?)??[]).map((v)=>v['id']).toSet();
 final size=SceneOutputSettings.fromNode(roots.first).dimensions(preview:!render);
 return sceneGpuSpec(evaluatedSceneModels(snapshot,modelingFolderMeshes(nodes,assets,folder).where((n)=>active.contains(n['id'])).toList(),render:render),[],snapshot['revision'] as int,0,0,1,material:true,camera:cameraOverride??folderSceneRender(roots.first),width:size.$1,height:size.$2);
}
Future<void> renderSceneCamera(BuildContext context,Json snapshot,String? folder)async{
 final spec=cameraSceneSpec(snapshot,folder,render:true);if(spec==null){ScaffoldMessenger.of(context).showSnackBar( SnackBar(content:Text(avsMessage822(context,'gui.c7b35e1dcbe27b70'))));return;}
 await showGpuSpec(context,spec,sceneCamera:true);
}
class SceneRenderPanel extends StatelessWidget{
 const SceneRenderPanel({super.key,required this.folder,this.section,this.cameraName});final String folder;final String? section,cameraName;
 @override Widget build(BuildContext context){final s=DockServices.of(context),root=s.transfers.node(folder),value=cameraName==null?folderSceneRender(root):Map<String,dynamic>.from(folderSceneCameras(root).firstWhere((v)=>v['name']==cameraName,orElse:()=>folderSceneCameras(root).first)['settings'] as Map);final enabled=root!=null&&s.writable&&!s.playing&&s.transfers.editable(folder);
 void commit(Json next){final current=DockServices.of(context);if(current.snapshot['revision']!=s.snapshot['revision']||current.folderFocus('scene')!=folder||!enabled||!current.writable||current.playing)return;current.command({'op':cameraName==null?'set_scene_render':'edit_scene_camera','folder':folder,'settings':next,if(cameraName!=null)...{'name':cameraName,'action':'update'},'expected_revision':s.snapshot['revision']});}
 Widget number(String label,double value,double min,double max,ValueChanged<double> update)=>TextFormField(key:ValueKey((label,s.snapshot['revision'],folder)),enabled:enabled,initialValue:value.toStringAsFixed(3),decoration:InputDecoration(labelText:label,filled:true,border:InputBorder.none),keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true),onFieldSubmitted:(text){final n=double.tryParse(text);if(n==null||!n.isFinite||n<min||n>max){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$label: $min〜$max')));return;}update(n);});
 Widget vector(String field,String label,double min,double max)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label),Row(children:[for(var i=0;i<3;i++)Expanded(child:Builder(builder:(_){final axis=i;return number('$label ${'XYZ'[axis]}',(value[field][axis] as num).toDouble(),min,max,(v){final a=List<num>.from(value[field] as List);a[axis]=v;commit({...value,field:a});});}))])]);
 Widget scalar(String field,String label,double min,double max)=>number(label,(value[field] as num).toDouble(),min,max,(v)=>commit({...value,field:v}));
 return ExpansionTile(key:ValueKey(section),initiallyExpanded:section!=null,title:Text(section=='camera'?avsMessage822(context,'gui.741deb2ffd4eed99'):section=='world'?avsMessage822(context,'gui.9f540adb86fdb8eb'):section!=null?avsMessage822(context,'gui.6cb2a974799d3c7a'):avsMessage822(context,'gui.68778f2942aa9f01')),children:[if(section==null)...[SceneRenderPresetPanel(folder:folder),SwitchListTile(title: Text(avsMessage822(context,'gui.7c3f8e339470c159')),subtitle: Text(avsMessage822(context,'gui.0e0f1c26b96e45b9')),value:root?['legacy'] is Map&&(root!['legacy'] as Map)['scene_camera_composite_v1']==true,onChanged:enabled?(v)=>s.command({'op':'set_scene_composite','folder':folder,'enabled':v,'expected_revision':s.snapshot['revision']}):null),Row(children:[for(var i=0;i<3;i++)Expanded(child:Builder(builder:(_){final axis=i;final cursor=folderSceneCursor(root);return number('カーソル ${'XYZ'[axis]}',cursor[axis],-1000,1000,(v){cursor[axis]=v;final current=DockServices.of(context);if(current.snapshot['revision']==s.snapshot['revision']&&current.folderFocus('scene')==folder)current.command({'op':'set_scene_cursor','folder':folder,'cursor':cursor,'expected_revision':s.snapshot['revision']});});}))])],if(section==null||section=='camera')...[vector('location','カメラ位置',-1000,1000),vector('rotation','カメラ回転 (°)',-360,360),SwitchListTile(title: Text(avsMessage822(context,'gui.c807035723475bc3')),value:value['perspective']==true,onChanged:enabled?(v)=>commit({...value,'perspective':v}):null),if(value['perspective']==true)scalar('fov','水平画角 (°)',5,150)else scalar('ortho_scale','平行投影幅',.1,1000),scalar('near','近クリップ',.01,100),scalar('far','遠クリップ',.1,10000)],if(section==null||section=='light')...[vector('light_rotation','平行光回転 (°)',-360,360),scalar('light_strength','直接光強度',0,4)],for(var i=0;i<7;i++)if(section==null||section=='light:$i')Builder(builder:(_){final index=i,lights=(value['extra_lights'] as List).cast<Json>();final light={...defaultExtraLights()[index],...lights[index]};final kind=light['kind'] as String;void update(Json next){final copy=List<Json>.of(lights);copy[index]=next;commit({...value,'extra_lights':copy});}return ExpansionTile(initiallyExpanded:section=='light:$index',title:Text(avsFormat822(context,'format.ffb71bb3c92bafad',{'v1': (index + 1).toString()})),subtitle:Text((light['strength'] as num)>0?avsMessage822(context,'gui.c9051992753747b7'):avsMessage822(context,'gui.ca5805d04da7ce4c')),children:[DropdownButton<String>(value:kind,items: [DropdownMenuItem(value:'directional',child:Text(avsMessage822(context,'gui.b188bf5be74b8aca'))),DropdownMenuItem(value:'area',child:Text(avsMessage822(context,'gui.53f2701d803bee9e'))),DropdownMenuItem(value:'point',child:Text(avsMessage822(context,'gui.488a2e5a325074e2')))],onChanged:enabled?(v){if(v!=null)update({...light,'kind':v});}:null),if(kind!='directional')number('光量 ${index+2}',(light['power'] as num).toDouble(),0,400000,(v)=>update({...light,'power':v})),if(kind=='area')number('サイズ ${index+2}',(light['size'] as num).toDouble(),.01,1000,(v)=>update({...light,'size':v})),number('強度 ${index+2}',(light['strength'] as num).toDouble(),0,4,(v)=>update({...light,'strength':v})),for(final field in ['rotation','color',if(kind!='directional')'location'])Row(children:[for(var j=0;j<3;j++)Expanded(child:Builder(builder:(_){final axis=j;return number('${index+2} ${field=="color"?"RGB"[axis]:"XYZ"[axis]} ${field=="rotation"?"回転":field=="location"?"位置":"色"}',(light[field][axis] as num).toDouble(),field=='location'?-1000:field=='rotation'?-360:0,field=='location'?1000:field=='rotation'?360:1,(v){final a=List<num>.from(light[field] as List);a[axis]=v;update({...light,field:a});});}))])]);}),if(section==null||section=='world')...[scalar('ambient','環境光',0,1),scalar('shadow_strength','シーン影の強さ',0,1),scalar('hdr_strength','HDR間接光（先頭のHDR付き表示素材）',0,4),scalar('hdr_yaw','HDR回転（カメラ相対）',-180,180),if(section==null)OutlinedButton(onPressed:enabled?()=>commit(defaultSceneRender()):null,child: Text(avsMessage822(context,'gui.acc42b1619ca988d'))),FilledButton.tonalIcon(onPressed:!s.playing&&!s.busy?()=>renderSceneCamera(context,s.snapshot,folder):null,icon:const Icon(Icons.camera_alt_outlined),label: Text(avsMessage822(context,'gui.07ab0fc83921efcf'))), Text(avsMessage822(context,'gui.644041176482c7d0'),style:TextStyle(fontSize:11))]]);
 }
}
/// Use the existing serial GPU render/release path. Scene data is only a frame
/// request derived from the project; no additional scene store or edit history.
GpuFrameSpec? sceneGpuSpec(List<Json> models,List selection,int revision,double yaw,double pitch,double zoom,{bool material=false,Json? camera,Json? lighting,Json? viewFit,int width=960,int height=540}){
  if(models.isEmpty||models.length>32)return null;
  final scene={'objects':[for(final n in models){'path':n['path'],'pose':scenePose(n),'selected':selection.contains(n['id']),if(n['shape_time853']!=null)'shape_time853':n['shape_time853']}],'yaw':yaw,'pitch':pitch,'zoom':zoom,'material':material,if(camera!=null)'camera':camera,if(lighting!=null)'lighting':lighting,if(viewFit!=null&&camera==null)'view_fit':viewFit};
  final request=jsonEncode({'width':width,'height':height,'layers':[],'scene':scene,'revision':revision});return GpuFrameSpec(request,width,height,request,request);
}
/// Camera navigation in Blender display/world axes. The original scene settings
/// remain immutable; only camera fields change. Core owns the committed history.
Json navigateSceneCamera(Json base,List<double> cursor,Offset delta,double width,{bool pan=false,double wheel=0}){
  if(!delta.dx.isFinite||!delta.dy.isFinite||!width.isFinite||width<=0||!wheel.isFinite||delta==Offset.zero&&wheel==0)return base;
  final loc=(base['location'] as List).map((v)=>(v as num).toDouble()).toList(),rot=(base['rotation'] as List).map((v)=>(v as num).toDouble()).toList();
  final back=_sceneRotate([0,0,1],rot),relative=List<double>.generate(3,(i)=>loc[i]-cursor[i]);
  final distance=List.generate(3,(i)=>relative[i]*back[i]).reduce((a,b)=>a+b).clamp(.1,1000.0).toDouble();
  final perspective=base['perspective']==true;
  double bounded(double v)=>v.clamp(-1000.0,1000.0).toDouble();
  double wrap(double v)=>(v+180)%360-180;
  if(wheel!=0){
    final factor=math.exp((wheel*.002).clamp(-3.0,3.0));
    if(!perspective)return {...base,'ortho_scale':((base['ortho_scale'] as num)*factor).clamp(.1,1000.0).toDouble()};
    final movement=(distance*factor).clamp(.1,1000.0)-distance;
    return {...base,'location':List<double>.generate(3,(i)=>bounded(loc[i]+back[i]*movement))};
  }
  if(pan){
    final span=perspective?2*distance*math.tan((base['fov'] as num)*math.pi/360):(base['ortho_scale'] as num).toDouble();
    final move=_sceneRotate([-delta.dx*span/width,delta.dy*span/width,0],rot);
    return {...base,'location':List<double>.generate(3,(i)=>bounded(loc[i]+move[i]))};
  }
  // World Z orbit and local X orbit (Rz Ry Rx), preserving the view-axis pivot.
  final next=[wrap(rot[0]+delta.dy*.35),wrap(rot[1]),wrap(rot[2]-delta.dx*.35)];
  final newBack=_sceneRotate([0,0,1],next);
  return {...base,'rotation':next,'location':List<double>.generate(3,(i)=>bounded(loc[i]-back[i]*distance+newBack[i]*distance))};
}

Json cameraNavigationCommand(String folder,String cameraName,int revision,Json settings)=>{'op':'edit_scene_camera','folder':folder,'name':cameraName,'action':'update','settings':settings,'expected_revision':revision};

Future<void> previewSceneCamera932(BuildContext context,Json snapshot,String? folder,{Json? camera})async{
  final spec=cameraSceneSpec(snapshot,folder,cameraOverride:camera);
  if(spec==null){ScaffoldMessenger.of(context).showSnackBar( SnackBar(content:Text(avsMessage822(context,'gui.c7b35e1dcbe27b70'))));return;}
  await showGpuSpec(context,spec,sceneCamera:true);
}
Future<void> exportFolderScene932(BuildContext context,DockServices s,String folder)async{
    final active=((s.snapshot['preview'] as List?)??[]).map((v)=>v['id']).toSet();
    final models=evaluatedSceneModels(s.snapshot,modelingFolderMeshes(s.items('nodes'),s.items('assets'),folder).where((n)=>active.contains(n['id'])).toList());
    if(models.isEmpty){ScaffoldMessenger.of(context).showSnackBar( SnackBar(content:Text(avsMessage822(context,'gui.0bff96c7cda8561c'))));return;}
    try{final original={for(final n in s.items('nodes'))n['id']:n};final rate=s.snapshot['project']['tick_rate'] as int;final root=s.transfers.node(folder),legacy=root?['legacy'];final presets=legacy is Map&&legacy['scene_render_presets_v1'] is List?(legacy['scene_render_presets_v1'] as List).cast<Json>():<Json>[];await saveSceneGlb(context,[for(final n in models){...n,'avs_snapshot_pose':scenePose(original[n['id']]??n),'avs_tick_rate':rate}],folderSceneRender(root),cameraPresets:presets);}
    catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}
  }
Future<void> importFolderScene932(BuildContext context,DockServices s,String folder)async{
    final rev=s.snapshot['revision'];Directory? dir;var committed=false;
    try{final file=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'シーンGLB',extensions:['glb'])]);if(file==null)return;if(await file.length()>SceneGlb.maxBytes)throw const FormatException('シーンGLB容量上限');final scene=await SceneGlb.decodeScene(await file.readAsBytes(),fallbackSettings:folderSceneRender(s.transfers.node(folder)));final parent=Directory('${(await applicationDataRoot()).path}/assets');await parent.create(recursive:true);dir=await parent.createTemp('scene-glb-');final entries=<Json>[];var i=0;
      for(final model in (scene['models'] as List).cast<Json>()){final output=File('${dir.path}/${i++}.avsm');await output.writeAsString(jsonEncode(model['document']),flush:true);final entry=Map<String,dynamic>.of(model)..remove('document');entries.add({...entry,'path':output.path});}
      if(!context.mounted)return;final now=DockServices.of(context);if(now.snapshot['revision']!=rev||now.folderFocus('scene')!=folder||!now.writable||now.playing||now.busy)throw StateError('取り込み先が変更されました');now.execute({'op':'import_scene_meshes','folder':folder,'entries':entries,'settings':scene['settings'],'camera_presets':scene['camera_presets']??[],'expected_revision':rev});committed=true;
    }catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}finally{if(!committed&&dir!=null&&await dir.exists())await dir.delete(recursive:true);}
  }
class SceneRenderPresetPanel extends StatelessWidget{
 const SceneRenderPresetPanel({super.key,required this.folder});final String folder;
 @override Widget build(BuildContext context){final s=DockServices.of(context),root=s.transfers.node(folder),legacy=root?['legacy'];final list=legacy is Map&&legacy['scene_render_presets_v1'] is List?legacy['scene_render_presets_v1'] as List:const [];final enabled=s.writable&&!s.playing&&!s.busy&&s.transfers.editable(folder);
 void send(String name,String action){final now=DockServices.of(context);if(now.snapshot['revision']==s.snapshot['revision']&&now.folderFocus('scene')==folder&&now.writable&&!now.playing&&!now.busy)now.command({'op':'edit_scene_render_preset','folder':folder,'name':name,'action':action,'expected_revision':s.snapshot['revision']});}
 Future<void> save()async{var name='';final result=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.ad73146c8ae676f7')),content:TextField(autofocus:true,onChanged:(v)=>name=v),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,name.trim()),child: Text(avsMessage822(context,'gui.80b89d5ebaad6bbf')))]));if(context.mounted&&result!=null&&result.isNotEmpty)send(result,'save');}
 return ExpansionTile(title: Text(avsMessage822(context,'gui.dee7b2ce35eb2748')),children:[TextButton(onPressed:enabled?save:null,child: Text(avsMessage822(context,'gui.f82451748689fccc'))),for(final item in list)Wrap(crossAxisAlignment:WrapCrossAlignment.center,children:[Text('${item['name']}'),IconButton(tooltip:avsMessage822(context,'gui.4b686214d336caa5'),onPressed:enabled?()=>send(item['name'] as String,'load_camera'):null,icon:const Icon(Icons.videocam_outlined)),IconButton(tooltip:avsMessage822(context,'gui.c71fbc15ff422cf8'),onPressed:enabled?()=>send(item['name'] as String,'load_light'):null,icon:const Icon(Icons.lightbulb_outline)),IconButton(tooltip:avsMessage822(context,'gui.8deafb711f09a3a2'),onPressed:enabled?()=>send(item['name'] as String,'delete'):null,icon:const Icon(Icons.delete_outline))]), Text(avsMessage822(context,'gui.c53bdbcc7465c527'),style:TextStyle(fontSize:11))]);}
}
/// StudioModelingPose451.EditAllGroup456 / EditWorld: one world-space
/// center for all selected vertices, and inverse transform back into each asset.
List<double> _sceneRotate(List<double> point,List<double> angles,{bool inverse=false}){
 final v=List<double>.of(point);for(final a in inverse?[2,1,0]:[0,1,2]){final rad=angles[a]*math.pi/180*(inverse?-1:1),b=(a+1)%3,c=(a+2)%3,x=v[b],y=v[c];v[b]=x*math.cos(rad)-y*math.sin(rad);v[c]=x*math.sin(rad)+y*math.cos(rad);}return v;
}
List<double> sceneVertexWorld(Json model,MeshDocument doc,List<double> vertex){
 final p=doc.transform(vertex),pose=scenePose(model),loc=pose['location'] as List<double>,scale=pose['scale'] as List<double>,rot=pose['rotation'] as List<double>;
 final display=[p[0],-p[2],p[1]];final q=_sceneRotate(List.generate(3,(i)=>display[i]*scale[i]),rot);return List.generate(3,(i)=>q[i]+loc[i]);
}
List<double> sceneVertexLocal(Json model,MeshDocument doc,List<double> world){
 final pose=scenePose(model),loc=pose['location'] as List<double>,scale=pose['scale'] as List<double>,rot=pose['rotation'] as List<double>;
 final q=_sceneRotate(List.generate(3,(i)=>world[i]-loc[i]),rot,inverse:true);for(var i=0;i<3;i++)q[i]/=scale[i];final p=_sceneRotate([q[0],q[2],-q[1]],doc.rotation,inverse:true);return List.generate(3,(i)=>p[i]/doc.scale[i]);
}
List<MeshDocument> sceneWorldBatchTransform(List<(Json,MeshDocument,Set<int>)> group,String op,int axis,double amount,{String pivot='median',List<double> cursor=const [0,0,0]}){
 if(group.isEmpty||axis<0||axis>2||!amount.isFinite||!['move','rotate','scale'].contains(op)||op=='scale'&&amount<=0)throw const FormatException('複数メッシュ変形の入力不正');
 final points=<List<double>>[];for(final (model,doc,ids) in group){if(ids.isEmpty||ids.any((i)=>i<0||i>=doc.vertices.length))throw const FormatException('選択頂点不正');for(final i in ids)points.add(sceneVertexWorld(model,doc,doc.vertices[i]));}
 final center=pivot=='cursor'?cursor:pivot=='bounds'?List<double>.generate(3,(a)=>(points.map((p)=>p[a]).reduce(math.min)+points.map((p)=>p[a]).reduce(math.max))/2):List<double>.generate(3,(a)=>points.fold<double>(0,(v,p)=>v+p[a])/points.length);
 return [for(final (model,doc,ids) in group)doc.geometry([for(var i=0;i<doc.vertices.length;i++)if(ids.contains(i))sceneVertexLocal(model,doc,(){final p=sceneVertexWorld(model,doc,doc.vertices[i]);if(op=='move'){p[axis]+=amount;}else if(op=='scale'){p[axis]=center[axis]+(p[axis]-center[axis])*amount;}else{final angles=List<double>.filled(3,0);angles[axis]=amount;final q=_sceneRotate(List.generate(3,(a)=>p[a]-center[a]),angles);for(var a=0;a<3;a++)p[a]=center[a]+q[a];}return p;}())else List<double>.of(doc.vertices[i])],doc.faces)];
}
class BatchMeshPanel extends StatefulWidget{
 const BatchMeshPanel({super.key,required this.folder,required this.models,this.directMode,this.directSelection=const {}});final String folder;final List<Json> models;final MeshMode? directMode;final Map<String,Set<int>> directSelection;
 @override State<BatchMeshPanel> createState()=>_BatchMeshPanelState();
}
/// Bounded per-mesh element selection. Blank means all; IDs are zero-based.
/// The batch is prepared before Core receives its single atomic command.
Set<int> batchMeshElements(String text,int count){
 if(count<=0)throw const FormatException('編集要素なし');
 if(text.trim().isEmpty)return {for(var i=0;i<count;i++)i};
 final result=<int>{};
 for(final token in text.trim().split(RegExp(r'[\s,]+'))){final pair=token.split('-');final a=int.tryParse(pair.first),b=pair.length==2?int.tryParse(pair.last):a;
 if(pair.length>2||a==null||b==null||a<0||b<a||b>=count)throw const FormatException('要素番号範囲不正');for(var i=a;i<=b;i++)result.add(i);}
 return result;
}
class _BatchMeshPanelState extends State<BatchMeshPanel>{
 bool busy=false;int axis=0;String amount='0.1',operation='move',pivot='median';MeshMode mode=MeshMode.vertex;
 final elementText=<String,String>{};
 @override void didUpdateWidget(covariant BatchMeshPanel oldWidget){super.didUpdateWidget(oldWidget);if(oldWidget.folder!=widget.folder){elementText.clear();return;}final previous={for(final m in oldWidget.models)m['id']:m['path']},current={for(final m in widget.models)m['id']:m['path']};elementText.removeWhere((id,_)=>!current.containsKey(id)||previous[id]!=current[id]);}
 Future<void> apply()async{final s=DockServices.of(context),rev=s.snapshot['revision'],folder=widget.folder,models=List<Json>.of(widget.models),v=operation=='subdivide'?1.0:double.tryParse(amount),a=axis,op=operation,selectionMode=widget.directMode??mode,centerMode=pivot,cursor=folderSceneCursor(s.transfers.node(folder)),selections=Map<String,String>.of(elementText),direct={for(final e in widget.directSelection.entries)e.key:Set<int>.of(e.value)};
 if(v==null||!v.isFinite||models.isEmpty||models.length>32)return;setState(()=>busy=true);Directory? dir;var committed=false;
 try{final parent=Directory('${(await applicationDataRoot()).path}/assets');await parent.create(recursive:true);dir=await parent.createTemp('batch-mesh-');final edits=<Json>[],prepared=<(Json,MeshDocument,Set<int>,Set<int>)>[];for(var i=0;i<models.length;i++){
 final model=models[i],file=File(model['path'] as String);if(await file.length()>MeshDocument.maxBytes)throw const FormatException('AVSMサイズ上限');final doc=MeshDocument.parse(jsonDecode(await file.readAsString()));if(doc.hasModifiers||doc.skin!=null||doc.curveRecipe!=null)throw const FormatException('モディファイア・スキン・カーブを含む一括編集は未対応');
 final count=selectionMode==MeshMode.vertex?doc.vertices.length:selectionMode==MeshMode.edge?doc.edges.length:doc.faces.length;
 final ids=widget.directMode==null?batchMeshElements(selections[model['id']]??'',count):direct[model['id']]??<int>{};if(ids.isEmpty||ids.any((i)=>i<0||i>=count))throw const FormatException('選択要素が変更されました');final vertices=doc.selectionVertices(selectionMode,ids);
 prepared.add((model,doc,ids,vertices));}
 final transformed=['move','rotate','scale'].contains(op)?sceneWorldBatchTransform([for(final item in prepared)(item.$1,item.$2,item.$4)],op,a,v,pivot:centerMode,cursor:cursor):null;
 for(var i=0;i<prepared.length;i++){final (model,doc,ids,_)=prepared[i];final logicalIds=doc.logicalFaces==null?ids:{for(final group in doc.logicalFaces!)if(group.any(ids.contains))...group};
 final next=switch(op){'inset'=>doc.insetFaces(ids,v),'extrude'=>doc.logicalFaces!=null?doc.logicalTopology.extrudeRegion(logicalIds,v):ids.length==1?doc.extrude(ids.single,v):throw const FormatException('論理面のないメッシュは単一面押し出しのみ'),'subdivide'=>doc.subdivideFaces(ids),_=>transformed![i]};
 final output=File('${dir.path}/$i.avsm');await output.writeAsString(jsonEncode(next.toJson()),flush:true);edits.add({'id':model['id'],'path':output.path});}
 if(!mounted)return;final now=DockServices.of(context);if(now.snapshot['revision']!=rev||now.folderFocus('scene')!=folder||!now.writable||now.playing||now.busy||jsonEncode(now.snapshot['selection'])!=jsonEncode(s.snapshot['selection']))throw StateError('編集対象が変更されました');now.execute({'op':'replace_mesh_placements','folder':folder,'edits':edits,'expected_revision':rev});committed=true;
 }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}finally{if(!committed&&dir!=null&&await dir.exists())await dir.delete(recursive:true);if(mounted)setState(()=>busy=false);}}
 @override Widget build(BuildContext context){final s=DockServices.of(context),enabled=!busy&&s.writable&&!s.playing&&!s.busy&&widget.models.isNotEmpty&&widget.models.every((n)=>s.transfers.editable(n['id'] as String));final faceOp=['inset','extrude','subdivide'].contains(operation),effectiveMode=widget.directMode??mode;
 return ExpansionTile(title: Text(avsMessage822(context,'gui.5d06e4506d677e5e')),children:[Text(widget.directMode==null?avsFormat822(context,'format.32567da229cc5f5b',{'v1': (widget.models.length).toString()}):avsFormat822(context,'format.57b83337d4262da7',{'v1': (widget.models.length).toString()})),if(widget.directMode==null)DropdownButton<MeshMode>(value:mode,items: [DropdownMenuItem(value:MeshMode.vertex,child:Text(avsMessage822(context,'gui.0788b266a04a6027'))),DropdownMenuItem(value:MeshMode.edge,child:Text(avsMessage822(context,'gui.c6774cb8ddf2485d'))),DropdownMenuItem(value:MeshMode.face,child:Text(avsMessage822(context,'gui.2a1c0e481cf5a264')))],onChanged:enabled?(v){if(v!=null)setState((){mode=v;operation='move';elementText.clear();});}:null),
 if(widget.directMode!=null)for(final n in widget.models)Text(avsFormat822(context,'format.9619f2acc03f2547',{'v1': (n['name']).toString(), 'v2': (widget.directSelection[n['id']]?.length ?? 0).toString()})),if(widget.directMode==null)for(final n in widget.models)TextFormField(key:ValueKey('${widget.folder}:${mode.name}:${n['id']}:${n['path']}'),initialValue:elementText[n['id']]??'',enabled:enabled,onChanged:(v)=>elementText[n['id'] as String]=v,decoration:InputDecoration(labelText:avsFormat822(context,'format.52578c0e7fa18915',{'v1': (n['name'] ?? n['id']).toString()}))),
 DropdownButton<String>(value:operation,items:[for(final pair in [('move','移動'),('rotate','回転'),('scale','軸別拡縮'),if(effectiveMode==MeshMode.face)...[('inset','インセット'),('extrude','押し出し'),('subdivide','面分割')]])DropdownMenuItem(value:pair.$1,child:Text(pair.$2))],onChanged:enabled?(v){if(v!=null)setState(()=>operation=v);}:null),
 if(!faceOp)DropdownButton<String>(value:pivot,items: [DropdownMenuItem(value:'median',child:Text(avsMessage822(context,'gui.d04ab45961e76557'))),DropdownMenuItem(value:'bounds',child:Text(avsMessage822(context,'gui.e69427e6d0bb8bf2'))),DropdownMenuItem(value:'cursor',child:Text(avsMessage822(context,'gui.1f58f2c462494509')))],onChanged:enabled?(v){if(v!=null)setState(()=>pivot=v);}:null),
 if(!faceOp)DropdownButton<int>(value:axis,items:[for(var i=0;i<3;i++)DropdownMenuItem(value:i,child:Text('XYZ'[i]))],onChanged:enabled?(v){if(v!=null)setState(()=>axis=v);}:null),
 if(operation!='subdivide')TextFormField(initialValue:amount,enabled:enabled,onChanged:(v)=>amount=v,decoration:InputDecoration(labelText:operation=='rotate'?avsMessage822(context,'gui.0534470aa43510af'):operation=='scale'?avsMessage822(context,'gui.3072c2b88154c8df'):avsMessage822(context,'gui.6bf54b4e8e3fa670')),keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true)),FilledButton.tonal(onPressed:enabled?apply:null,child: Text(avsMessage822(context,'gui.d56b60fae86d28d5'))), Text(avsMessage822(context,'gui.8af74128b3b6c2d8'),style:TextStyle(fontSize:11))]);}
}
