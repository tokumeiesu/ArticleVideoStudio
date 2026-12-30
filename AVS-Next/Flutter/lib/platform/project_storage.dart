import 'dart:io';
import 'package:path_provider/path_provider.dart';

/// Shared helper for the cross-OS default project folder (`Documents/AVS`) and
/// optional user-configured override stored in `appearance.json`.
String joinProjectPath(String base, String name) {
  final trimmed = base.replaceAll(RegExp(r'[\\/]+$'), '');
  final cleanName = name.replaceAll(RegExp(r'^[\\/]+'), '');
  if (trimmed.isEmpty) return '${Platform.pathSeparator}$cleanName';
  final sep = trimmed.contains('\\') && !trimmed.contains('/') ? '\\' : Platform.pathSeparator;
  return '$trimmed$sep$cleanName';
}

bool isContentProjectUri(String raw) => raw.trim().toLowerCase().startsWith('content://');

String? normalizeProjectDirectory(Object? raw) {
  if (raw is! String) return null;
  var value = raw.trim();
  if (value.isEmpty || value.contains('\x00') || value.contains('://')) return null;
  // Preserve filesystem roots such as "/" or "C:\".
  if (!RegExp(r'^([A-Za-z]:[\\/]|/)$').hasMatch(value)) {
    value = value.replaceAll(RegExp(r'[\\/]+$'), '');
  }
  return value.isEmpty ? null : value;
}

bool isAbsoluteProjectDirectory(String raw) {
  final value = normalizeProjectDirectory(raw);
  if (value == null) return false;
  return RegExp(r'^([A-Za-z]:[\\/]|\\\\|/)').hasMatch(value);
}

const String androidSharedDocumentsAvs = '/storage/emulated/0/Documents/AVS';

/// Resolves the OS-standard `Documents/AVS` directory.
///
/// - Windows/macOS/iOS: `<Documents>/AVS` via `path_provider`.
/// - Linux: XDG `DOCUMENTS` via `path_provider`, falling back to `$HOME/Documents/AVS`.
/// - Android: shared `/storage/emulated/0/Documents/AVS` (with scoped-storage
///   fallback handled by [ensureProjectDirectory] when direct creation is denied).
Future<Directory> defaultProjectDirectory({
  bool? isAndroidOverride,
  bool? isLinuxOverride,
  Map<String, String>? envOverride,
  Future<Directory> Function()? documentsDirOverride,
}) async {
  final isAndroid = isAndroidOverride ?? Platform.isAndroid;
  if (isAndroid) return Directory(androidSharedDocumentsAvs);
  final docsProvider = documentsDirOverride ?? getApplicationDocumentsDirectory;
  final isLinux = isLinuxOverride ?? Platform.isLinux;
  if (isLinux) {
    try {
      final docs = await docsProvider();
      if (docs.path.trim().isNotEmpty) {
        return Directory(joinProjectPath(docs.path, 'AVS'));
      }
    } catch (_) {
      final env = envOverride ?? Platform.environment;
      final home = env['HOME']?.trim();
      if (home != null && home.isNotEmpty) {
        return Directory(joinProjectPath(joinProjectPath(home, 'Documents'), 'AVS'));
      }
      rethrow;
    }
  }
  final docs = await docsProvider();
  return Directory(joinProjectPath(docs.path, 'AVS'));
}

Future<Directory> resolveProjectDirectory(
  String? customPath, {
  bool? isAndroidOverride,
  bool? isLinuxOverride,
  Map<String, String>? envOverride,
  Future<Directory> Function()? documentsDirOverride,
}) async {
  final normalized = normalizeProjectDirectory(customPath);
  if (normalized != null && isAbsoluteProjectDirectory(normalized)) {
    return Directory(normalized);
  }
  return defaultProjectDirectory(
    isAndroidOverride: isAndroidOverride,
    isLinuxOverride: isLinuxOverride,
    envOverride: envOverride,
    documentsDirOverride: documentsDirOverride,
  );
}

typedef ResolvedProjectDirectory = ({Directory directory, bool usedFallback});

Future<ResolvedProjectDirectory> ensureProjectDirectory(
  String? customPath, {
  bool? isAndroidOverride,
  bool? isLinuxOverride,
  Map<String, String>? envOverride,
  Future<Directory> Function()? documentsDirOverride,
}) async {
  final normalized = normalizeProjectDirectory(customPath);
  if (normalized != null && isAbsoluteProjectDirectory(normalized)) {
    final dir = Directory(normalized);
    await dir.create(recursive: true);
    return (directory: dir, usedFallback: false);
  }
  final isAndroid = isAndroidOverride ?? Platform.isAndroid;
  final primary = await defaultProjectDirectory(
    isAndroidOverride: isAndroidOverride,
    isLinuxOverride: isLinuxOverride,
    envOverride: envOverride,
    documentsDirOverride: documentsDirOverride,
  );
  try {
    await primary.create(recursive: true);
    return (directory: primary, usedFallback: false);
  } on FileSystemException {
    if (!isAndroid) rethrow;
    final docs = await (documentsDirOverride ?? getApplicationDocumentsDirectory)();
    final fallback = Directory(joinProjectPath(joinProjectPath(docs.path, 'Documents'), 'AVS'));
    await fallback.create(recursive: true);
    return (directory: fallback, usedFallback: true);
  }
}
