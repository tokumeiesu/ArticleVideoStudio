import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/core.dart';
import 'package:avs_next/dock_services.dart';
import 'package:avs_next/modeling_docks.dart';
import 'package:avs_next/project_session.dart';
import 'package:avs_next/project_transfer.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:avs_next/project_transport.dart';

void main() {
  test('main.dart scheduleModelingStartup only binds existing scene folder without creating one', () {
    final source = File('lib/main.dart').readAsStringSync();
    expect(source.contains('modelingStartupPending'), isFalse);
    final start = source.indexOf('void scheduleModelingStartup()');
    expect(start, greaterThanOrEqualTo(0));
    final end = source.indexOf('void createModelingPrimitive(', start);
    expect(end, greaterThan(start));
    final body = source.substring(start, end);
    expect(body.contains("'add_folder'"), isFalse);
    expect(body.contains("bindEditorFolder(roots.single['id'] as String,'scene')"), isTrue);

    final createEnd = source.indexOf('Future<void> saveModelingPlacement(', end);
    final createBody = source.substring(end, createEnd);
    expect(createBody.contains("'op':'create_mesh_placement'"), isTrue);
    expect(createBody.contains("'parent':folder"), isTrue);
    expect(createBody.contains("bindEditorFolder(id,'scene')"), isTrue);
  });

  testWidgets('opening empty modeling viewport executes no commands until a mesh primitive is added', (tester) async {
    final commands = <Json>[];
    final createdPrimitives = <String>[];
    final jobs = ProductionJobs();
    final state = <String, dynamic>{
      'revision': 0,
      'tick': 0,
      'selection': <String>[],
      'project': <String, dynamic>{
        'name': 'Empty',
        'tick_rate': 1000,
        'lanes': <Json>[{'id': 'lane-1', 'name': 'Layer 1'}],
        'nodes': <Json>[],
        'assets': <Json>[],
      },
    };
    final session = ProjectSession((_) => state, () {});
    session.dispatch({'op': 'state'});
    final transport = ProjectTransport(
      readState: () => state,
      canPlay: () => true,
      seekCore: (_) {},
      changed: () {},
      reportError: (_) {},
      createAudio: () => throw UnimplementedError(),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: DockServices(
          transport: transport,
          snapshot: state,
          transfers: ProjectTransfer(session),
          focus: session.focus,
          changeFolderFocus: (_, __) => false,
          registerExternalDock: () {},
          jobs: jobs,
          selectedAssetId: null,
          busy: false,
          selectAsset: (_) {},
          execute: (cmd) {
            commands.add(cmd);
            return state;
          },
          command: commands.add,
          select: (_, __) {},
          modeling: ModelingBindings(
            save: (_, __, ___, ____, _____) async {},
            createPrimitive: createdPrimitives.add,
            create: () {},
            importObj: () {},
            importGltf: () {},
            export: (_, __) {},
          ),
          child: const Scaffold(body: ModelingDock('viewport')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(commands, isEmpty);
    expect(createdPrimitives, isEmpty);

    await tester.tap(find.text('追加'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('メッシュ ▸ 立方体'));
    await tester.pumpAndSettle();

    expect(commands, isEmpty);
    expect(createdPrimitives, ['cube']);

    await tester.pumpWidget(const SizedBox.shrink());
    session.close();
    jobs.close();
    transport.close();
  });
}
