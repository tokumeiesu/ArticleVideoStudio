import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/ai_docks.dart';
import 'package:avs_next/avs_language822.dart';
import 'package:avs_next/caption_dock900.dart';
import 'package:avs_next/subtitles436.dart';

void main() {
  for (final en in [false, true]) {
    final locale = Locale(en ? 'en' : 'ja');
    testWidgets('AI settings use the selected language: $locale', (tester) async {
      await tester.pumpWidget(MaterialApp(
        locale: locale, supportedLocales: avsLocales822,
        localizationsDelegates: const [AvsUi822.delegate, ...GlobalMaterialLocalizations.delegates],
        home: Builder(builder: (context) => Scaffold(body: TextButton(
          onPressed: () => showAiEditSettings941(context), child: const Text('Open')))),
      ));
      await tester.tap(find.text('Open')); await tester.pumpAndSettle();
      final auto = en ? 'Apply video editing drafts automatically' : '動画編集案を自動適用';
      final sound = en ? 'Use registered music and sound effects' : '登録済みの音楽・効果音を使う';
      final review = en ? 'Review video before applying' : '適用前に映像を検証';
      expect(find.text(auto), findsOneWidget); expect(find.text(sound), findsOneWidget);
      expect(find.text(en ? '動画編集案を自動適用' : 'Apply video editing drafts automatically'), findsNothing);
      await tester.tap(find.text(auto)); await tester.pumpAndSettle();
      expect(find.text(review), findsOneWidget);
      await tester.tap(find.text(auto)); await tester.pumpAndSettle();
      await tester.tap(find.text(en ? 'Close' : '閉じる')); await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    });
    testWidgets('Caption style panel uses the selected language: $locale',(tester) async {
      await tester.pumpWidget(MaterialApp(
        locale:locale, supportedLocales:avsLocales822,
        localizationsDelegates: const [AvsUi822.delegate, ...GlobalMaterialLocalizations.delegates],
        home:Builder(builder:(context)=>Scaffold(body:TextButton(onPressed:()=>
          showCaptionStyleEditor941(context, SubtitleStyle827.white, requireName:false),
          child:const Text('Open')))),
      ));
      await tester.tap(find.text('Open')); await tester.pumpAndSettle();
      expect(find.text(en?'Create caption preset':'テロッププリセットを作成'),findsOneWidget);
      expect(find.text(en?'Font':'フォント'),findsOneWidget);
      await tester.tap(find.text(en?'Appearance':'外観')); await tester.pumpAndSettle();
      expect(find.text(en?'Fill':'塗り'),findsOneWidget);
      expect(find.text(en?'塗り':'Fill'),findsNothing);
      await tester.tap(find.text(en?'Cancel':'取消')); await tester.pumpAndSettle();
      expect(find.byType(AlertDialog),findsNothing);
    });
  }
}

