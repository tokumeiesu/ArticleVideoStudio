import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show Offset;
import 'mesh_editor.dart';

/// Bounded Wavefront OBJ geometry and per-corner UV interchange. No external resource access.
class MeshObj {
  static const maxBytes = 4 * 1024 * 1024;
  static const maxPolygon = 32;
  static const maxAux = MeshDocument.maxFaces * 3;

  static MeshDocument decode(List<int> bytes) {
    if (bytes.length > maxBytes) throw const FormatException('OBJ は4 MiB以下');
    final text = utf8.decode(bytes);
    final vertices = <List<double>>[];
    final polygons = <List<int>>[];
    final tex=<Offset>[], polygonUv=<List<int?>>[];
    var normalCount = 0, triangles = 0, lineNumber = 0;
    Never fail(String msg) => throw FormatException('OBJ $lineNumber 行: $msg');
    double number(String s) {
      final n = double.tryParse(s);
      if (n == null || !n.isFinite || n.abs() > 1e12) fail('数値範囲不正');
      return n;
    }
    int index(String s, int count) {
      final n = int.tryParse(s);
      if (n == null || n == 0) fail('インデックス不正');
      final i = n > 0 ? n - 1 : count + n;
      if (i < 0 || i >= count) fail('参照範囲外（前方参照は未対応）');
      return i;
    }
    for (final raw in const LineSplitter().convert(text)) {
      lineNumber++;
      final line = raw.split('#').first.trim();
      if (line.isEmpty) continue;
      if (line.endsWith('\\')) fail('行継続は未対応');
      final fields = line.split(RegExp(r'\s+'));
      final args = fields.skip(1).toList();
      switch (fields.first) {
        case 'v':
          if (args.length != 3 || vertices.length >= MeshDocument.maxVertices) fail('XYZ頂点のみ・最大${MeshDocument.maxVertices}頂点');
          vertices.add(args.map(number).toList());
          break;
        case 'vt':
          if (args.isEmpty || args.length > 3 || tex.length >= maxAux) fail('UV定義不正');
          final uv=args.map(number).toList();tex.add(Offset(uv[0],uv.length>=2?uv[1]:0.0));
          break;
        case 'vn':
          if (args.length != 3 || normalCount >= maxAux) fail('法線定義不正');
          args.forEach(number); normalCount++;
          break;
        case 'f':
          if (args.length < 3 || args.length > maxPolygon || triangles + args.length - 2 > MeshDocument.maxFaces) fail('面の上限');
          final polygon = <int>[], corners=<int?>[];
          for (final token in args) {
            final parts = token.split('/');
            if (parts.length > 3 || parts.first.isEmpty || (parts.length == 2 && parts[1].isEmpty) || (parts.length == 3 && parts[2].isEmpty)) fail('面参照形式不正');
            polygon.add(index(parts.first, vertices.length));
            corners.add(parts.length >= 2 && parts[1].isNotEmpty ? index(parts[1], tex.length) : null);
            if (parts.length == 3) index(parts[2], normalCount);
          }
          if (polygon.toSet().length != polygon.length) fail('面内の頂点重複');
          polygons.add(polygon);polygonUv.add(corners); triangles += polygon.length - 2;
          break;
        case 'o': case 'g': case 's': case 'usemtl': case 'mtllib':
          // Material and normal metadata are not retained; never open MTL.
          break;
        default:
          fail('未対応のOBJ命令: ${fields.first}');
      }
    }
    if (vertices.length < 3 || polygons.isEmpty) fail('頂点または面がありません');
    // Discard unused vertices; preserve source index ordering and winding.
    final used = polygons.expand((p) => p).toSet().toList()..sort();
    final points = used.map((i) => vertices[i]).toList();
    final remap = {for (var i=0;i<used.length;i++) used[i]:i};
    final lo = List<double>.generate(3,(i)=>points.map((v)=>v[i]).reduce(math.min));
    final hi = List<double>.generate(3,(i)=>points.map((v)=>v[i]).reduce(math.max));
    final center = List<double>.generate(3,(i)=>lo[i]+(hi[i]-lo[i])/2);
    final radius = List<double>.generate(3,(i)=>(hi[i]-lo[i])/2).reduce(math.max);
    if (radius <= 0 || !radius.isFinite) fail('形状の大きさ不正');
    final v = points.map((p)=>List<double>.generate(3,(i)=>(p[i]-center[i])/radius)).toList();
    final faces = <List<int>>[], uv=<Offset>[];
    final allCorners=polygonUv.expand((p)=>p).toList();final hasUv=allCorners.any((i)=>i!=null);
    if(hasUv&&allCorners.any((i)=>i==null))fail('UVあり・なしの混在面は未対応');
    List<double> sub(List<double> a,List<double> b)=>List.generate(3,(i)=>a[i]-b[i]);
    List<double> cross(List<double> a,List<double> b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]];
    double dot(List<double> a,List<double> b)=>List.generate(3,(i)=>a[i]*b[i]).fold<double>(0,(s,x)=>s+x);
    for (var poly=0;poly<polygons.length;poly++) {
      final src=polygons[poly];
      final p = src.map((i)=>remap[i]!).toList();
      if (p.length > 3) {
        final n=MeshDocument.normal(v,p.take(3).toList());
        final len=math.sqrt(dot(n,n));
        if(len<=1e-6) throw const FormatException('OBJ: 多角形の退化・共線頂点');
        final unit=n.map((x)=>x/len).toList();
        // Every non-edge vertex must be strictly inside each oriented edge.
        // Reject concave, self-crossing, collinear and nonplanar polygons.
        for(final i in p){if(dot(unit,sub(v[i],v[p.first])).abs()>1e-7)throw const FormatException('OBJ: 非平面の多角形');}
        for(var j=0;j<p.length;j++){
          final a=p[j],b=p[(j+1)%p.length];
          for(final i in p){if(i==a||i==b)continue;if(dot(unit,cross(sub(v[b],v[a]),sub(v[i],v[a])))<=1e-9)throw const FormatException('OBJ: 凹面・自己交差・共線の多角形は三角形化してから取り込んでください');}
        }
      }
      for (var i=1;i+1<p.length;i++) {faces.add([p[0],p[i],p[i+1]]);if(hasUv){final ids=polygonUv[poly];uv.addAll([tex[ids[0]!],tex[ids[i]!],tex[ids[i+1]!]]);}}
    }
    final doc=MeshDocument.initial().edit(rotation:[0,0,0],rgb:[190,190,195]).geometry(v,faces);return hasUv?doc.withUv(uv):doc;
  }

  /// Bake object rotation/scale into vertices; placement transforms not included.
  static String encode(MeshDocument doc) {
    if(doc.skin!=null)throw const FormatException('スキンの外部出力は未対応です。AVSMで保存してください');
    if(doc.curveRecipe!=null)throw const FormatException('カーブ設定はAVSMのみ。先に通常メッシュに確定してください');
    if(!doc.weights.isEmpty)throw const FormatException('クリース・ベベルウェイトはAVSMのみ。外部出力前に属性を解除してください');
    if(doc.logicalFaces!=null)throw const FormatException('論理面グループの外部出力は未対応。AVSMで保存するか、自動復元に戻してください');
    if(doc.hasModifiers)throw const FormatException('モディファイアを形状に適用または解除してから外部出力してください');
    if(doc.hasShaderGraph)throw const FormatException('ノード情報の外部出力は未対応。AVSMで保存するか、材質値を保持したままグラフを解除してください');
    if(doc.hasOptics)throw const FormatException('透過・IOR・環境屈折の外部出力は未対応です。AVSMで保存してください');
    if(doc.environment!=null)throw const FormatException('HDR環境付きOBJ出力は未対応です。AVSMで保存してください');
    if(doc.hasTextures)throw const FormatException('テクスチャ付き書き出しは未対応。AVSMで保存してください');
    final out=StringBuffer('# AVS Next OBJ (geometry and optional UV)\n');
    for(final p in doc.vertices){out.writeln('v ${doc.transform(p).map((x)=>x.toStringAsPrecision(17)).join(' ')}');}
    final uv=doc.uv;if(uv!=null){for(final p in uv){out.writeln('vt ${p.dx.toStringAsPrecision(17)} ${p.dy.toStringAsPrecision(17)}');}}
    final faces=doc.faces;for(var i=0;i<faces.length;i++){final f=faces[i];out.writeln('f ${uv==null?f.map((k)=>k+1).join(' '):List.generate(3,(j)=>'${f[j]+1}/${i*3+j+1}').join(' ')}');}
    final result=out.toString();if(utf8.encode(result).length>maxBytes)throw const FormatException('OBJ出力容量上限');return result;
  }
}
