import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/ai_production.dart';
import 'package:avs_next/core.dart';
import 'package:avs_next/dock_services.dart';
import 'package:avs_next/environment_whisper.dart';
import 'package:avs_next/generation_docks.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:avs_next/project_session.dart';
import 'package:avs_next/project_transfer.dart';
import 'package:avs_next/project_transport.dart';

void main() {
  testWidgets('transcription callback respects selection, writability and runtime availability', (tester) async {
    final ai = AiProduction();
    final jobs = ProductionJobs();
    final session = ProjectSession((request) => <String,dynamic>{}, () {});
    final transport = ProjectTransport(readState: () => session.state,
      canPlay: () => false, seekCore: (_) {}, changed: () {}, reportError: (_) {},
      createAudio: () => throw StateError('audio must not start in this test'));
    final transfers = ProjectTransfer(session);
    final assets = <Json>[
      {'id':'a','kind':'audio','name':'Audio'},
      {'id':'v','kind':'video','name':'Video'},
      {'id':'i','kind':'image','name':'Image'},
    ];
    Future<void> show(String? id, {bool readOnly = false, bool aiBusy = false}) async {
      ai.busy = aiBusy;
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: DockServices(
        ai: ai, registerExternalDock: () {}, jobs: jobs, transport: transport,
        transfers: transfers, focus: session.focus, changeFolderFocus: session.focus.setFolder,
        snapshot: <String,dynamic>{'revision': 1, 'project': {'assets':assets,'read_only':readOnly}},
        selectedAssetId: id, busy: false, selectAsset: (_) {}, execute: (_) => <String,dynamic>{},
        command: (_) {}, select: (_, __) {}, child: const MediaAnalysisDock(),
      ))));
      await tester.pump();
    }
    FilledButton button() => tester.widget<FilledButton>(find.widgetWithText(FilledButton,'文字起こし付きで解析'));
    FilledButton plain() => tester.widget<FilledButton>(find.widgetWithText(FilledButton,'選択素材を解析'));
    await show(null); expect(button().onPressed,isNull); expect(plain().onPressed,isNull);
    await show('i'); expect(button().onPressed,isNull); expect(plain().onPressed,isNull);
    await show('a',readOnly:true); expect(button().onPressed,isNull); expect(plain().onPressed,isNull);
    await show('a',aiBusy:true); expect(button().onPressed,isNull); expect(plain().onPressed,isNull);
    for (final id in ['a','v']) {
      await show(id);
      expect(plain().onPressed,isNotNull);
      expect(button().onPressed,whisperAvailable ? isNotNull : isNull);
    }
    expect(tester.takeException(),isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    ai.dispose(); jobs.close(); transport.close(); session.close();
  });
}
