import 'dart:ui' as ui;

/// Load once per isolate; no platform-specific paint implementation.
class PhotoTonePrograms {
  PhotoTonePrograms._(this._programs);
  final List<ui.FragmentProgram> _programs;
  static const assets=<String>[
    'shaders/photo_tone402.frag',
    'shaders/photo_tone_levels429.frag',
    'shaders/photo_tone_color429.frag',
    'shaders/photo_tone_channels429.frag',
    'shaders/photo_tone_mix429.frag',
    'shaders/photo_tone_filter429.frag',
    'shaders/photo_tone_selective429.frag',
    'shaders/photo_tone_lookup429.frag',
  ];
  static int indexForMode(int mode) {
    if(mode>=1&&mode<=3)return 0;
    if(mode>=4&&mode<=5)return 1;
    if(mode>=6&&mode<=10)return 2;
    if(mode>=11&&mode<=13)return 3;
    if(mode>=14&&mode<=16)return 4;
    if(mode>=17&&mode<=17)return 5;
    if(mode>=18&&mode<=18)return 6;
    if(mode>=19&&mode<=19)return 7;
    throw ArgumentError.value(mode,'mode','Unknown PhotoCraft shader mode');
  }
  static Future<PhotoTonePrograms> load() async => PhotoTonePrograms._(
    await Future.wait(assets.map(ui.FragmentProgram.fromAsset)));
  ui.FragmentShader fragmentShader(int mode)=>_programs[indexForMode(mode)].fragmentShader();
}
Future<PhotoTonePrograms>? _toneProgram;
Future<PhotoTonePrograms> photoToneProgram() async {
  final pending=_toneProgram??=PhotoTonePrograms.load();
  try{return await pending;}catch(_){if(identical(_toneProgram,pending))_toneProgram=null;rethrow;}
}

