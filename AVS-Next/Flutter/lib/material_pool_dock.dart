import 'workspace_shortcuts.dart';
import 'material_context_menu.dart';
import 'package:flutter/services.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'core.dart';
import 'dock_services.dart';
import 'dock_transfer.dart';
import 'folder_asset_catalog.dart';
import 'workspace_profile.dart';

Widget buildMaterialPoolDock(String placement)=>const MaterialPoolDock();
Widget buildGeneralPoolDock(String placement)=>const MaterialPoolDock(generic:true);
const semanticFields=['Label','Description','Mood','Usage','Tags','Source'];
Map assetMetadata(Json a)=>a['legacy'] is Map?a['legacy'] as Map:const {};
String? poolAudioFormat(Json a){final m=assetMetadata(a),channels=m['audio_source_channels'],rate=m['audio_sample_rate'],bits=m['audio_valid_bits'];if(a['kind']!='audio'||channels is! num||rate is! num)return null;return '${channels.toInt()} ch · ${(rate/1000).toStringAsFixed(rate%1000==0?0:1)} kHz${bits is num?' · ${bits.toInt()} bit':''}${channels>2?' → ステレオ再生':''}';}
bool poolIsLabeled(Json a)=>assetMetadata(a)['Labeled']==true;
bool poolIsGeneral(Json a)=>poolIsLabeled(a)&&assetMetadata(a)['GeneralPurpose']==true;
bool semanticPoolMatch(Json a,String query)=>poolNameMatches(query,[a['name'],a['kind'],...semanticFields.map((k)=>assetMetadata(a)[k]),assetMetadata(a)['VisionDescription'],(a['path']?.toString()??'').split(RegExp(r'[/\\]')).last]);
bool poolAssetVisible(Json a){final m=assetMetadata(a);return m['PoolRemoved']!=true&&m['Origin']!='telop-preset'&&(m['ImageCandidateStateWin08']??'')=='';}
// Foundation RefreshLiveFolderPool531: hide leaves used only inside live folders.
Set<String> nestedOnlyAssetIds(List<Json> nodes){final inside=<String>{},outside=<String>{};for(final n in nodes){final id=n['asset'];if(id is String){(n['parent']==null?outside:inside).add(id);}}return inside.difference(outside);}

class MaterialPoolDock extends StatefulWidget {
 const MaterialPoolDock({super.key,this.generic=false});
 final bool generic;
 @override State<MaterialPoolDock> createState()=>_MaterialPoolDockState();
}
class _MaterialPoolDockState extends State<MaterialPoolDock> {
 final search=TextEditingController();
 String query='';
 @override void dispose(){search.dispose();super.dispose();}
 Future<void> editLabel(Json a,DockServices services,{bool forceGeneral=false}) async {
  final revision=services.snapshot['revision'];final meta=assetMetadata(a);
  final controllers=[for(final k in semanticFields)TextEditingController(text:(meta[k]??(k=='Label'?a['name']:'' )).toString())];
  var general=forceGeneral||meta['GeneralPurpose']==true;
  try{
   final result=await showDialog<Json>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setLocal)=>AlertDialog(title:const Text('素材の意味・用途を登録'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
    for(var i=0;i<controllers.length;i++)Padding(padding:const EdgeInsets.symmetric(vertical:4),child:TextField(controller:controllers[i],maxLength:i==0?160:2000,maxLines:i==1?3:1,decoration:InputDecoration(labelText:const ['ラベル（必須）','内容・特徴','雰囲気・ムード','用途','検索タグ','出典・ライセンス'][i],counterText:''))),
    CheckboxListTile(value:general,onChanged:forceGeneral?null:(v)=>setLocal(()=>general=v==true),title:const Text('汎用素材として登録'))])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('取消')),FilledButton(onPressed:(){if(controllers.first.text.trim().isEmpty)return;Navigator.pop(ctx,<String,dynamic>{'op':'set_asset_label','id':a['id'],'label':controllers[0].text,'description':controllers[1].text,'mood':controllers[2].text,'usage':controllers[3].text,'tags':controllers[4].text,'source':controllers[5].text,'generic':general,'expected_revision':revision});},child:const Text('登録'))])));
   if(mounted&&result!=null){final current=DockServices.of(context);if(current.writable)current.command(result);}
  }finally{for(final c in controllers)c.dispose();}
 }
 void setGeneral(Json a,DockServices s,bool value){if(!s.writable)return;if(value&&!poolIsLabeled(a)){editLabel(a,s,forceGeneral:true);return;}s.command({'op':'set_asset_generic','id':a['id'],'generic':value,'expected_revision':s.snapshot['revision']});}
 IconData kindIcon(Object? kind)=>switch(kind){'image'=>Icons.image_outlined,'video'=>Icons.movie_outlined,'audio'||'midi'=>Icons.audio_file_outlined,'model3d'=>Icons.view_in_ar,'vector'=>Icons.category_outlined,'text'=>Icons.text_fields,'folder'=>Icons.folder_outlined,_=>Icons.insert_drive_file_outlined};
 Widget tile({required String name,required IconData icon,required Widget menu,required Widget? thumbnail,required bool selected,required bool labeled,required VoidCallback onTap,VoidCallback? onOpen})=>Card.filled(clipBehavior:Clip.antiAlias,color:selected?Theme.of(context).colorScheme.secondaryContainer:null,child:InkWell(onTap:onTap,onDoubleTap:onOpen,child:Stack(children:[Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Expanded(child:thumbnail??Center(child:Icon(icon,size:32))),Padding(padding:const EdgeInsets.fromLTRB(5,2,22,4),child:Text(name,overflow:TextOverflow.ellipsis,maxLines:1,style:Theme.of(context).textTheme.labelSmall))]),Positioned(right:0,top:0,child:menu),if(labeled)const Positioned(right:3,bottom:3,child:Icon(Icons.check_circle,color:Colors.green,size:15))])));
 Future<void> poolMenu(PopupMenuButton<String> menu,Offset at)async{
   final rev=DockServices.of(context).snapshot['revision'];
   final action=await contextChoice(context,at,menu.itemBuilder(context));
   if(mounted&&action!=null&&DockServices.of(context).snapshot['revision']==rev)menu.onSelected?.call(action);
 }
 Widget poolTarget(PopupMenuButton<String> menu,Widget child,{VoidCallback? remove})=>Focus(onKeyEvent:(node,e){
   if(shortcutEventReservedForInput(e)||e.logicalKey!=LogicalKeyboardKey.delete)return KeyEventResult.ignored;
   if(e is KeyDownEvent&&remove!=null)remove();return KeyEventResult.handled;
 },child:Builder(builder:(ctx)=>GestureDetector(behavior:HitTestBehavior.deferToChild,onSecondaryTapUp:(d){Focus.of(ctx).requestFocus();poolMenu(menu,d.globalPosition);},onLongPressStart:(d){Focus.of(ctx).requestFocus();poolMenu(menu,d.globalPosition);},child:Listener(onPointerDown:(_)=>Focus.of(ctx).requestFocus(),child:child))));
 Future<void> removePool(Json a,int revision)async{
   final s=DockServices.of(context);if(!s.writable||s.snapshot['revision']!=revision)return;
   final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('素材プールから削除'),content:Text('「${a['name']}」の登録を削除します。既存のタイムライン配置と元ファイルは保持します。'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('取消')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('削除'))]));
   if(!mounted||yes!=true)return;final now=DockServices.of(context);if(now.writable&&now.snapshot['revision']==revision)now.command({'op':'remove_pool_asset','id':a['id'],'expected_revision':revision});
 }
 Widget assetTile(Json a,DockServices s){final id=a['id'] as String;final revision=s.snapshot['revision'] as int;final data=PoolAssetDrag(id,revision);final name=a['name'] as String;final path=a['path'] as String?;
  final menu=PopupMenuButton<String>(tooltip:'素材の操作',padding:EdgeInsets.zero,iconSize:18,onSelected:(v){if(v=='actions'){s.selectAsset(id);s.openDock?.call('素材固有キーフレーム');}if(v=='vision'){s.selectAsset(id);s.openDock?.call('資料画像検索');}if(v=='label')editLabel(a,s);if(v=='place')s.poolActions!.place(data);if(v=='repairMedia')s.poolActions?.repairMedia?.call(a);if(v=='general')setGeneral(a,s,!widget.generic);if(v=='delete')removePool(a,revision);if(v=='clear')s.command({'op':'clear_asset_label','id':id,'expected_revision':revision});},itemBuilder:(_)=>[if(s.openDock!=null)const PopupMenuItem(value:'actions',child:Text('素材固有キーフレーム')),if(['image','video'].contains(a['kind'])&&s.openDock!=null)PopupMenuItem(value:'vision',child:Text('${a['kind']=='video'?'動画':'画像'}内容解析${assetMetadata(a)['VisionDescription'] is String?'（保存済み）':''}')),PopupMenuItem(value:'label',enabled:s.writable,child:Text(poolIsLabeled(a)?'ラベル編集':'ラベル付け')),PopupMenuItem(value:'place',enabled:s.writable,child:const Text('タイムラインへ配置')),if(['audio','video'].contains(a['kind'])&&s.poolActions?.repairMedia!=null)PopupMenuItem(value:'repairMedia',enabled:s.writable,child:const Text('再生互換形式に修復')),PopupMenuItem(value:'general',enabled:s.writable,child:Text(widget.generic?'汎用素材から外す':'汎用素材に追加')),if(poolIsLabeled(a)&&!widget.generic)PopupMenuItem(value:'clear',enabled:s.writable,child:const Text('ラベル完了状態を解除')),const PopupMenuDivider(),contextItem('delete','素材プールから削除 (Delete)',Icons.delete_outline,enabled:s.writable)]);
  final thumb=a['kind']=='image'&&path!=null&&path.isNotEmpty&&!path.startsWith('avs-live://')?Image.file(File(path),fit:BoxFit.contain,cacheWidth:256,errorBuilder:(_,__,___)=>Center(child:Icon(kindIcon(a['kind']),size:32))):null;
  return Draggable<PoolAssetDrag>(data:data,maxSimultaneousDrags:s.writable?1:0,dragAnchorStrategy:pointerDragAnchorStrategy,feedback:Material(child:Chip(label:Text(name))),child:Tooltip(message:[name,if(poolAudioFormat(a)!=null)poolAudioFormat(a)!,if(assetMetadata(a)['hdr_to_sdr']==true)'HDR原本・SDRトーンマッピング',...([...semanticFields.skip(1),'VisionDescription'].map((k)=>assetMetadata(a)[k]).whereType<String>().where((v)=>v.isNotEmpty))].join('\n'),child:poolTarget(menu,tile(name:name,icon:kindIcon(a['kind']),menu:menu,thumbnail:thumb,selected:s.selectedAssetId==id,labeled:poolIsLabeled(a),onTap:()=>s.selectAsset(id)),remove:s.writable?()=>removePool(a,revision):null)));
 }
 Future<void> browseFolder(Json a,DockServices s,{required bool snapshot}) async {
  final id=a['id'] as String;final revision=s.snapshot['revision'] as int;
  final nodes=snapshot?(a['nodes'] as List).cast<Json>():s.items('nodes');
  final root=snapshot?a['root'] as String:id;var current=root;
  final byId={for(final n in nodes)n['id']:n};
  final data=snapshot?FolderAssetDrag(id,revision):HierarchyDrag(id,revision);
  final place=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setLocal)=>AlertDialog(title:Text(a['name'] as String),content:SizedBox(width:360,height:300,child:Column(children:[ListTile(dense:true,leading:const Icon(Icons.folder_outlined),title:Text(byId[current]?['name']?.toString()??'')),if(current!=root)ListTile(dense:true,leading:const Icon(Icons.arrow_upward),title:const Text('上へ'),onTap:()=>setLocal(()=>current=byId[current]?['parent'] as String? ??root)),Expanded(child:ListView(children:[for(final n in nodes.where((n)=>n['parent']==current))ListTile(dense:true,leading:Icon(n['asset']==null?Icons.folder_outlined:Icons.insert_drive_file_outlined),title:Text(n['name'] as String),onTap:n['asset']==null?()=>setLocal(()=>current=n['id'] as String):null)]))])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('閉じる')),if(snapshot)FilledButton(onPressed:s.writable?()=>Navigator.pop(ctx,true):null,child:const Text('タイムラインへ配置'))])));
  if(mounted&&place==true){final now=DockServices.of(context);if(now.writable&&data.validIn(now.snapshot))now.poolActions!.place(data);}
 }
 Widget folderTile(Json a,DockServices s,{required bool snapshot}){final id=a['id'] as String;final revision=s.snapshot['revision'] as int;final data=snapshot?FolderAssetDrag(id,revision):HierarchyDrag(id,revision);final name=a['name'] as String;
  final menu=PopupMenuButton<String>(tooltip:'フォルダーの操作',padding:EdgeInsets.zero,iconSize:18,onSelected:(v){if(v=='open')browseFolder(a,s,snapshot:snapshot);if(v=='place')s.poolActions!.place(data);if(v=='capture'&&data is HierarchyDrag)s.captureFolder(data);if(v=='rename')s.poolActions!.renameFolder(a,revision);if(v=='export')s.poolActions!.exportFolder(a);if(v=='deleteLive')s.command({'op':'delete','ids':[id],'expected_revision':revision});if(v=='delete')s.command({'op':'delete_folder_asset','id':id,'expected_revision':revision});},itemBuilder:(_)=>[const PopupMenuItem(value:'open',child:Text('フォルダーを開く')),if(snapshot)PopupMenuItem(value:'place',enabled:s.writable,child:const Text('タイムラインへ配置')),if(!snapshot)PopupMenuItem(value:'capture',enabled:s.writable&&s.transfers.canCapture(data as HierarchyDrag),child:const Text('フォルダーを素材として登録')),if(snapshot)...[PopupMenuItem(value:'rename',enabled:s.writable,child:const Text('名前を変更')),PopupMenuItem(value:'export',enabled:!s.busy,child:const Text('素材情報をファイルに保存')),PopupMenuItem(value:'delete',enabled:s.writable,child:const Text('登録を削除（配置は保持）'))]else contextItem('deleteLive','フォルダー配置を削除',Icons.delete_outline,enabled:s.writable&&s.transfers.editable(id))]);
  final card=poolTarget(menu,tile(name:name,icon:Icons.folder_outlined,menu:menu,thumbnail:null,selected:!snapshot&&((s.snapshot['selection'] as List?)??[]).contains(id),labeled:true,onTap:(){if(!snapshot)s.select(id,false);},onOpen:()=>browseFolder(a,s,snapshot:snapshot)),remove:s.writable&&(snapshot||s.transfers.editable(id))?()=>menu.onSelected?.call(snapshot?'delete':'deleteLive'):null);
  if(snapshot)return Draggable<FolderAssetDrag>(data:data as FolderAssetDrag,dragAnchorStrategy:pointerDragAnchorStrategy,maxSimultaneousDrags:s.writable?1:0,feedback:Material(child:Chip(label:Text(name))),child:card);
  return Draggable<HierarchyDrag>(data:HierarchyDrag(id,revision),dragAnchorStrategy:pointerDragAnchorStrategy,maxSimultaneousDrags:s.writable?1:0,feedback:Material(child:Chip(label:Text(name))),child:card);
 }
 @override Widget build(BuildContext context){final s=DockServices.of(context);final actions=s.poolActions!;final view=actions.view;final assets=s.items('assets');final nodes=s.items('nodes');final folders=s.items('folder_assets');
  final hidden=nestedOnlyAssetIds(nodes);
  final visible=view.visibleAssets(assets).where((a)=>poolAssetVisible(a)&&semanticPoolMatch(a,query)&&(widget.generic?poolIsGeneral(a):!hidden.contains(a['id'])||assetMetadata(a)['GeneralPurpose']==true)).toList();
  final keep=matchingHierarchyIds(nodes,assets,view.kind,query:query);
  final rootFolders=widget.generic||!view.showFolders?const <Json>[]:nodes.where((n)=>n['asset']==null&&n['parent']==null&&(keep==null||keep.contains(n['id']))).toList();
  final saved=widget.generic||!view.showFolders?const <Json>[]:filterFolderAssetsByKind(folders,query,view.kind,sort:view.sort);
  final cards=<Widget>[if(!widget.generic&&actions.pendingImport!=null)Card(child:Padding(padding:const EdgeInsets.all(8),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[LinearProgressIndicator(value:actions.importProgress456),const SizedBox(height:8),Text(actions.pendingImport!,maxLines:2,overflow:TextOverflow.ellipsis),Text(actions.importPhase.isEmpty?'読み込み・索引準備中':actions.importPhase,style:const TextStyle(fontSize:10),maxLines:2,overflow:TextOverflow.ellipsis)]))),for(final a in visible)assetTile(a,s),for(final f in rootFolders)folderTile(f,s,snapshot:false),for(final f in saved)folderTile(f,s,snapshot:true)];
  final body=Column(children:[if(!widget.generic)Row(children:[IconButton(tooltip:'素材追加',onPressed:s.writable&&!actions.importActive?actions.importFiles:null,icon:const Icon(Icons.add)),IconButton(tooltip:'フォルダー素材を読み込む',onPressed:s.writable?actions.importFolder:null,icon:const Icon(Icons.folder_open_outlined)),PopupMenuButton<String>(tooltip:'素材取り込みの詳細',onSelected:(v){if(v=='opus')actions.importCompactAudio();if(v=='repairAll')actions.repairAllMedia?.call();},itemBuilder:(_)=>[PopupMenuItem(value:'opus',enabled:s.writable,child:const Text('WAVをOpusに圧縮して取り込み（多ch→ステレオ）')),if(actions.repairAllMedia!=null)PopupMenuItem(value:'repairAll',enabled:s.writable,child:const Text('動画・音声を一括再生修復'))]),const Spacer(),if(actions.cancelImport!=null)IconButton(tooltip:'未登録の取り込みを取り消す（処理終了後に破棄）',onPressed:actions.cancelImport,icon:const Icon(Icons.cancel_outlined))]),Padding(padding:const EdgeInsets.symmetric(horizontal:6),child:TextField(controller:search,onChanged:(v)=>setState(()=>query=v),decoration:InputDecoration(hintText:'名前・内容・ムード・用途・タグ',prefixIcon:const Icon(Icons.search),suffixIcon:query.isEmpty?null:IconButton(tooltip:'検索解除',onPressed:()=>setState((){search.clear();query='';}),icon:const Icon(Icons.close)),border:InputBorder.none,filled:true))),Padding(padding:const EdgeInsets.symmetric(horizontal:6),child:DropdownButton<String>(isExpanded:true,value:view.kind,items:[for(final k in PoolViewSettings.kinds)DropdownMenuItem(value:k,child:Text(const {'all':'すべて','image':'画像','video':'動画','audio':'音声','text':'テキスト','vector':'ベクター','model3d':'3Dモデル','midi':'MIDI','puppet':'2Dモデル','url':'URL','annotation':'注釈'}[k]??k))],onChanged:(k){if(k!=null)actions.changeView(view.copyWith(kind:k));})),PopupMenuButton<String>(tooltip:'表示設定',onSelected:(v){if(v=='folders'){actions.changeView(view.copyWith(showFolders:!view.showFolders));}else{actions.changeView(view.copyWith(sort:v));}},itemBuilder:(_)=>[for(final e in const {'original':'登録順','name':'名前順','kind':'種類順'}.entries)CheckedPopupMenuItem(value:e.key,checked:view.sort==e.key,child:Text(e.value)),if(!widget.generic)CheckedPopupMenuItem(value:'folders',checked:view.showFolders,child:const Text('フォルダーを表示'))]),Expanded(child:cards.isEmpty?const Center(child:Text('素材がありません')):GridView(gridDelegate:const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent:132,mainAxisExtent:104),padding:const EdgeInsets.all(4),children:cards))]);
  if(widget.generic)return DragTarget<PoolAssetDrag>(onWillAcceptWithDetails:(d)=>s.writable&&d.data.validIn(s.snapshot),onAcceptWithDetails:(d){if(!s.writable||!d.data.validIn(s.snapshot))return;final a=assets.firstWhere((a)=>a['id']==d.data.id);setGeneral(a,s,true);},builder:(_,c,r)=>body);
  return DragTarget<HierarchyDrag>(onWillAcceptWithDetails:(d)=>s.writable&&s.transfers.canCapture(d.data),onAcceptWithDetails:(d)=>s.captureFolder(d.data),builder:(_,c,r)=>DecoratedBox(decoration:BoxDecoration(border:Border.all(color:c.isEmpty?Colors.transparent:Theme.of(context).colorScheme.primary)),child:body));
 }
}
