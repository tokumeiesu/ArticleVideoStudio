part of 'mesh_editor.dart';

/// Bounded spline sweep; committed indexed geometry is the rendering authority.
/// A clamped cubic rational Bézier span is also a degree-3 NURBS span.
class MeshCurveTube {
  static List<double> add(List<double> a,List<double> b)=>List.generate(3,(i)=>a[i]+b[i]);
  static List<double> mul(List<double> a,double s)=>a.map((x)=>x*s).toList();
  static List<double> unit(List<double> a){final l=math.sqrt(MeshUv.dot(a,a));if(l<1e-8)throw const FormatException('カーブに長さゼロまたは折り返しがあります');return mul(a,1/l);}
  static List<double> uniformKnots(int n,int degree){
    if(n<2||n>16||degree<1||degree>5||degree>=n)throw const FormatException('NURBS次数・制御点数不正');
    return List.generate(n+degree+1,(i)=>((i-degree)/(n-degree)).clamp(0.0,1.0).toDouble());
  }
  // Periodic uniform knot vector: append the first p controls virtually.
  static List<double> periodicKnots(int n,int degree){
    uniformKnots(n,degree);if(n<3)throw const FormatException('周期NURBSは3点以上必要です');
    return List.generate(n+2*degree+1,(i)=>i/(n+2*degree));
  }
  static List<double> knotsFor(int n,int degree,bool closed)=>closed?periodicKnots(n,degree):uniformKnots(n,degree);
  static void validateKnots(int n,int degree,List<double> knots,{bool closed=false}){
    if(closed){final expected=periodicKnots(n,degree);if(knots.length!=expected.length||List.generate(expected.length,(i)=>i).any((i)=>!knots[i].isFinite||(knots[i]-expected[i]).abs()>1e-12))throw const FormatException('周期NURBSは均等周期ノットのみ対応');return;}
    uniformKnots(n,degree);
    if(knots.length!=n+degree+1||knots.any((x)=>!x.isFinite||x<0||x>1))throw const FormatException('ノット配列不正');
    for(var i=0;i<=degree;i++){if(knots[i]!=0||knots[n+i]!=1)throw const FormatException('両端クランプが必要です');}
    for(var i=degree+1;i<n;i++){if(knots[i]-knots[i-1]<1e-6||1-knots[i]<1e-6)throw const FormatException('内部ノットは厳密昇順です');}
  }
  static double deBoor(List<double> values,List<double> weights,int degree,List<double> knots,int span,double t){
    final d=List.generate(degree+1,(j){final i=span-degree+j;return values[i]*weights[i];});
    final w=List.generate(degree+1,(j)=>weights[span-degree+j]);
    for(var r=1;r<=degree;r++){for(var j=degree;j>=r;j--){final i=span-degree+j,den=knots[i+degree-r+1]-knots[i],a=den>0?(t-knots[i])/den:0.0;d[j]=d[j-1]*(1-a)+d[j]*a;w[j]=w[j-1]*(1-a)+w[j]*a;}}
    return d[degree]/w[degree];
  }
  static List<double> nurbsSamples(List<double> values,List<double> weights,int degree,List<double> knots,int resolution,{bool closed=false}){
    validateKnots(values.length,degree,knots,closed:closed);if(weights.length!=values.length||weights.any((w)=>!w.isFinite||w<.1||w>10)||resolution<2||resolution>32)throw const FormatException('NURBS属性・解像度不正');
    if(closed){final n=values.length,v=[...values,...values.take(degree)],w=[...weights,...weights.take(degree)],k=periodicKnots(n,degree);
      return [for(var span=degree;span<n+degree;span++)for(var j=0;j<resolution;j++)deBoor(v,w,degree,k,span,k[span]+(k[span+1]-k[span])*j/resolution)];}
    return [for(var span=degree;span<values.length;span++)for(var j=0;j<resolution;j++)deBoor(values,weights,degree,knots,span,knots[span]+(knots[span+1]-knots[span])*j/resolution),values.last];
  }
  static List<List<double>> sample(List<List<double>> controls,String kind,int resolution,List<double> weights,{bool closed=false,int degree=3,List<double>? knots}){
    if((kind=='nurbs'?(controls.length<2||controls.length>16):controls.length!=4)||controls.any((p)=>p.length!=3||p.any((x)=>!x.isFinite||x.abs()>4))||!['bezier','rational','poly','nurbs'].contains(kind)||resolution<2||resolution>32||weights.length!=controls.length||weights.any((w)=>!w.isFinite||w<.1||w>10))throw const FormatException('カーブ制御点・解像度・ウェイト範囲不正');
    if(closed&&kind!='poly'&&kind!='nurbs')throw const FormatException('閉じた曲線は折れ線・周期NURBSのみ対応');
    if(kind=='nurbs'){final k=knots??knotsFor(controls.length,degree,closed);final axes=List.generate(3,(a)=>nurbsSamples(controls.map((p)=>p[a]).toList(),weights,degree,k,resolution,closed:closed));return List.generate(axes.first.length,(i)=>List.generate(3,(a)=>axes[a][i]));}
    if(kind=='poly')return [for(var i=0;i<(closed?4:3);i++)for(var j=0;j<resolution;j++)add(mul(controls[i],1-j/resolution),mul(controls[(i+1)%4],j/resolution)),if(!closed)List<double>.of(controls.last)];
    return List.generate(resolution+1,(j){final t=j/resolution,u=1-t,b=[u*u*u,3*u*u*t,3*u*t*t,t*t*t];if(kind=='rational'){for(var i=0;i<4;i++){b[i]*=weights[i];}}final total=b.reduce((a,b)=>a+b);return List.generate(3,(a)=>List.generate(4,(i)=>b[i]*controls[i][a]).reduce((a,b)=>a+b)/total);});
  }
  /// Rotation-minimizing frame; same shortest-arc transport as the old Curve508.
  static List<double> transport(List<double> n,List<double> a,List<double> b){
    final c=MeshUv.dot(a,b).clamp(-1.0,1.0).toDouble();if(c<-.99999)throw const FormatException('断面が180度反転します');
    final v=MeshUv.cross(a,b),r=add(add(n,MeshUv.cross(v,n)),mul(MeshUv.cross(v,MeshUv.cross(v,n)),1/(1+c)));
    return unit(MeshUv.sub(r,mul(b,MeshUv.dot(r,b))));
  }
  static List<double> profile(List<double> values,String kind,int resolution,List<double> weights,bool closed,{int degree=3,List<double>? knots}){
    if(kind=='nurbs')return nurbsSamples(values,weights,degree,knots??knotsFor(values.length,degree,closed),resolution,closed:closed);
    if(kind=='poly')return [for(var i=0;i<(closed?4:3);i++)for(var j=0;j<resolution;j++)values[i]*(1-j/resolution)+values[(i+1)%4]*j/resolution,if(!closed)values.last];
    return List.generate(resolution+1,(j){final t=j/resolution,u=1-t,b=[u*u*u,3*u*u*t,3*u*t*t,t*t*t];if(kind=='rational'){for(var i=0;i<4;i++){b[i]*=weights[i];}}return List.generate(4,(i)=>b[i]*values[i]).reduce((a,b)=>a+b)/b.reduce((a,b)=>a+b);});
  }
  // Trimming is measured along the sampled polyline, not the cubic parameter.
  static ({List<List<double>> points,List<double> radii,List<double> tilts}) path(List<List<double>> controls,String kind,int resolution,List<double> weights,List<double> radii,List<double> tilts,bool closed,double start,double end,bool reverse,{int degree=3,List<double>? knots}){
    if(!start.isFinite||!end.isFinite||start<0||end>1||end-start<1e-6||closed&&(start!=0||end!=1))throw const FormatException('カーブ範囲不正（閉曲線は全範囲のみ）');
    var p=sample(controls,kind,resolution,weights,closed:closed,degree:degree,knots:knots),r=profile(radii,kind,resolution,weights,closed,degree:degree,knots:knots),t=profile(tilts,kind,resolution,weights,closed,degree:degree,knots:knots);
    if(reverse){p=p.reversed.toList();r=r.reversed.toList();t=t.reversed.toList();}
    if(start==0&&end==1)return (points:p,radii:r,tilts:t);
    final length=<double>[0];for(var i=1;i<p.length;i++){final d=MeshUv.sub(p[i],p[i-1]),l=math.sqrt(MeshUv.dot(d,d));if(l<1e-8)throw const FormatException('トリム前の区間に長さゼロがあります');length.add(length.last+l);}
    final lo=length.last*start,hi=length.last*end,eps=length.last*1e-9;
    final points=<List<double>>[],rs=<double>[],ts=<double>[];
    void at(double d){var j=1;while(j<length.length-1&&length[j]<d){j++;}final a=((d-length[j-1])/(length[j]-length[j-1])).clamp(0.0,1.0).toDouble();points.add(add(mul(p[j-1],1-a),mul(p[j],a)));rs.add(r[j-1]*(1-a)+r[j]*a);ts.add(t[j-1]*(1-a)+t[j]*a);}
    at(lo);for(var i=1;i<p.length-1;i++){if(length[i]>lo+eps&&length[i]<hi-eps){points.add(p[i]);rs.add(r[i]);ts.add(t[i]);}}at(hi);
    return (points:points,radii:rs,tilts:ts);
  }
  // Simple CCW polygon or non-self-intersecting open chain. Preserve the old convex fan.
  static const sectionEps=1e-8;
  static double cross2(List<double> a,List<double> b,List<double> c)=>(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0]);
  static bool sectionConvex(List<List<double>> p)=>List.generate(p.length,(i)=>i).every((i)=>cross2(p[(i+p.length-1)%p.length],p[i],p[(i+1)%p.length])>sectionEps);
  static bool sectionHit(List<double> a,List<double> b,List<double> c,List<double> d){
    final x=cross2(a,b,c),y=cross2(a,b,d),z=cross2(c,d,a),w=cross2(c,d,b);
    bool on(List<double> a,List<double> b,List<double> p,double cross)=>cross.abs()<=sectionEps&&List.generate(2,(i)=>i).every((i)=>p[i]>=math.min(a[i],b[i])-sectionEps&&p[i]<=math.max(a[i],b[i])+sectionEps);
    return ((x>sectionEps&&y< -sectionEps||x< -sectionEps&&y>sectionEps)&&(z>sectionEps&&w< -sectionEps||z< -sectionEps&&w>sectionEps))||on(a,b,c,x)||on(a,b,d,y)||on(c,d,a,z)||on(c,d,b,w);
  }
  static void validateSection(List<List<double>> section,int sides,{bool open=false}){
    if(section.length!=sides||sides<(open?2:3)||sides>24||section.any((p)=>p.length!=2||p.any((x)=>!x.isFinite||x.abs()>2)))throw const FormatException('断面は開いた2～24点または閉じた3～24点・座標±2以内です');
    for(var i=0;i<sides;i++){for(var j=i+1;j<sides;j++){final a=section[i],b=section[j],x=a[0]-b[0],y=a[1]-b[1];if(x*x+y*y<=1e-12)throw const FormatException('断面に重複点があります');}}
    final edges=open?sides-1:sides;
    for(var i=0;i<edges;i++){for(var j=i+1;j<edges;j++){if(j==i+1||!open&&i==0&&j==edges-1)continue;if(sectionHit(section[i],section[(i+1)%sides],section[j],section[(j+1)%sides]))throw const FormatException('断面が自己交差しています');}}
    for(var i=open?1:0;i<(open?sides-1:sides);i++){final a=section[(i+sides-1)%sides],b=section[i],c=section[(i+1)%sides];if(cross2(a,b,c).abs()<=sectionEps){final dot=(a[0]-b[0])*(c[0]-b[0])+(a[1]-b[1])*(c[1]-b[1]);if(!open||dot>=0)throw const FormatException('断面に直線上の余分な点または折り返しがあります');}}
    if(!open){var area=0.0;for(var i=0;i<sides;i++){final a=section[i],b=section[(i+1)%sides];area+=a[0]*b[1]-a[1]*b[0];}if(area<=2*sectionEps)throw const FormatException('閉じた断面は反時計回りにしてください');}
  }
  static List<List<int>> capTriangles(List<List<double>> p){
    validateSection(p,p.length);if(sectionConvex(p))return [for(var i=1;i<p.length-1;i++)[0,i,i+1]];
    final remaining=List.generate(p.length,(i)=>i),triangles=<List<int>>[];
    while(remaining.length>3){var found=false;for(var i=0;i<remaining.length;i++){final a=remaining[(i+remaining.length-1)%remaining.length],b=remaining[i],c=remaining[(i+1)%remaining.length];if(cross2(p[a],p[b],p[c])<=sectionEps)continue;if(remaining.any((j)=>j!=a&&j!=b&&j!=c&&cross2(p[a],p[b],p[j])>=-sectionEps&&cross2(p[b],p[c],p[j])>=-sectionEps&&cross2(p[c],p[a],p[j])>=-sectionEps))continue;triangles.add([a,b,c]);remaining.removeAt(i);found=true;break;}if(!found)throw const FormatException('断面の耳切り三角形化に失敗しました');}
    if(cross2(p[remaining[0]],p[remaining[1]],p[remaining[2]])<=sectionEps)throw const FormatException('断面の端面が退化します');triangles.add(remaining);return triangles;
  }
  // A homothetic hole is valid when the origin lies strictly in every
  // inward edge half-plane (the kernel of the simple CCW outer contour).
  static void validateHole(List<List<double>> shape,bool open,double holeScale){
    if(!holeScale.isFinite||holeScale!=0&&(holeScale<.05||holeScale>.95||open))throw const FormatException('中空倍率は0または0.05～0.95、閉断面のみです');
    if(holeScale==0)return;
    validateSection(shape,shape.length);
    for(var i=0;i<shape.length;i++){if(cross2(shape[i],shape[(i+1)%shape.length],[0.0,0.0])<=sectionEps)throw const FormatException('中空断面は原点から全辺が見える形状にしてください');}
  }
  // Explicit holes are CCW in storage; only their swept wall winding is reversed.
  static bool sectionContains(List<List<double>> poly,List<double> p){
    var inside=false;for(var i=0;i<poly.length;i++){final a=poly[i],b=poly[(i+1)%poly.length];if(sectionHit(a,b,p,p))return false;if((a[1]>p[1])!=(b[1]>p[1])&&p[0]<(b[0]-a[0])*(p[1]-a[1])/(b[1]-a[1])+a[0])inside=!inside;}return inside;
  }
  static void validateHoles(List<List<double>> outer,List<List<List<double>>> holes,bool open,double scale){
    if(open||scale!=0||holes.isEmpty||holes.length>3||outer.length+holes.fold<int>(0,(n,h)=>n+h.length)>64)throw const FormatException('独立内周は閉断面・1～3穴・合計64点以内です');
    validateSection(outer,outer.length);
    bool touch(List<List<double>> a,List<List<double>> b){for(var i=0;i<a.length;i++){for(var j=0;j<b.length;j++){if(sectionHit(a[i],a[(i+1)%a.length],b[j],b[(j+1)%b.length]))return true;}}return false;}
    for(var i=0;i<holes.length;i++){final h=holes[i];validateSection(h,h.length);if(!h.every((p)=>sectionContains(outer,p))||touch(outer,h))throw const FormatException('内周が外周の内側に収まりません');for(var j=0;j<i;j++){final q=holes[j];if(touch(h,q)||sectionContains(h,q.first)||sectionContains(q,h.first))throw const FormatException('穴の交差・接触・入れ子は使用できません');}}
  }
  /// Even/odd containment for disjoint simple CCW closed contours. A contour
  /// at even depth bounds solid material; an odd contour bounds a void.
  static List<int> sectionDepths(List<List<List<double>>> loops){
    if(loops.isEmpty||loops.length>4||loops.fold<int>(0,(n,q)=>n+q.length)>64)throw const FormatException('階層断面は最大4輪郭・合計64点です');
    for(final q in loops){validateSection(q,q.length);}
    final depths=List<int>.filled(loops.length,0);
    for(var i=0;i<loops.length;i++){for(var j=0;j<i;j++){
      final a=loops[i],b=loops[j];for(var x=0;x<a.length;x++){for(var y=0;y<b.length;y++){if(sectionHit(a[x],a[(x+1)%a.length],b[y],b[(y+1)%b.length]))throw const FormatException('断面輪郭が交差または接触しています');}}
      if(sectionContains(b,a.first))depths[i]++;if(sectionContains(a,b.first))depths[j]++;
    }}return depths;
  }
  static int hierarchyCapCount(List<List<List<double>>> loops,List<int> depths)=>loops.fold<int>(0,(n,q)=>n+q.length)+depths.fold<int>(0,(n,d)=>n+(d.isOdd?2:-2));
  static List<List<int>> hierarchyCap(List<List<List<double>>> loops){
    final depths=sectionDepths(loops),offsets=<int>[0],out=<List<int>>[];
    for(final q in loops){offsets.add(offsets.last+q.length);}
    for(var i=0;i<loops.length;i++){if(depths[i].isOdd)continue;
      final children=[for(var j=0;j<loops.length;j++)if(depths[j]==depths[i]+1&&sectionContains(loops[i],loops[j].first))j];
      final local=children.isEmpty?capTriangles(loops[i]):multiHoleCap(loops[i],children.map((j)=>loops[j]).toList());
      final ids=[for(final j in [i,...children])for(var k=offsets[j];k<offsets[j+1];k++)k];
      out.addAll(local.map((t)=>t.map((j)=>ids[j]).toList()));
    }
    if(out.length!=hierarchyCapCount(loops,depths))throw const FormatException('階層断面の端面数が一致しません');return out;
  }
  // Bounded planar straight-line graph: insert only visible noncrossing diagonals,
  // then walk its oriented faces. No new vertices or hole bridges with duplicate IDs.
  static List<List<int>> multiHoleCap(List<List<double>> outer,List<List<List<double>>> holes){
    validateHoles(outer,holes,false,0);
    final loops=[outer,...holes],p=loops.expand((v)=>v).toList(),edges=<(int,int)>[],boundary=<(int,int)>{};
    var offset=0;for(var l=0;l<loops.length;l++){final n=loops[l].length;for(var i=0;i<n;i++){final a=offset+i,b=offset+(i+1)%n;edges.add(a<b?(a,b):(b,a));boundary.add(l==0?(a,b):(b,a));}offset+=n;}
    bool inside(List<double> q)=>sectionContains(outer,q)&&!holes.any((h)=>sectionContains(h,q));
    final candidates=<(int,int)>[];for(var i=0;i<p.length;i++){for(var j=i+1;j<p.length;j++){if(!edges.contains((i,j)))candidates.add((i,j));}}
    double length2((int,int) e){final a=p[e.$1],b=p[e.$2],x=a[0]-b[0],y=a[1]-b[1];return x*x+y*y;}
    candidates.sort((a,b){final k=length2(a).compareTo(length2(b));return k!=0?k:a.$1!=b.$1?a.$1.compareTo(b.$1):a.$2.compareTo(b.$2);});
    for(final e in candidates){final a=p[e.$1],b=p[e.$2];if(!inside([(a[0]+b[0])/2,(a[1]+b[1])/2]))continue;
      var blocked=false;for(var i=0;i<p.length;i++){if(i!=e.$1&&i!=e.$2&&sectionHit(a,b,p[i],p[i])){blocked=true;break;}}if(blocked)continue;
      for(final f in edges){if(f.$1==e.$1||f.$1==e.$2||f.$2==e.$1||f.$2==e.$2)continue;if(sectionHit(a,b,p[f.$1],p[f.$2])){blocked=true;break;}}if(!blocked)edges.add(e);
    }
    final adj=List.generate(p.length,(_)=><int>[]);for(final e in edges){adj[e.$1].add(e.$2);adj[e.$2].add(e.$1);}for(var i=0;i<p.length;i++){final a=p[i];adj[i].sort((j,k)=>math.atan2(p[j][1]-a[1],p[j][0]-a[0]).compareTo(math.atan2(p[k][1]-a[1],p[k][0]-a[0])));}
    final seen=<(int,int)>{},out=<List<int>>[];
    for(var a=0;a<p.length;a++){for(final b in adj[a]){if(seen.contains((a,b)))continue;final face=<int>[];var x=a,y=b;do{if(!seen.add((x,y))||face.length>2*edges.length)throw const FormatException('端面の接続が不正です');face.add(x);final next=adj[y],j=next.indexOf(x),z=next[(j+next.length-1)%next.length];x=y;y=z;}while(x!=a||y!=b);
      var area=0.0;for(var i=0;i<face.length;i++){final u=p[face[i]],v=p[face[(i+1)%face.length]];area+=u[0]*v[1]-u[1]*v[0];}if(area<=sectionEps)continue;
      // Positive cycles inside a hole are its original boundary (opposite winding to domain).
      if(face.asMap().entries.every((e)=>boundary.contains((face[(e.key+1)%face.length],e.value))))continue;
      if(face.length!=3)throw const FormatException('端面の制約付き三角形化に失敗しました');out.add(face);
    }}
    final directed=<(int,int)>{};for(final t in out){if(cross2(p[t[0]],p[t[1]],p[t[2]])<=sectionEps||!inside(List.generate(2,(i)=>(p[t[0]][i]+p[t[1]][i]+p[t[2]][i])/3)))throw const FormatException('穴付き端面が退化します');for(var j=0;j<3;j++){if(!directed.add((t[j],t[(j+1)%3])))throw const FormatException('穴付き端面が重複しています');}}
    if(out.length!=p.length+2*holes.length-2||!boundary.every(directed.contains)||directed.any((e)=>!boundary.contains(e)&&!directed.contains((e.$2,e.$1))))throw const FormatException('穴付き端面の境界が一致しません');return out;
  }
  static List<List<double>> openSection(int sides)=>List.generate(sides,(i)=>[-1+2*i/(sides-1),0.0]);
  static void validateTaper(List<List<double>> p,bool closed){
    if(p.length<2||p.length>16||p.any((v)=>v.length!=2||!v[0].isFinite||v[0]<0||v[0]>1||!v[1].isFinite||v[1]<.1||v[1]>2)||p.first[0]!=0||p.last[0]!=1||closed&&(p.first[1]-p.last[1]).abs()>1e-8)throw const FormatException('テーパーは2～16点・倍率0.1～2、閉曲線は両端同値です');
    for(var i=1;i<p.length;i++){if(p[i][0]-p[i-1][0]<1e-6)throw const FormatException('テーパー位置は単調増加にしてください');}
  }
  static double taperAt(List<List<double>>? p,double t){if(p==null)return 1;var j=1;while(j<p.length-1&&p[j][0]<t){j++;}final a=p[j-1],b=p[j];return a[1]+(b[1]-a[1])*((t-a[0])/(b[0]-a[0])).clamp(0.0,1.0).toDouble();}
  static List<List<double>> regularSection(int sides)=>List.generate(sides,(j){final a=2*math.pi*j/sides;return [math.cos(a),math.sin(a)];});
  static List<double> sectionU(List<List<double>> section,double aspect,{bool open=false}){final lengths=<double>[0];for(var i=0;i<section.length-(open?1:0);i++){final a=section[i],b=section[(i+1)%section.length],x=b[0]-a[0],y=(b[1]-a[1])*aspect;lengths.add(lengths.last+math.sqrt(x*x+y*y));}return lengths.map((x)=>x/lengths.last).toList();}
  static List<double> rotateFrame(List<double> normal,List<double> tangent,double angle)=>add(mul(normal,math.cos(angle)),mul(MeshUv.cross(tangent,normal),math.sin(angle)));
  static MeshDocument generate(MeshDocument source,List<List<double>> controls,{String kind='bezier',int resolution=16,int sides=12,double radius=.12,double taper=1,double aspect=1,bool caps=true,List<double> weights=const [1,1,1,1],List<double> radii=const [1,1,1,1],List<double> tilts=const [0,0,0,0],bool closed=false,int material=0,bool append=false,double trimStart=0,double trimEnd=1,bool reverse=false,List<List<double>>? section,bool sectionOpen=false,List<List<double>>? taperProfile,double holeScale=0,List<List<List<double>>>? sectionHoles,bool sectionHierarchy=false,int degree=3,List<double>? knots}){
    if(source.hasModifiers)throw const FormatException('先にモディファイアを適用または解除してください');
    if(!append&&!source.weights.isEmpty)throw const FormatException('置き換え前にクリース・ウェイトを解除してください');
    if(sides<(sectionOpen?2:3)||sides>24||!radius.isFinite||radius<.01||radius>.5||!taper.isFinite||taper<.1||taper>2||!aspect.isFinite||aspect<.25||aspect>2||material<0||material>source.slots.length||radii.length!=controls.length||radii.any((r)=>!r.isFinite||r<.1||r>2)||tilts.length!=controls.length||tilts.any((t)=>!t.isFinite||t.abs()>180)||(closed&&(caps||taper!=1)))throw const FormatException('断面設定範囲不正');
    if(sectionOpen&&(section==null||caps))throw const FormatException('開いた断面にはカスタム断面・端面なしが必要です');
    if(section!=null)validateSection(section,sides,open:sectionOpen);if(taperProfile!=null)validateTaper(taperProfile,closed);
    final sideEdges=sectionOpen?sides-1:sides;
    final sampled=path(controls,kind,resolution,weights,radii,tilts,closed,trimStart,trimEnd,reverse,degree:degree,knots:knots),p=sampled.points,n=p.length,links=closed?n:n-1;
    final shape=section??regularSection(sides),u=section==null?List.generate(sides+1,(j)=>j/sides):sectionU(shape,aspect,open:sectionOpen);
    validateHole(shape,sectionOpen,holeScale);
    final hollow=holeScale>0,stride=sides*(hollow?2:1);
    final contours=[shape,...?sectionHoles],flat=contours.expand((h)=>h).toList(),explicit=sectionHoles!=null,ringStride=explicit?flat.length:stride;
    if(sectionHierarchy&&(sectionOpen||holeScale!=0))throw const FormatException('階層断面は閉輪郭のみです');
    if(explicit&&!sectionHierarchy)validateHoles(shape,sectionHoles,sectionOpen,holeScale);
    final depths=sectionHierarchy?sectionDepths(contours):List.generate(contours.length,(i)=>i==0?0:1);
    final capMesh=explicit&&caps?(sectionHierarchy?hierarchyCap(contours):multiHoleCap(shape,sectionHoles)):null;
    final count=n*ringStride+(append?source.vertices.length:0),triangles=(explicit?2*links*ringStride+(caps?2*capMesh!.length:0):2*links*sideEdges*(hollow?2:1)+(caps?(hollow?4*sides:2*(sides-2)):0))+(append?source.faces.length:0);
    if(count>MeshDocument.maxVertices||triangles>MeshDocument.maxFaces)throw const FormatException('生成後のメッシュ上限を超えます');
    final lengths=<double>[0],segments=<List<double>>[];
    for(var i=0;i<links;i++){final d=MeshUv.sub(p[(i+1)%n],p[i]);segments.add(unit(d));lengths.add(lengths.last+math.sqrt(MeshUv.dot(d,d)));}
    final tangents=List.generate(n,(i)=>closed?unit(add(segments[(i+n-1)%n],segments[i])):i==0?segments.first:i==n-1?segments.last:unit(add(segments[i-1],segments[i])));
    final seed=tangents.first[1].abs()<.9?<double>[0,1,0]:<double>[1,0,0];
    var normal=unit(MeshUv.sub(seed,mul(tangents.first,MeshUv.dot(seed,tangents.first))));
    final normals=<List<double>>[normal];for(var i=1;i<n;i++){normal=transport(normal,tangents[i-1],tangents[i]);normals.add(normal);}
    var correction=0.0;if(closed){final end=transport(normals.last,tangents.last,tangents.first);correction=math.atan2(MeshUv.dot(tangents.first,MeshUv.cross(end,normals.first)),MeshUv.dot(end,normals.first));}
    final rs=sampled.radii,ts=sampled.tilts;
    final v=<List<double>>[if(append)...source.vertices],f=<List<int>>[if(append)...source.faces],uv=<Offset>[if(append)...(source.uv??MeshUv.unwrap(source.vertices,source.faces))],slots=<int>[if(append)for(var i=0;i<source.faces.length;i++)source.slotAt(i)],groups=<List<int>>[if(append)...(source.logicalFaces??List.generate(source.faces.length,(i)=>[i]))];
    final start=v.length;
    for(var i=0;i<n;i++){
      final tangent=tangents[i];normal=rotateFrame(normals[i],tangent,correction*lengths[i]/lengths.last+ts[i]*math.pi/180);
      final binormal=MeshUv.cross(tangent,normal),r=radius*rs[i]*(1+(taper-1)*lengths[i]/lengths.last)*taperAt(taperProfile,lengths[i]/lengths.last);
      for(var j=0;j<ringStride;j++){final h=explicit||j<sides?1.0:holeScale,a=explicit?flat[j]:shape[j%sides],q=add(p[i],add(mul(normal,r*h*a[0]),mul(binormal,r*h*aspect*a[1])));if(q.any((x)=>!x.isFinite||x.abs()>4))throw const FormatException('カーブ断面が座標範囲外です');if(i>0&&MeshUv.dot(MeshUv.sub(q,v[start+(i-1)*ringStride+j]),segments[i-1])<=1e-8)throw const FormatException('断面が局所的に折り返します。半径を下げてください');v.add(q);}
    }
    if(closed){for(var j=0;j<ringStride;j++){if(MeshUv.dot(MeshUv.sub(v[start+j],v[start+(n-1)*ringStride+j]),segments.last)<=1e-8)throw const FormatException('閉じた断面が折り返します');}}
    void face(List<int> ids,List<Offset> coords){if(MeshUv.dot(MeshDocument.normal(v,ids),MeshDocument.normal(v,ids))<=1e-12)throw const FormatException('カーブ面が退化します');f.add(ids);uv.addAll(coords);slots.add(material);}
    if(explicit){
      var off=0;for(var l=0;l<contours.length;l++){final contour=contours[l],m=contour.length,cu=sectionU(contour,aspect);
        for(var i=0;i<links;i++){final y=lengths[i]/lengths.last*(caps ? .7 : 1),z=lengths[i+1]/lengths.last*(caps ? .7 : 1);for(var j=0;j<m;j++){final a=start+i*ringStride+off+j,b=start+i*ringStride+off+(j+1)%m,c=start+((i+1)%n)*ringStride+off+(j+1)%m,d=start+((i+1)%n)*ringStride+off+j,x=(l+cu[j])/contours.length,w=(l+cu[j+1])/contours.length,k=f.length;
          if(depths[l].isEven){face([a,b,c],[Offset(x,y),Offset(w,y),Offset(w,z)]);face([a,c,d],[Offset(x,y),Offset(w,z),Offset(x,z)]);}else{face([a,c,b],[Offset(x,y),Offset(w,z),Offset(w,y)]);face([a,d,c],[Offset(x,y),Offset(x,z),Offset(w,z)]);}groups.add([k,k+1]);}}
        off+=m;
      }
      if(caps){final scale=flat.expand((p)=>p).fold<double>(1,(m,x)=>math.max(m,x.abs()).toDouble());for(var end=0;end<2;end++){final base=start+(end==0?0:n-1)*ringStride;Offset capUv(int j)=>Offset((end==0 ? .25 : .75)+.13*flat[j][0]/scale,.85+.13*flat[j][1]/scale);for(final tri in capMesh!){final ids=end==0?[tri[0],tri[2],tri[1]]:tri;groups.add([f.length]);face(ids.map((a)=>base+a).toList(),ids.map(capUv).toList());}}}
      return source.geometry(v,f,assignments:slots,uvMapping:uv,logicalMapping:groups,weightMapping:append?source.weights:const MeshWeights());
    }
    for(var i=0;i<links;i++){final y=lengths[i]/lengths.last*(caps ? .7 : 1),z=lengths[i+1]/lengths.last*(caps ? .7 : 1);for(var j=0;j<sideEdges;j++){
      final a=start+i*stride+j,b=start+i*stride+(j+1)%sides,c=start+((i+1)%n)*stride+(j+1)%sides,d=start+((i+1)%n)*stride+j,x=u[j]*(hollow ? .5 : 1),w=u[j+1]*(hollow ? .5 : 1),k=f.length;
      face([a,b,c],[Offset(x,y),Offset(w,y),Offset(w,z)]);face([a,c,d],[Offset(x,y),Offset(w,z),Offset(x,z)]);groups.add([k,k+1]);
      if(hollow){final k=f.length;face([a+sides,c+sides,b+sides],[Offset(.5+x,y),Offset(.5+w,z),Offset(.5+w,y)]);face([a+sides,d+sides,c+sides],[Offset(.5+x,y),Offset(.5+x,z),Offset(.5+w,z)]);groups.add([k,k+1]);}}}
    if(caps&&hollow){
      final scale=shape.expand((p)=>p).fold<double>(1,(m,x)=>math.max(m,x.abs()).toDouble());
      for(var end=0;end<2;end++){final base=start+(end==0?0:n-1)*stride;
        Offset capUv(int j){final a=shape[j%sides],h=j<sides?1.0:holeScale;return Offset((end==0 ? .25 : .75)+.13*h*a[0]/scale,.85+.13*h*a[1]/scale);}
        for(var j=0;j<sides;j++){final next=(j+1)%sides,k=f.length;for(final tri in [[j,next,next+sides],[j,next+sides,j+sides]]){final ids=end==0?[tri[0],tri[2],tri[1]]:tri;face(ids.map((a)=>base+a).toList(),ids.map(capUv).toList());}groups.add([k,k+1]);}
      }
    }else if(caps){final cap=capTriangles(shape),convex=sectionConvex(shape);for(var end=0;end<2;end++){final base=start+(end==0?0:n-1)*sides,first=f.length;Offset capUv(int j){final a=shape[j],scale=section==null?1.0:shape.expand((p)=>p).fold<double>(1,(m,x)=>math.max(m,x.abs()).toDouble());return Offset((end==0 ? .25 : .75)+.13*a[0]/scale,.85+.13*a[1]/scale);}
      for(final tri in cap){final ids=end==0?[tri[0],tri[2],tri[1]]:tri;face(ids.map((k)=>base+k).toList(),ids.map(capUv).toList());}if(convex){groups.add(List.generate(f.length-first,(i)=>first+i));}else{for(var k=first;k<f.length;k++){groups.add([k]);}}}}
    return source.geometry(v,f,assignments:slots,uvMapping:uv,logicalMapping:groups,weightMapping:append?source.weights:const MeshWeights());
  }
  /// Local circular bend (axis s, next cyclic axis r); positive Jacobian and bounded angle.
  static MeshDocument bend(MeshDocument d,int axis,double curvature){
    if(axis<0||axis>2||!curvature.isFinite||curvature.abs()>.5)throw const FormatException('円弧変形設定範囲不正');
    if(curvature.abs()<1e-8)return d;
    final r=(axis+1)%3,k=curvature;
    final out=d.vertices.map((p){final a=k*p[axis],factor=1+k*p[r];if(a.abs()>math.pi/3||factor<=.05)throw const FormatException('円弧変形の角度または半径が範囲外です');final q=List<double>.of(p);q[axis]=factor*math.sin(a)/k;q[r]=p[r]*math.cos(a)-2*math.pow(math.sin(a/2),2).toDouble()/k;return q;}).toList();
    for(final t in d.faces){final a=MeshDocument.normal(d.vertices,t),b=MeshDocument.normal(out,t);if(MeshUv.dot(a,b)<=0||MeshUv.dot(b,b)<=1e-12)throw const FormatException('円弧変形で面が反転・退化します');}
    return d.geometry(out,d.faces);
  }
}

/// Editable authoring metadata. Baked geometry remains authoritative for Rust rendering.
class MeshCurveSpec {
  MeshCurveSpec._(this.controls,this.kind,this.resolution,this.sides,this.radius,this.taper,this.aspect,this.caps,this.closed,this.weights,this.radii,this.tilts,this.material,this.trimStart,this.trimEnd,this.reverse,this.section,this.sectionOpen,this.taperProfile,this.holeScale,this.sectionHoles,this.sectionHierarchy,this.degree,this.knots);
  final List<List<double>> controls;final String kind;final int resolution,sides,material;final double radius,taper,aspect;final bool caps,closed;final List<double> weights,radii,tilts;final double trimStart,trimEnd;final bool reverse;final List<List<double>>? section,taperProfile;final bool sectionOpen;final double holeScale;final List<List<List<double>>>? sectionHoles;final bool sectionHierarchy;final int degree;final List<double>? knots;
  factory MeshCurveSpec.initial(int material,{double z=0})=>MeshCurveSpec.parse({'controls':[[-1.5,-.6,z],[-.7,1.1,z],[.7,-1.1,z],[1.5,.6,z]],'kind':'bezier','resolution':16,'sides':12,'radius':.12,'taper':1,'aspect':1,'caps':true,'closed':false,'weights':[1,1,1,1],'radii':[1,1,1,1],'tilts':[0,0,0,0],'material':material});
  factory MeshCurveSpec.parse(Object? raw){
    const keys=['controls','kind','resolution','sides','radius','taper','aspect','caps','closed','weights','radii','tilts','material'];
    const optional=['trim_start','trim_end','reverse','section','section_open','taper_profile','hole_scale','section_holes','section_hierarchy','degree','knots'];
    if(raw is! Map||!keys.every(raw.containsKey)||!raw.keys.every((k)=>keys.contains(k)||optional.contains(k)))throw const FormatException('カーブ設定項目不正');
    double number(Object? x,double lo,double hi){if(x is! num||!x.isFinite||x<lo||x>hi)throw const FormatException('カーブ値範囲不正');return x.toDouble();}
    int integer(Object? x,int lo,int hi){if(x is! int||x<lo||x>hi)throw const FormatException('カーブ整数範囲不正');return x;}
    List<double> vector(Object? x,int n,double lo,double hi){if(x is! List||x.length!=n)throw const FormatException('カーブ配列不正');return List<double>.unmodifiable(x.map((a)=>number(a,lo,hi)));}
    final points=raw['controls'],kind=raw['kind'],caps=raw['caps'],closed=raw['closed'];if(points is! List||(kind=='nurbs'?(points.length<2||points.length>16):points.length!=4)||kind is! String||!['bezier','rational','poly','nurbs'].contains(kind)||caps is! bool||closed is! bool)throw const FormatException('カーブ種類不正');
    final degree=kind=='nurbs'?integer(raw['degree'],1,5):3;List<double>? knots;if(kind=='nurbs'){knots=vector(raw['knots'],points.length+degree*(closed?2:1)+1,0,1);MeshCurveTube.validateKnots(points.length,degree,knots,closed:closed);}else if(raw.containsKey('degree')||raw.containsKey('knots')){throw const FormatException('ノットはNURBS専用です');}
    final taper=number(raw['taper'],.1,2);if(closed&&((kind!='poly'&&kind!='nurbs')||caps||taper!=1))throw const FormatException('閉じたカーブには折れ線または周期NURBS・端面なし・テーパー1が必要です');
    final start=number(raw.containsKey('trim_start')?raw['trim_start']:0,0,1),end=number(raw.containsKey('trim_end')?raw['trim_end']:1,0,1),reverse=raw.containsKey('reverse')?raw['reverse']:false;
    if(end-start<1e-6||closed&&(start!=0||end!=1)||reverse is! bool)throw const FormatException('カーブ範囲・方向不正');
    final open=raw.containsKey('section_open')?raw['section_open']:false;if(open is! bool||open&&(caps||!raw.containsKey('section')))throw const FormatException('開いた断面設定不正');
    final sides=integer(raw['sides'],open?2:3,24);List<List<double>>? section,taperProfile;
    if(raw.containsKey('section')){final shape=raw['section'];if(shape is! List||shape.length!=sides)throw const FormatException('断面配列不正');section=List<List<double>>.unmodifiable(shape.map((p)=>vector(p,2,-2,2)));MeshCurveTube.validateSection(section,sides,open:open);}
    if(raw.containsKey('taper_profile')){final shape=raw['taper_profile'];if(shape is! List||shape.length<2||shape.length>16)throw const FormatException('テーパー配列不正');taperProfile=List<List<double>>.unmodifiable(shape.map((p)=>vector(p,2,0,2)));MeshCurveTube.validateTaper(taperProfile,closed);}
    final holeScale=number(raw.containsKey('hole_scale')?raw['hole_scale']:0,0,.95);MeshCurveTube.validateHole(section??MeshCurveTube.regularSection(sides),open,holeScale);
    final hierarchy=raw.containsKey('section_hierarchy')?raw['section_hierarchy']:false;if(hierarchy is! bool||hierarchy&&(open||holeScale!=0))throw const FormatException('階層断面設定不正');
    List<List<List<double>>>? holes;if(raw.containsKey('section_holes')){final h=raw['section_holes'];if(h is! List||h.isEmpty||h.length>3)throw const FormatException('内周の数が不正です');holes=List<List<List<double>>>.unmodifiable(h.map((q){if(q is! List||q.length<3||q.length>24)throw const FormatException('内周点数が不正です');return List<List<double>>.unmodifiable(q.map((p)=>vector(p,2,-2,2)));}));if(hierarchy){MeshCurveTube.sectionDepths([section??MeshCurveTube.regularSection(sides),...holes]);}else{MeshCurveTube.validateHoles(section??MeshCurveTube.regularSection(sides),holes,open,holeScale);}}
    return MeshCurveSpec._(List<List<double>>.unmodifiable(points.map((p)=>vector(p,3,-4,4))),kind,integer(raw['resolution'],2,32),sides,number(raw['radius'],.01,.5),taper,number(raw['aspect'],.25,2),caps,closed,vector(raw['weights'],points.length,.1,10),vector(raw['radii'],points.length,.1,2),vector(raw['tilts'],points.length,-180,180),integer(raw['material'],0,15),start,end,reverse,section,open,taperProfile,holeScale,holes,hierarchy,degree,knots);
  }
  Json toJson()=>{'controls':controls,'kind':kind,'resolution':resolution,'sides':sides,'radius':radius,'taper':taper,'aspect':aspect,'caps':caps,'closed':closed,'weights':weights,'radii':radii,'tilts':tilts,'material':material,if(trimStart!=0)'trim_start':trimStart,if(trimEnd!=1)'trim_end':trimEnd,if(reverse)'reverse':true,if(section!=null)'section':section,if(sectionOpen)'section_open':true,if(taperProfile!=null)'taper_profile':taperProfile,if(holeScale>0)'hole_scale':holeScale,if(sectionHoles!=null)'section_holes':sectionHoles,if(sectionHierarchy)'section_hierarchy':true,if(kind=='nurbs')'degree':degree,if(kind=='nurbs')'knots':knots};
  MeshCurveSpec edit(Json values){final data={...toJson(),...values};for(final key in ['section','taper_profile','section_holes','degree','knots']){if(values.containsKey(key)&&values[key]==null)data.remove(key);}return MeshCurveSpec.parse(data);}
  int get rings=>trimStart!=0||trimEnd!=1?MeshCurveTube.path(controls,kind,resolution,weights,radii,tilts,closed,trimStart,trimEnd,reverse,degree:degree,knots:knots).points.length:kind=='poly'?(closed?4*resolution:3*resolution+1):kind=='nurbs'?(closed?controls.length*resolution:(controls.length-degree)*resolution+1):resolution+1;
  /// Single distinct knot insertion in homogeneous position/radius/tilt space.
  /// Exact continuous curve, but sampled sweep and arc-length trim can change.
  MeshCurveSpec insertKnot(double t){
    if(kind!='nurbs'||closed||controls.length>=16||!t.isFinite||t<=0||t>=1)throw const FormatException('ノット挿入は開NURBS・16点未満のみ対応');
    final k=knots!,p=degree,n=controls.length;
    if(k.any((x)=>(x-t).abs()<1e-6))throw const FormatException('既存ノットと十分な間隔が必要です');
    var span=p;while(span<n-1&&t>=k[span+1]){span++;}
    final h=List.generate(n,(i)=>[...controls[i].map((x)=>x*weights[i]),radii[i]*weights[i],tilts[i]*weights[i],weights[i]]);
    final q=List.generate(n+1,(i){if(i<=span-p)return h[i];if(i>span)return h[i-1];final a=(t-k[i])/(k[i+p]-k[i]);return List.generate(6,(j)=>h[i-1][j]*(1-a)+h[i][j]*a);});
    final next=List<double>.of(k)..insert(span+1,t);
    // Clamp only roundoff at the already validated attribute boundaries.
    double attr(List<double> row,int i,double lo,double hi)=>(row[i]/row[5]).clamp(lo,hi).toDouble();
    return edit({'knots':next,'controls':q.map((row)=>List.generate(3,(i)=>attr(row,i,-4,4))).toList(),'weights':q.map((row)=>row[5].clamp(.1,10).toDouble()).toList(),'radii':q.map((row)=>attr(row,3,.1,2)).toList(),'tilts':q.map((row)=>attr(row,4,-180,180)).toList()});
  }
  int get ringStride=>sectionHoles==null?sides*(holeScale>0?2:1):sides+sectionHoles!.fold<int>(0,(n,h)=>n+h.length);
  int get vertexCount=>rings*ringStride;
  List<List<List<double>>> get sectionContours=>[section??MeshCurveTube.regularSection(sides),...?sectionHoles];
  List<int> get contourDepths=>sectionHierarchy?MeshCurveTube.sectionDepths(sectionContours):List.generate(sectionContours.length,(i)=>i==0?0:1);
  int get faceCount=>sectionHoles!=null?2*(closed?rings:rings-1)*ringStride+(caps?2*(sectionHierarchy?MeshCurveTube.hierarchyCapCount(sectionContours,contourDepths):ringStride+2*sectionHoles!.length-2):0):2*(closed?rings:rings-1)*(sectionOpen?sides-1:sides)*(holeScale>0?2:1)+(caps?(holeScale>0?4*sides:2*(sides-2)):0);
  MeshDocument generate(MeshDocument source,{bool append=false})=>MeshCurveTube.generate(source,controls,kind:kind,resolution:resolution,sides:sides,radius:radius,taper:taper,aspect:aspect,caps:caps,closed:closed,weights:weights,radii:radii,tilts:tilts,material:material,append:append,trimStart:trimStart,trimEnd:trimEnd,reverse:reverse,section:section,sectionOpen:sectionOpen,taperProfile:taperProfile,holeScale:holeScale,sectionHoles:sectionHoles,sectionHierarchy:sectionHierarchy,degree:degree,knots:knots);
}
class MeshCurveRecipe {
  MeshCurveRecipe._(this.splines);final List<MeshCurveSpec> splines;
  factory MeshCurveRecipe.parse(Object? raw){if(raw is! List||raw.isEmpty||raw.length>4)throw const FormatException('カーブは1～4スプライン');return MeshCurveRecipe._(List<MeshCurveSpec>.unmodifiable(raw.map(MeshCurveSpec.parse)));}
  List<Json> toJson()=>splines.map((s)=>s.toJson()).toList();
  void validate(MeshDocument doc){if(!doc.custom||doc.uv==null||!doc.weights.isEmpty||splines.fold<int>(0,(n,s)=>n+s.vertexCount)!=doc.vertices.length||splines.fold<int>(0,(n,s)=>n+s.faceCount)!=doc.faces.length)throw const FormatException('カーブ設定と確定メッシュの個数が一致しません');var start=0;for(final s in splines){if(s.material>doc.slots.length||List.generate(s.faceCount,(i)=>start+i).any((i)=>doc.slotAt(i)!=s.material))throw const FormatException('カーブ材質割当不正');start+=s.faceCount;}}
  MeshDocument generate(MeshDocument source,{bool append=false}){
    if(source.hasModifiers)throw const FormatException('先にモディファイアを適用または解除してください');
    final nv=splines.fold<int>(append?source.vertices.length:0,(n,s)=>n+s.vertexCount),nf=splines.fold<int>(append?source.faces.length:0,(n,s)=>n+s.faceCount);if(nv>MeshDocument.maxVertices||nf>MeshDocument.maxFaces)throw const FormatException('全スプラインの合計メッシュ上限を超えます');
    var d=source.withoutCurveRecipe();for(var i=0;i<splines.length;i++){d=splines[i].generate(d,append:append||i>0);}
    return append?d:MeshDocument.parse({...d.toJson(),'curve_recipe':toJson()});
  }
}
class _CurveTubeDialog extends StatefulWidget {
  const _CurveTubeDialog(this.source,this.material,this.sources);final MeshDocument source;final int material;
  final List<({String name,Future<MeshDocument> Function() load})> sources;
  @override State<_CurveTubeDialog> createState()=>_CurveTubeDialogState();
}
class _CurveTubeDialogState extends State<_CurveTubeDialog>{
  late List<MeshCurveSpec> splines=List.of(widget.source.curveRecipe?.splines??[MeshCurveSpec.initial(widget.material)]);
  int selected=0,point=0,sectionPoint=0,taperPoint=0,holeIndex=0,holePoint=0;double insertAt=.5;bool append=false;String editError='';
  void edit(Json values)=>setState((){try{splines[selected]=splines[selected].edit(values);point=point.clamp(0,splines[selected].controls.length-1).toInt();sectionPoint=sectionPoint.clamp(0,splines[selected].sides-1).toInt();taperPoint=taperPoint.clamp(0,(splines[selected].taperProfile?.length??1)-1).toInt();holeIndex=holeIndex.clamp(0,math.max(0,(splines[selected].sectionHoles?.length??1)-1)).toInt();holePoint=holePoint.clamp(0,(splines[selected].sectionHoles==null?1:splines[selected].sectionHoles![holeIndex].length)-1).toInt();editError='';}on FormatException catch(e){editError=e.message.toString();}});
  Future<void> captureProfile(bool taper)async{
    final index=selected,before=splines[index];
    final values=await showDialog<Json>(context:context,builder:(_)=>_CurveCaptureDialog(before,widget.sources,taper:taper));
    if(!mounted||values==null||index!=selected||!identical(splines[index],before))return;
    try{final candidate=before.edit(values),next=List<MeshCurveSpec>.of(splines)..[index]=candidate;
      MeshCurveRecipe.parse(next.map((x)=>x.toJson()).toList()).generate(widget.source,append:append);
      edit(values);
    }on FormatException catch(e){setState(()=>editError=e.message);}
  }
  @override Widget build(BuildContext context){final s=splines[selected];MeshDocument? result;String error='';try{result=MeshCurveRecipe.parse(splines.map((x)=>x.toJson()).toList()).generate(widget.source,append:append);}on FormatException catch(e){error=e.message.toString();}
    final preview=result;
    Widget slider(String label,double value,double min,double max,ValueChanged<double> change,{int? divisions})=>Row(children:[SizedBox(width:85,child:Text(label)),Expanded(child:Slider(value:value.clamp(min,max).toDouble(),min:min,max:max,divisions:divisions,onChanged:max>min?change:null)),Text(value.toStringAsFixed(divisions==null?2:0))]);
    void profile(String key,List<double> v,double value){final next=List<double>.of(v);next[point]=value;edit({key:next});}
    return AlertDialog(scrollable:true,title: Text(avsMessage822(context,'gui.35967f3a4582134f')),content:SizedBox(width:480,child:Column(mainAxisSize:MainAxisSize.min,children:[
      if(preview!=null)AspectRatio(aspectRatio:16/9,child:MeshTextureImages(textures:preview.textureMaps,builder:(im)=>CustomPaint(painter:MeshPainter(preview,false,textures:im)))),
      if(editError.isNotEmpty)Text(editError,style:TextStyle(color:Theme.of(context).colorScheme.error)),
      if(error.isNotEmpty)Text(error,style:TextStyle(color:Theme.of(context).colorScheme.error)),
      Wrap(spacing:4,children:[for(var i=0;i<splines.length;i++)ChoiceChip(label:Text(avsFormat822(context,'format.92ae16c8d42c8971',{'v1': (i + 1).toString()})),selected:selected==i,onSelected:(_)=>setState((){selected=i;point=0;sectionPoint=0;taperPoint=0;holeIndex=0;holePoint=0;editError='';})),IconButton(tooltip:avsMessage822(context,'gui.106849b9cc8e413f'),onPressed:splines.length>=4?null:()=>setState((){splines.add(MeshCurveSpec.initial(widget.material,z:splines.length*.6));selected=splines.length-1;point=0;sectionPoint=0;taperPoint=0;holeIndex=0;holePoint=0;editError='';}),icon:const Icon(Icons.add)),IconButton(tooltip:avsMessage822(context,'gui.46e54a329447c875'),onPressed:splines.length<=1?null:()=>setState((){splines.removeAt(selected);selected=0;point=0;sectionPoint=0;taperPoint=0;holeIndex=0;holePoint=0;editError='';}),icon:const Icon(Icons.delete_outline))]),
      Wrap(spacing:4,children:[for(final entry in [('bezier','ベジェ'),('rational','有理3次'),('poly','折れ線'),('nurbs','NURBS')])ChoiceChip(label:Text(entry.$2),selected:s.kind==entry.$1,onSelected:(_){if(entry.$1==s.kind)return;final n=s.controls.length;if(entry.$1=='nurbs'){edit({'kind':'nurbs','closed':false,'degree':3,'knots':MeshCurveTube.uniformKnots(n,3)});}else if(s.kind=='nurbs'&&n!=4){setState(()=>editError='旧曲線種類へ変更するには制御点を4点にしてください');}else{edit({'kind':entry.$1,'degree':null,'knots':null,if(entry.$1!='poly')'closed':false});}})]),
      if(s.kind=='poly')... [SwitchListTile(title: Text(avsMessage822(context,'gui.80b93f02194a2df6')),value:s.closed,onChanged:(v)=>edit({'closed':v,if(v)...{'caps':false,'taper':1,'trim_start':0,'trim_end':1,'taper_profile':null}})),if(s.closed)TextButton(onPressed:()=>edit({'controls':[[-1,-1,0],[1,-1,0],[1,1,0],[-1,1,0]],'radius':.04,'radii':[1,1,1,1],'tilts':[0,0,0,0]}),child: Text(avsMessage822(context,'gui.1eaf1eb7a4dbebef')))],
      Wrap(spacing:4,children:[for(var i=0;i<s.controls.length;i++)ChoiceChip(label:Text(s.kind=='poly'||s.kind=='nurbs'?avsFormat822(context,'format.0a6d8081f7441c32',{'v1': (i+1).toString()}):_curveControlLabelsL10n(context)[i]),selected:point==i,onSelected:(_)=>setState(()=>point=i))]),
      if(s.kind=='nurbs')...[Text(avsFormat822(context,'format.7f83f7922294f602',{'v1': (s.controls.length).toString(), 'v2': (s.closed ? s.controls.length : s.controls.length - s.degree).toString()})),
        SwitchListTile(title: Text(avsMessage822(context,'gui.d6a0383a5c0cf173')),value:s.closed,onChanged:s.controls.length<3?null:(v)=>edit({'closed':v,'knots':MeshCurveTube.knotsFor(s.controls.length,s.degree,v),if(v)...{'caps':false,'taper':1,'trim_start':0,'trim_end':1,'taper_profile':null}})),
        if(s.closed)TextButton(onPressed:(){final n=math.max(4,s.controls.length),p=math.min(3,n-1);edit({'controls':List.generate(n,(i)=>[1.2*math.cos(2*math.pi*i/n),1.2*math.sin(2*math.pi*i/n),0.0]),'degree':p,'knots':MeshCurveTube.periodicKnots(n,p),'weights':List.filled(n,1.0),'radii':List.filled(n,1.0),'tilts':List.filled(n,0.0),'radius':.04});},child: Text(avsMessage822(context,'gui.ac69b67ecf483a1d'))),
        slider('次数',s.degree.toDouble(),1,math.min(5,s.controls.length-1).toDouble(),(v)=>edit({'degree':v.round(),'knots':MeshCurveTube.knotsFor(s.controls.length,v.round(),s.closed)}),divisions:math.max(1,math.min(5,s.controls.length-1)-1)),
        Wrap(spacing:4,children:[TextButton(onPressed:s.controls.length>=16?null:(){final a=s.controls.map((p)=>List<double>.of(p)).toList(),w=List<double>.of(s.weights),r=List<double>.of(s.radii),t=List<double>.of(s.tilts);final i=math.min(point,a.length-2);a.insert(i+1,List.generate(3,(j)=>(a[i][j]+a[i+1][j])/2));w.insert(i+1,(w[i]+w[i+1])/2);r.insert(i+1,(r[i]+r[i+1])/2);t.insert(i+1,(t[i]+t[i+1])/2);edit({'controls':a,'weights':w,'radii':r,'tilts':t,'knots':MeshCurveTube.knotsFor(a.length,s.degree,s.closed)});},child: Text(avsMessage822(context,'gui.d5539719ed1e692f'))),
        TextButton(onPressed:s.controls.length<=(s.closed?3:2)?null:(){final a=List.of(s.controls)..removeAt(point),w=List.of(s.weights)..removeAt(point),r=List.of(s.radii)..removeAt(point),t=List.of(s.tilts)..removeAt(point),degree=math.min(s.degree,a.length-1);edit({'controls':a,'weights':w,'radii':r,'tilts':t,'degree':degree,'knots':MeshCurveTube.knotsFor(a.length,degree,s.closed)});},child: Text(avsMessage822(context,'gui.b1dd100385fdbbff'))),
        TextButton(onPressed:()=>edit({'knots':MeshCurveTube.knotsFor(s.controls.length,s.degree,s.closed)}),child: Text(avsMessage822(context,'gui.18691a6d34fdbf62')))]),
         Text(avsMessage822(context,'gui.8cfebe674854319e')),
        if(!s.closed)...[slider('挿入位置',insertAt,.001,.999,(v)=>setState(()=>insertAt=v)),
          TextButton(onPressed:s.controls.length>=16?null:()=>setState((){try{splines[selected]=s.insertKnot(insertAt);editError='';}on FormatException catch(e){editError=e.message.toString();}}),child: Text(avsMessage822(context,'gui.96834ca74eae2057'))),
           Text(avsMessage822(context,'gui.78901229f7641b05'))],
        if(!s.closed)for(var i=s.degree+1;i<s.controls.length;i++)slider('ノット $i',s.knots![i],s.knots![i-1],s.knots![i+1],(v){final k=List<double>.of(s.knots!);k[i]=v;edit({'knots':k});}),
      ],
      for(var a=0;a<3;a++)slider('XYZ'[a],s.controls[point][a],-4,4,(v){final p=s.controls.map((x)=>List<double>.of(x)).toList();p[point][a]=v;edit({'controls':p});}),
      if(s.kind=='rational'||s.kind=='nurbs')slider('有理ウェイト',s.weights[point],.1,10,(v)=>profile('weights',s.weights,v)),
      slider('点別半径',s.radii[point],.1,2,(v)=>profile('radii',s.radii,v)),slider('点別傾斜°',s.tilts[point],-180,180,(v)=>profile('tilts',s.tilts,v)),
      slider('解像度',s.resolution.toDouble(),2,32,(v)=>edit({'resolution':v.round()}),divisions:30),slider('断面点数',s.sides.toDouble(),s.sectionOpen?2:3,24,(v)=>edit({'sides':v.round(),if(s.section!=null)'section':s.sectionOpen?MeshCurveTube.openSection(v.round()):MeshCurveTube.regularSection(v.round())}),divisions:s.sectionOpen?22:21),
      SwitchListTile(title: Text(avsMessage822(context,'gui.73728f04913dc377')),value:s.reverse,onChanged:(v)=>edit({'reverse':v})),
      if(!s.closed)...[slider('開始（弧長）',s.trimStart,0,1,(v)=>edit({'trim_start':math.min(v,math.max(0.0,s.trimEnd-.000001))})),slider('終了（弧長）',s.trimEnd,0,1,(v)=>edit({'trim_end':math.max(v,math.min(1.0,s.trimStart+.000001))})),TextButton(onPressed:()=>edit({'trim_start':0,'trim_end':1}),child: Text(avsMessage822(context,'gui.560292f6c1c817c0')))],
      OutlinedButton.icon(onPressed:()=>captureProfile(false),icon:const Icon(Icons.file_download_outlined),label: Text(avsMessage822(context,'gui.bc925e78f5b907f9'))),
      SwitchListTile(title: Text(avsMessage822(context,'gui.289fca2d852536c1')),value:s.section!=null,onChanged:(v)=>edit({'section':v?MeshCurveTube.regularSection(s.sides):null,if(!v)...{'section_open':false,'sides':math.max(3,s.sides).toInt()}})),
      if(s.section!=null)SwitchListTile(title: Text(avsMessage822(context,'gui.1b87500e7911b36e')),value:s.sectionOpen,onChanged:(v){final count=v?s.sides:math.max(3,s.sides).toInt();edit({'section_open':v,'sides':count,'section':v?MeshCurveTube.openSection(count):MeshCurveTube.regularSection(count),if(v)...{'caps':false,'hole_scale':0,'section_holes':null,'section_hierarchy':false}});}),
      if(s.section!=null)...[SizedBox(height:150,width:150,child:CustomPaint(painter:_CurveSectionPainter(s.section!,sectionPoint.clamp(0,s.sides-1).toInt(),Theme.of(context).colorScheme,open:s.sectionOpen,holeScale:s.holeScale,holes:s.sectionHoles))),Wrap(spacing:4,children:[for(var i=0;i<s.sides;i++)ChoiceChip(label:Text('${i+1}'),selected:sectionPoint==i,onSelected:(_)=>setState(()=>sectionPoint=i))]),for(var a=0;a<2;a++)slider('断面 ${'XY'[a]}',s.section![sectionPoint.clamp(0,s.sides-1).toInt()][a],-2,2,(v){final p=s.section!.map((x)=>List<double>.of(x)).toList();p[sectionPoint.clamp(0,s.sides-1).toInt()][a]=v;edit({'section':p});}),TextButton(onPressed:()=>edit({'section':s.sectionOpen?MeshCurveTube.openSection(s.sides):MeshCurveTube.regularSection(s.sides)}),child:Text(s.sectionOpen?avsMessage822(context,'gui.a073beae528a1aaa'):avsMessage822(context,'gui.7f14a8f2e2bfcf6c')))],
      if(!s.sectionOpen)...[
        SwitchListTile(title: Text(avsMessage822(context,'gui.c76e1ac784954ea5')),value:s.holeScale>0,onChanged:s.sectionHoles!=null||s.sectionHierarchy?null:(v)=>edit({'hole_scale':v ? .6 : 0})),
        if(s.holeScale>0)...[if(s.section==null)SizedBox(height:130,width:130,child:CustomPaint(painter:_CurveSectionPainter(MeshCurveTube.regularSection(s.sides),-1,Theme.of(context).colorScheme,holeScale:s.holeScale))),slider('内周倍率',s.holeScale,.05,.95,(v)=>edit({'hole_scale':v})), Text(avsMessage822(context,'gui.13d114d0481486e6'))],
      ],
      if(!s.sectionOpen&&s.holeScale==0)...[
        SwitchListTile(title: Text(avsMessage822(context,'gui.d6844a0571fa7b08')),value:s.sectionHierarchy,onChanged:(v)=>edit({'section_hierarchy':v})),
        Row(children:[Expanded(child:Text(s.sectionHierarchy?avsMessage822(context,'gui.5d8c158781f86ee5'):avsMessage822(context,'gui.788bea9464f0c5df'))),IconButton(tooltip:avsMessage822(context,'gui.8e1ad010551877cc'),onPressed:(s.sectionHoles?.length??0)>=3?null:(){final outer=s.section??MeshCurveTube.regularSection(s.sides),holes=s.sectionHoles??<List<List<double>>>[];for(final size in [.2,.1,.05]){for(var y=-8;y<=8;y++){for(var x=-8;x<=8;x++){final h=MeshCurveTube.regularSection(4).map((p)=>[p[0]*size+x*.2,p[1]*size+y*.2]).toList();try{if(s.sectionHierarchy){MeshCurveTube.sectionDepths([outer,...holes,h]);}else{MeshCurveTube.validateHoles(outer,[...holes,h],false,0);}}on FormatException{continue;}edit({'section_holes':[...holes,h]});setState((){holeIndex=holes.length;holePoint=0;});return;}}}setState(()=>editError='追加可能な穴の位置がありません');},icon:const Icon(Icons.add)),IconButton(tooltip:avsMessage822(context,'gui.3dd0ebc335de890e'),onPressed:s.sectionHoles==null?null:(){final h=List.of(s.sectionHoles!)..removeAt(holeIndex);edit({'section_holes':h.isEmpty?null:h});},icon:const Icon(Icons.delete_outline))]),
        if(s.sectionHierarchy)...[
          Wrap(spacing:4,children:[for(final target in [0,1,2,3])TextButton(onPressed:(s.sectionHoles?.length??0)>=3?null:(){final loops=s.sectionContours,beforeDepth=s.contourDepths;for(final size in [.2,.1,.05,.025]){for(var y=-9;y<=9;y++){for(var x=-9;x<=9;x++){final h=MeshCurveTube.regularSection(4).map((p)=>[p[0]*size+x*.2,p[1]*size+y*.2]).toList();try{final d=MeshCurveTube.sectionDepths([...loops,h]);if(d.last!=target||List.generate(loops.length,(i)=>i).any((i)=>d[i]!=beforeDepth[i]))continue;}on FormatException{continue;}edit({'section_holes':[...?s.sectionHoles,h]});setState((){holeIndex=loops.length-1;holePoint=0;});return;}}}setState(()=>editError='指定深度の輪郭を配置できません');},child:Text(['外周追加','穴追加','島追加','島の穴追加'][target]))]),
          Text(avsFormat822(context,'format.050822ad48477a70',{'v1': (s.contourDepths.first).toString(), 'v2': (s.contourDepths.first.isEven?avsMessage822(context,'gui.ecca702852052d07'):avsMessage822(context,'gui.9d493755cf783eef')).toString()})),
        ],
        if(s.sectionHoles!=null)...[
          SizedBox(height:160,width:160,child:CustomPaint(painter:_CurveSectionPainter(s.section??MeshCurveTube.regularSection(s.sides),-1,Theme.of(context).colorScheme,holes:s.sectionHoles,holeIndex:holeIndex,holePoint:holePoint))),
          Wrap(spacing:4,children:[for(var i=0;i<s.sectionHoles!.length;i++)ChoiceChip(label:Text(s.sectionHierarchy?avsFormat822(context,'format.1092b32054f1cd74',{'v1': (i+2).toString(), 'v2': (s.contourDepths[i+1]).toString(), 'v3': (s.contourDepths[i+1].isEven?avsMessage822(context,'gui.ecca702852052d07'):avsMessage822(context,'gui.9d493755cf783eef')).toString()}):avsFormat822(context,'format.009b47c71456fc26',{'v1': (i+1).toString()})),selected:holeIndex==i,onSelected:(_)=>setState((){holeIndex=i;holePoint=0;}))]),
          slider('内周点数',s.sectionHoles![holeIndex].length.toDouble(),3,24,(v){final h=List.of(s.sectionHoles!),q=h[holeIndex],cx=q.fold<double>(0,(n,p)=>n+p[0])/q.length,cy=q.fold<double>(0,(n,p)=>n+p[1])/q.length,r=q.map((p)=>math.sqrt(math.pow(p[0]-cx,2)+math.pow(p[1]-cy,2))).reduce((a,b)=>math.min(a,b).toDouble());h[holeIndex]=MeshCurveTube.regularSection(v.round()).map((p)=>[cx+p[0]*r,cy+p[1]*r]).toList();edit({'section_holes':h});},divisions:21),
          Wrap(spacing:4,children:[for(var i=0;i<s.sectionHoles![holeIndex].length;i++)ChoiceChip(label:Text('${i+1}'),selected:holePoint==i,onSelected:(_)=>setState(()=>holePoint=i))]),
          for(var a=0;a<2;a++)slider('内周 ${'XY'[a]}',s.sectionHoles![holeIndex][holePoint][a],-2,2,(v){final h=s.sectionHoles!.map((q)=>q.map((p)=>List<double>.of(p)).toList()).toList();h[holeIndex][holePoint][a]=v;edit({'section_holes':h});}),
          Text(s.sectionHierarchy?avsMessage822(context,'gui.85357ae90fb327e2'):avsMessage822(context,'gui.29d098c9c72f34f1')),
        ],
      ],
      slider('半径',s.radius,.01,.5,(v)=>edit({'radius':v})),if(!s.closed)slider('テーパー',s.taper,.1,2,(v)=>edit({'taper':v})),slider('断面比',s.aspect,.25,2,(v)=>edit({'aspect':v})),
      OutlinedButton.icon(onPressed:()=>captureProfile(true),icon:const Icon(Icons.file_download_outlined),label: Text(avsMessage822(context,'gui.8e135776388a8681'))),
      SwitchListTile(title: Text(avsMessage822(context,'gui.f9648f297d714b6d')),value:s.taperProfile!=null,onChanged:(v)=>edit({'taper_profile':v?[[0,1],[.25,1],[.5,1],[.75,1],[1,1]]:null})),
      if(s.taperProfile!=null)...[
        SizedBox(height:100,width:260,child:CustomPaint(painter:_CurveTaperPainter(s.taperProfile!,taperPoint,Theme.of(context).colorScheme))),
        slider('倍率点数',s.taperProfile!.length.toDouble(),2,16,(v)=>edit({'taper_profile':List.generate(v.round(),(i)=>[i/(v.round()-1),MeshCurveTube.taperAt(s.taperProfile,i/(v.round()-1))])}),divisions:14),
        Wrap(spacing:4,children:[for(var i=0;i<s.taperProfile!.length;i++)ChoiceChip(label:Text('${i+1}'),selected:taperPoint==i,onSelected:(_)=>setState(()=>taperPoint=i))]),
        if(taperPoint>0&&taperPoint<s.taperProfile!.length-1&&s.taperProfile![taperPoint+1][0]-s.taperProfile![taperPoint-1][0]>2.000001e-6)slider('弧長位置',s.taperProfile![taperPoint][0],s.taperProfile![taperPoint-1][0]+.000001,s.taperProfile![taperPoint+1][0]-.000001,(v){final p=s.taperProfile!.map((x)=>List<double>.of(x)).toList();p[taperPoint][0]=v;edit({'taper_profile':p});}),
        slider('倍率',s.taperProfile![taperPoint][1],.1,2,(v){final p=s.taperProfile!.map((x)=>List<double>.of(x)).toList();p[taperPoint][1]=v;if(s.closed&&(taperPoint==0||taperPoint==p.length-1)){p.first[1]=v;p.last[1]=v;}edit({'taper_profile':p});}),
      ],
      DropdownButton<int>(isExpanded:true,value:s.material,items:[for(var i=0;i<=widget.source.slots.length;i++)DropdownMenuItem(value:i,child:Text(avsFormat822(context,'format.ba42cb3a4a952021',{'v1': (i).toString()})))],onChanged:(v){if(v!=null)edit({'material':v});}),
      if(!s.closed&&!s.sectionOpen)SwitchListTile(title: Text(avsMessage822(context,'gui.73450e412ad8fe60')),value:s.caps,onChanged:(v)=>edit({'caps':v})),
      if(widget.source.curveRecipe==null)SwitchListTile(title: Text(avsMessage822(context,'gui.cf59d0a2a3243b3f')),value:append,onChanged:(v)=>setState(()=>append=v)),
      if(preview!=null)Text(avsFormat822(context,'format.52915e9172332d19',{'v1': (preview.vertices.length).toString(), 'v2': (preview.faces.length).toString()})),Text(append?avsMessage822(context,'gui.850f1ae639f6c6d6'):avsMessage822(context,'gui.347caf5a74cc99e1'))
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:preview==null?null:()=>Navigator.pop(context,preview),child:Text(append?avsMessage822(context,'gui.ffc3261d47274504'):avsMessage822(context,'gui.b0bba8c5cf9fd1fa')))]);
  }
}

/// Local section preview uses the same coordinates as the sweep (Y up).
class _CurveSectionPainter extends CustomPainter {
  _CurveSectionPainter(this.points,this.selected,this.colors,{this.open=false,this.holeScale=0,this.holes,this.holeIndex=-1,this.holePoint=-1});final bool open;final double holeScale;final List<List<List<double>>>? holes;final int holeIndex,holePoint;
  final List<List<double>> points;final int selected;final ColorScheme colors;
  @override void paint(Canvas canvas,Size size){
    final center=Offset(size.width/2,size.height/2),scale=math.min(size.width,size.height)/4.4;
    Offset at(List<double> p)=>center+Offset(p[0]*scale,-p[1]*scale);
    final axis=Paint()..color=colors.outlineVariant..strokeWidth=1;
    canvas.drawLine(Offset(0,center.dy),Offset(size.width,center.dy),axis);canvas.drawLine(Offset(center.dx,0),Offset(center.dx,size.height),axis);
    final path=Path()..moveTo(at(points.first).dx,at(points.first).dy);for(final p in points.skip(1)){final q=at(p);path.lineTo(q.dx,q.dy);}if(!open)path.close();
    if(holeScale>0){path.fillType=PathFillType.evenOdd;final first=at(points.first.map((x)=>x*holeScale).toList());path.moveTo(first.dx,first.dy);for(final p in points.skip(1)){final q=at(p.map((x)=>x*holeScale).toList());path.lineTo(q.dx,q.dy);}path.close();}
    if(holes!=null){path.fillType=PathFillType.evenOdd;for(final h in holes!){final a=at(h.first);path.moveTo(a.dx,a.dy);for(final p in h.skip(1)){final q=at(p);path.lineTo(q.dx,q.dy);}path.close();}}
    if(!open)canvas.drawPath(path,Paint()..color=colors.primaryContainer);canvas.drawPath(path,Paint()..color=colors.primary..style=PaintingStyle.stroke..strokeWidth=1.5);
    if(holes!=null){for(var l=0;l<holes!.length;l++){for(var i=0;i<holes![l].length;i++){canvas.drawCircle(at(holes![l][i]),l==holeIndex&&i==holePoint?5:3,Paint()..color=l==holeIndex?colors.primary:colors.onSurfaceVariant);}}}
    for(var i=0;i<points.length;i++){canvas.drawCircle(at(points[i]),i==selected?5:3,Paint()..color=i==selected?colors.primary:colors.onSurfaceVariant);}
  }
  @override bool shouldRepaint(covariant _CurveSectionPainter old)=>old.points!=points||old.selected!=selected||old.colors!=colors||old.open!=open||old.holeScale!=holeScale||old.holes!=holes||old.holeIndex!=holeIndex||old.holePoint!=holePoint;
}

class _CurveTaperPainter extends CustomPainter {
  _CurveTaperPainter(this.points,this.selected,this.colors);final List<List<double>> points;final int selected;final ColorScheme colors;
  @override void paint(Canvas canvas,Size size){Offset at(List<double> p)=>Offset(6+p[0]*(size.width-12),size.height-6-p[1]/2*(size.height-12));final a=at(points.first),path=Path()..moveTo(a.dx,a.dy);for(final p in points.skip(1)){final q=at(p);path.lineTo(q.dx,q.dy);}canvas.drawLine(at([0,1]),at([1,1]),Paint()..color=colors.outlineVariant);canvas.drawPath(path,Paint()..color=colors.primary..style=PaintingStyle.stroke..strokeWidth=1.5);for(var i=0;i<points.length;i++){canvas.drawCircle(at(points[i]),i==selected?5:3,Paint()..color=i==selected?colors.primary:colors.onSurfaceVariant);}}
  @override bool shouldRepaint(covariant _CurveTaperPainter old)=>old.points!=points||old.selected!=selected||old.colors!=colors;
}

List<String> _curveControlLabelsL10n(BuildContext context)=>[avsText822(context,'始点','Start'),avsText822(context,'始点ハンドル','Start Handle'),avsText822(context,'終点ハンドル','End Handle'),avsText822(context,'終点','End')];
