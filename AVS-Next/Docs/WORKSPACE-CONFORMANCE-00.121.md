# 00.121 DockProfileStability
- Serialize writes on the shared profile store, recover after rejected write.
- Sort generation filenames numerically and skip identical consecutive snapshots so repeated manual saves do not evict recovery points.
- Reset only current workspace timeline display settings, retaining project and other workspace preferences.
- No change to mixed focus, Core, adapters or Manager. No native SDK in this environment; Dart tests added but not run. Same-type multiple dock instances remain unimplemented.
