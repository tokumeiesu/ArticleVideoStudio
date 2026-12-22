import 'core.dart';

/// Order follows PhotoCraft ui-egui/src/menu_catalog.rs. Unsupported entries
/// remain disabled; single-PNG contents use a temporary child editing session.
const photoSmartMenu=[
  ('convert','スマートオブジェクトに変換'),
  ('copy','コピーによる新規スマートオブジェクト'),
  ('',''),
  ('reveal','ファイルの場所を表示'),
  ('',''),
  ('update','変更されたコンテンツを更新'),
  ('update_all','すべての変更されたコンテンツを更新'),
  ('',''),
  ('edit','コンテンツを編集'),
  ('reset','変形をリセット'),
  ('relink','ファイルに再リンク…'),
  ('replace','コンテンツを置き換え…'),
  ('export','コンテンツを書き出し…'),
  ('',''),
  ('embed','リンクされたコンテンツを埋め込み'),
  ('embed_all','すべてのリンクを埋め込み'),
  ('linked','リンクに変換…'),
  ('to_layers','レイヤーに変換'),
];
bool photoSmartAllowed(Json? layer,String action){
  if(layer==null||layer['kind']!='image')return false;
  final smart=layer['photo_smart']!=null;
  return action=='convert'? !smart&&layer['photo_effect']==null&&(layer['path'] as String).toLowerCase().endsWith('.png'):
    smart&&(action=='reset'?((layer['transform_keys'] as List?)?.isEmpty??true):const ['copy','edit','replace','export','to_layers'].contains(action));
}
