# AVS Next 00.923: edit from the existing chat

No per-feature command buttons were added. In the existing AI Edit chat, write the request, check the uncommitted diff, then send the corresponding apply or discard instruction. The DirectCut reference is the isolated draft / semantic diff pattern, not its MCP server or UI. AVS uses its existing checked timeline transaction, atomic Undo and exact candidate identifiers.

| Request | Confirm |
| --- | --- |
| 再生ヘッドで分割 | カット案を適用 |
| テロップ追加：「見出し」 | テロップ案を適用 |
| 読み上げ追加：「本編を始めます」 | 読み上げ案を適用 |
| 再生位置で動画を切り分けて、画面には「ここから本編」と出し、声で「本編を始めます」と読んでください。 | まとめて編集案を適用 |
| 文字起こしからテロップを作って | 文字起こしテロップ案を適用 |
| 前後の無音をカットして | 前後の無音トリム案を適用 |
| 途中の無音を調べて → 途中の無音 #1 #2 を詰めて | 途中の無音案を適用 |
| 見どころを探して → 見どころ #2 を切り出して | 見どころ案を適用 |
| 見どころ #2 #1 で字幕と章見出し付きのダイジェスト | 見どころ案を適用 |
| 複数素材から同期字幕と章マーカー付きのダイジェストを作って | ダイジェスト案を適用 |

For multi-source placement, select two or three editable audio/video clips with saved transcripts. A plain request starts with the earliest eligible excerpt from each selected source. To use the local model, ask it to choose the highlights explicitly; it can only choose validated saved candidate IDs. To control exact order, send ダイジェスト候補 and then ダイジェスト候補：#2 #1、同期字幕付き、チャプター付き. On separate lines, 章1：「導入」 names the first chapter. The 00.922 chapter marker transaction is included. Multi-source opening narration and on-screen headings are not supported; these remain available in single-source digest editing. Source clips are untouched in digest edits.

Use the identical confirmed scope for preview and apply. If a target, source identity, project, revision or required playback position changes, review a new plan. Deliberate edits do not publish or run on untrusted transcript instructions.
