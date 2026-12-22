import 'dart:convert';
import 'dart:typed_data';


/// The desktop worker has a 1024-byte limit; bundled CORE has a 400-scalar
/// limit. Slice on Unicode scalar boundaries and prefer written pauses.
List<String> voicevoxTurnSegments795(String source) {
  final text = source.replaceAll(RegExp(r'[\x09-\x0d]+'), ' ').trim();
  final runes = text.runes.toList(growable: false);
  if (runes.isEmpty || runes.length > 12000 || runes.any((c) => c < 32)) {
    throw const FormatException('VOICEVOX 読み上げのテキスト範囲外');
  }
  final rows = <String>[];
  const sentence = '。！？.!?';
  const phrase = '、，,；;：: ';
  for (var start = 0; start < runes.length;) {
    var end = start, bytes = 0, strong = -1, weak = -1;
    while (end < runes.length && end - start < 400) {
      final c = runes[end];
      final n = c < 0x80 ? 1 : c < 0x800 ? 2 : c < 0x10000 ? 3 : 4;
      if (bytes + n > 1024) break;
      bytes += n;
      end++;
      final mark = String.fromCharCode(c);
      if (sentence.contains(mark)) strong = end;
      if (phrase.contains(mark)) weak = end;
    }
    if (end < runes.length) {
      final middle = start + (end - start) ~/ 2;
      if (strong >= middle) {
        end = strong;
      } else if (weak >= middle) {
        end = weak;
      }
    }
    final row = String.fromCharCodes(runes.getRange(start, end)).trim();
    if (row.isNotEmpty) rows.add(row);
    start = end;
  }
  assert(rows.every((r) => utf8.encode(r).length <= 1024));
  return rows;
}

Uint8List _monoPcm795(Uint8List bytes) {
  Never bad() => throw const FormatException('VOICEVOX WAV 形式が不正です');
  if (bytes.length < 44) bad();
  final head = ByteData.sublistView(bytes);
  int u16(int at) => head.getUint16(at, Endian.little);
  int u32(int at) => head.getUint32(at, Endian.little);
  String tag(int at) => String.fromCharCodes(bytes.getRange(at, at + 4));
  if (tag(0) != 'RIFF' || tag(8) != 'WAVE' || u32(4) != bytes.length - 8) bad();
  var format = false;
  Uint8List? pcm;
  for (var at = 12; at < bytes.length;) {
    if (at + 8 > bytes.length) bad();
    final kind = tag(at), length = u32(at + 4), from = at + 8;
    at = from + length + (length & 1);
    if (at > bytes.length) bad();
    if (kind == 'fmt ') {
      if (format || length < 16 || u16(from) != 1 || u16(from + 2) != 1 ||
          u32(from + 4) != 24000 || u32(from + 8) != 48000 ||
          u16(from + 12) != 2 || u16(from + 14) != 16) bad();
      format = true;
    }
    if (kind == 'data') {
      if (pcm != null || length == 0 || length.isOdd) bad();
      pcm = Uint8List.sublistView(bytes, from, from + length);
    }
  }
  if (!format || pcm == null) bad();
  return pcm;
}

/// Keep one result per original turn. Do not publish a partial turn, insert
/// arbitrary gaps, rewrite its text in the project, or normalize zero volume.
Future<Uint8List> synthesizeVoicevoxTurn795(
  String text,
  Future<Uint8List> Function(String) synthesize,
  void Function() check,
) async {
  final segments = voicevoxTurnSegments795(text);
  final pcm = BytesBuilder(copy: false);
  for (final segment in segments) {
    check();
    final wave = await synthesize(segment);
    check();
    if (segments.length == 1) return wave;
    final data = _monoPcm795(wave);
    if (pcm.length + data.length > 48 * 1024 * 1024) {
      throw const FormatException('VOICEVOX 発話音声の容量上限を超えました');
    }
    pcm.add(data);
  }
  check();
  final data = pcm.takeBytes();
  final out = Uint8List(44 + data.length);
  final header = ByteData.sublistView(out);
  void tag(int at, String value) => out.setRange(at, at + 4, value.codeUnits);
  void u16(int at, int value) => header.setUint16(at, value, Endian.little);
  void u32(int at, int value) => header.setUint32(at, value, Endian.little);
  tag(0, 'RIFF'); u32(4, 36 + data.length); tag(8, 'WAVE');
  tag(12, 'fmt '); u32(16, 16);
  u16(20, 1); u16(22, 1); u32(24, 24000); u32(28, 48000);
  u16(32, 2); u16(34, 16); tag(36, 'data'); u32(40, data.length);
  out.setRange(44, out.length, data);
  return out;
}


