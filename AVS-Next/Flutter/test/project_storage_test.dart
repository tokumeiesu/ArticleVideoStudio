import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/main.dart';
import 'package:avs_next/platform/project_storage.dart';
import 'package:avs_next/production_jobs.dart';

void main() {
  group('project_storage helpers', () {
    test('normalizes valid paths and rejects relative, NUL, and URI paths', () {
      expect(normalizeProjectDirectory('  /tmp/AVS/  '), '/tmp/AVS');
      expect(normalizeProjectDirectory(r'C:\Users\me\Documents\AVS\'), r'C:\Users\me\Documents\AVS');
      expect(normalizeProjectDirectory('/'), '/');
      expect(normalizeProjectDirectory(r'C:\'), r'C:\');
      expect(normalizeProjectDirectory(''), isNull);
      expect(normalizeProjectDirectory('content://tree/primary:Documents'), isNull);
      expect(normalizeProjectDirectory('/tmp/a\x00b'), isNull);
      expect(isContentProjectUri('content://com.android.externalstorage.documents/tree/primary'), isTrue);
      expect(isContentProjectUri('/storage/emulated/0/Documents/AVS'), isFalse);
      expect(isAbsoluteProjectDirectory('relative/AVS'), isFalse);
      expect(isAbsoluteProjectDirectory('/home/user/Documents/AVS'), isTrue);
      expect(isAbsoluteProjectDirectory(r'C:\Users\user\Documents\AVS'), isTrue);
    });

    test('resolves Documents/AVS on desktop, iOS, Linux fallback, and Android', () async {
      final desktop = await defaultProjectDirectory(
        isAndroidOverride: false,
        isLinuxOverride: false,
        documentsDirOverride: () async => Directory(r'C:\Users\demo\Documents'),
      );
      expect(desktop.path, r'C:\Users\demo\Documents\AVS');

      final linuxFallback = await defaultProjectDirectory(
        isAndroidOverride: false,
        isLinuxOverride: true,
        envOverride: const {'HOME': '/home/demo'},
        documentsDirOverride: () async => throw StateError('no XDG'),
      );
      expect(linuxFallback.path.replaceAll('\\', '/'), '/home/demo/Documents/AVS');

      final android = await defaultProjectDirectory(
        isAndroidOverride: true,
        isLinuxOverride: false,
        documentsDirOverride: () async => Directory('/data/user/0/app/app_flutter'),
      );
      expect(android.path, androidSharedDocumentsAvs);
    });

    test('ensureProjectDirectory creates custom directory and resolves valid overrides', () async {
      final temp = Directory.systemTemp.createTempSync('avs-project-dir-');
      addTearDown(() => temp.deleteSync(recursive: true));
      final custom = joinProjectPath(temp.path, 'CustomProjects');
      final ensured = await ensureProjectDirectory(custom);
      expect(ensured.usedFallback, isFalse);
      expect(ensured.directory.existsSync(), isTrue);

      final resolved = await resolveProjectDirectory(
        custom,
        isAndroidOverride: false,
        isLinuxOverride: false,
        documentsDirOverride: () async => Directory(joinProjectPath(temp.path, 'Docs')),
      );
      expect(resolved.path, custom);

      final ignoredRelative = await resolveProjectDirectory(
        'relative/folder',
        isAndroidOverride: false,
        isLinuxOverride: false,
        documentsDirOverride: () async => Directory(joinProjectPath(temp.path, 'Docs')),
      );
      expect(ignoredRelative.path, joinProjectPath(joinProjectPath(temp.path, 'Docs'), 'AVS'));
    });
  });

  testWidgets('settings dialog lets users pick, enter, persist, and reset default project directory', (tester) async {
    tester.binding.platformDispatcher.localesTestValue = [const Locale('ja', 'JP')];
    addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);

    final temp = Directory.systemTemp.createTempSync('avs-project-settings-');
    addTearDown(() {
      try {
        temp.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows may hold the preference handle briefly.
      }
    });
    final pref = File(joinProjectPath(temp.path, 'appearance.json'));
    final defaultDir = Directory(joinProjectPath(joinProjectPath(temp.path, 'Documents'), 'AVS'));
    final pickedDir = Directory(joinProjectPath(temp.path, 'Picked'));
    final manualDir = Directory(joinProjectPath(temp.path, 'Manual'));
    final jobs = ProductionJobs();
    addTearDown(jobs.close);

    String? nextPick = pickedDir.path;
    Widget app() => AvsApp(
      appearanceFile: () async => pref,
      defaultProjectDirectory: () async => defaultDir,
      pickProjectDirectory: (_) async => nextPick,
      homeBuilder: (settings) => Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => settings(context, jobs),
            child: const Text('OpenSettings'),
          ),
        ),
      ),
    );

    Future<void> waitIO() async {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
      await tester.pumpAndSettle();
    }

    Future<Map<String, dynamic>> readPref() async {
      for (var i = 0; i < 40; i++) {
        await waitIO();
        if (pref.existsSync()) {
          try {
            return jsonDecode(pref.readAsStringSync()) as Map<String, dynamic>;
          } on FormatException {
            // Write may still be flushing.
          }
        }
      }
      fail('appearance.json was not written');
    }

    Future<void> waitForText(String expected) async {
      for (var i = 0; i < 30; i++) {
        final current = find.byKey(const ValueKey('avs-project-dir-value'));
        if (current.evaluate().isNotEmpty && tester.widget<SelectableText>(current).data == expected) {
          return;
        }
        await waitIO();
      }
      final current = find.byKey(const ValueKey('avs-project-dir-value'));
      final actual = current.evaluate().isEmpty ? '<missing>' : tester.widget<SelectableText>(current).data;
      fail('Expected avs-project-dir-value "$expected"; got "$actual"');
    }

    await tester.pumpWidget(app());
    await waitIO();
    await tester.tap(find.text('OpenSettings'));
    await waitForText(defaultDir.path);
    expect(find.text('デフォルトのプロジェクト保存先'), findsOneWidget);

    // Pick custom directory via folder picker.
    await tester.tap(find.byKey(const ValueKey('avs-project-dir-pick')));
    await waitForText(pickedDir.path);
    expect(pickedDir.existsSync(), isTrue);
    final savedAfterPick = await readPref();
    expect(savedAfterPick['projectDirectory'], pickedDir.path);

    // Restart and verify persistence.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(app());
    await waitIO();
    await tester.tap(find.text('OpenSettings'));
    await waitForText(pickedDir.path);

    // Android-style content:// URI opens manual entry dialog with explanation.
    nextPick = 'content://com.android.externalstorage.documents/tree/primary:Documents';
    await tester.tap(find.byKey(const ValueKey('avs-project-dir-pick')));
    await tester.pumpAndSettle();
    expect(find.text('プロジェクト保存先パス'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'relative/path');
    await tester.tap(find.text('適用'));
    await tester.pumpAndSettle();
    expect(find.text('絶対パスのフォルダーを指定してください。'), findsOneWidget);

    // Enter valid manual absolute path.
    await tester.tap(find.byKey(const ValueKey('avs-project-dir-manual')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), manualDir.path);
    await tester.tap(find.text('適用'));
    await waitForText(manualDir.path);
    expect(manualDir.existsSync(), isTrue);
    final savedAfterManual = await readPref();
    expect(savedAfterManual['projectDirectory'], manualDir.path);

    // Reset to default omits projectDirectory from appearance.json.
    await tester.tap(find.byKey(const ValueKey('avs-project-dir-reset')));
    await waitForText(defaultDir.path);
    for (var i = 0; i < 40; i++) {
      await waitIO();
      try {
        final doc = jsonDecode(pref.readAsStringSync()) as Map<String, dynamic>;
        if (!doc.containsKey('projectDirectory')) return;
      } on FormatException {
        // Serialized write may still be flushing.
      }
    }
    fail('projectDirectory was not cleared from appearance.json');
  });
}
