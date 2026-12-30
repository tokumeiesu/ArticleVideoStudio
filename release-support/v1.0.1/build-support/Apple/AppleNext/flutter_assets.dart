// Reuse the installed Flutter tool's release asset builder without invoking
// Xcode. The generic 'flutter build bundle' selects Android shader formats.
import 'dart:io';

import 'package:flutter_tools/src/base/template.dart';
import 'package:flutter_tools/src/build_info.dart';
import 'package:flutter_tools/src/build_system/build_system.dart';
import 'package:flutter_tools/src/build_system/targets/assets.dart';
import 'package:flutter_tools/src/build_system/targets/common.dart';
import 'package:flutter_tools/src/build_system/targets/native_assets.dart';
import 'package:flutter_tools/src/cache.dart';
import 'package:flutter_tools/src/context_runner.dart';
import 'package:flutter_tools/src/devfs.dart';
import 'package:flutter_tools/src/globals.dart' as globals;
import 'package:flutter_tools/src/isolated/mustache_template.dart';
import 'package:flutter_tools/src/isolated/native_assets/dart_hook_result.dart';
import 'package:flutter_tools/src/isolated/native_assets/native_assets_manifest.dart';

import 'dart:convert' show jsonDecode;

Future<void> main(List<String> args) async {
  final platform = switch (args.first) {
    'ios' => TargetPlatform.ios,
    'macos' => TargetPlatform.darwin,
    _ => throw ArgumentError('Expected ios or macos'),
  };
  Cache.flutterRoot = Platform.environment['FLUTTER_ROOT']!;
  await runInContext(() async {
    final fs = globals.fs;
    final destination = fs.directory(args[1]);
    final output = destination.childDirectory('flutter_assets')..createSync();
    // Both directories are siblings of the unpublished result. They are
    // removed by the Python bridge, even when an SDK target fails.
    final build = destination.parent.childDirectory('avs_sdk')..createSync();
    final useHooks = Platform.environment['AVS_FLUTTER_SDK_HOOKS'] == '1';
    final install =
        Platform.environment['AVS_FLUTTER_INSTALL_CODE_ASSETS'] == '1';
    if (install && !useHooks)
      throw ArgumentError('InstallCodeAssets requires LinkHooks');
    final env = Environment(
      projectDir: fs.currentDirectory,
      packageConfigPath: fs.path.absolute('.dart_tool', 'package_config.json'),
      outputDir: build,
      buildDir: destination.parent.childDirectory('avs_intermediates'),
      cacheDir: globals.cache.getRoot(),
      flutterRootDir: fs.directory(Cache.flutterRoot),
      fileSystem: fs,
      logger: globals.logger,
      artifacts: globals.artifacts!,
      processManager: globals.processManager,
      platform: globals.platform,
      analytics: globals.analytics,
      engineVersion: globals.cache.engineRevision,
      generateDartPluginRegistry: true,
      defines: {
        kTargetPlatform: platform.getName(),
        kBuildMode: 'release',
        if (platform == TargetPlatform.ios) ...{
          kIosArchs: 'arm64',
          kSdkRoot: Platform.environment['SDKROOT'] ?? 'iPhoneOS.sdk',
        } else
          kDarwinArchs: 'arm64 x86_64',
        kDeferredComponents: 'false',
        if (args.length > 2) kDartDefines: encodeDartDefines(args.sublist(2)),
      },
    );
    // Invoke the SDK's kernel_snapshot_program target, exactly as assemble
    // would. Its intermediate app.dill is not listed in --build-outputs.
    final result = await globals.buildSystem.build(const KernelSnapshot(), env);
    if (!result.success) {
      for (final failure in result.exceptions.values) {
        stderr.writeln('${failure.target}: ${failure.exception}');
        if (failure.fatal) stderr.writeln(failure.stackTrace);
      }
      throw StateError('Kernel compilation failed');
    }
    // InstallCodeAssets depends on LinkHooks, which consumes recorded_uses.json
    // when record-use is enabled. Load the *final* combined result only once.
    DartHooksResult hookResult = DartHooksResult.empty();
    final additional = <String, DevFSContent>{};
    if (useHooks) {
      final built = await globals.buildSystem.build(
        install ? const InstallCodeAssets() : const LinkHooks(),
        env,
      );
      if (!built.success) {
        for (final failure in built.exceptions.values) {
          stderr.writeln('${failure.target}: ${failure.exception}');
        }
        throw StateError('Flutter SDK native assets build failed');
      }
      hookResult = await LinkHooks.loadHookResult(env);
      await env.buildDir
          .childFile(LinkHooks.resultFilename)
          .copy(destination.childFile('link_hooks_result.json').path);
      if (install) {
        final manifest = env.buildDir.childFile(
          InstallCodeAssets.nativeAssetsFilename,
        );
        final parsed = NativeAssetsManifest.fromJson(
          jsonDecode(await manifest.readAsString()) as Map<String, Object?>,
        );
        final staged = await manifest.copy(
          destination.childFile('native_assets.json').path,
        );
        additional['NativeAssetsManifest.json'] = DevFSFileContent(staged);
        // Stage only referenced, regular framework members, not a build cache,
        // dSYMs, or symbolic links. macOS has a versioned source framework.
        final copied = <String>{};
        for (final assets in parsed.assets.values) {
          for (final path
              in assets.values.whereType<NativeAssetAbsolutePath>()) {
            final match = RegExp(r'^@rpath/([A-Za-z0-9_.+-]+)\.framework/\1$')
                .firstMatch(path.path);
            if (match == null)
              throw FormatException('Unsafe Apple asset path: ${path.path}');
            final name = match[1]!;
            if (!copied.add(name)) continue;
            final framework = build
                .childDirectory('native_assets')
                .childDirectory('$name.framework');
            final ios = platform == TargetPlatform.ios;
            final source = ios
                ? framework
                : framework.childDirectory('Versions').childDirectory('A');
            final resources = ios ? source : source.childDirectory('Resources');
            final target =
                destination
                    .childDirectory('sdk-frameworks')
                    .childDirectory('$name.framework')
                  ..createSync(recursive: true);
            for (final input in [
              source.childFile(name),
              resources.childFile('Info.plist'),
            ]) {
              if (await input.resolveSymbolicLinks() !=
                  fs.path.join(
                    await build.resolveSymbolicLinks(),
                    fs.path.relative(input.path, from: build.path),
                  )) {
                throw StateError('Linked framework member: ${input.path}');
              }
              await input.copy(target.childFile(input.basename).path);
            }
          }
        }
      }
    }
    for (final filename in [
      KernelSnapshot.dillName,
      KernelSnapshot.recordedUsesFileName,
    ]) {
      await env.buildDir
          .childFile(filename)
          .copy(destination.childFile(filename).path);
    }
    await copyAssets(
      env,
      output,
      dartHookResult: hookResult,
      targetPlatform: platform,
      buildMode: BuildMode.release,
      additionalContent: additional,
    );
  }, overrides: {TemplateRenderer: () => const MustacheTemplateRenderer()});
}
