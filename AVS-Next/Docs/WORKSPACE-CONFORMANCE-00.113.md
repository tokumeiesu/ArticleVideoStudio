# 00.113 WorkspaceTransactions
- Schema 4 retained. Named custom workspaces can be renamed, duplicated or removed. Standard eight are protected; duplicate any standard layout to customize independently. Copies carry all geometry/settings and effective DAW defaults, never project data.
- ReplaceExternalDocks validates a candidate registry before swapping, preserves inboxes for unchanged manifests, removes obsolete registrations on restoring a profile. Project revision/history/tick unaffected. Existing conflicting manifests on bundle import still rejected. No arbitrary code execution.
- Restore newest valid snapshot, including full schema and native registry validation, fall back to prior immutable snapshot on error. No silent overwrite during recovery.
- Same workspace multiple instances, true tempo/chord lanes, async generation integration and arbitrary plugin execution remain pending.
- References: https://docs.blender.org/manual/en/5.0/interface/window_system/workspaces.html ; https://docs.flutter.dev/app-architecture/concepts
