/// Exact convenience aliases for local AVS edit commands.
/// Normal conversational text and user asset names are never rewritten.
const _englishLocalEditCommands = <String,String>{
  'apply video draft': '動画案を適用',
  'discard video draft': '動画案を破棄',
  'apply clip edit': 'クリップ編集案を適用',
  'discard clip edit': 'クリップ編集案を破棄',
  'apply cut draft': 'カット案を適用',
  'discard cut draft': 'カット案を破棄',
  'apply caption draft': 'テロップ案を適用',
  'discard caption draft': 'テロップ案を破棄',
  'apply narration draft': '読み上げ案を適用',
  'discard narration draft': '読み上げ案を破棄',
  'apply combined edit': 'まとめて編集案を適用',
  'discard combined edit': 'まとめて編集案を破棄',
  'append to narration script': '読み上げ原稿へ追記',
  'draft narration for this caption': 'このテロップの読み上げ案を作る',
  'cancel speech synthesis': '音声合成を中断',
  'apply highlight suggestions': '見どころ案を適用',
  'apply highlight draft': '見どころ案を適用',
  'discard highlight suggestions': '見どころ案を破棄',
  'discard highlight draft': '見どころ案を破棄',
  'apply digest draft': 'ダイジェスト案を適用',
  'discard digest draft': 'ダイジェスト案を破棄',
};
String avsLocalEditIntent(String instruction) {
 final trimmed=instruction.trim();
 return _englishLocalEditCommands[trimmed.toLowerCase()]??trimmed;
}
