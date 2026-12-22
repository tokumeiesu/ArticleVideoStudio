# AVS Next 00.660 — Niji Grid Cache

Exact-base cumulative update from 00.607, continuing 00.659.

## Implemented
- `PuppetGridDeformer612.warp631` now shares the direct and nested Grid sampling implementation.
- Static Grid sampling caches cell index and bilinear fractions for exact matches of lattice axes, source coordinates and both posed matrices. Offset values and current vertices are not cached. Repeated poses with changing offsets use the same plan; transform or topology changes are compared by content, not UUID or a hash alone.
- Dynamic Grid always samples current posed points; it never uses the static plan. Both modes evaluate grid and child determinants once per warp. The legacy arithmetic and edge snapping are retained.
- Bounded LRU: up to 16 plans and 120,000 points (36 bytes per point in typed arrays, plus small axes/matrix metadata). No document references or changes to INP1 storage. CPU-only, no new GPU shader or format.

## Verification
- Independent Python reference: `python Tests/niji660_reference.py` (4 tests; randomized comparison across 2,000 cases, boundary/singular checks and LRU key checks).
- Related Python regressions: 612, 613, 617, 631, 632, 641, 659 (31 tests).
- Added Dart tests `Flutter/test/niji660_test.dart` (4 tests, not executed here; Flutter SDK unavailable).
- Run with `flutter test test/niji660_test.dart test/niji631_test.dart test/niji632_test.dart` from Flutter when SDK is available.
- No runtime performance measurements. Plans are compared by full content on each lookup; animated transforms may reduce hit rate. GPU Grid, Path and bone skinning remain pending.
