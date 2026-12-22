import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// Per-corner UVs (OBJ convention: V increases upwards). Never weld position
/// vertices just to store a UV seam. Port of StudioUvEditor461, with coplanar
/// edge-connected charts in place of the legacy polygon-group metadata.
class MeshUv {
  static List<Offset> parse(Object? raw, int count) {
    if (raw is! List || raw.length != count) throw const FormatException('UV角数不正');
    return List.unmodifiable(raw.map((p) {
      if (p is! List || p.length != 2 || p.any((x)=>x is! num || !x.isFinite || x.abs()>100)) throw const FormatException('UV座標範囲不正');
      return Offset((p[0] as num).toDouble(), (p[1] as num).toDouble());
    }));
  }
  static List<List<double>> json(List<Offset> uv)=>uv.map((p)=>[p.dx,p.dy]).toList();
  static List<double> sub(List<double> a,List<double> b)=>List.generate(3,(i)=>a[i]-b[i]);
  static double dot(List<double> a,List<double> b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2];
  static List<double> cross(List<double> a,List<double> b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]];
  static List<double> unit(List<double> v){final l=math.sqrt(dot(v,v));if(l<1e-12)throw const FormatException('UV投影面が退化');return v.map((x)=>x/l).toList();}
  static List<List<int>> groups(List<List<int>> faces,bool Function(int,int,int,int) connects){
    final parent=List<int>.generate(faces.length,(i)=>i);
    int root(int i){while(parent[i]!=i){parent[i]=parent[parent[i]];i=parent[i];}return i;}
    final edges=<(int,int),List<int>>{};
    for(var i=0;i<faces.length;i++){final f=faces[i];for(var j=0;j<3;j++){final a=f[j],b=f[(j+1)%3];edges.putIfAbsent((math.min(a,b),math.max(a,b)),()=>[]).add(i);}}
    for(final e in edges.entries){final fs=e.value;if(fs.length==2&&connects(fs[0],fs[1],e.key.$1,e.key.$2)){final a=root(fs[0]),b=root(fs[1]);parent[math.max(a,b)]=math.min(a,b);}}
    final result=<int,List<int>>{};for(var i=0;i<faces.length;i++){result.putIfAbsent(root(i),()=>[]).addAll([3*i,3*i+1,3*i+2]);}return result.values.toList();
  }
  static List<List<int>> islands(List<List<int>> f,List<Offset> uv,{Set<(int,int)> seams=const {}})=>groups(f,(i,j,a,b){
    if(seams.contains(edgeKey(a,b)))return false;
    Offset at(int face,int v)=>uv[3*face+f[face].indexOf(v)];
    return (at(i,a)-at(j,a)).distanceSquared<1e-16&&(at(i,b)-at(j,b)).distanceSquared<1e-16;
  });
  static List<int> welded(List<List<int>> f,List<Offset> uv,int corner,{Set<(int,int)> seams=const {}}){
    if(seams.isEmpty)return [for(var i=0;i<uv.length;i++)if(f[i~/3][i%3]==f[corner~/3][corner%3]&&(uv[i]-uv[corner]).distanceSquared<1e-16)i];
    final roots=_cornerRoots(f,seams,uv:uv),r=roots[corner];return [for(var i=0;i<roots.length;i++)if(roots[i]==r)i];
  }
  static (int,int) edgeKey(int a,int b)=>a<b?(a,b):(b,a);
  static Map<(int,int),List<(int,int)>> incidence(List<List<int>> f){
    final out=<(int,int),List<(int,int)>>{};
    for(var i=0;i<f.length;i++){for(var j=0;j<3;j++){final k=(j+1)%3;out.putIfAbsent(edgeKey(f[i][j],f[i][k]),()=>[]).add((3*i+j,3*i+k));}}return out;
  }
  static Set<(int,int)> parseSeams(Object? raw,List<List<int>> faces){
    final valid=incidence(faces).keys.toSet(),out=<(int,int)>{};
    if(raw is! List||raw.isEmpty||raw.length>valid.length)throw const FormatException('UVシーム形式不正');
    for(final row in raw){if(row is! List||row.length!=2||row[0] is! int||row[1] is! int)throw const FormatException('UVシーム形式不正');final k=(row[0] as int,row[1] as int);if(!valid.contains(k)||!out.add(k))throw const FormatException('UVシーム辺が不正です');}return Set.unmodifiable(out);
  }
  static List<List<int>> seamJson(Set<(int,int)> seams){final keys=seams.toList()..sort((a,b)=>a.$1==b.$1?a.$2.compareTo(b.$2):a.$1.compareTo(b.$1));return [for(final k in keys)[k.$1,k.$2]];}
  // Corner fans are glued only across actual non-seam edges. Do not weld
  // coincident positions from unrelated fans or across an explicit cut.
  static List<int> _cornerRoots(List<List<int>> f,Set<(int,int)> seams,{List<Offset>? uv,bool strict=false}){
    final p=List<int>.generate(f.length*3,(i)=>i);
    int root(int i){while(p[i]!=i){p[i]=p[p[i]];i=p[i];}return i;}
    void join(int a,int b){final x=root(a),y=root(b);p[math.max(x,y)]=math.min(x,y);}
    int vertex(int c)=>f[c~/3][c%3];
    for(final entry in incidence(f).entries){final e=entry.value;if(e.length>2&&strict)throw const FormatException('非多様体の辺はUV展開できません');if(e.length!=2)continue;final a=e[0],b=e[1];final opposite=vertex(a.$1)==vertex(b.$2)&&vertex(a.$2)==vertex(b.$1);if(!opposite&&strict)throw const FormatException('面の向きが不一致です');if(seams.contains(entry.key))continue;
      final x=opposite?b.$2:b.$1,y=opposite?b.$1:b.$2;
      if(uv!=null&&((uv[a.$1]-uv[x]).distanceSquared>=1e-16||(uv[a.$2]-uv[y]).distanceSquared>=1e-16))continue;join(a.$1,x);join(a.$2,y);
    }return List.generate(p.length,root);
  }
  /// Port of StudioUvSeams469. Each chart must be a connected orientable disk.
  /// Positive uniform harmonic weights with arc-length circular boundary.
  static List<Offset> unwrapSeams(List<List<double>> v,List<List<int>> f,Set<(int,int)> seams){
    final roots=_cornerRoots(f,seams,strict:true),charts=groups(f,(i,j,a,b)=>!seams.contains(edgeKey(a,b))),out=List<Offset>.filled(f.length*3,Offset.zero);
    int vertex(int c)=>f[c~/3][c%3];
    for(final corners in charts){final nodes=corners.map((c)=>roots[c]).toSet().toList()..sort();
      if(nodes.length>512||corners.length>3072)throw const FormatException('UV島が大きすぎます。シームで分割してください（512頂点・1024三角面まで）');
      final adjacent={for(final i in nodes)i:<int>{}},directed=<(int,int),List<(int,int)>>{};
      for(final c in corners){final a=roots[c],b=roots[c~/3*3+(c+1)%3];if(a==b)throw const FormatException('UV面が崩壊しました');adjacent[a]!.add(b);adjacent[b]!.add(a);directed.putIfAbsent(edgeKey(a,b),()=>[]).add((a,b));}
      if(nodes.length-directed.length+corners.length~/3!=1||directed.values.any((e)=>e.length>2))throw const FormatException('UV島が円板状ではありません。シームを追加してください');
      final boundary=<int,int>{},incoming=<int>{};for(final e in directed.values){if(e.length==2){if(e[0].$1!=e[1].$2||e[0].$2!=e[1].$1)throw const FormatException('UV島の面方向が不一致です');continue;}final (a,b)=e.single;if(boundary.containsKey(a)||!incoming.add(b))throw const FormatException('シーム境界が分岐しています');boundary[a]=b;}
      if(boundary.length<3||!boundary.keys.every(incoming.contains))throw const FormatException('UV島に境界がありません。シームを追加してください');
      final start=boundary.keys.reduce(math.min),loop=<int>[];var at=start;do{loop.add(at);at=boundary[at]!;if(loop.length>boundary.length)throw const FormatException('UV境界不正');}while(at!=start);
      if(loop.length!=boundary.length)throw const FormatException('UV島に穴があります。シームを追加してください');
      final lengths=List<double>.generate(loop.length,(i){final d=sub(v[vertex(loop[i])],v[vertex(loop[(i+1)%loop.length])]);return math.sqrt(dot(d,d));});final perimeter=lengths.fold<double>(0,(a,b)=>a+b);
      if(perimeter<=1e-7||lengths.any((x)=>x<=1e-10))throw const FormatException('UV境界長不正');
      final coords={for(final i in nodes)i:Offset.zero};var distance=0.0;for(var i=0;i<loop.length;i++){final angle=2*math.pi*distance/perimeter;coords[loop[i]]=Offset(math.cos(angle),math.sin(angle));distance+=lengths[i];}
      final interior=nodes.where((i)=>!boundary.containsKey(i)).toList();var converged=interior.isEmpty;
      for(var step=0;step<1024&&!converged;step++){var error=0.0;for(final i in interior){final neighbours=adjacent[i]!,next=neighbours.fold<Offset>(Offset.zero,(s,n)=>s+coords[n]!)/neighbours.length.toDouble();error=math.max(error,(next-coords[i]!).distance);coords[i]=next;}converged=error<1e-8;}
      if(!converged)throw const FormatException('UV展開が収束しません。島を分割してください');
      for(final c in corners){out[c]=coords[roots[c]]!;}for(final c in corners.where((c)=>c%3==0)){final a=out[c+1]-out[c],b=out[c+2]-out[c];if(a.dx*b.dy-a.dy*b.dx<=1e-9)throw const FormatException('UV面の反転・退化。シームを見直してください');}
    }return packGroups(out,charts);
  }
  static List<Offset> unwrap(List<List<double>> v,List<List<int>> f){
    final normals=f.map((t)=>unit(cross(sub(v[t[1]],v[t[0]]),sub(v[t[2]],v[t[0]])))).toList();
    final charts=groups(f,(i,j,a,b)=>dot(normals[i],normals[j])>=1-1e-10);
    final uv=List<Offset>.filled(f.length*3,Offset.zero);
    List<double> point(int c)=>v[f[c~/3][c%3]];
    for(final chart in charts){final first=chart.first,o=point(first),u=unit(sub(point(first+1),o)),w=cross(normals[first~/3],u);
      for(final c in chart){final p=sub(point(c),o);uv[c]=Offset(dot(p,u),dot(p,w));}
      for(var j=0;j<chart.length;j+=3){final c=chart[j],a=uv[c+1]-uv[c],b=uv[c+2]-uv[c];if((a.dx*b.dy-a.dy*b.dx).abs()<1e-10)throw const FormatException('UV投影面が退化');}
    }
    return packGroups(uv,charts);
  }
  static List<Offset> pack(List<List<int>> f,List<Offset> uv,{Set<(int,int)> seams=const {}})=>packGroups(uv,islands(f,uv,seams:seams));
  static List<Offset> packGroups(List<Offset> uv,List<List<int>> groups,{double padding=.04}){
    if(groups.isEmpty||!padding.isFinite||padding<0||padding>=.4)throw const FormatException('UVパック設定不正');
    final cols=math.sqrt(groups.length).ceil(),rows=(groups.length+cols-1)~/cols,cell=math.min(1/cols,1/rows);
    final lows=<Offset>[],sizes=<Offset>[];var extent=0.0;
    for(final ids in groups){var lo=uv[ids.first],hi=lo;for(final i in ids){final p=uv[i];lo=Offset(math.min(lo.dx,p.dx),math.min(lo.dy,p.dy));hi=Offset(math.max(hi.dx,p.dx),math.max(hi.dy,p.dy));}lows.add(lo);sizes.add(hi-lo);extent=math.max(extent,math.max(hi.dx-lo.dx,hi.dy-lo.dy));}
    if(extent<1e-12)throw const FormatException('UV島の面積がありません');
    final s=cell*(1-2*padding)/extent,out=List<Offset>.of(uv);
    for(var j=0;j<groups.length;j++){final o=Offset((j%cols)*cell,(j~/cols)*cell)+(Offset(cell,cell)-sizes[j]*s)*.5;for(final i in groups[j])out[i]=o+(uv[i]-lows[j])*s;}return out;
  }
  static List<Offset> transform(List<Offset> uv,Set<int> ids,{Offset offset=Offset.zero,double degrees=0,double scale=1}){
    if(ids.isEmpty||ids.any((i)=>i<0||i>=uv.length)||!scale.isFinite||scale<=0||!degrees.isFinite||!offset.isFinite)throw const FormatException('UV変形値不正');
    final unique=ids.map((i)=>uv[i]).toSet();final center=unique.reduce((a,b)=>a+b)/unique.length.toDouble(),c=math.cos(degrees*math.pi/180),s=math.sin(degrees*math.pi/180),out=List<Offset>.of(uv);
    for(final i in ids){final p=(uv[i]-center)*scale;out[i]=center+offset+Offset(c*p.dx-s*p.dy,s*p.dx+c*p.dy);}return parse(json(out),uv.length);
  }
}

/// Fit all coordinates as well as the unit tile, including UVs outside [0,1].
class UvView {
  UvView(List<Offset> uv,Size size){var lo=Offset.zero,hi=const Offset(1,1);for(final p in uv){lo=Offset(math.min(lo.dx,p.dx),math.min(lo.dy,p.dy));hi=Offset(math.max(hi.dx,p.dx),math.max(hi.dy,p.dy));}factor=math.max(1.0,math.min(size.width-24,size.height-24))/math.max(hi.dx-lo.dx,hi.dy-lo.dy);center=(lo+hi)*.5;screen=size.center(Offset.zero);}
  late final double factor;late final Offset center,screen;
  Offset project(Offset p)=>screen+Offset(p.dx-center.dx,center.dy-p.dy)*factor;
}
class UvPainter extends CustomPainter {
  UvPainter(this.uv,this.selected,this.colors,{this.drag=Offset.zero,this.texture});final Offset drag;final ui.Image? texture;final List<Offset> uv;final Set<int> selected;final ColorScheme colors;
  @override void paint(Canvas canvas,Size size){
    final view=UvView(uv,size),tile=Rect.fromPoints(view.project(Offset.zero),view.project(const Offset(1,1)));canvas.drawRect(Offset.zero&size,Paint()..color=colors.surfaceContainerHighest);
    for(var x=0;x<8;x++){for(var y=0;y<8;y++){canvas.drawRect(Rect.fromLTWH(tile.left+x*tile.width/8,tile.top+y*tile.height/8,tile.width/8,tile.height/8),Paint()..color=((x+y)%2==0?colors.surface:colors.outlineVariant));}}
    final im=texture;if(im!=null)canvas.drawImageRect(im,Rect.fromLTWH(0,0,im.width.toDouble(),im.height.toDouble()),tile,Paint()..filterQuality=FilterQuality.none);
    canvas.drawRect(tile,Paint()..color=colors.outline..style=PaintingStyle.stroke);
    Offset position(int i)=>view.project(uv[i])+(selected.contains(i)?drag:Offset.zero);
    for(var i=0;i<uv.length;i+=3){final pts=List.generate(3,(j)=>position(i+j)),path=Path()..addPolygon(pts,true);final on=[i,i+1,i+2].every(selected.contains);if(on)canvas.drawPath(path,Paint()..color=colors.primary.withValues(alpha:.22));canvas.drawPath(path,Paint()..color=(on?colors.primary:colors.onSurface)..style=PaintingStyle.stroke..strokeWidth=1.2);}
    for(var i=0;i<uv.length;i++){canvas.drawCircle(position(i),selected.contains(i)?3.5:2,Paint()..color=(selected.contains(i)?colors.primary:colors.onSurface));}
  }
  @override bool shouldRepaint(covariant UvPainter old)=>true;
}
