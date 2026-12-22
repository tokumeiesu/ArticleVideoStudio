# 00.122 PreviewDockProfiles
- Persist independent GPU preference and manipulation guide visibility for the main preview and scene-folder preview in each workspace. GPU-required media still enforce GPU.
- Existing schema 4 and bundle schema 1 read without optional preview fields; export with non-default records adds previews. Older versions may reject these bundles.
- Clone/rename/delete/reset/import/export preserve local preferences; no project changes. Multiple same-type instances remain unimplemented.
- Flutter SDK unavailable; tests added, not executed.
