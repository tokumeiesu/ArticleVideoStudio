import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/avs_language822.dart';
import 'package:avs_next/dock_catalog819.dart';
import 'package:avs_next/dock_registry.dart';
import 'package:avs_next/expressive_theme.dart';
import 'package:avs_next/main.dart';
import 'package:avs_next/production_jobs.dart';

void main(){
 test('device locales choose supported preferences and safely fall back to Japanese',(){
  expect(resolveAvsLocale822([const Locale('el'),const Locale('en','GB')],avsLocales822),const Locale('en'));
  expect(resolveAvsLocale822([const Locale('el')],avsLocales822),const Locale('ja'));
  expect(AvsLanguage822.parse('bogus'),AvsLanguage822.system);
  expect(AvsLanguage822.parse('ja'),AvsLanguage822.japanese);
  expect(resolveAvsLocale822([const Locale('zh','TW')],avsLocales822),const Locale.fromSubtags(languageCode:'zh',scriptCode:'Hant'));
  expect(resolveAvsLocale822([const Locale('zh','HK')],avsLocales822),const Locale.fromSubtags(languageCode:'zh',scriptCode:'Hant'));
  expect(resolveAvsLocale822([const Locale.fromSubtags(languageCode:'zh',scriptCode:'Hant')],avsLocales822),const Locale.fromSubtags(languageCode:'zh',scriptCode:'Hant'));
  expect(resolveAvsLocale822([const Locale('zh','CN')],avsLocales822),const Locale('zh'));
  expect(resolveAvsLocale822([const Locale('zh')],avsLocales822),const Locale('zh'));
  expect(resolveAvsLocale822([const Locale('fr','FR')],avsLocales822),const Locale('fr'));
  expect(resolveAvsLocale822([const Locale('pt','BR')],avsLocales822),const Locale('pt'));
  expect(resolveAvsLocale822([const Locale('ko','KR')],avsLocales822),const Locale('ko'));
  expect(resolveAvsLocale822([const Locale('es','MX')],avsLocales822),const Locale('es'));
  expect(resolveAvsLocale822([const Locale('de','DE')],avsLocales822),const Locale('de'));
  expect(resolveAvsLocale822([const Locale('it','IT')],avsLocales822),const Locale('it'));
  expect(resolveAvsLocale822([const Locale('ru','RU')],avsLocales822),const Locale('ru'));
 });
 testWidgets('settings change live, translate the workspace and persist across app restart',(tester)async{
  tester.binding.platformDispatcher.localesTestValue=[const Locale('el','GR')];
  addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
  final root=Directory.systemTemp.createTempSync('avs-appearance822-');
  addTearDown((){try{root.deleteSync(recursive:true);}on FileSystemException{ /* Windows may still be closing the final test preference handle. */ }});
  final pref=File(root.path+Platform.pathSeparator+'appearance.json');
  pref.writeAsStringSync('{"seed":4,"mode":1}');
  final jobs=ProductionJobs();
  addTearDown(jobs.close);
  String? selected;
  Widget app()=>AvsApp(appearanceFile:()async=>pref,homeBuilder:(settings)=>Builder(builder:(context)=>Scaffold(body:Column(children:[
   ExpressiveWorkspaceTabs(names:const ['素材','編集','設定'],selected:'編集',onSelected:(id)=>selected=id,actions:const []),
   TextButton(onPressed:()=>settings(context,jobs),child:Text(avsText822(context,'設定'))),
   TextButton(onPressed:()=>showDockCatalog819(context,external:const [],dockTitle:(id)=>avsText822(context,dockDisplayName(id)),
    isPlaced:(_)=>false,showDock:(id)=>selected=id,hideDock:(_){}),child:Text(avsText822(context,'ドック一覧'))),
  ]))));
  Future<void> waitIO()async{await tester.runAsync(()=>Future<void>.delayed(const Duration(milliseconds:120)));await tester.pumpAndSettle();}
  Future<void> saved(String expected) async {
   for(var attempt=0;attempt<40;attempt++){
    await waitIO();
    try{final doc=jsonDecode(pref.readAsStringSync());if(doc['language']==expected)return;}
    on FormatException{ /* A serialized write may still be in progress. */ }
   }
   fail('appearance language was not saved: '+expected);
  }
  Future<void> choose(String label)async{
   await tester.tap(find.byKey(const ValueKey('avs-display-language')));await tester.pumpAndSettle();
   await tester.tap(find.text(label).last);await tester.pumpAndSettle();
  }
  await tester.pumpWidget(app());await waitIO();
  expect(find.byTooltip('編集'),findsOneWidget);
  await tester.tap(find.widgetWithText(TextButton,'設定'));
  for(var i=0;i<20&&find.text('表示言語').evaluate().isEmpty;i++){await waitIO();}
  expect(find.text('表示言語'),findsOneWidget);
  await choose('English');
  expect(find.text('Display language'),findsOneWidget);
  expect(find.text('Theme color'),findsOneWidget);
  await tester.tap(find.widgetWithText(TextButton,'Close'));await tester.pumpAndSettle();
  expect(find.byTooltip('Edit'),findsOneWidget);
  expect(find.byTooltip('設定'),findsOneWidget);
  await tester.tap(find.widgetWithText(TextButton,'Dock list'));await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField),'Timeline');await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ListTile,'Timeline'));await tester.pumpAndSettle();
  expect(selected,'タイムライン');
  await saved('en');
  expect(jsonDecode(pref.readAsStringSync()),{'seed':4,'mode':1,'language':'en'});
  await tester.pumpWidget(const SizedBox.shrink());await tester.pumpWidget(app());
  for(var i=0;i<20&&find.widgetWithText(TextButton,'Settings').evaluate().isEmpty;i++){await waitIO();}
  expect(find.widgetWithText(TextButton,'Settings'),findsOneWidget);
  await tester.tap(find.widgetWithText(TextButton,'Settings'));await tester.pumpAndSettle();
  await choose('Follow device language');
  expect(find.text('表示言語'),findsOneWidget);
  await choose('日本語');
  expect(find.text('表示言語'),findsOneWidget);
  await saved('ja');
  expect(jsonDecode(pref.readAsStringSync())['language'],'ja');
 });
}
