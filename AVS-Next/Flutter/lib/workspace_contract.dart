import 'core.dart';
import 'dock_tree.dart';
import 'dock_registry.dart' show blenderModelingDock893,nomadSculptDock893;
export 'dock_registry.dart';

/// Workspace names change only the arrangement of shared docks.
const previousWorkspaceDefaults = <String,List<String>>{
  '素材':['素材プール','プレイビュー','階層・フォルダー','タイムライン','ドック転送'],
  '編集':['プレイビュー','タイムライン','素材プール','階層・フォルダー','ミキサー','プロパティ'],
  '書き出し':['プレイビュー','書き出し設定','タイムライン','ミキサー','素材プール'],
  '画像編集':['画像コマンド','画像ツール','サブツール','ツールプロパティ','カラーサークル','画像キャンバス','ナビゲーター','画像レイヤー','タイムライン'],
  '2Dモデリング':['2Dパーツ階層','2Dモデルキャンバス','2D属性','2Dパラメータ','2Dメッシュ','2D素材管理','タイムライン','素材プール'],
  '3Dモデリング':['3Dプリミティブ','階層・フォルダー','PBRマテリアル','UV・テクスチャ','スカルプト','骨格・リグ','タイムライン','素材プール'],
  'アニメーション':['プレイビュー','タイムライン','階層・フォルダー','素材プール','素材固有キーフレーム'],
  'DAW':['音楽トランスポート','タイムライン','ピアノロール・歌唱','ミキサー','楽器・音源ブラウザー','素材プール','プレイビュー'],
};
const workspaceDefaults = <String,List<String>>{
  '素材':['素材プール','プレイビュー','階層・フォルダー','タイムライン','ドック転送'],
  '編集':['プレイビュー','タイムライン','素材プール','階層・フォルダー','ミキサー','プロパティ'],
  '書き出し':['プレイビュー','書き出し設定','タイムライン','ミキサー','素材プール'],
  '画像編集':['画像ツール','画像キャンバス','プレイビュー','画像編集'],
  '2Dモデリング':['素材プール','2Dモデリング','タイムライン'],
  '3Dモデリング':[blenderModelingDock893,nomadSculptDock893,'タイムライン'],
  'アニメーション':['プレイビュー','タイムライン','階層・フォルダー','素材プール','素材固有キーフレーム'],
  'DAW':['タイムライン','ピアノロール・歌唱','楽器・音源ブラウザー','ミキサー','音楽トランスポート'],
};
/// Reference screenshot proportions, using the same editable tree as every dock.
/// Compact commands are constrained to their actual usable minimum at small sizes.
DockNode? defaultWorkspaceTree(String name){
  const timeline=DockNode.leaf('タイムライン');
  DockNode l(String id)=>DockNode.leaf(id);
  DockNode h(double ratio,DockNode a,DockNode b)=>DockNode.branch('horizontal',ratio,a,b);
  DockNode v(double ratio,DockNode a,DockNode b)=>DockNode.branch('vertical',ratio,a,b);
  return switch(name){
    'DAW'=>v(.91,h(.80,v(.51,timeline,l('ピアノロール・歌唱')),v(.39,l('楽器・音源ブラウザー'),l('ミキサー'))),l('音楽トランスポート')),
    '2Dモデリング'=>v(.78,h(.18,l('素材プール'),l('2Dモデリング')),timeline),
    '画像編集'=>h(.042,l('画像ツール'),h(.79,DockNode.stack(['画像キャンバス','プレイビュー'],'画像キャンバス'),l('画像編集'))),
    '3Dモデリング'=>v(.81,DockNode.stack([blenderModelingDock893,nomadSculptDock893],blenderModelingDock893),timeline),
    _=>null,
  };
}
Map<String,DockNode?> freshDefaultTrees()=>{for(final name in workspaceDefaults.keys)if(defaultWorkspaceTree(name)!=null)name:defaultWorkspaceTree(name)};
/// An old untouched list may migrate; a user-modified layout never does.
bool isUntouchedWorkspaceDefault(String name,List<String> names){
  final old=previousWorkspaceDefaults[name];return old!=null&&old.length==names.length&&List.generate(old.length,(i)=>old[i]==names[i]).every((v)=>v);
}
const oldWorkspaceNames = {'動画編集':'編集','3D制作':'3Dモデリング','画像編集':'画像編集','音楽制作':'DAW','2Dモデル':'2Dモデリング'};
String? workspaceName(String old)=>workspaceDefaults.containsKey(old)?old:oldWorkspaceNames[old];
Map<String,List<String>> freshWorkspaces()=>{for(final e in workspaceDefaults.entries)e.key:List.of(e.value)};

// Legacy folder_kind is only a display hint; every folder is an editor target.
bool isFolderNode(Json? node)=>node!=null&&node['asset']==null;
/// Stable placement/folder identity, never material ID or workspace name.
bool insideFolder(List<Json> nodes,String id,String folder){
  final byId={for(final n in nodes)n['id']:n};
  var parent=byId[id]?['parent'];
  final seen=<dynamic>{};
  while(parent!=null&&seen.add(parent)&&seen.length<=32){if(parent==folder)return true;parent=byId[parent]?['parent'];}
  return false;
}
/// The ordinary play view always uses the complete plan. A dedicated editor may scope it.
List<Json> scopedVisuals(List<Json> plan,String? folder)=>folder==null?List.of(plan):plan.where((v)=>(v['parents'] as List).contains(folder)).toList();

/// The catalog is global; a workspace never authorizes dock types.
const dockSearchAliases={'2Dモデリング':'inochi creator inochi2d nijigenerate nijilive inp inx mesh puppet リグ パーツ メッシュ','スライドエディター':'deckcraft slide powerpoint pptx プレゼン スライド','タイムライン':'timeline 編集 レーン 時間 ループ','階層・フォルダー':'hierarchy folder 階層管理 親子','素材プール':'asset media 素材 画像 動画 音声','プレイビュー':'preview 再生 映像','ミキサー':'mixer 音声 DAW','画像キャンバス':'raster ペイント 画像',blenderModelingDock893:'blender mesh model モデリング',nomadSculptDock893:'nomad sculpt mesh スカルプト 彫刻 モデリング','ライブ配信':'live capture 配信','映像・音声入力':'source input capture ソース追加 ループ カメラ マイク','書き出し設定':'export 保存 出力'};
bool dockCatalogMatches(String name,String title,String query){final haystack='$name $title ${dockSearchAliases[name]??""}'.toLowerCase();return query.trim().toLowerCase().split(RegExp(r'\s+')).every(haystack.contains);}


/// Only the exact prior stock 3D tree/list is auto-migrated. All user layouts
/// retain their independent docks and remain editable through the global catalog.
bool isPriorModelingDefault(List<String>? names,DockNode? tree){
  const old=['3Dプリミティブ','シーンコレクション','3Dプロパティ','タイムライン'];
  if(names==null)return false;
  // The only immediate predecessor eligible for automatic tab insertion is
  // the untouched 00.892 stock split. A custom grid with these IDs stays put.
  const stock=[blenderModelingDock893,'タイムライン'];
  if(names.length==stock.length&&List.generate(stock.length,(i)=>names[i]==stock[i]).every((v)=>v)){
    bool single(DockNode? n,String id)=>n!=null&&n.leaf&&n.tabs==null&&n.name==id;
    return tree!=null&&!tree.leaf&&tree.axis=='vertical'&&(tree.ratio-.81).abs()<1e-9&&
      single(tree.first,blenderModelingDock893)&&single(tree.second,'タイムライン');
  }
  const compact=['3Dプリミティブ','シーンコレクション','タイムライン'];
  final compactSet=names.length==3&&names.toSet().containsAll(compact);
  final oldSet=names.length==old.length&&List.generate(old.length,(i)=>names[i]==old[i]).every((v)=>v);
  if(!compactSet&&!oldSet)return false;
  if(tree==null)return oldSet;
  const previous=DockNode.branch('vertical',.81,DockNode.branch('horizontal',.82,DockNode.leaf('3Dプリミティブ'),DockNode.branch('vertical',.38,DockNode.leaf('シーンコレクション'),DockNode.leaf('3Dプロパティ'))),DockNode.leaf('タイムライン'));
  bool equal(DockNode a,DockNode b)=>a.leaf||b.leaf?a.leaf&&b.leaf&&a.tabs==null&&b.tabs==null&&a.name==b.name:a.axis==b.axis&&(a.ratio-b.ratio).abs()<1e-9&&equal(a.first!,b.first!)&&equal(a.second!,b.second!);
  const compactPrevious=DockNode.branch('horizontal',.82,DockNode.branch('vertical',.81,DockNode.leaf('3Dプリミティブ'),DockNode.leaf('タイムライン')),DockNode.leaf('シーンコレクション'));
  return oldSet&&equal(tree,previous)||compactSet&&equal(tree,compactPrevious);
}

/// Migrate only the untouched pre-PhotoCraft image layout, including its saved tree.
bool isPriorRasterDefault(List<String>? names,DockNode? tree){
  if(names==null||!isUntouchedWorkspaceDefault('画像編集',names))return false;
  if(tree==null)return true;
  DockNode l(String id)=>DockNode.leaf(id);
  DockNode h(double r,DockNode a,DockNode b)=>DockNode.branch('horizontal',r,a,b);
  DockNode v(double r,DockNode a,DockNode b)=>DockNode.branch('vertical',r,a,b);
  final prior=v(.085,l('画像コマンド'),v(.80,h(.23,h(.15,l('画像ツール'),v(.32,l('サブツール'),v(.27,l('ツールプロパティ'),l('カラーサークル')))),h(.76,l('画像キャンバス'),v(.36,l('ナビゲーター'),l('画像レイヤー')))),l('タイムライン')));
  bool equal(DockNode a,DockNode b)=>a.leaf||b.leaf?a.leaf&&b.leaf&&a.tabs==null&&b.tabs==null&&a.name==b.name:a.axis==b.axis&&(a.ratio-b.ratio).abs()<1e-9&&equal(a.first!,b.first!)&&equal(a.second!,b.second!);
  return equal(tree,prior);
}

/// Preserve custom profiles, migrate only the unmodified 00.605 stock arrangement.
bool isPriorPuppetDefault606(List<String>? names,DockNode? tree){
 const old=['2Dパーツ階層','2Dメッシュ','2Dパラメータ','2Dモデルキャンバス','タイムライン'];
 if(names==null||names.length!=old.length||!List.generate(old.length,(i)=>names[i]==old[i]).every((v)=>v))return false;
 if(tree==null)return true;
 const prior=DockNode.branch('vertical',.72,DockNode.branch('horizontal',.18,DockNode.leaf('2Dパーツ階層'),DockNode.branch('horizontal',.27,DockNode.branch('vertical',.34,DockNode.leaf('2Dメッシュ'),DockNode.leaf('2Dパラメータ')),DockNode.leaf('2Dモデルキャンバス'))),DockNode.leaf('タイムライン'));
 bool equal(DockNode a,DockNode b)=>a.leaf||b.leaf?a.leaf&&b.leaf&&a.tabs==null&&b.tabs==null&&a.name==b.name:a.axis==b.axis&&(a.ratio-b.ratio).abs()<1e-9&&equal(a.first!,b.first!)&&equal(a.second!,b.second!);
 return equal(tree,prior);
}

/// A timeline selection is authoritative only for a folder or a puppet inside
/// one. Ordinary media selections never redirect the rig editor. No ambiguous
/// default is chosen when several folders exist.
String? resolvePuppetFolder608(List<Json> nodes,List<Json> assets,List<dynamic> selection,String? previous){
  final byId={for(final n in nodes)n['id']:n};
  if(selection.length==1){final n=byId[selection.single];if(isFolderNode(n))return n!['id'] as String;
    if(n!=null&&assets.any((a)=>a['id']==n['asset']&&a['kind']=='puppet')){if(isFolderNode(byId[previous])&&insideFolder(nodes,n['id'] as String,previous!))return previous;final parent=n['parent'];if(isFolderNode(byId[parent]))return parent as String;}}
  if(isFolderNode(byId[previous]))return previous;
  final folders=nodes.where(isFolderNode).toList();return folders.length==1?folders.single['id'] as String:null;
}

/// A saved stock grid without a split tree can be upgraded without disturbing
/// an explicitly arranged workspace or floating docks.
bool isStockPuppetGrid608(List<String>? names,DockNode? tree)=>tree==null&&names!=null&&names.length==3&&names.toSet().containsAll(workspaceDefaults['2Dモデリング']!);
