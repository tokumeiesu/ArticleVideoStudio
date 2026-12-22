import 'dart:convert';
import 'dart:typed_data';
import 'core.dart';

/// Bounded INP2 DataNode codec (Inochi2D 0.9).
/// The INP1 document model remains the editor-facing representation; INP2
/// values are decoded without dropping typed blobs, textures or vendor data.
class Inp2Document733 {
  const Inp2Document733(this.root, this.textures, this.textureFormats, this.extensions, this.bigEndian);
  final Json root;
  final List<Uint8List> textures;
  final List<int> textureFormats;
  final Map<String, Uint8List> extensions;
  final bool bigEndian;
}

class Inp2Codec733 {
  static const int maxBytes = 256 * 1024 * 1024;
  static const int maxStringBytes = 32 * 1024 * 1024;
  static const int maxBlobBytes = 128 * 1024 * 1024;
  static const int maxNodes = 1000000;
  static const int maxDepth = 128;

  static Inp2Document733 decode(Uint8List bytes) {
    if (bytes.length < 12 || bytes.length > maxBytes ||
        ascii.decode(bytes.sublist(0, 8), allowInvalid: true) != 'TRNSRTS2') {
      throw const FormatException('INP2署名またはサイズ不正');
    }
    final firstTag = ByteData.sublistView(bytes, 8, 12);
    final littleTag = firstTag.getUint32(0, Endian.little);
    final bigTag = firstTag.getUint32(0, Endian.big);
    final littleRoot = (littleTag & 0xff) == 0x12 && ((littleTag >>> 8) & 0xffffff) <= maxNodes;
    final bigRoot = (bigTag & 0xff) == 0x12 && ((bigTag >>> 8) & 0xffffff) <= maxNodes;
    if (!littleRoot && !bigRoot) throw const FormatException('INP2ルートタグ不正');
    // The current spec says little-endian; accept the big-endian word order
    // used by published byte examples and preserve the detected order.
    final bigEndian = !littleRoot && bigRoot;
    final reader = _Inp2Reader733(bytes, 8, bigEndian);
    final value = reader.readValue(0);
    if (reader.offset != bytes.length || value is! Map<String, dynamic>) {
      throw const FormatException('INP2ルート不正');
    }
    final puppet = value['INP_SECT'];
    final textureSection = value['TEX_SECT'] ?? const <dynamic>[];
    final extensionSection = value['EXT_SECT'];
    if (puppet is! Map<String, dynamic> || textureSection is! List) {
      throw const FormatException('INP2 INP_SECT/TEX_SECT不正');
    }
    if (textureSection.length > 4096) throw const FormatException('INP2テクスチャ数上限');
    final textures = <Uint8List>[];
    final formats = <int>[];
    for (final entry in textureSection) {
      if (entry is! Map<String, dynamic>) throw const FormatException('INP2テクスチャ項目不正');
      final format = entry['format'];
      final data = entry['data'];
      if (format is! int || !const {0, 1, 2}.contains(format) || data is! Uint8List || data.isEmpty) {
        throw const FormatException('INP2テクスチャ形式またはデータ不正');
      }
      textures.add(Uint8List.fromList(data));
      formats.add(format);
    }
    final extensions = <String, Uint8List>{};
    if (extensionSection != null) {
      if (extensionSection is! Map<String, dynamic> || extensionSection.length > 4096) {
        throw const FormatException('INP2 EXT_SECT不正');
      }
      for (final entry in extensionSection.entries) {
        if (entry.key.isEmpty || entry.key.runes.length > 255 || utf8.encode(entry.key).length > 0xffffff || entry.value is! Uint8List) {
          throw const FormatException('INP2 vendor extension不正');
        }
        extensions[entry.key] = Uint8List.fromList(entry.value as Uint8List);
      }
    }
    return Inp2Document733(
      puppet.cast<String, dynamic>(),
      List.unmodifiable(textures),
      List.unmodifiable(formats),
      Map.unmodifiable(extensions),
      bigEndian,
    );
  }

  static Uint8List encode(Json root, List<Uint8List> textures, List<int> formats,
      Map<String, Uint8List> extensions, {bool bigEndian = false}) {
    if (textures.length != formats.length || textures.length > 4096 || extensions.length > 4096) {
      throw const FormatException('INP2セクション数不正');
    }
    final textureSection = <Json>[];
    for (var i = 0; i < textures.length; i++) {
      final format = formats[i];
      final data = textures[i];
      if (!const {0, 1, 2}.contains(format) || data.isEmpty || data.length > maxBlobBytes) {
        throw const FormatException('INP2テクスチャデータ不正');
      }
      textureSection.add({'format': format, 'data': data});
    }
    final extensionSection = <String, dynamic>{};
    for (final entry in extensions.entries) {
      if (entry.key.isEmpty || entry.key.runes.length > 255 || utf8.encode(entry.key).length > 0xffffff || entry.value.length > maxBlobBytes) {
        throw const FormatException('INP2 vendor extension不正');
      }
      extensionSection[entry.key] = entry.value;
    }
    final container = <String, dynamic>{
      'INP_SECT': root,
      'TEX_SECT': textureSection,
      if (extensionSection.isNotEmpty) 'EXT_SECT': extensionSection,
    };
    final writer = _Inp2Writer733(bigEndian);
    writer.add(ascii.encode('TRNSRTS2'));
    writer.writeValue(container, 0);
    final result = writer.takeBytes();
    if (result.length > maxBytes) throw const FormatException('INP2保存上限');
    return result;
  }

  static dynamic deepCopy(dynamic value) {
    if (value is Uint8List) return Uint8List.fromList(value);
    if (value is Map) return <String, dynamic>{
      for (final entry in value.entries)
        if (entry.key is String) (entry.key as String): deepCopy(entry.value),
    };
    if (value is List) return value.map(deepCopy).toList();
    return value;
  }

  static int _crc32(Uint8List bytes) {
    var crc = 0xffffffff;
    for (final byte in bytes) {
      crc ^= byte;
      for (var i = 0; i < 8; i++) {
        crc = (crc & 1) != 0 ? ((crc >>> 1) ^ 0xedb88320) : (crc >>> 1);
      }
    }
    return (crc ^ 0xffffffff) & 0xffffffff;
  }
}

class _Inp2Reader733 {
  _Inp2Reader733(this.bytes, this.offset, this.bigEndian);
  final Uint8List bytes;
  final bool bigEndian;
  int offset;
  int nodes = 0;

  int _u32() {
    if (offset + 4 > bytes.length) throw const FormatException('INP2途中終了');
    final value = ByteData.sublistView(bytes, offset, offset + 4).getUint32(0, bigEndian ? Endian.big : Endian.little);
    offset += 4;
    return value;
  }

  int _tag() => _u32();

  int _i32() {
    if (offset + 4 > bytes.length) throw const FormatException('INP2 int途中終了');
    final value = ByteData.sublistView(bytes, offset, offset + 4).getInt32(0, bigEndian ? Endian.big : Endian.little);
    offset += 4;
    return value;
  }

  Uint8List _takePadded(int length) {
    if (length < 0 || length > bytes.length - offset) throw const FormatException('INP2データ長不正');
    final padded = (length + 3) & ~3;
    if (padded > bytes.length - offset) throw const FormatException('INP2パディング途中終了');
    final data = Uint8List.sublistView(bytes, offset, offset + length);
    for (var i = offset + length; i < offset + padded; i++) {
      if (bytes[i] != 0) throw const FormatException('INP2パディング不正');
    }
    offset += padded;
    return data;
  }

  int _length(int metadata, int maximum) {
    final length = metadata == 0x00ffffff ? _u32() : metadata;
    if (length > maximum) throw const FormatException('INP2フィールド容量上限');
    return length;
  }

  String _readKey() {
    final word = _tag();
    if ((word & 0xff) != 0xf0) throw const FormatException('INP2オブジェクトキー不正');
    final length = (word >>> 8) & 0xffffff;
    if (length == 0 || length > 1020) throw const FormatException('INP2キー長不正');
    try {
      final key = utf8.decode(_takePadded(length), allowMalformed: false);
      if (key.runes.length > 255) throw const FormatException('INP2キー文字数上限');
      return key;
    } on FormatException {
      throw const FormatException('INP2キーUTF-8不正');
    }
  }

  dynamic readValue(int depth) {
    if (depth > Inp2Codec733.maxDepth || ++nodes > Inp2Codec733.maxNodes) {
      throw const FormatException('INP2ノード数または階層上限');
    }
    final word = _tag();
    final type = word & 0xff;
    final metadata = (word >>> 8) & 0xffffff;
    switch (type) {
      case 0x00:
        return null;
      case 0x01:
        final value = _u32();
        if (value > 1) throw const FormatException('INP2 bool不正');
        return value == 1;
      case 0x02:
        return _i32();
      case 0x03:
        return _u32();
      case 0x04:
        if (offset + 4 > bytes.length) throw const FormatException('INP2 float途中終了');
        final value = ByteData.sublistView(bytes, offset, offset + 4).getFloat32(0, bigEndian ? Endian.big : Endian.little);
        offset += 4;
        if (!value.isFinite) throw const FormatException('INP2 float不正');
        return value;
      case 0x05:
        final length = _length(metadata, Inp2Codec733.maxStringBytes);
        try {
          return utf8.decode(_takePadded(length), allowMalformed: false);
        } on FormatException {
          throw const FormatException('INP2文字列UTF-8不正');
        }
      case 0x06:
        final length = _length(metadata, Inp2Codec733.maxBlobBytes);
        final data = Uint8List.fromList(_takePadded(length));
        if (offset + 4 > bytes.length) throw const FormatException('INP2 CRC途中終了');
        final crc = ByteData.sublistView(bytes, offset, offset + 4).getUint32(0, Endian.big);
        offset += 4;
        if (crc != Inp2Codec733._crc32(data)) throw const FormatException('INP2 CRC不一致');
        return data;
      case 0x10:
        return _readArray(metadata, depth);
      case 0x12:
        return _readObject(metadata, depth);
      default:
        throw FormatException('INP2未対応タグ: 0x${type.toRadixString(16)}');
    }
  }

  List<dynamic> _readArray(int count, int depth) {
    if (count > Inp2Codec733.maxNodes) throw const FormatException('INP2配列要素数上限');
    final result = <dynamic>[];
    while (true) {
      if (offset + 4 > bytes.length) throw const FormatException('INP2配列終端なし');
      final word = ByteData.sublistView(bytes, offset, offset + 4).getUint32(0, bigEndian ? Endian.big : Endian.little);
      if ((word & 0xff) == 0x11) {
        offset += 4;
        if (word != 0x11 || result.length != count) throw const FormatException('INP2配列要素数不一致');
        return result;
      }
      if (result.length >= count) throw const FormatException('INP2配列要素数超過');
      result.add(readValue(depth + 1));
    }
  }

  Json _readObject(int count, int depth) {
    if (count > Inp2Codec733.maxNodes) throw const FormatException('INP2オブジェクト要素数上限');
    final result = <String, dynamic>{};
    while (true) {
      if (offset + 4 > bytes.length) throw const FormatException('INP2オブジェクト終端なし');
      final word = ByteData.sublistView(bytes, offset, offset + 4).getUint32(0, bigEndian ? Endian.big : Endian.little);
      if ((word & 0xff) == 0x13) {
        offset += 4;
        if (word != 0x13 || result.length != count) throw const FormatException('INP2オブジェクト要素数不一致');
        return result;
      }
      if (result.length >= count) throw const FormatException('INP2オブジェクト要素数超過');
      final key = _readKey();
      if (result.containsKey(key)) throw const FormatException('INP2重複キー');
      result[key] = readValue(depth + 1);
    }
  }
}

class _Inp2Writer733 {
  _Inp2Writer733(this.bigEndian);
  final bool bigEndian;
  final BytesBuilder _out = BytesBuilder(copy: false);
  int _length = 0;
  int _nodes = 0;
  int get length => _length;

  void add(List<int> bytes) {
    if (length + bytes.length > Inp2Codec733.maxBytes) throw const FormatException('INP2保存上限');
    _out.add(bytes);
    _length += bytes.length;
  }

  void _u32(int value) {
    final data = ByteData(4)..setUint32(0, value, bigEndian ? Endian.big : Endian.little);
    add(data.buffer.asUint8List());
  }

  void _tag(int type, int metadata) {
    if (metadata < 0 || metadata > 0xffffff) throw const FormatException('INP2タグメタデータ上限');
    _u32((metadata << 8) | type);
  }

  void _payload(Uint8List bytes) {
    add(bytes);
    final pad = (4 - (bytes.length & 3)) & 3;
    if (pad != 0) add(Uint8List(pad));
  }

  void _lengthTag(int type, int length, int maximum) {
    if (length < 0 || length > maximum) throw const FormatException('INP2フィールド容量上限');
    if (length > 0x00fffffe) {
      _tag(type, 0x00ffffff);
      _u32(length);
    } else {
      _tag(type, length);
    }
  }

  void _writeKey(String key) {
    final bytes = Uint8List.fromList(utf8.encode(key));
    if (key.isEmpty || key.runes.length > 255 || bytes.length > 0xffffff) throw const FormatException('INP2キー長上限');
    _tag(0xf0, bytes.length);
    _payload(bytes);
  }

  void writeValue(dynamic value, int depth) {
    if (depth > Inp2Codec733.maxDepth || ++_nodes > Inp2Codec733.maxNodes) throw const FormatException('INP2階層またはノード数上限');
    if (value == null) {
      _tag(0, 0);
    } else if (value is bool) {
      _tag(1, 0);
      _u32(value ? 1 : 0);
    } else if (value is int) {
      if (value >= -0x80000000 && value <= 0x7fffffff) {
        _tag(2, 0);
        _u32(value & 0xffffffff);
      } else if (value >= 0 && value <= 0xffffffff) {
        _tag(3, 0);
        _u32(value);
      } else {
        throw const FormatException('INP2整数範囲外');
      }
    } else if (value is double) {
      if (!value.isFinite || value.abs() > 3.402823466e38) throw const FormatException('INP2 float範囲外');
      _tag(4, 0);
      final data = ByteData(4)..setFloat32(0, value, bigEndian ? Endian.big : Endian.little);
      add(data.buffer.asUint8List());
    } else if (value is String) {
      final bytes = Uint8List.fromList(utf8.encode(value));
      _lengthTag(5, bytes.length, Inp2Codec733.maxStringBytes);
      _payload(bytes);
    } else if (value is Uint8List) {
      if (value.length > Inp2Codec733.maxBlobBytes) throw const FormatException('INP2 blob容量上限');
      if (value.length > 0x00fffffe) {
        _tag(6, 0x00ffffff);
        _u32(value.length);
      } else {
        _tag(6, value.length);
      }
      _payload(value);
      final data = ByteData(4)..setUint32(0, Inp2Codec733._crc32(value), Endian.big);
      add(data.buffer.asUint8List());
    } else if (value is List) {
      if (value.length > 0xffffff) throw const FormatException('INP2配列要素数上限');
      _tag(0x10, value.length);
      for (final item in value) writeValue(item, depth + 1);
      _tag(0x11, 0);
    } else if (value is Map) {
      if (value.length > 0xffffff) throw const FormatException('INP2オブジェクト要素数上限');
      _tag(0x12, value.length);
      for (final entry in value.entries) {
        if (entry.key is! String) throw const FormatException('INP2キーは文字列のみ');
        _writeKey(entry.key as String);
        writeValue(entry.value, depth + 1);
      }
      _tag(0x13, 0);
    } else {
      throw FormatException('INP2未対応値型: ${value.runtimeType}');
    }
  }

  Uint8List takeBytes() => _out.takeBytes();
}
