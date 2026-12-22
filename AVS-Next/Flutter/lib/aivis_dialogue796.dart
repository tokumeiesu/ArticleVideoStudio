import 'dart:typed_data';

/// Combine real native-rate PCM from serial, bounded acoustic batches.
/// Do not use the singing WAV writer or resample at an arbitrary desktop rate.
Future<Uint8List> renderAivisDialogue796(
  Object? plan,
  int rate,
  Future<List<Uint8List>> Function(List<String>) render,
  void Function() check,
  Uint8List Function(Uint8List,int) wave,
) async {
  Never invalid() => throw const FormatException('AIVMX 発話の計画またはPCM形式が不正です');
  if (plan is! List || plan.isEmpty || plan.length>256 || !{24000,44100,48000}.contains(rate)) invalid();
  final rows=<(String,int)>[];
  for (final clause in plan) {
    if (clause is! Map) invalid();
    final text=clause['text'],pause=clause['pause_ms'];
    if (text is! String || text.trim().isEmpty || text.runes.length>64 ||
        pause is! int || !{0,120,220}.contains(pause)) invalid();
    rows.add((text,pause));
  }
  if (rows.last.$2!=0) invalid();
  final pcm=BytesBuilder(copy:false);
  final limit=48*1024*1024;
  for (var start=0;start<rows.length;start+=4) {
    check();
    final group=rows.skip(start).take(4).toList(growable:false);
    final result=await render([for(final clause in group)clause.$1]);
    check();
    if (result.length!=group.length) invalid();
    for (var i=0;i<result.length;i++) {
      final bytes=result[i];
      if (bytes.length<46 || bytes.length.isOdd) invalid();
      final h=ByteData.sublistView(bytes);
      int u16(int at)=>h.getUint16(at,Endian.little);
      int u32(int at)=>h.getUint32(at,Endian.little);
      String tag(int at)=>String.fromCharCodes(Uint8List.sublistView(bytes,at,at+4));
      if (tag(0)!='RIFF'||tag(8)!='WAVE'||tag(12)!='fmt '||tag(36)!='data'||
          u32(4)!=bytes.length-8||u32(16)!=16||u16(20)!=1||u16(22)!=1||
          u32(24)!=rate||u32(28)!=2*rate||u16(32)!=2||u16(34)!=16||
          u32(40)!=bytes.length-44) invalid();
      final silence=rate*group[i].$2~/1000*2;
      if (pcm.length+bytes.length-44+silence>limit) {
        throw const FormatException('AIVMX 発話音声の容量上限を超えました');
      }
      pcm.add(Uint8List.sublistView(bytes,44));
      if (silence>0) pcm.add(Uint8List(silence));
    }
  }
  check();
  return wave(pcm.takeBytes(),rate);
}

