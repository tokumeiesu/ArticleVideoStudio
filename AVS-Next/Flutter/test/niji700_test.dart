import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/niji_embedded696.dart';
import 'package:avs_next/niji_preview699.dart';

void main(){
  test('Inactive tracker refuses layer commands and keeps default mask',(){
    final tracker=NijiEmbedded696((){});
    expect(tracker.previewMode700,3);
    expect(tracker.setPreviewMode700(0),isFalse);
    expect(tracker.setPreviewMode700(4),isFalse);
    expect(tracker.diagnosticSignals700,isEmpty);
    expect(tracker.previewMode700,3);
    tracker.close();
  });
  testWidgets('Legacy SDK keeps layer controls disabled; scoped B shortcut toggles diagnostics',(tester)async{
    final tracker=NijiEmbedded696((){});
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:NijiPreview699(tracker:tracker))));
    FilterChip chip(String name)=>tester.widget<FilterChip>(find.widgetWithText(FilterChip,name));
    expect(chip('Video (V)').onSelected,isNull);
    expect(chip('Wire (W)').onSelected,isNull);
    expect(chip('Blendshape (B)').selected,isFalse);
    await tester.tap(find.text('Waiting for camera frame'));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.pump();
    expect(chip('Blendshape (B)').selected,isTrue);
    expect(find.text('No face signals'),findsOneWidget);
    await tester.tap(find.widgetWithText(FilterChip,'Blendshape (B)'));
    await tester.pump();
    expect(chip('Blendshape (B)').selected,isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
    tracker.close();
  });
}
