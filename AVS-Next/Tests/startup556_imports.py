"""Focused source guard for SDK import regressions; not a Dart analyzer.
Checks qualified and unqualified SDK tokens, including interpolation in strings.
Parts inherit their owning library imports. Existing explicit re-exports are not
needed by this tree for the checked symbols; use a direct import for new uses.
"""
from pathlib import Path
import re
import unittest
ROOT = Path(__file__).resolve().parents[1]
RULES = {
    'dart:convert': r'\b(?:JsonEncoder|JsonDecoder|jsonEncode|jsonDecode|utf8|base64Encode|base64Decode)\b',
    'dart:io': r'\b(?:HttpClient|HttpServer|InternetAddress|Process|ProcessResult|FileSystemEntity|RandomAccessFile|Socket|ServerSocket|File|Directory|Platform)\s*(?:\(|\.|<)',
    'dart:async': r'\b(?:Completer|StreamController|Timer|unawaited)\s*(?:\(|\.|<)',
}

def missing_imports(text, library):
    missing = []
    for sdk, pattern in RULES.items():
        # Retain strings because ${...} contains real Dart expressions.
        if re.search(pattern, text) and not re.search(r"^\s*import\s+['\"]" + re.escape(sdk) + r"['\"]", library, re.M):
            missing.append(sdk)
    return missing

class Startup556(unittest.TestCase):
    def test_preview_keeps_both_json_approval_paths(self):
        text = (ROOT/'Flutter/lib/comfy_frontend_preview482.dart').read_text(encoding='utf8')
        self.assertIn("import 'dart:convert' show JsonEncoder;", text)
        self.assertIn('JsonEncoder.withIndent("  ").convert(service.registryEnabled517)', text)
        self.assertIn('JsonEncoder.withIndent("  ").convert(identity)', text)
        self.assertEqual(missing_imports(text, text), [])

    def test_guard_detects_removed_imports(self):
        for sdk, text in [('dart:convert', 'const JsonEncoder.withIndent("  ").convert(identity)'), ('dart:io', 'final client=HttpClient();'), ('dart:async', 'unawaited(task());')]:
            self.assertIn(sdk, missing_imports(text, text))
            self.assertEqual(missing_imports(text, f"import '{sdk}';\n" + text), [])

    def test_all_common_and_adapter_dart_sources(self):
        failures = []
        paths = sorted(p for folder in ('Flutter', 'Adapters') for p in (ROOT/folder).rglob('*.dart'))
        self.assertGreater(len(paths), 400)
        for path in paths:
            text = path.read_text(encoding='utf8')
            part = re.search(r"^\s*part of ['\"]([^'\"]+)['\"]", text, re.M)
            library = (path.parent/part.group(1)).read_text(encoding='utf8') if part else text
            for sdk in missing_imports(text, library):
                failures.append(f'{path.relative_to(ROOT)}: {sdk}')
        self.assertEqual(failures, [])

if __name__ == '__main__':
    unittest.main(verbosity=2)
