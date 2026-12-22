# 00.114 FlutterBuildRepair

Base: exact 00.113. User Windows build log: 120 Rust tests passed, 3 hardware GPU tests ignored, Rust release FFI and 11 native-smoke PASS records. Flutter analyze reported 4 errors, 10 warnings, 73 info (87 total).

Repairs: integer pixel budget for ORM baking; unmatched extra closing parenthesis in shader status widget; explicit MeshUv import in curve tests; ten redundant casts/null operators. Analyzer informational diagnostics are not fatal (`--no-fatal-infos`); errors and warnings remain fatal, followed by actual Flutter tests and target build. No error suppression or skipped tests. `material.dart` deprecation is retained pending a verified SDK-wide migration; no package replacement guessed from a diagnostic alone.

No changes to Rust Core, ABI, project schema, user workspace layout or OS adapters. No claimed Flutter compilation or 5OS runtime verification.
