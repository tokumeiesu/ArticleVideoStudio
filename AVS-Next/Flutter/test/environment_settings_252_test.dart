import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/environment_setup.dart';
import 'package:avs_next/environment_python.dart';
import 'package:avs_next/production_jobs.dart';

void main(){
  test('CPython diagnostics reject unsupported ABI and non-isolated environment',(){
    final fixture={'implementation':'cpython','bits':64,'version':[3,12,1],'machine':'AMD64','isolated':true,'no_site':true,'ignore_environment':true,'no_user_site':true};
    expect(parseDesktopPythonProbe(jsonEncode(fixture)),'3.12.1');
    for(final patch in [{'bits':32},{'implementation':'pypy'},{'version':[3,14,0]},{'no_site':false},{'isolated':false},{'machine':'unknown'}]){
      expect(()=>parseDesktopPythonProbe(jsonEncode({...fixture,...patch})),throwsFormatException);
    }
  });
  testWidgets('settings route opens catalogue without any DockServices ancestor',(tester)async{
    final jobs=ProductionJobs();addTearDown(jobs.close);
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(context)=>TextButton(onPressed:()=>showEnvironmentSetup(context,jobs:jobs),child:const Text('設定から開く'))))));
    await tester.tap(find.text('設定から開く'));await tester.pumpAndSettle();
    expect(find.text('環境の導入・検証'),findsOneWidget);
    final detail=find.text('環境・検査の詳細');
    await tester.ensureVisible(detail);await tester.tap(detail);await tester.pumpAndSettle();
    expect(find.text('デスクトップPython'),findsOneWidget);
    expect(find.text('DAW・外部プラグイン'),findsOneWidget);
    await tester.tap(find.text('閉じる'));await tester.pumpAndSettle();expect(tester.takeException(),isNull);
  });
}
