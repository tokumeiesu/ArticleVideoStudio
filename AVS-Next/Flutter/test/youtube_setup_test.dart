import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/youtube_setup.dart';
import 'package:avs_next/youtube_studio_guide.dart';
import 'package:avs_next/platform/encoder_probe.dart';

void main(){
  const sample='test-0000-fake-1111';
  test('opaque key format and explicit confirmation',(){
    expect(normalizeYouTubeKey('  $sample  '),sample);
    for(final bad in [null,'','rtmps://example.invalid/live2/key','abcdefgh?x','abcd efgh','abcd\nefgh',List.filled(257,'a').join()]){expect(normalizeYouTubeKey(bad),isNull);}
    expect(looksLikeCopiedYouTubeKey(sample),isTrue);
    expect(looksLikeCopiedYouTubeKey('abcdefgh'),isFalse);
    expect(youtubeDestination(sample),'rtmps://a.rtmps.youtube.com:443/live2/$sample');
    expect(()=>youtubeDestination('https://example.invalid'),throwsFormatException);
    final session=YouTubeSetupSession();addTearDown(session.dispose);
    expect(session.ready,isFalse);session.keyController.text=sample;expect(session.ready,isFalse);
    session.confirm(true);expect(session.ready,isTrue);
    session.setBitrate(0);expect(session.ready,isFalse);session.setBitrate(8000);expect(session.ready,isTrue);
    session.keyController.text='test-2222-fake-3333';expect(session.confirmed,isFalse);
    session.confirm(true);session.reset();expect(session.ready,isFalse);expect(session.keyController.text,isEmpty);expect(session.bitrateController.text,'8000');
  });
  test('RTMPS must be in output and probe has no destination',(){
    expect(hasRtmpsOutput('Input:\n  rtmps\nOutput:\n  rtmp\n'),isFalse);
    expect(hasRtmpsOutput('Input:\n  rtmp\nOutput:\n  rtmps\n'),isTrue);
    expect(localFlvProbeArgs.last,'pipe:1');expect(localFlvProbeArgs.any((s)=>s.contains('://')),isFalse);
  });
  testWidgets('manual paste rejects URL and does not expose key; sending disabled',(tester) async {
    final session=YouTubeSetupSession();String? clipboard='rtmps://a.rtmps.youtube.com/live2/';
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:SingleChildScrollView(child:YouTubeSetupPanel(session:session,openStudio:()async=>true,readClipboard:()async=>clipboard)))));
    expect(find.byType(YouTubeStudioGuide),findsOneWidget);
    final paste=find.text('コピーしたキーを貼り付け');await tester.ensureVisible(paste);await tester.tap(paste);await tester.pumpAndSettle();
    expect(session.valid,isFalse);expect(find.text('キーのみをコピーしてください（URLは不可）。'),findsOneWidget);
    clipboard=sample;await tester.tap(paste);await tester.pumpAndSettle();expect(session.valid,isTrue);expect(session.confirmed,isFalse);
    expect(tester.widget<TextField>(find.byType(TextField).first).obscureText,isTrue);
    final confirm=find.text('配信先・公開範囲を確認しました');await tester.ensureVisible(confirm);await tester.tap(confirm);await tester.pumpAndSettle();expect(session.ready,isTrue);
    final send=find.widgetWithText(FilledButton,'配信を開始（送信未接続）');expect(tester.widget<FilledButton>(send).onPressed,isNull);
    await tester.pumpWidget(const SizedBox());session.dispose();
  });
  testWidgets('one opted-in return reads a changed grouped key once',(tester)async{
    final session=YouTubeSetupSession();int reads=0,opens=0;String? clipboard='old0-0000-fake-1111';
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:SingleChildScrollView(child:YouTubeSetupPanel(session:session,openStudio:()async{opens++;return true;},readClipboard:()async{reads++;return clipboard;})))));
    final auto=find.text('コピーしたキーを自動反映');await tester.ensureVisible(auto);await tester.tap(auto);await tester.pumpAndSettle();
    final open=find.text('配信管理を開く');await tester.ensureVisible(open);await tester.tap(open);await tester.pumpAndSettle();expect(reads,1);expect(opens,1);
    clipboard=sample;tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);await tester.pumpAndSettle();
    expect(session.keyController.text,sample);expect(session.confirmed,isFalse);expect(reads,2);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);await tester.pumpAndSettle();expect(reads,2);
    await tester.pumpWidget(const SizedBox());session.dispose();
  });
  testWidgets('late clipboard result cannot replace typed key',(tester) async {
    final session=YouTubeSetupSession();final pending=Completer<String?>();
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:SingleChildScrollView(child:YouTubeSetupPanel(session:session,openStudio:()async=>true,readClipboard:()=>pending.future)))));
    final paste=find.text('コピーしたキーを貼り付け');await tester.ensureVisible(paste);await tester.tap(paste);await tester.pump();
    session.keyController.text='test-2222-fake-3333';pending.complete(sample);await tester.pumpAndSettle();expect(session.keyController.text,'test-2222-fake-3333');
    await tester.pumpWidget(const SizedBox());session.dispose();
  });
}
