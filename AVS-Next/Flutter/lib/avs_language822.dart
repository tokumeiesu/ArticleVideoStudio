import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

enum AvsLanguage822 {
 system('system',null), japanese('ja',Locale('ja')), english('en',Locale('en'));
 const AvsLanguage822(this.id,this.locale);
 final String id;
 final Locale? locale;
 static AvsLanguage822 parse(Object? raw)=>values.firstWhere((v)=>v.id==raw,orElse:()=>system);
}

const avsLocales822=[Locale('ja'),Locale('en')];
Locale resolveAvsLocale822(List<Locale>? locales,Iterable<Locale> supported){
 for(final requested in locales??const <Locale>[]){
  for(final local in supported){if(requested.languageCode==local.languageCode)return local;}
 }
 return const Locale('ja');
}

class AvsUi822 {
 const AvsUi822(this.locale);
 final Locale locale;
 static const delegate=_AvsUiDelegate822();
 static AvsUi822 of(BuildContext context)=>Localizations.of<AvsUi822>(context,AvsUi822)??const AvsUi822(Locale('ja'));
 String text(String japanese,[String? english])=>locale.languageCode=='en'?english??_english[japanese]??japanese:japanese;

 static const _english={
  '設定':'Settings','表示言語':'Display language','端末設定に合わせる':'Follow device language',
  '環境の導入・検証':'Install and verify runtimes','全機能共通の自動セットアップ':'Automatic setup for all features',
  'テーマカラー':'Theme color','外観モード':'Appearance','デバイス設定':'System theme',
  'ライト':'Light','ダーク':'Dark','閉じる':'Close','取消':'Cancel',
  '素材':'Media','編集':'Edit','書き出し':'Export','画像編集':'Image Editing',
  '2Dモデリング':'2D Modeling','3Dモデリング':'3D Modeling','アニメーション':'Animation','DAW':'DAW',
  'Blender準拠3Dモデリング':'Blender-style 3D Modeling','Nomad Sculpt風3Dモデリング':'Nomad Sculpt-style 3D Modeling',
  'ドック一覧':'Dock list','自由分割':'Free-form layout','ドック名・用途で検索':'Search docks by name or purpose',
  '配置済み':'In this workspace','このワークスペースに配置':'Add to this workspace','配置から外す':'Remove from layout','外部ドック登録':'Register external dock',
  'タイムライン':'Timeline','階層管理':'Hierarchy','素材プール':'Media Pool','汎用素材プール':'General Media Pool',
  'プレイビュー':'Preview','資料画像検索':'Reference Image Search','生成AI':'Generative AI','スライドエディター':'Slide Editor',
  'ComfyUI互換':'ComfyUI Compatibility','AI作曲・編曲':'AI Composition and Arrangement','映像・音声解析':'Video & Audio Analysis',
  'AI編集':'AI Editing','音声・会話':'Speech & Dialogue','音楽ミキサー':'Music Mixer','ピアノロール・歌唱':'Piano Roll & Vocals',
  '音源エクスプローラー':'Instrument Browser','音楽トランスポート':'Music Transport','外部ドック':'External Docks',
  '素材を新規作成':'Create Media','プロパティ':'Properties','素材固有キーフレーム':'Asset Keyframes','素材・姿勢編集':'Asset & Pose Editing',
  '画像キャンバス':'Image Canvas','画像ツール':'Image Tools','サブツール':'Subtools','ツールプロパティ':'Tool Properties',
  'カラーサークル':'Color Wheel','ナビゲーター':'Navigator','画像コマンド':'Image Commands','3Dプロパティ':'3D Properties',
  'PBRマテリアル':'PBR Materials','UV・テクスチャ':'UV & Textures','スカルプト':'Sculpt','骨格・リグ':'Skeleton & Rig',
  '画像レイヤー':'Image Layers','書き出し設定':'Export Settings','ライブ配信':'Live Streaming','映像・音声入力':'Video & Audio Input',
  'プロジェクト操作':'Project actions','プロジェクトを開く':'Open project','新規':'New','Next新規':'New Next project',
  'Next保存':'Save Next project','ドック配置保存':'Save dock layout','保存したドック配置を復元':'Restore dock layout',
  'Nextプロジェクトを開く':'Open Next project','Foundation読取専用インポート':'Import Foundation project (read-only)',
  '画面キャプチャーをすべて停止':'Stop all screen captures',
 };
}

class _AvsUiDelegate822 extends LocalizationsDelegate<AvsUi822> {
 const _AvsUiDelegate822();
 @override bool isSupported(Locale locale)=>avsLocales822.any((l)=>l.languageCode==locale.languageCode);
 @override Future<AvsUi822> load(Locale locale)=>SynchronousFuture(AvsUi822(locale));
 @override bool shouldReload(_AvsUiDelegate822 old)=>false;
}

String avsText822(BuildContext context,String japanese,[String? english])=>AvsUi822.of(context).text(japanese,english);
