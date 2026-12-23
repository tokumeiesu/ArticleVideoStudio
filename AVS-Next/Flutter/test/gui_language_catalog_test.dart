import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/avs_language822.dart';
import 'package:avs_next/avs_gui_l10n.g.dart';
import 'package:avs_next/dock_registry.dart';
import 'package:avs_next/ai_edit_command_l10n.dart';

void main(){
 test('both language aliases reach the same local edit path while ordinary user text is untouched',(){
  expect(avsLocalEditIntent(' APPLY VIDEO DRAFT '),'動画案を適用');
  expect(avsLocalEditIntent('discard clip edit'),'クリップ編集案を破棄');
  expect(avsLocalEditIntent('読み上げ案を適用'),'読み上げ案を適用');
  expect(avsLocalEditIntent('Use the clip named “Apply Video Draft”'),'Use the clip named “Apply Video Draft”');
 });

 test('known workspace and AI notifications are localized without altering technical detail',(){
  const en=AvsUi822(Locale('en')); const ja=AvsUi822(Locale('ja'));
  expect(localizeAvsDiagnostic822(en,'フォルダーを指定してください'),'Choose a folder.');
  expect(localizeAvsDiagnostic822(en,'プロジェクトの自動保存に失敗: 原稿.avs'), 'Could not autosave the project: 原稿.avs');
  expect(localizeAvsDiagnostic822(ja,'プロジェクトの自動保存に失敗: 原稿.avs'), 'プロジェクトの自動保存に失敗: 原稿.avs');
  expect(localizeAvsDiagnostic822(en,'任意の外部エラー'), '任意の外部エラー');
  expect(localizeAvsDiagnostic822(en,'Bad state: 適用する動画案がありません。'),
    'Operation unavailable: There is no video draft to apply.');
  expect(localizeAvsDiagnostic822(en,'FormatException: ファイル上限'),
    'Invalid input: The file exceeds the allowed size.');
  expect(localizeAvsDiagnostic822(en,'Bad state: 原稿.avs'),
    'Bad state: 原稿.avs');

 });

 test('every built-in dock title is English under the English locale',(){
  const ui=AvsUi822(Locale('en'));
  expect(builtinDockRegistry.length,46);
  final jp=RegExp(r'[\u3040-\u30ff\u3400-\u9fff]');
  for(final item in builtinDockRegistry.entries){
   expect(ui.text(item.value.title),isNot(matches(jp)),reason:item.key);
  }
 });

 test('language choices are the catalog, with all existing settings IDs preserved',(){
  expect(AvsLanguage822.values.skip(1).map((e)=>e.id).toSet(),avsLocaleNames.keys.toSet());
  expect(AvsLanguage822.parse('ja').locale,const Locale('ja'));
  expect(AvsLanguage822.parse('en').displayName,'English');
  expect(AvsLanguage822.parse('system').locale,isNull);
 });
 test('localized dynamic labels preserve the unmodified user name and validate arguments',(){
  const en=AvsUi822(Locale('en')); const ja=AvsUi822(Locale('ja'));
  expect(en.message('ai.story.pending',{'name':'自作映像 {count}'}),'Unapplied video draft: 自作映像 {count}');
  expect(ja.message('ai.batch.pending',{'count':4}),'まとめて編集：4件（未適用）');
  expect(()=>en.message('ai.story.pending',{'wrong':'x'}),throwsArgumentError);
 });
 test('legacy label IDs still resolve to the common language data',(){
  expect(const AvsUi822(Locale('en')).text('設定'),'Settings');
  expect(const AvsUi822(Locale('ja')).text('設定'),'設定');
  expect(const AvsUi822(Locale('en')).text('my clip name'),'my clip name');
 });
}

