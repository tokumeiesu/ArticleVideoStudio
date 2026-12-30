import 'avs_language822.dart';
import 'caption_dock900.dart';
import 'package:flutter/widgets.dart';
import 'dock_identity.dart';
import 'jizura_dock827.dart';
import 'deck_dock560.dart';
import 'external_manager_dock.dart';
import 'material_pool_dock.dart';
import 'property_docks.dart';
import 'raster_docks.dart';
import 'puppet_docks.dart';
import 'modeling_docks.dart';
import 'nomad_sculpt_dock893.dart';
import 'asset_action_dock.dart';
import 'music_docks.dart';
import 'midi_docks.dart';
import 'speech_docks.dart';
import 'ai_docks.dart';
import 'reference_dock.dart';
import 'generation_docks.dart';
import 'music_generation_dock463.dart';

/// The only registry of implemented built-in dock roles. Placement IDs are
/// stable for old profiles; titles are presentation only. No workspace gates.
enum DockRole { timeline, hierarchy, preview, module,
  vector,
  exportOutput, live, input, externalRelay }
class DockRegistration {
  const DockRegistration(this.role,this.title):builder=null;
  /// Trusted, compiled Flutter module: placement identity is unchanged.
  const DockRegistration.module(this.title,Widget Function(String) buildView):role=DockRole.module,builder=buildView;
  final Widget Function(String)? builder;
  final DockRole role;
  final String title;
}
// Keep the persisted Blender placement ID. Titles can evolve independently.
const blenderModelingDock893='3Dプリミティブ',nomadSculptDock893='nomad_sculpt';
const blenderModelingTitle893='Blender準拠3Dモデリング',nomadSculptTitle893='Nomad Sculpt風3Dモデリング';

const builtinDockRegistry=<String,DockRegistration>{
  'JIZURA':DockRegistration.module('左JIZURAドック',buildJizura827),
  'JIZURA 演出':DockRegistration.module('右JIZURAドック',buildJizuraStyle833),
  'タイムライン':DockRegistration(DockRole.timeline,'タイムライン'),
  '階層・フォルダー':DockRegistration(DockRole.hierarchy,'階層管理'),
  '素材プール':DockRegistration.module('素材プール',buildMaterialPoolDock),
  '汎用素材プール':DockRegistration.module('汎用素材プール',buildGeneralPoolDock),
  'プレイビュー':DockRegistration(DockRole.preview,'プレイビュー'),
  '資料画像検索':DockRegistration.module('資料画像検索',buildReferenceDock),
  '画像生成AI':DockRegistration.module('生成AI',buildImageGenerationDock),
  'スライドエディター':DockRegistration.module('スライドエディター',buildDeckDock560),
  'ComfyUI互換':DockRegistration.module('ComfyUI互換',buildComfyCompatDock),
  'AI作曲・編曲':DockRegistration.module('AI作曲・編曲',buildMusicGenerationDock468),
  '映像・音声解析':DockRegistration.module('映像・音声解析',buildMediaAnalysisDock),
  'caption_create900':DockRegistration.module('テロップ作成',buildCaptionCreate900),
  'caption_presets900':DockRegistration.module('テロッププリセット',buildCaptionPresets900),
  'AI編集':DockRegistration.module('AI編集',buildAiEditDock),
  '音声・会話':DockRegistration.module('音声・会話',buildSpeechDock),
  'ミキサー':DockRegistration.module('音楽ミキサー',buildMusicMixer),
  'ピアノロール・歌唱':DockRegistration.module('ピアノロール・歌唱',buildPianoRoll),
  '楽器・音源ブラウザー':DockRegistration.module('音源エクスプローラー',buildInstrumentBrowser),
  '音楽トランスポート':DockRegistration.module('音楽トランスポート',buildMusicTransport),
  'ドック転送':DockRegistration.module('外部ドック',buildExternalManagerDock),
  'ベクター制作':DockRegistration(DockRole.vector,'素材を新規作成'),
  'プロパティ':DockRegistration.module('プロパティ',buildPropertiesDock),
  '素材固有キーフレーム':DockRegistration.module('素材固有キーフレーム',buildAssetActionDock),
  '素材・姿勢編集':DockRegistration.module('素材・姿勢編集',buildPoseDock),
  '画像編集':DockRegistration.module('画像編集',buildPhotoCraftDock),
  '画像キャンバス':DockRegistration.module('画像キャンバス',buildRasterCanvas),
  '画像ツール':DockRegistration.module('画像ツール',buildRasterTools),
  'サブツール':DockRegistration.module('サブツール',buildRasterSubtools),
  'ツールプロパティ':DockRegistration.module('ツールプロパティ',buildRasterProperties),
  'カラーサークル':DockRegistration.module('カラーサークル',buildRasterColor),
  'ナビゲーター':DockRegistration.module('ナビゲーター',buildRasterNavigator),
  '画像コマンド':DockRegistration.module('画像コマンド',buildRasterCommands),
  '2Dモデリング':DockRegistration.module('2Dモデリング',buildPuppetModeling606),
  blenderModelingDock893:DockRegistration.module(blenderModelingTitle893,buildModelingViewport),
  nomadSculptDock893:DockRegistration.module(nomadSculptTitle893,buildNomadSculptDock893),
  '3Dプロパティ':DockRegistration.module('3Dプロパティ',buildModelingProperties),
  'PBRマテリアル':DockRegistration.module('PBRマテリアル',buildModelingMaterial),
  'UV・テクスチャ':DockRegistration.module('UV・テクスチャ',buildModelingUv),
  'スカルプト':DockRegistration.module('スカルプト',buildModelingSculpt),
  '骨格・リグ':DockRegistration.module('骨格・リグ',buildModelingRig),
  '画像レイヤー':DockRegistration.module('画像レイヤー',buildRasterLayers),
  '書き出し設定':DockRegistration(DockRole.exportOutput,'書き出し設定'),
  'ライブ配信':DockRegistration(DockRole.live,'ライブ配信'),
  '映像・音声入力':DockRegistration(DockRole.input,'映像・音声入力'),
};
DockRegistration? dockRegistration(String id,Iterable<String> external){
  if(retiredDocks.contains(id))return null;
  final builtin=builtinDockRegistry[id];if(builtin!=null)return builtin;
  if(external.contains(id))return DockRegistration(DockRole.externalRelay,id);
  return null;
}
List<String> get sharedDockNames=>builtinDockRegistry.keys.toList(growable:false);
List<String> registeredDockNames(Iterable<String> external)=>
  {...builtinDockRegistry.keys,...external.where((id)=>!retiredDocks.contains(id))}.toList();
/// Known historical IDs are accepted only for validation before pruning layouts.
List<String> savedDockIds(Iterable<String> active)=>{...active,...retiredDocks}.toList();
List<String> primaryDockCatalog(Iterable<String> external)=>registeredDockNames(external);
String dockDisplayName(String id,[Map<String,String> externalTitles=const {}])=>
  externalTitles[id]??builtinDockRegistry[id]?.title??id;
String dockDisplayTitle822(BuildContext context,String id,[Map<String,String> externalTitles=const {}]){
  final ext=externalTitles[id];
  if(ext!=null)return ext;
  if(id==secondaryTimelineDock)return avsFormat822(context,'dock.slotTitle',{'title':avsText822(context,'タイムライン'),'slot':'2'});
  final previewIndex=extraPreviewDocks.indexOf(id);
  if(previewIndex>=0)return avsFormat822(context,'dock.slotTitle',{'title':avsText822(context,'プレイビュー'),'slot':'${previewIndex+2}'});
  return avsText822(context,dockDisplayName(id));
}

/// Editing the common project never requires a timeline widget to be visible.
/// Additional visible views may provide their own navigation context.
List<String> timelinePlacementTargets(Iterable<String> placements,Iterable<String> external)=>
  {'タイムライン',...placements.where((id)=>dockRegistration(id,external)?.role==DockRole.timeline)}.toList();
