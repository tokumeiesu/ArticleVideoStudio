// Build the official Flutter manifest from the WSL dynamic code assets.
// AVS rewrites install names on Linux, so use the verified final @rpath,
// not the original Linux output filename and not a Windows host path.
import 'dart:convert';
import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:flutter_tools/src/isolated/native_assets/macos/native_assets_host.dart'
    show assetTargetLocationsApple;
import 'package:flutter_tools/src/isolated/native_assets/native_assets.dart';
import 'package:flutter_tools/src/isolated/native_assets/native_assets_manifest.dart';
import 'package:hooks/hooks.dart' show EncodedAsset;

void main(List<String> args) {
  if (args.length != 2) throw ArgumentError('input output');
  final rows = jsonDecode(File(args[0]).readAsStringSync()) as List<Object?>;
  final expected = <FlutterCodeAsset, String>{};
  final ids = <(String, String)>{};
  for (final row in rows.cast<Map<String, Object?>>()) {
    final encoded = EncodedAsset.fromJson(row['asset'] as Map<String, Object?>);
    if (!encoded.isCodeAsset) throw FormatException('Not a code asset');
    final code = CodeAsset.fromEncoded(encoded);
    final asset = FlutterCodeAsset(
      codeAsset: code,
      os: OS.fromString(row['os'] as String),
      architecture: Architecture.fromString(row['arch'] as String),
    );
    if (code.linkMode is! DynamicLoadingBundled ||
        !ids.add((asset.targetString, code.id))) {
      throw FormatException('Invalid or duplicate bundled asset: ' + code.id);
    }
    expected[asset] = row['bundlePath'] as String;
  }
  final locations = assetTargetLocationsApple(expected.keys.toList());
  for (final entry in expected.entries) {
    if (locations[entry.key]?.bundlePath?.path != entry.value) {
      throw FormatException(
        'Installed framework differs from Flutter Apple mapping',
      );
    }
  }
  final manifest = NativeAssetsManifest.fromTargetLocations(locations);
  final decoded = NativeAssetsManifest.fromJson(manifest.toJson());
  File(args[1]).writeAsStringSync(decoded.toJsonString());
}
