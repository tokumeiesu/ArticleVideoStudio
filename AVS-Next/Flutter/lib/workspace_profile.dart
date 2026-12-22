import 'dart:convert';
import 'dart:io';
import 'dock_tree.dart';
import 'dock_identity.dart';
import 'floating_docks.dart';

const maxWorkspaceCount=40;
const maxProfileBytes=1024*1024;
String checkedWorkspaceName(dynamic value){
  if(value is! String||value.trim()!=value||value.isEmpty||value.runes.length>48||RegExp(r'[\x00-\x1f\x7f/\\]').hasMatch(value))throw const FormatException('ワークスペース名が不正です');
  return value;
}
List<String> checkedDockList(dynamic raw,List<String> allowed){
  if(raw is! List||raw.length>allowed.length||raw.any((v)=>v is! String||!allowed.contains(v))||raw.toSet().length!=raw.length)throw const FormatException('ドックID不正');
  return List<String>.from(raw);
}
/// Presentation only: no asset IDs, project data, credentials or job state.
class TimelineViewSettings {
  const TimelineViewSettings({this.zoom=1,this.captureLane=true,this.showTempo=false,this.showChord=false,this.compact=false});
  // showTempo and showChord independently control the conductor and chord rows.
  final double zoom; final bool captureLane,showTempo,showChord,compact;
  Map<String,dynamic> toJson()=>{'zoom':zoom,'captureLane':captureLane,'showTempo':showTempo,'showChord':showChord,if(compact)'compact':true};
  TimelineViewSettings copyWith({double? zoom,bool? captureLane,bool? showTempo,bool? showChord,bool? compact})=>TimelineViewSettings(zoom:zoom??this.zoom,captureLane:captureLane??this.captureLane,showTempo:showTempo??this.showTempo,showChord:showChord??this.showChord,compact:compact??this.compact);
  static TimelineViewSettings parse(dynamic raw){
    if(raw is! Map||(raw.length!=4&&raw.length!=5)||raw.keys.any((k)=>!['zoom','captureLane','showTempo','showChord','compact'].contains(k))||(raw.containsKey('compact')&&raw['compact'] is! bool)||raw['showTempo'] is! bool||raw['showChord'] is! bool||raw['zoom'] is! num||!raw['zoom'].isFinite||raw['zoom']<0.25||raw['zoom']>8||raw['captureLane'] is! bool)throw const FormatException('タイムライン表示設定不正');
    return TimelineViewSettings(zoom:(raw['zoom'] as num).toDouble(),captureLane:raw['captureLane'] as bool,showTempo:raw['showTempo'] as bool,showChord:raw['showChord'] as bool,compact:raw['compact']==true);
  }
}
/// Local preview presentation only; never changes the project or export renderer.
class PreviewViewSettings {
  const PreviewViewSettings({this.preferGpu=false,this.showHints=true});
  final bool preferGpu,showHints;
  Map<String,dynamic> toJson()=>{'preferGpu':preferGpu,'showHints':showHints};
  PreviewViewSettings copyWith({bool? preferGpu,bool? showHints})=>PreviewViewSettings(preferGpu:preferGpu??this.preferGpu,showHints:showHints??this.showHints);
  static PreviewViewSettings parse(dynamic raw){
    if(raw is! Map||raw.length!=2||raw['preferGpu'] is! bool||raw['showHints'] is! bool)throw const FormatException('プレビュー表示設定不正');
    return PreviewViewSettings(preferGpu:raw['preferGpu'] as bool,showHints:raw['showHints'] as bool);
  }
  static const docks=['プレイビュー','3Dフォルダー確認',...extraPreviewDocks];
  static Map<String,PreviewViewSettings> parseDocks(dynamic raw){
    if(raw is! Map||raw.keys.any((k)=>!docks.contains(k)))throw const FormatException('プレビュードックID不正');
    return {for(final e in raw.entries)(e.key as String):parse(e.value)};
  }
}
/// Pool presentation only. No project names, search history or asset references.
class PoolViewSettings {
  const PoolViewSettings({this.kind='all',this.sort='original',this.showFolders=true});
  final String kind,sort; final bool showFolders;
  static const kinds=['all','image','video','audio','text','vector','model3d','midi','puppet','url','annotation'];
  static const sorts=['original','name','kind'];
  Map<String,dynamic> toJson()=>{'kind':kind,'sort':sort,'showFolders':showFolders};
  PoolViewSettings copyWith({String? kind,String? sort,bool? showFolders})=>PoolViewSettings(kind:kind??this.kind,sort:sort??this.sort,showFolders:showFolders??this.showFolders);
  static PoolViewSettings parse(dynamic raw){
    if(raw is! Map||raw.length!=3||!kinds.contains(raw['kind'])||!sorts.contains(raw['sort'])||raw['showFolders'] is! bool)throw const FormatException('素材プール表示設定不正');
    return PoolViewSettings(kind:raw['kind'] as String,sort:raw['sort'] as String,showFolders:raw['showFolders'] as bool);
  }
  List<Map<String,dynamic>> visibleAssets(List<Map<String,dynamic>> assets){
    final result=assets.where((a)=>kind=='all'||a['kind']==kind).toList();
    if(sort!='original')result.sort((a,b){int cmp(String key)=>(a[key]?.toString()??'').toLowerCase().compareTo((b[key]?.toString()??'').toLowerCase());final first=cmp(sort);if(first!=0)return first;final name=cmp('name');return name!=0?name:cmp('id');});
    return result;
  }
}
/// Versioned, data-only bundle. Uses installed dock IDs, never executable code.
class WorkspaceBundle {
  const WorkspaceBundle(this.name,this.docks,this.tree,this.floating,this.timeline,{this.manifests=const [],this.columns=3,this.height=420,this.sizes=const {},this.widths=const {},this.split=true,this.previews=const {},this.pool=const PoolViewSettings(),this.secondaryTimeline=const TimelineViewSettings()});
  final String name;final List<String> docks;final DockNode? tree;final List<FloatingDock> floating;final TimelineViewSettings timeline,secondaryTimeline;
  final List<Map<String,dynamic>> manifests;final int columns;final double height;final Map<String,double> sizes,widths;final bool split; final Map<String,PreviewViewSettings> previews; final PoolViewSettings pool;
  Map<String,dynamic> toJson()=>{'kind':'avs.workspace','schema':1,'name':name,'docks':docks,'tree':tree?.toJson(),'floating':floating.map((f)=>f.toJson()).toList(),'timeline':timeline.toJson(),'secondaryTimeline':secondaryTimeline.toJson(),'externalDocks':manifests,'columns':columns,'height':height,'sizes':sizes,'widths':widths,'split':split,'pool':pool.toJson(),if(previews.isNotEmpty)'previews':{for(final e in previews.entries)e.key:e.value.toJson()}};
  static WorkspaceBundle parse(dynamic raw,List<String> allowed){
    const fields={'kind','schema','name','docks','tree','floating','timeline','externalDocks','columns','height','sizes','widths','split'};
    if(raw is! Map||!fields.every(raw.containsKey)||!raw.keys.every((k)=>fields.contains(k)||k=='previews'||k=='pool'||k=='secondaryTimeline')||raw['kind']!='avs.workspace'||raw['schema']!=1)throw const FormatException('ワークスペースプラグイン形式不正');
    final list=raw['externalDocks'];if(list is! List||list.length>63)throw const FormatException('外部ドック一覧不正');
    final manifests=<Map<String,dynamic>>[],ids=<String>{};for(final item in list){final m=validateRelayManifest(item);if(!ids.add(m['id'] as String))throw const FormatException('ドックID重複');manifests.add(m);}
    final name=checkedWorkspaceName(raw['name']),docks=checkedDockList(raw['docks'],[...allowed,...ids,...retiredDocks]),floating=FloatingDock.parse(raw['floating'],docks);
    if(!docks.toSet().containsAll(ids))throw const FormatException('未使用の外部ドック');
    final tree=DockNode.parse(raw['tree'],docks.where((n)=>!floating.any((f)=>f.name==n)).toList());
    final cols=raw['columns'],height=raw['height'],split=raw['split'];if(cols is! int||cols<1||cols>4||height is! num||!height.isFinite||height<360||height>720||split is! bool||(!split&&floating.isNotEmpty))throw const FormatException('配置設定不正');
    Map<String,double> dimension(dynamic v,double min,double max){if(v is! Map)throw const FormatException('サイズ不正');final result=<String,double>{};for(final e in v.entries){if(e.key is! String||!docks.contains(e.key)||e.value is! num||!e.value.isFinite||e.value<min||e.value>max)throw const FormatException('サイズ不正');result[e.key as String]=(e.value as num).toDouble();}return result;}
    var cleanedTree=tree;for(final id in retiredDocks){cleanedTree=DockNode.remove(cleanedTree,id);}
    return WorkspaceBundle(name,docks.where((id)=>!retiredDocks.contains(id)).toList(),cleanedTree,floating.where((f)=>!retiredDocks.contains(f.name)).toList(),TimelineViewSettings.parse(raw['timeline']),manifests:manifests,columns:cols,height:height.toDouble(),sizes:dimension(raw['sizes'],360,1200)..removeWhere((k,v)=>retiredDocks.contains(k)),widths:dimension(raw['widths'],.25,4)..removeWhere((k,v)=>retiredDocks.contains(k)),split:split,previews:PreviewViewSettings.parseDocks(raw['previews']??const {})..removeWhere((k,v)=>retiredDocks.contains(k)),secondaryTimeline:raw.containsKey('secondaryTimeline')?TimelineViewSettings.parse(raw['secondaryTimeline']):const TimelineViewSettings(),pool:raw.containsKey('pool')?PoolViewSettings.parse(raw['pool']):const PoolViewSettings());
  }
}
/// Monotonic, immutable snapshots: rename on same volume, keep previous valid files.
class WorkspaceProfileStore {
  WorkspaceProfileStore(this.directory);
  final Directory directory;
  Future<void> _writes=Future.value();
  static int _stamp(File file)=>int.parse(RegExp(r'layout-([0-9]+)\.json$').firstMatch(file.path)!.group(1)!);
  Future<List<File>> list()async{
    if(!await directory.exists())return [];
    final files=await directory.list(followLinks:false).where((f)=>f is File&&RegExp(r'layout-[0-9]+\.json$').hasMatch(f.path)).cast<File>().toList();
    files.sort((a,b)=>_stamp(b).compareTo(_stamp(a)));return files;
  }
  Future<void> write(String contents){
    final result=_writes.then((_)=>_write(contents));
    // A failed request must not poison subsequent queued writes.
    _writes=result.then<void>((_) {},onError:(Object _,StackTrace __) {});
    return result;
  }
  Future<void> _write(String contents)async{
    if(utf8.encode(contents).length>maxProfileBytes)throw StateError('ユーザー配置データ上限');
    await directory.create(recursive:true);
    final files=await list();var stamp=DateTime.now().microsecondsSinceEpoch;
    if(files.isNotEmpty){
      // Identical snapshots must not evict useful recovery generations.
      try{if(await files.first.length()<=maxProfileBytes&&await files.first.readAsString()==contents)return;}on FileSystemException{/* write a fresh generation */}
      final previous=_stamp(files.first);if(stamp<=previous)stamp=previous+1;
    }
    final file=File('${directory.path}/layout-$stamp.json'),temp=File('${file.path}.tmp');
    try{await temp.writeAsString(contents,flush:true);await temp.rename(file.path);}finally{if(await temp.exists())await temp.delete();}
    for(final old in files.skip(4)){try{await old.delete();}on FileSystemException{/* retain on cleanup failure */}}
  }
  Future<dynamic> read(File file)async{if(await file.length()>maxProfileBytes)throw StateError('ユーザー配置データ上限');return jsonDecode(await file.readAsString());}
}

const relayKinds=['image','text','url','audio','video','vector','annotation','folder','midi','model3d','puppet'];
Map<String,dynamic> validateRelayManifest(dynamic raw){
  const fields={'id','title','apiVersion','inputs','outputs','permissions','description','actionLabel','action'};
  if(raw is! Map||raw.length!=fields.length||!raw.keys.every(fields.contains))throw const FormatException('外部ドック形式不正');
  final id=raw['id'];
  bool label(dynamic v)=>v is String&&v.trim().isNotEmpty&&utf8.encode(v).length<=128&&!RegExp(r'[\x00-\x1f\x7f]').hasMatch(v);
  if(id is! String||id.length>96||!RegExp(r'^external\.[a-z0-9._-]+$').hasMatch(id)||id.endsWith('.')||id.contains('..')||raw['apiVersion']!=1||raw['action']!='relay'||!label(raw['title'])||!label(raw['actionLabel'])||raw['description'] is! String||utf8.encode(raw['description'] as String).length>1000)throw const FormatException('外部ドック契約不正');
  final inputs=checkedDockList(raw['inputs'],relayKinds),outputs=checkedDockList(raw['outputs'],inputs),permissions=checkedDockList(raw['permissions'],['asset.read','asset.publish']);
  if(inputs.isEmpty||!permissions.contains('asset.read')||(outputs.isNotEmpty&&!permissions.contains('asset.publish')))throw const FormatException('外部ドック権限不正');
  // Canonical key order, no extra fields.
  return {'id':id,'title':raw['title'],'apiVersion':1,'inputs':inputs,'outputs':outputs,'permissions':permissions,'description':raw['description'],'actionLabel':raw['actionLabel'],'action':'relay'};
}

/// Pure profile-only edit. Names are keys in schema 4; preserve tab order on rename.
Map<String,dynamic> editWorkspaceProfile(Map<String,dynamic> raw,String source,String action,{String? name,required Set<String> builtins}){
  final result=jsonDecode(jsonEncode(raw)) as Map<String,dynamic>;
  final layouts=result['layouts'] as Map<String,dynamic>;
  if(!layouts.containsKey(source)||!['rename','duplicate','delete'].contains(action))throw const FormatException('ワークスペース操作不正');
  if(action!='duplicate'&&builtins.contains(source))throw const FormatException('標準ワークスペースは保護されています');
  if(action=='duplicate'&&layouts.length>=maxWorkspaceCount)throw const FormatException('ワークスペース数上限');
  if(action=='delete'&&layouts.length<=1)throw const FormatException('最後のワークスペースは削除できません');
  final target=action=='delete'?null:checkedWorkspaceName(name);
  if(target!=null&&(layouts.containsKey(target)||builtins.contains(target)))throw const FormatException('同名のワークスペースがあります');
  const maps=['layouts','dockSizes','dockWidths','floatingLayouts','splitLayouts','timelineViews','columnSettings','heightSettings','previewViews','poolViews','secondaryTimelineViews'];
  for(final key in maps){
    final map=result.putIfAbsent(key,()=> <String,dynamic>{}) as Map<String,dynamic>;
    if(!map.containsKey(source))continue;
    if(action=='duplicate'){map[target!]=jsonDecode(jsonEncode(map[source]));}
    else if(action=='delete'){map.remove(source);}
    else {result[key]={for(final entry in map.entries)(entry.key==source?target!:entry.key):entry.value};}
  }
  final inactive=result['inactiveSplits'] as List;
  if(inactive.contains(source)){
    if(action=='duplicate'){inactive.add(target);}
    else if(action=='delete'){inactive.remove(source);}
    else{inactive[inactive.indexOf(source)]=target;}
  }
  if(action=='duplicate'){
    final prefs=result['timelineViews'] as Map<String,dynamic>;
    prefs.putIfAbsent(target!,()=>const TimelineViewSettings().toJson());
  }
  final next=result['layouts'] as Map<String,dynamic>;
  if(action=='delete'){if(result['preset']==source)result['preset']=next.containsKey('編集')?'編集':next.keys.first;}
  else {result['preset']=target;}
  final active=result['preset'];result['columns']=(result['columnSettings'] as Map)[active]??3;result['height']=(result['heightSettings'] as Map)[active]??420;
  return result;
}
/// Try newest to oldest, including full schema validation supplied by the caller.
Future<File> recoverWorkspaceProfile(WorkspaceProfileStore store,List<File> files,void Function(dynamic) apply)async{
  for(final file in files){try{final raw=await store.read(file);apply(raw);return file;}catch(_){/* continue to prior immutable snapshot */}}
  throw const FormatException('有効なユーザー配置がありません');
}

/// Reorder tabs only. Values, selection and all per-workspace settings stay intact.
Map<String,T> moveWorkspaceTab<T>(Map<String,T> layouts,String name,int delta){
  if(delta!=1&&delta!=-1)throw ArgumentError.value(delta,'delta');
  final keys=layouts.keys.toList();final from=keys.indexOf(name);
  if(from<0)throw ArgumentError.value(name,'name');
  final to=from+delta;
  if(to<0||to>=keys.length)return Map.of(layouts);
  keys.removeAt(from);keys.insert(to,name);
  return {for(final key in keys)key:layouts[key]!};
}

/// Move a tab to the target's original index, without changing its profile.
Map<String,T> dropWorkspaceTab<T>(Map<String,T> layouts,String source,String target){
  final keys=layouts.keys.toList();
  final from=keys.indexOf(source),to=keys.indexOf(target);
  if(from<0||to<0)throw ArgumentError('Unknown workspace');
  if(from==to)return Map.of(layouts);
  keys.removeAt(from);keys.insert(to,source);
  return {for(final key in keys)key:layouts[key]!};
}

/// Project-local navigation keyed by placement; never serialized in a layout.
Map<(String,String),String> editDockFolderScopes(Map<(String,String),String> current,String source,String action,{String? name,required bool Function(String) hasFolder,required bool Function(String,String) hasDock}){
  final next=Map<(String,String),String>.of(current);
  for(final e in current.entries.where((e)=>e.key.$1==source)){
    if(action=='rename'||action=='delete')next.remove(e.key);
    if((action=='rename'||action=='duplicate')&&name!=null)next[(name,e.key.$2)]=e.value;
  }
  next.removeWhere((key,id)=>!hasDock(key.$1,key.$2)||!hasFolder(id));
  return next;
}
