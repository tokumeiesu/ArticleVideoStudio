import 'dart:typed_data';
import 'dart:math' as math;
import 'dart:ui' show Offset;
import 'puppet_path614.dart';
import 'puppet_skin628.dart';
import 'puppet_mesh_wire656.dart';

/// A draw's own indexed geometry in posed local coordinates. The GPU applies
/// the two affine rows; local mesh deformation has already been evaluated.
class PuppetAffineGeometry659 {
  final List<List<double>> vertices;
  final List<int> indices;
  final List<double> rows;
  final List<double>? grid661,lattice662,lattice663,large695,weldTerms733;
  final PuppetSkinGpuPacket737? skin737;
  final bool _frozen710;
  PuppetAffineGeometry659(this.vertices,this.indices,this.rows,{this.grid661,this.lattice662,this.lattice663,this.large695,this.weldTerms733,this.skin737}):_frozen710=false;
  PuppetAffineGeometry659._frozen(this.vertices,this.indices,this.rows,{this.grid661,this.lattice662,this.lattice663,this.large695,this.weldTerms733,this.skin737}):_frozen710=true;
  /// Only deeply immutable copies are eligible for identity-based packet reuse.
  factory PuppetAffineGeometry659.frozen710(PuppetAffineGeometry659 g){
    List<double>? freeze(List<double>? v)=>v==null?null:List<double>.unmodifiable(v);
    return PuppetAffineGeometry659._frozen(List<List<double>>.unmodifiable(g.vertices.map((v)=>List<double>.unmodifiable(v))),List<int>.unmodifiable(g.indices),List<double>.unmodifiable(g.rows),grid661:freeze(g.grid661),lattice662:freeze(g.lattice662),lattice663:freeze(g.lattice663),large695:freeze(g.large695),weldTerms733:freeze(g.weldTerms733),skin737:g.skin737);
  }
  static PuppetAffineGeometry659? build(List<double> xy,List<double> uv,List<int> indices,List<double> matrix,double cx,double cy,double scale,double opacity,{bool solid=false}){
    if(xy.length%2!=0||(!solid&&uv.length!=xy.length)||indices.length%3!=0||matrix.length!=6||indices.any((i)=>i<0||i>=xy.length~/2))return null;
    final sx=scale/384,sy=-scale/216;
    final ox=indices.isEmpty?0.0:xy[2*indices.first],oy=indices.isEmpty?0.0:xy[2*indices.first+1];
    final rows=[matrix[0]*sx,matrix[2]*sx,(matrix[0]*ox+matrix[2]*oy+matrix[4]-cx)*sx,matrix[1]*sy,matrix[3]*sy,(matrix[1]*ox+matrix[3]*oy+matrix[5]-cy)*sy];
    if(rows.any((v)=>!v.isFinite||v.abs()>1e8))return null;
    final map=<int,int>{},v=<List<double>>[],idx=<int>[];
    var maxX=0.0,maxY=0.0;
    for(final i in indices){idx.add(map.putIfAbsent(i,(){final x=xy[2*i]-ox,y=xy[2*i+1]-oy;maxX=math.max(maxX,x.abs());maxY=math.max(maxY,y.abs());v.add([x,y,solid?0.0:uv[2*i].clamp(0,1).toDouble(),solid?0.0:uv[2*i+1].clamp(0,1).toDouble(),opacity.clamp(0,1).toDouble()]);return v.length-1;}));}
    // Reject cancellation-prone geometry, allowing the old CPU-projected
    // path to handle it. Conservative float32 error bound in clip space.
    final bound=math.max(rows[0].abs()*maxX+rows[1].abs()*maxY+rows[2].abs(),rows[3].abs()*maxX+rows[4].abs()*maxY+rows[5].abs());
    if(!bound.isFinite||bound>16||v.any((a)=>a.any((x)=>!x.isFinite)||a[0].abs()>1e8||a[1].abs()>1e8))return null;
    return PuppetAffineGeometry659(v,idx,rows);
  }
  /// Path rigid transport is represented using the existing PMD4 affine
  /// rows. Verify the final clip coordinates against the retained CPU pose.
  static PuppetAffineGeometry659? pathAffineChecked666(List<double> xy,List<double> finalXY,List<double> uv,List<int> indices,List<double> world,List<double> posedMatrix,double cx,double cy,double scale,double opacity,{bool solid=false}){
    if(xy.length!=finalXY.length||posedMatrix.length!=6||indices.isEmpty)return null;
    final geo=build(xy,uv,indices,world,cx,cy,scale,opacity,solid:solid);if(geo==null)return null;
    final r=Float32List.fromList(geo.rows),scratch=Float32List(2),seen=<int>{};var j=0;
    for(final i in indices){if(!seen.add(i))continue;final v=geo.vertices[j++];scratch[0]=v[0];scratch[1]=v[1];
      final x=scratch[0],y=scratch[1],a=finalXY[2*i],b=finalXY[2*i+1],m=posedMatrix;
      final expected=[(m[0]*a+m[2]*b+m[4]-cx)*scale/384,-(m[1]*a+m[3]*b+m[5]-cy)*scale/216];
      for(var k=0;k<2;k++){final q=k*3,value=r[q]*x+r[q+1]*y+r[q+2];if(!value.isFinite||!expected[k].isFinite||(value-expected[k]).abs()>5e-6)return null;}
    }
    return geo;
  }
  /// PMD8 mode 4: (t, signed along, encoded normal) in the existing
  /// dynamic stream, normalized controls in the wide uniform. The original
  /// alpha is a draw constant, not the encoded normal. Compare every vertex
  /// with the canonical CPU pose before admitting the GPU candidate.
  static PuppetAffineGeometry659? pathCurveChecked668(PuppetCurveTransport668 data,List<double> finalXY,List<double> uv,List<int> indices,List<double> posedMatrix,double cx,double cy,double scale,double opacity,{bool solid=false,PuppetSkinGpuPacket737? skin737}){
    if(skin737!=null&&(!skin737.pathControls||skin737.points.length!=data.points.length*4||data.pair724!=null||data.fused723!=null||data.parent688!=null))return null;
    if(data.pair724!=null){
      final triple=pathTriple726(data,finalXY,uv,indices,posedMatrix,cx,cy,scale,opacity,solid:solid);
      if(triple!=null)return triple;
      final pair=pathPair724(data,finalXY,uv,indices,posedMatrix,cx,cy,scale,opacity,solid:solid);
      if(pair!=null)return pair;
    }
    final alternative723=data.fused723;
    if(alternative723!=null){
      final fused=pathCurveChecked668(alternative723,finalXY,uv,indices,posedMatrix,cx,cy,scale,opacity,solid:solid);
      if(fused!=null)return fused;
    }
    if(indices.isEmpty||finalXY.length!=data.frames.length*2||posedMatrix.length!=6||(!solid&&uv.length!=finalXY.length)||indices.length%3!=0||indices.any((i)=>i<0||i>=data.frames.length))return null;
    final origin=data.points.first;var norm=0.0;
    for(final p in data.points){norm=math.max(norm,math.max((p.dx-origin.dx).abs(),(p.dy-origin.dy).abs()));}
    for(final (_,a,b) in data.frames){norm=math.max(norm,math.max(a.abs(),b.abs()));}
    if(!norm.isFinite||norm<1e-4)return null;
    final g=data.matrix,m=posedMatrix,sx=scale/384,sy=-scale/216;
    final rows=Float32List.fromList([g[0]*norm*sx,g[2]*norm*sx,(g[0]*origin.dx+g[2]*origin.dy+g[4]-cx)*sx,g[1]*norm*sy,g[3]*norm*sy,(g[1]*origin.dx+g[3]*origin.dy+g[5]-cy)*sy]);
    if(rows.any((v)=>!v.isFinite)||[0,3].any((i)=>rows[i].abs()+rows[i+1].abs()+rows[i+2].abs()>4))return null;
    final block=Float32List(144);for(var i=0;i<data.points.length;i++){block[2*i]=(data.points[i].dx-origin.dx)/norm;block[2*i+1]=(data.points[i].dy-origin.dy)/norm;}
    final e=PuppetPathEvaluator667([for(var i=0;i<data.points.length;i++)Offset(block[2*i],block[2*i+1])],spline:data.spline);
    final original=PuppetPathEvaluator667(data.points,spline:data.spline);
    final meta=List<double>.filled(16,0);meta[3]=skin737==null?4.0:15.0;meta[8]=data.points.length.toDouble();meta[9]=data.spline?1.0:0.0;meta[10]=skin737==null?opacity.clamp(0,1).toDouble():4.0;meta[11]=skin737==null?0.0:opacity.clamp(0,1).toDouble();
    final map=<int,int>{},vertices=<List<double>>[],idx=<int>[];
    for(final i in indices){final old=map[i];if(old!=null){idx.add(old);continue;}
      final (t,a,b)=data.frames[i];final f=Float32List.fromList([t,a/norm,(b/norm+1)*.5]);
      if(f.any((v)=>!v.isFinite)||f[0]<0||f[0]>1||f[1].abs()>1||f[2]<0||f[2]>1)return null;
      // Avoid unstable tangent normalization and the original fallback threshold.
      if(original.derivative668(t).distanceSquared<=1e-8)return null;
      final d=e.derivative668(f[0]);if(d.distance<.05)return null;
      final v=d/d.distance,q=e.position(f[0])+v*f[1]+Offset(-v.dy,v.dx)*(2*f[2]-1);
      final expected=[(m[0]*finalXY[2*i]+m[2]*finalXY[2*i+1]+m[4]-cx)*sx,(m[1]*finalXY[2*i]+m[3]*finalXY[2*i+1]+m[5]-cy)*sy];
      for(var k=0;k<2;k++){final j=k*3,value=rows[j]*q.dx+rows[j+1]*q.dy+rows[j+2];if(!value.isFinite||!expected[k].isFinite||(value-expected[k]).abs()>5e-6)return null;}
      map[i]=vertices.length;idx.add(vertices.length);vertices.add([f[0],f[1],solid?0.0:uv[2*i].clamp(0,1).toDouble(),solid?0.0:uv[2*i+1].clamp(0,1).toDouble(),f[2]]);
    }
    PuppetSkinGpuPacket737? pathSkin;
    if(skin737!=null){final c=skin737.rigToTarget;final normalized=<double>[c[0]/norm,c[1]/norm,c[2]/norm,c[3]/norm];if(normalized.any((v)=>!v.isFinite||v.abs()>1e6))return null;pathSkin=skin737.withClipFromRig(normalized);}
    final leaf=PuppetAffineGeometry659(vertices,idx,rows,grid661:meta,lattice663:block,skin737:pathSkin);
    final parent=data.parent688;
    if(parent==null)return leaf;
    return nestedPath688(leaf,data,parent,origin,norm,finalXY,indices,posedMatrix,cx,cy,scale)??leaf;
  }
  /// Partition triangle order, never a triangle. Each packet's compact IDs
  /// are independent; a source vertex may occur in several consecutive draws.
  static List<List<int>>? splitTriangles727(List<int> indices,int limit,int maxDraws){
    if(indices.isEmpty||indices.length%3!=0||limit<3||maxDraws<1||indices.any((i)=>i<0))return null;
    final result=<List<int>>[],seen=<int>{};var batch=<int>[];
    for(var i=0;i<indices.length;i+=3){
      final triangle=indices.sublist(i,i+3),added=triangle.toSet().difference(seen).length;
      if(seen.length+added>limit){
        result.add(batch);if(result.length>=maxDraws)return null;
        batch=<int>[];seen.clear();
      }
      batch.addAll(triangle);seen.addAll(triangle);
    }
    result.add(batch);return result;
  }
  static List<double>? _pathNorms727(List<PuppetCurveTransport668> stages,List<List<(double,Offset,Offset)>> rest,Set<int> unique){
    final norms=<double>[];
    for(var j=0;j<stages.length;j++){
      final stage=stages[j];if(stage.points.length<2||stage.points.length>8)return null;
      final o=stage.points.first;var norm=0.0;
      double extent(Offset p)=>math.max(p.dx.abs(),p.dy.abs());
      for(final p in stage.points){norm=math.max(norm,extent(p-o));}
      for(final i in unique){
        if(i<0||i>=stage.frames.length||(j>0&&i>=rest[j-1].length))return null;
        final (_,a,b)=stage.frames[i];norm=math.max(norm,math.max(a.abs(),b.abs()));
        if(j>0)norm=math.max(norm,extent(rest[j-1][i].$2-o));
      }
      if(!norm.isFinite||norm<1e-4)return null;norms.add(norm);
    }
    return norms;
  }
  /// Callers may split Normal unmasked bodies or ordered mask coverage sources.
  /// A masked body or special blend still requires grouped compositing.
  /// The entire Part shares normalization to keep duplicated boundary vertex
  /// float32 inputs and clip rows identical, even across different packets.
  /// Admission is atomic: no partially admitted Part is returned.
  static List<PuppetAffineGeometry659>? pathBatches727(PuppetCurveTransport668 data,List<double> finalXY,List<double> uv,List<int> indices,List<double> m,double cx,double cy,double scale,double opacity,{required int maxDraws,bool solid=false}){
    final candidate=data.pair724!=null?data:data.fused723;
    final pair=candidate?.pair724;
    if(candidate==null||pair==null||maxDraws<2||indices.length>300000)return null;
    final unique=indices.toSet();
    if(unique.length>2000||unique.any((i)=>i<0||i>=candidate.frames.length))return null;
    for(final triple in [true,false]){
      final prefix=pair.prefix726,middle=pair.middleRest726;
      if(triple&&(prefix==null||middle==null||pair.middleInput726==null))continue;
      final limit=triple?76:153;
      if(unique.length<=limit)continue; // retain the ordinary single-draw path
      final groups=splitTriangles727(indices,limit,maxDraws);if(groups==null)continue;
      final stages=triple?[prefix!,pair.first,candidate]:[pair.first,candidate];
      final rest=triple?[middle!,pair.rest]:[pair.rest];
      final norms=_pathNorms727(stages,rest,unique);if(norms==null)continue;
      final result=<PuppetAffineGeometry659>[];
      for(final group in groups){
        final g=triple?pathTriple726(candidate,finalXY,uv,group,m,cx,cy,scale,opacity,solid:solid,sharedNorms727:norms):pathPair724(candidate,finalXY,uv,group,m,cx,cy,scale,opacity,solid:solid,sharedNorms727:norms);
        if(g==null)break;
        result.add(g);
      }
      if(result.length==groups.length)return result;
    }
    return null;
  }
  /// PMDD mode 11: two successive leaf filters, not nested cage transport.
  /// First t/along/normal occupy the vertex stream; the second authored
  /// t/anchor/tangent is indexed by the compact vertex ID in the large block.
  /// Both curve evaluations and the intermediate coordinate map run on GPU.
  static PuppetAffineGeometry659? pathPair724(PuppetCurveTransport668 data,List<double> finalXY,List<double> uv,List<int> indices,List<double> m,double cx,double cy,double scale,double opacity,{bool solid=false,List<double>? sharedNorms727}){
    final pair=data.pair724!;final first=pair.first;
    if(first.points.length<2||first.points.length>8||data.points.length<2||data.points.length>8||first.matrix.length!=6||data.matrix.length!=6||(pair.input725!=null&&pair.input725!.length!=6))return null;
    if(indices.isEmpty||indices.length%3!=0||indices.toSet().length>153||data.frames.length*2!=finalXY.length||first.frames.length!=data.frames.length||pair.rest.length!=data.frames.length||m.length!=6||(!solid&&uv.length!=finalXY.length)||indices.any((i)=>i<0||i>=data.frames.length))return null;
    final o1=first.points.first,o2=data.points.first;
    double extent(Offset p)=>math.max(p.dx.abs(),p.dy.abs());
    final norms=sharedNorms727??_pathNorms727([first,data],[pair.rest],indices.toSet());
    if(norms==null||norms.length!=2||norms.any((n)=>!n.isFinite||n<1e-4))return null;
    final n1=norms[0],n2=norms[1];
    final a=first.matrix,b=pair.input725??data.matrix,outMatrix=data.matrix,det=b[0]*b[3]-b[1]*b[2];
    if(!det.isFinite||det.abs()<1e-12)return null;
    Offset map(Offset p){final x=a[0]*p.dx+a[2]*p.dy+a[4]-b[4],y=a[1]*p.dx+a[3]*p.dy+a[5]-b[5];return (Offset((b[3]*x-b[2]*y)/det,(-b[1]*x+b[0]*y)/det)-o2)/n2;}
    final o=map(o1),x=map(o1+Offset(n1,0))-o,y=map(o1+Offset(0,n1))-o;
    final wide=Float32List(144),large=Float32List(640),extra725=Float32List(40);
    for(var i=0;i<first.points.length;i++){final p=(first.points[i]-o1)/n1;wide[2*i]=p.dx;wide[2*i+1]=p.dy;}
    for(var i=0;i<data.points.length;i++){final p=(data.points[i]-o2)/n2;large[2*i]=p.dx;large[2*i+1]=p.dy;}
    large.setRange(16,24,[x.dx,y.dx,o.dx,0.0,x.dy,y.dy,o.dy,0.0]);
    final sx=scale/384,sy=-scale/216;
    final rows=Float32List.fromList([outMatrix[0]*n2*sx,outMatrix[2]*n2*sx,(outMatrix[0]*o2.dx+outMatrix[2]*o2.dy+outMatrix[4]-cx)*sx,outMatrix[1]*n2*sy,outMatrix[3]*n2*sy,(outMatrix[1]*o2.dx+outMatrix[3]*o2.dy+outMatrix[5]-cy)*sy]);
    if(rows.any((v)=>!v.isFinite)||[0,3].any((i)=>rows[i].abs()+rows[i+1].abs()+rows[i+2].abs()>4)||wide.any((v)=>!v.isFinite||v.abs()>1)||large.any((v)=>!v.isFinite||v.abs()>4))return null;
    final e1=PuppetPathEvaluator667([for(var i=0;i<first.points.length;i++)Offset(wide[2*i],wide[2*i+1])],spline:first.spline),e2=PuppetPathEvaluator667([for(var i=0;i<data.points.length;i++)Offset(large[2*i],large[2*i+1])],spline:data.spline);
    final original1=PuppetPathEvaluator667(first.points,spline:first.spline),original2=PuppetPathEvaluator667(data.points,spline:data.spline);
    final vertices=<List<double>>[],idx=<int>[],ids=<int,int>{};
    for(final i in indices){
      final old=ids[i];if(old!=null){idx.add(old);continue;}
      final (t,h,k)=first.frames[i];final (s,r,u)=pair.rest[i];
      final f=Float32List.fromList([t,h/n1,(k/n1+1)*.5]);
      final id=vertices.length,anchor=(r-o2)/n2;
      final j=id<120?24+id*5:id<145?16+(id-120)*5:(id-145)*5;
      final plane=id<120?large:id<145?wide:extra725;
      plane.setRange(j,j+5,[s,anchor.dx,anchor.dy,u.dx,u.dy]);
      if(f.any((v)=>!v.isFinite)||f[0]<0||f[0]>1||f[1].abs()>1||f[2]<0||f[2]>1||plane.sublist(j,j+5).any((v)=>!v.isFinite||v.abs()>1)||plane[j]<0||(plane[j+3]*plane[j+3]+plane[j+4]*plane[j+4]-1).abs()>0.00001||original1.derivative668(t).distanceSquared<=1e-8||original2.derivative668(s).distanceSquared<=1e-8)return null;
      final d1=e1.derivative668(f[0]),d2=e2.derivative668(plane[j]);if(d1.distance<.05||d2.distance<.05)return null;
      final v1=d1/d1.distance,v2=d2/d2.distance,q=e1.position(f[0])+v1*f[1]+Offset(-v1.dy,v1.dx)*(2*f[2]-1);
      final p=Offset(large[16]*q.dx+large[17]*q.dy+large[18],large[20]*q.dx+large[21]*q.dy+large[22])-Offset(plane[j+1],plane[j+2]);
      final h2=p.dx*plane[j+3]+p.dy*plane[j+4],k2=-p.dx*plane[j+4]+p.dy*plane[j+3];
      final z=e2.position(plane[j])+v2*h2+Offset(-v2.dy,v2.dx)*k2;
      final expected=[(m[0]*finalXY[2*i]+m[2]*finalXY[2*i+1]+m[4]-cx)*sx,(m[1]*finalXY[2*i]+m[3]*finalXY[2*i+1]+m[5]-cy)*sy];
      // Reject cancellation-prone intermediate coordinates as well as clip error.
      if(extent(p)>2||extent(z)>2)return null;
      for(var k=0;k<2;k++){final h=k*3,v=rows[h]*z.dx+rows[h+1]*z.dy+rows[h+2];if(!v.isFinite||!expected[k].isFinite||(v-expected[k]).abs()>5e-6)return null;}
      ids[i]=vertices.length;idx.add(vertices.length);vertices.add([f[0],f[1],solid?0.0:uv[2*i].clamp(0,1).toDouble(),solid?0.0:uv[2*i+1].clamp(0,1).toDouble(),f[2]]);
    }
    final meta=List<double>.filled(16,0);meta[3]=11;meta[8]=first.points.length.toDouble();meta[9]=first.spline?1.0:0.0;meta[10]=opacity.clamp(0,1).toDouble();meta[11]=data.points.length.toDouble();meta[12]=data.spline?1.0:0.0;meta[13]=vertices.length>120?1.0:0.0;
    return PuppetAffineGeometry659(vertices,idx,rows,grid661:meta,lattice662:vertices.length>120?extra725:null,lattice663:wide,large695:large);
  }
  /// PMDD mode 12: three independent nonlinear filters, 76 compact vertices.
  /// The 3 control polygons and two maps occupy wide words 0..63. Ten
  /// correspondence words per vertex span large, wide tail, then small.
  static PuppetAffineGeometry659? pathTriple726(PuppetCurveTransport668 data,List<double> finalXY,List<double> uv,List<int> indices,List<double> m,double cx,double cy,double scale,double opacity,{bool solid=false,List<double>? sharedNorms727}){
    final pair=data.pair724,prefix=pair?.prefix726,rest2=pair?.middleRest726,input2=pair?.middleInput726;
    if(pair==null||prefix==null||rest2==null||input2==null)return null;
    final stages=[prefix,pair.first,data],rest=[rest2,pair.rest],inputs=[input2,pair.input725??data.matrix];
    final unique=indices.toSet(),n=data.frames.length;
    if(indices.isEmpty||indices.length%3!=0||unique.length>76||unique.any((i)=>i<0||i>=n)||finalXY.length!=n*2||(!solid&&uv.length!=finalXY.length)||m.length!=6||rest.any((r)=>r.length!=n)||inputs.any((r)=>r.length!=6)||stages.any((s)=>s.points.length<2||s.points.length>8||s.matrix.length!=6||s.frames.length!=n))return null;
    double extent(Offset p)=>math.max(p.dx.abs(),p.dy.abs());
    final origins=stages.map((s)=>s.points.first).toList();
    final norms=sharedNorms727??_pathNorms727(stages,rest,unique);
    if(norms==null||norms.length!=3||norms.any((n)=>!n.isFinite||n<1e-4))return null;
    final w=Float32List(144),l=Float32List(40),large=Float32List(640);
    for(var j=0;j<3;j++){for(var k=0;k<stages[j].points.length;k++){final p=(stages[j].points[k]-origins[j])/norms[j];w[j*16+k*2]=p.dx;w[j*16+k*2+1]=p.dy;}}
    for(var j=0;j<2;j++){
      final a=stages[j].matrix,b=inputs[j],det=b[0]*b[3]-b[1]*b[2];if(!det.isFinite||det.abs()<1e-12)return null;
      Offset map(Offset p){final x=a[0]*p.dx+a[2]*p.dy+a[4]-b[4],y=a[1]*p.dx+a[3]*p.dy+a[5]-b[5];return (Offset((b[3]*x-b[2]*y)/det,(-b[1]*x+b[0]*y)/det)-origins[j+1])/norms[j+1];}
      final o=map(origins[j]),x=map(origins[j]+Offset(norms[j],0))-o,y=map(origins[j]+Offset(0,norms[j]))-o;
      w.setRange(48+8*j,56+8*j,[x.dx,y.dx,o.dx,0.0,x.dy,y.dy,o.dy,0.0]);
    }
    if(w.any((v)=>!v.isFinite||v.abs()>4))return null;
    final out=data.matrix,o=origins[2],norm=norms[2],sx=scale/384,sy=-scale/216;
    final rows=Float32List.fromList([out[0]*norm*sx,out[2]*norm*sx,(out[0]*o.dx+out[2]*o.dy+out[4]-cx)*sx,out[1]*norm*sy,out[3]*norm*sy,(out[1]*o.dx+out[3]*o.dy+out[5]-cy)*sy]);
    if(rows.any((v)=>!v.isFinite)||[0,3].any((j)=>rows[j].abs()+rows[j+1].abs()+rows[j+2].abs()>4))return null;
    final ev=[for(var j=0;j<3;j++)PuppetPathEvaluator667([for(var k=0;k<stages[j].points.length;k++)Offset(w[j*16+k*2],w[j*16+k*2+1])],spline:stages[j].spline)];
    final orig=[for(final stage in stages)PuppetPathEvaluator667(stage.points,spline:stage.spline)];
    Offset? transport(int j,double t,double a,double b){final d=ev[j].derivative668(t);if(d.distance<.05)return null;final u=d/d.distance;return ev[j].position(t)+u*a+Offset(-u.dy,u.dx)*b;}
    final vertices=<List<double>>[],idx=<int>[],ids=<int,int>{};
    for(final i in indices){final old=ids[i];if(old!=null){idx.add(old);continue;}
      final (t,a,b)=prefix.frames[i];final f=Float32List.fromList([t,a/norms[0],(b/norms[0]+1)*.5]);
      if(f.any((v)=>!v.isFinite)||f[0]<0||f[0]>1||f[1].abs()>1||f[2]<0||f[2]>1||orig[0].derivative668(t).distanceSquared<=1e-8)return null;
      var q=transport(0,f[0],f[1],2*f[2]-1);if(q==null)return null;
      final id=vertices.length,plane=id<64?large:id<72?w:l,at=id<64?id*10:id<72?64+(id-64)*10:(id-72)*10;
      for(var j=0;j<2;j++){
        final (s,r,u)=rest[j][i];final anchor=(r-origins[j+1])/norms[j+1],k=at+j*5,h=48+j*8;
        plane.setRange(k,k+5,[s,anchor.dx,anchor.dy,u.dx,u.dy]);
        if(plane.sublist(k,k+5).any((v)=>!v.isFinite||v.abs()>1)||plane[k]<0||(plane[k+3]*plane[k+3]+plane[k+4]*plane[k+4]-1).abs()>1e-5||orig[j+1].derivative668(s).distanceSquared<=1e-8)return null;
        final current=q;if(current==null)return null;
        final p=Offset(w[h]*current.dx+w[h+1]*current.dy+w[h+2],w[h+4]*current.dx+w[h+5]*current.dy+w[h+6])-Offset(plane[k+1],plane[k+2]);
        if(extent(p)>2)return null;
        q=transport(j+1,plane[k],p.dx*plane[k+3]+p.dy*plane[k+4],-p.dx*plane[k+4]+p.dy*plane[k+3]);if(q==null||extent(q)>2)return null;
      }
      final expected=[(m[0]*finalXY[2*i]+m[2]*finalXY[2*i+1]+m[4]-cx)*sx,(m[1]*finalXY[2*i]+m[3]*finalXY[2*i+1]+m[5]-cy)*sy];
      final last=q;if(last==null)return null;
      for(var j=0;j<2;j++){final h=j*3,v=rows[h]*last.dx+rows[h+1]*last.dy+rows[h+2];if(!v.isFinite||!expected[j].isFinite||(v-expected[j]).abs()>5e-6)return null;}
      ids[i]=id;idx.add(id);vertices.add([f[0],f[1],solid?0.0:uv[2*i].clamp(0,1).toDouble(),solid?0.0:uv[2*i+1].clamp(0,1).toDouble(),f[2]]);
    }
    final meta=List<double>.filled(16,0);meta[3]=12;meta[10]=opacity.clamp(0,1).toDouble();for(var j=0;j<3;j++){final k=j==0?8:j==1?11:13;meta[k]=stages[j].points.length.toDouble();meta[k+1]=stages[j].spline?1.0:0.0;}
    return PuppetAffineGeometry659(vertices,idx,rows,grid661:meta,lattice662:l,lattice663:w,large695:large);
  }
  static PuppetAffineGeometry659? nestedPath688(PuppetAffineGeometry659 leaf,PuppetCurveTransport668 child,PuppetCurveTransport668 parent,Offset origin,double norm,List<double> finalXY,List<int> indices,List<double> m,double cx,double cy,double scale){
    if(parent.frames.length!=child.points.length)return null;
    final po=parent.points.first;var pn=0.0;
    for(final q in parent.points){pn=math.max(pn,math.max((q.dx-po.dx).abs(),(q.dy-po.dy).abs()));}
    for(final (_,a,b) in parent.frames){pn=math.max(pn,math.max(a.abs(),b.abs()));}
    if(!pn.isFinite||pn<1e-4)return null;
    final g=parent.matrix,c=child.matrix,det=c[0]*c[3]-c[1]*c[2];
    if(!det.isFinite||det.abs()<1e-12)return null;
    Offset map(Offset q){final x=g[0]*q.dx+g[2]*q.dy+g[4]-c[4],y=g[1]*q.dx+g[3]*q.dy+g[5]-c[5];return (Offset((c[3]*x-c[2]*y)/det,(-c[1]*x+c[0]*y)/det)-origin)/norm;}
    final o=map(po),a=map(po+Offset(pn,0))-o,b=map(po+Offset(0,pn))-o;
    final block=Float32List(144);for(var i=0;i<parent.points.length;i++){block[i*2]=(parent.points[i].dx-po.dx)/pn;block[i*2+1]=(parent.points[i].dy-po.dy)/pn;}
    block.setRange(40,48,[a.dx,b.dx,o.dx,0.0,a.dy,b.dy,o.dy,0.0]);
    if(block.any((v)=>!v.isFinite||v.abs()>4))return null;
    final e=PuppetPathEvaluator667([for(var i=0;i<parent.points.length;i++)Offset(block[2*i],block[2*i+1])],spline:parent.spline);
    final original=PuppetPathEvaluator667(parent.points,spline:parent.spline),controls=<Offset>[];
    for(var i=0;i<parent.frames.length;i++){
      final (t,x,y)=parent.frames[i];final j=16+i*3;block[j]=t;block[j+1]=x/pn;block[j+2]=y/pn;
      if(block[j]<0||block[j]>1||block[j+1].abs()>1||block[j+2].abs()>1||original.derivative668(t).distanceSquared<=1e-8)return null;
      final d=e.derivative668(block[j]);if(d.distance<.05)return null;
      final u=d/d.distance,q=e.position(block[j])+u*block[j+1]+Offset(-u.dy,u.dx)*block[j+2];
      final p=Offset(block[40]*q.dx+block[41]*q.dy+block[42],block[44]*q.dx+block[45]*q.dy+block[46]);
      if(!p.dx.isFinite||!p.dy.isFinite||p.dx.abs()>1.001||p.dy.abs()>1.001||(p-(child.points[i]-origin)/norm).distance>1e-6)return null;
      controls.add(p);
    }
    final ce=PuppetPathEvaluator667(controls,spline:child.spline),seen=<int>{};var j=0;
    for(final i in indices){if(!seen.add(i))continue;final v=leaf.vertices[j++],d=ce.derivative668(v[0]);if(d.distance<.05)return null;final u=d/d.distance,q=ce.position(v[0])+u*v[1]+Offset(-u.dy,u.dx)*(2*v[4]-1);
      final expected=[(m[0]*finalXY[2*i]+m[2]*finalXY[2*i+1]+m[4]-cx)*scale/384,-(m[1]*finalXY[2*i]+m[3]*finalXY[2*i+1]+m[5]-cy)*scale/216];
      for(var k=0;k<2;k++){final h=k*3,z=leaf.rows[h]*q.dx+leaf.rows[h+1]*q.dy+leaf.rows[h+2];if(!z.isFinite||(z-expected[k]).abs()>5e-6)return null;}
    }
    final meta=List<double>.of(leaf.grid661!);meta[3]=7;meta[11]=parent.points.length.toDouble();meta[12]=parent.spline?1.0:0.0;
    final two=PuppetAffineGeometry659(leaf.vertices,leaf.indices,leaf.rows,grid661:meta,lattice663:block);
    final grand=parent.parent688;
    return grand==null?two:thirdPath722(two,child,parent,grand,po,pn,origin,norm,finalXY,indices,m,cx,cy,scale)??two;
  }
  /// Optional PMDB third-stage extension, using the reserved wide slots.
  /// Every intermediate control and final clip point must still agree with
  /// the canonical CPU pose. Failed admission keeps the verified two-stage draw.
  static PuppetAffineGeometry659? thirdPath722(PuppetAffineGeometry659 two,PuppetCurveTransport668 child,PuppetCurveTransport668 parent,PuppetCurveTransport668 grand,Offset po,double pn,Offset origin,double norm,List<double> finalXY,List<int> indices,List<double> m,double cx,double cy,double scale){
    if(grand.frames.length!=parent.points.length)return null;
    final go=grand.points.first;var gn=0.0;
    for(final q in grand.points){gn=math.max(gn,math.max((q.dx-go.dx).abs(),(q.dy-go.dy).abs()));}
    for(final (_,a,b) in grand.frames){gn=math.max(gn,math.max(a.abs(),b.abs()));}
    if(!gn.isFinite||gn<1e-4)return null;
    final g=grand.matrix,c=parent.matrix,det=c[0]*c[3]-c[1]*c[2];
    if(!det.isFinite||det.abs()<1e-12)return null;
    Offset map(Offset q){final x=g[0]*q.dx+g[2]*q.dy+g[4]-c[4],y=g[1]*q.dx+g[3]*q.dy+g[5]-c[5];return (Offset((c[3]*x-c[2]*y)/det,(-c[1]*x+c[0]*y)/det)-po)/pn;}
    final o=map(go),a=map(go+Offset(gn,0))-o,b=map(go+Offset(0,gn))-o;
    final block=Float32List.fromList(two.lattice663!);
    for(var i=0;i<grand.points.length;i++){block[48+2*i]=(grand.points[i].dx-go.dx)/gn;block[49+2*i]=(grand.points[i].dy-go.dy)/gn;}
    block.setRange(88,96,[a.dx,b.dx,o.dx,0.0,a.dy,b.dy,o.dy,0.0]);
    final original=PuppetPathEvaluator667(grand.points,spline:grand.spline);
    final ge=PuppetPathEvaluator667([for(var i=0;i<grand.points.length;i++)Offset(block[48+2*i],block[49+2*i])],spline:grand.spline);
    Offset? transport(PuppetPathEvaluator667 e,int j,int row){
      final t=block[j],x=block[j+1],y=block[j+2];
      if(t<0||t>1||x.abs()>1||y.abs()>1)return null;
      final d=e.derivative668(t);if(d.distance<.05)return null;
      final u=d/d.distance,q=e.position(t)+u*x+Offset(-u.dy,u.dx)*y;
      final p=Offset(block[row]*q.dx+block[row+1]*q.dy+block[row+2],block[row+4]*q.dx+block[row+5]*q.dy+block[row+6]);
      return p.dx.isFinite&&p.dy.isFinite&&p.dx.abs()<=1.001&&p.dy.abs()<=1.001?p:null;
    }
    final parents=<Offset>[];
    for(var i=0;i<grand.frames.length;i++){
      final (t,x,y)=grand.frames[i];final j=64+3*i;
      block[j]=t;block[j+1]=x/gn;block[j+2]=y/gn;
      if(original.derivative668(t).distanceSquared<=1e-8)return null;
      final p=transport(ge,j,88);if(p==null||(p-(parent.points[i]-po)/pn).distance>1e-6)return null;
      parents.add(p);
    }
    if(block.any((v)=>!v.isFinite||v.abs()>4))return null;
    final pe=PuppetPathEvaluator667(parents,spline:parent.spline),controls=<Offset>[];
    for(var i=0;i<child.points.length;i++){
      final p=transport(pe,16+3*i,40);if(p==null||(p-(child.points[i]-origin)/norm).distance>1e-6)return null;
      controls.add(p);
    }
    final ce=PuppetPathEvaluator667(controls,spline:child.spline),seen=<int>{};var j=0;
    for(final i in indices){if(!seen.add(i))continue;final v=two.vertices[j++],d=ce.derivative668(v[0]);if(d.distance<.05)return null;final u=d/d.distance,q=ce.position(v[0])+u*v[1]+Offset(-u.dy,u.dx)*(2*v[4]-1);
      final expected=[(m[0]*finalXY[2*i]+m[2]*finalXY[2*i+1]+m[4]-cx)*scale/384,-(m[1]*finalXY[2*i]+m[3]*finalXY[2*i+1]+m[5]-cy)*scale/216];
      for(var k=0;k<2;k++){final h=k*3,z=two.rows[h]*q.dx+two.rows[h+1]*q.dy+two.rows[h+2];if(!z.isFinite||!expected[k].isFinite||(z-expected[k]).abs()>5e-6)return null;}
    }
    final meta=List<double>.of(two.grid661!);meta[13]=grand.points.length.toDouble();meta[14]=grand.spline?1.0:0.0;
    return PuppetAffineGeometry659(two.vertices,two.indices,two.rows,grid661:meta,lattice663:block);
  }
  /// A single two-by-two cage. Source and sample coordinates must coincide.
  /// The CPU pose is retained for fallback and a conservative precision check.
  static PuppetAffineGeometry659? gridQuad661(List<double> xy,List<double> finalXY,List<double> uv,List<int> indices,List<double> matrix,List<double> gridMatrix,List<double> ax,List<double> ay,List<double> offsets,double cx,double cy,double scale,double opacity,{bool solid=false}){
    if(ax.length!=2||ay.length!=2||offsets.length!=8||gridMatrix.length!=6||matrix.length!=6||xy.length!=finalXY.length||indices.isEmpty)return null;
    final geo=build(xy,uv,indices,matrix,cx,cy,scale,opacity,solid:solid);if(geo==null)return null;
    final g=gridMatrix,m=matrix,dx=ax[1]-ax[0],dy=ay[1]-ay[0],det=g[0]*g[3]-g[1]*g[2];
    if(!det.isFinite||det.abs()<1e-12||dx<1e-4||dy<1e-4)return null;
    final ox=xy[2*indices.first],oy=xy[2*indices.first+1];
    final tx=m[0]*ox+m[2]*oy+m[4]-g[4],ty=m[1]*ox+m[3]*oy+m[5]-g[5];
    final a=[(g[3]*m[0]-g[2]*m[1])/det/dx,(g[3]*m[2]-g[2]*m[3])/det/dx,((g[3]*tx-g[2]*ty)/det-ax[0])/dx,1.0,
      (-g[1]*m[0]+g[0]*m[1])/det/dy,(-g[1]*m[2]+g[0]*m[3])/det/dy,((-g[1]*tx+g[0]*ty)/det-ay[0])/dy,0.0,
      for(var i=0;i<8;i+=2)...[(g[0]*offsets[i]+g[2]*offsets[i+1])*scale/384,-(g[1]*offsets[i]+g[3]*offsets[i+1])*scale/216]];
    if(a.any((x)=>!x.isFinite||x.abs()>1e8)||a.skip(8).any((x)=>x.abs()>4))return null;
    final f=Float32List.fromList(a),r=Float32List.fromList(geo.rows);var j=0;final seen=<int>{},scratch=Float32List(2);
    double snap(double v)=>v<=1e-4?0.0:v>=1-1e-4?1.0:v;
    for(final i in indices){if(!seen.add(i))continue;final v=geo.vertices[j++];scratch[0]=v[0];scratch[1]=v[1];final px=scratch[0],py=scratch[1];
      for(final k in [0,4]){final bound=f[k].abs()*px.abs()+f[k+1].abs()*py.abs()+f[k+2].abs();if(!bound.isFinite||bound>8)return null;final t=f[k]*px+f[k+1]*py+f[k+2];if((t-1e-4).abs()<4e-6||(t-(1-1e-4)).abs()<4e-6)return null;}
      final u=snap(f[0]*px+f[1]*py+f[2]),w=snap(f[4]*px+f[5]*py+f[6]);
      for(var k=0;k<2;k++){final q=k*3;final value=r[q]*px+r[q+1]*py+r[q+2]+f[8+k]*(1-u)*(1-w)+f[10+k]*u*(1-w)+f[12+k]*(1-u)*w+f[14+k]*u*w;
        final ex=k==0?(m[0]*finalXY[2*i]+m[2]*finalXY[2*i+1]+m[4]-cx)*scale/384:-(m[1]*finalXY[2*i]+m[3]*finalXY[2*i+1]+m[5]-cy)*scale/216;
        if(!value.isFinite||!ex.isFinite||(value-ex).abs()>1e-5)return null;}
    }
    return PuppetAffineGeometry659(geo.vertices,geo.indices,geo.rows,grid661:a);
  }
  /// Single direct 2..8 by 2..8 lattice, including nonuniform axes.
  /// PMD6 keeps the original compact layout; PMD7 adds a wide lattice block.
  static PuppetAffineGeometry659? gridLattice662(List<double> xy,List<double> finalXY,List<double> uv,List<int> indices,List<double> matrix,List<double> gridMatrix,List<double> ax,List<double> ay,List<double> offsets,double cx,double cy,double scale,double opacity,{bool solid=false,PuppetSkinGpuPacket737? skin737}){
    final nx=ax.length,ny=ay.length;
    final large=nx>8||ny>8,wide=nx>4||ny>4,slots=large?20:wide?8:4,offsetBase=slots*2;
    if(nx<2||ny<2||nx>17||ny>17||offsets.length!=nx*ny*2||gridMatrix.length!=6||matrix.length!=6||xy.length!=finalXY.length||indices.isEmpty)return null;
    if(skin737!=null&&(!skin737.valid||skin737.points.length!=nx*ny*4||skin737.clipFromRig!=null))return null;
    final geo=build(xy,uv,indices,matrix,cx,cy,scale,opacity,solid:solid);if(geo==null)return null;
    final g=gridMatrix,m=matrix,dx=ax.last-ax.first,dy=ay.last-ay.first,det=g[0]*g[3]-g[1]*g[2];
    if(!det.isFinite||det.abs()<1e-12||dx<1e-4||dy<1e-4)return null;
    final ox=xy[2*indices.first],oy=xy[2*indices.first+1];
    final tx=m[0]*ox+m[2]*oy+m[4]-g[4],ty=m[1]*ox+m[3]*oy+m[5]-g[5];
    final baseMode=large?9.0:wide?3.0:2.0;
    final a=[(g[3]*m[0]-g[2]*m[1])/det/dx,(g[3]*m[2]-g[2]*m[3])/det/dx,((g[3]*tx-g[2]*ty)/det-ax[0])/dx,skin737==null?baseMode:14.0,
      (-g[1]*m[0]+g[0]*m[1])/det/dy,(-g[1]*m[2]+g[0]*m[3])/det/dy,((-g[1]*tx+g[0]*ty)/det-ay[0])/dy,0.0,nx.toDouble(),ny.toDouble(),skin737==null?0.0:baseMode,0.0,0.0,0.0,0.0,0.0];
    final block=List<double>.filled(large?640:offsetBase+slots*slots*2,0);
    for(var i=0;i<nx;i++){block[i]=(ax[i]-ax.first)/dx;}
    for(var i=0;i<ny;i++){block[slots+i]=(ay[i]-ay.first)/dy;}
    if(skin737==null){for(var i=0;i<offsets.length;i+=2){block[offsetBase+i]=(g[0]*offsets[i]+g[2]*offsets[i+1])*scale/384;block[offsetBase+1+i]=-(g[1]*offsets[i]+g[3]*offsets[i+1])*scale/216;}}
    if(a.any((v)=>!v.isFinite||v.abs()>1e8)||block.any((v)=>!v.isFinite||v.abs()>4))return null;
    final f=Float32List.fromList(a),b=Float32List.fromList(block),r=Float32List.fromList(geo.rows);
    for(final (start,n) in [(0,nx),(slots,ny)]){for(var i=1;i<n;i++){if(b[start+i]-b[start+i-1]<(large ? .025 : .05))return null;}}
    // Reject ambiguous snap boundaries; exact cell boundaries agree on the
    // shared control point. Check projected result against the CPU pose.
    (int,double)? interval(int start,int n,double t){
      final clamped=t.clamp(0.0,1.0).toDouble();var i=0;
      while(i<n-2&&clamped>=b[start+i+1]){i++;}
      final v=(clamped-b[start+i])/(b[start+i+1]-b[start+i]);
      if((v-1e-4).abs()<3e-5||(v-.9999).abs()<3e-5)return null;
      return (i,v<=1e-4?0.0:v>=.9999?1.0:v);
    }
    var j=0;final seen=<int>{},scratch=Float32List(2),rounding=Float32List(1);
    double f32(double z){rounding[0]=z;return rounding[0];}
    double dot(List<double> row,int k,double x,double y)=>large?f32(f32(f32(row[k]*x)+f32(row[k+1]*y))+row[k+2]):row[k]*x+row[k+1]*y+row[k+2];
    double mix(double x,double y,double t)=>f32(f32(x*f32(1-t))+f32(y*t));
    for(final i in indices){if(!seen.add(i))continue;final v=geo.vertices[j++];scratch[0]=v[0];scratch[1]=v[1];final x=scratch[0],y=scratch[1];
      for(final k in [0,4]){final bound=f[k].abs()*x.abs()+f[k+1].abs()*y.abs()+f[k+2].abs();if(!bound.isFinite||bound>2)return null;}
      final u=interval(0,nx,dot(f,0,x,y)),w=interval(slots,ny,dot(f,4,x,y));if(u==null||w==null)return null;
      final (ix,s)=u;final (iy,t)=w;final base=offsetBase+2*(iy*nx+ix);
      for(var k=0;k<2;k++){final q=k*3;final value=large?f32(dot(r,q,x,y)+mix(mix(b[base+k],b[base+2+k],f32(s)),mix(b[base+2*nx+k],b[base+2*nx+2+k],f32(s)),f32(t))):r[q]*x+r[q+1]*y+r[q+2]+b[base+k]*(1-s)*(1-t)+b[base+2+k]*s*(1-t)+b[base+2*nx+k]*(1-s)*t+b[base+2*nx+2+k]*s*t;
        final ex=k==0?(m[0]*finalXY[2*i]+m[2]*finalXY[2*i+1]+m[4]-cx)*scale/384:-(m[1]*finalXY[2*i]+m[3]*finalXY[2*i+1]+m[5]-cy)*scale/216;
        if(!value.isFinite||!ex.isFinite||(value-ex).abs()>5e-6)return null;}
    }
    PuppetSkinGpuPacket737? clipSkin;
    if(skin737!=null){
      final c=skin737.rigToTarget,sx=scale/384,sy=-scale/216;
      final clip=<double>[sx*(g[0]*c[0]+g[2]*c[2]),sx*(g[0]*c[1]+g[2]*c[3]),sy*(g[1]*c[0]+g[3]*c[2]),sy*(g[1]*c[1]+g[3]*c[3])];
      if(clip.any((v)=>!v.isFinite||v.abs()>1e6))return null;
      clipSkin=skin737.withClipFromRig(clip);
    }
    return PuppetAffineGeometry659(geo.vertices,geo.indices,geo.rows,grid661:a,lattice662:wide?null:block,lattice663:wide&&!large?block:null,large695:large?block:null,skin737:clipSkin);
  }
}

/// Per-model bounded cache of encoded immutable geometry fragments. Headers,
/// texture tokens, masks, draw order and all frame-wide limits are rebuilt
/// and validated on every encode. No native lease or frame token is retained.
class PuppetAffinePacketMemo710 {
  PuppetAffinePacketMemo710({this.maxBytes=2*1024*1024,this.maxEntries=128});
  final int maxBytes,maxEntries;
  final _entries=Map<PuppetAffineGeometry659,_AffineFragment710>.identity();
  int retainedBytes=0,hits=0,misses=0,encodedBytesAvoided=0;
  int validationScans717=0,validationReuses717=0;
  int get entries=>_entries.length;
  void clear(){_entries.clear();retainedBytes=0;hits=0;misses=0;encodedBytesAvoided=0;validationScans717=0;validationReuses717=0;}
  _AffineFragment710? _get(PuppetAffineGeometry659 g){
    if(!g._frozen710)return null;
    final cached=_entries.remove(g);
    if(cached==null){misses++;return null;}
    _entries[g]=cached;hits++;encodedBytesAvoided+=cached.cost;return cached;
  }
  _AffineFragment710? _put(PuppetAffineGeometry659 g,Uint8List topology,Uint8List body){
    final ext=[g.grid661,g.lattice662,g.lattice663,g.large695];
    final cost=topology.length+body.length+ext.fold<int>(0,(n,v)=>n+(v?.length??0)*4);
    if(!g._frozen710||g.skin737!=null||maxEntries<=0||cost>maxBytes)return null;
    final fragment=_AffineFragment710(Uint8List.fromList(topology),Uint8List.fromList(body),[for(final v in ext) _AffineFragment710.encodeExtension(v)]);
    final old=_entries.remove(g);if(old!=null)retainedBytes-=old.cost;
    while(_entries.isNotEmpty&&(_entries.length>=maxEntries||retainedBytes+fragment.cost>maxBytes)){
      retainedBytes-=_entries.remove(_entries.keys.first)!.cost;
    }
    _entries[g]=fragment;retainedBytes+=fragment.cost;return fragment;
  }
}
class _AffineFragment710 {
  _AffineFragment710(this.topology,this.body,this.extensions711);
  final Uint8List topology,body;
  final List<Uint8List?> extensions711;
  int get cost=>topology.length+body.length+extensions711.fold<int>(0,(n,v)=>n+(v?.length??0));
  static Uint8List? encodeExtension(List<double>? values){
    if(values==null)return null;
    final b=ByteData(values.length*4);
    for(var i=0;i<values.length;i++){b.setFloat32(i*4,values[i],Endian.little);}
    return b.buffer.asUint8List();
  }
}

/// Direct PMB2 topology construction without expanded triangles or PMB2 split.
/// PMD4 holds 6 float32 affine coefficients per geometry, then local XY/alpha.
class PuppetAffinePacket659 {
  final Uint8List topology,body;
  final int width,height;final bool curve668,nested674,nested686,nestedPath688,weld694,hasSkin737;final Uint8List? grids661,lattices662,lattices663,large695,dynamicWeld733,skinBytes737;
  PuppetAffinePacket659(this.topology,this.body,this.width,this.height,{this.grids661,this.lattices662,this.lattices663,this.large695,this.dynamicWeld733,this.skinBytes737,this.hasSkin737=false,this.curve668=false,this.nested674=false,this.nested686=false,this.nestedPath688=false,this.weld694=false});
  static PuppetAffinePacket659? encode(int width,int height,List<Map<String,dynamic>> parts,{PuppetAffinePacketMemo710? memo710}){
    if(width<320||width>1920||height<180||height>1080||width*9!=height*16||parts.length>256)return null;
    var size=16,dynamicSize=0,total=0,maskCount=0;final grids=<List<double>?>[];var hasGrid=false,hasLattice=false,hasCurve=false,hasNested=false,hasThree=false,hasPath688=false,hasWeld694=false;final lattices=<List<double>?>[],wideLattices=<List<double>?>[];var hasWide=false,hasLarge=false;final largeBlocks=<List<double>?>[],dynamicWeldBlocks=<List<double>?>[],skinBlocks737=<PuppetSkinGpuPacket737?>[];var hasDynamicWeld=false,hasSkin737=false;
    // A fragment can only be admitted after this encoder has validated the
    // entire frame. Reuse that proof for the exact immutable object, or for
    // repeated frozen geometry in this call. Never cache a mutable object.
    final checked717=Set<PuppetAffineGeometry659>.identity();
    bool geometry(Object? value,bool empty){
      if(value is! PuppetAffineGeometry659)return false;
      final g=value,n=g.vertices.length,k=g.indices.length;
      // Context-dependent admission must run even on a cached empty mask.
      if((!empty&&k==0)||k%3!=0||n>k)return false;
      final a=g.grid661,l=g.lattice662,w=g.lattice663,large=g.large695,dynamicWeld=g.weldTerms733,skin=g.skin737;
      final reuse=g.weldTerms733==null&&g.skin737==null&&g._frozen710&&(checked717.contains(g)||(memo710?._entries.containsKey(g)??false));
      if(reuse){
        if(memo710!=null)memo710.validationReuses717++;
      }else{
        if(memo710!=null)memo710.validationScans717++;
        if(g.indices.any((i)=>i<0||i>=n)||g.rows.length!=6||g.rows.any((x)=>!x.isFinite||x.abs()>1e8))return false;
        if(g.vertices.any((a)=>a.length!=5||a.any((x)=>!x.isFinite)||a[0].abs()>1e8||a[1].abs()>1e8||a.skip(2).any((x)=>x<0||x>1)))return false;
        if(a!=null&&(a.length!=16||a.any((x)=>!x.isFinite||x.abs()>1e8)))return false;
        if(skin!=null&&(a==null||!(a[3]==14||a[3]==15)||skin.pathControls!=(a[3]==15)||!skin.valid||skin.clipFromRig==null||skin.clipFromRig!.length!=4))return false;
        if(skin==null&&a!=null&&(a[3]==14||a[3]==15))return false;
        final gridMode=a!=null&&(a[3]==14||a[3]==15)?a[10]:a?[3];
        if(l!=null&&(l.length!=40||l.any((x)=>!x.isFinite||x.abs()>4)||a==null||gridMode!=2&&a[3]!=12&&!(a[3]==11&&a[13]==1)))return false;
        if(l==null&&a!=null&&(gridMode==2||a[3]==12||a[3]==11&&a[13]==1))return false;
        if(w!=null&&(w.length!=144||w.any((x)=>!x.isFinite||x.abs()>4)||a==null||(gridMode!=3&&a[3]!=4&&a[3]!=5&&a[3]!=6&&a[3]!=7&&a[3]!=8&&a[3]!=11&&a[3]!=12&&a[3]!=15)))return false;
        if(w==null&&a!=null&&(gridMode==3||a[3]==4||a[3]==5||a[3]==6||a[3]==7||a[3]==8||a[3]==11||a[3]==12||a[3]==15))return false;
        final needsLarge=a!=null&&(gridMode==9||a[3]==9||a[3]==10||a[3]==11||a[3]==12);
        if((large!=null)!=needsLarge||large!=null&&(large.length!=640||large.any((x)=>!x.isFinite||x.abs()>4)))return false;
        final needsDynamicWeld=a!=null&&a[3]==13;
        if((dynamicWeld!=null)!=needsDynamicWeld||dynamicWeld!=null&&(dynamicWeld.isEmpty||dynamicWeld.length%4!=0||dynamicWeld.length>6000*4||dynamicWeld.any((x)=>!x.isFinite)))return false;
        if(dynamicWeld!=null){final count=dynamicWeld.length~/4,grid=a;if(grid==null||grid[0]!=count.toDouble()||grid[1]!=0||grid[2]!=0||grid[4]!=0||grid[5]!=0||grid[6]!=0||grid[7]!=0||grid.skip(8).any((x)=>x!=0)||g.rows.length!=6||g.rows[0]!=1||g.rows[1]!=0||g.rows[2]!=0||g.rows[3]!=0||g.rows[4]!=1||g.rows[5]!=0||g.vertices.length>6000)return false;var previous=-1.0;for(var i=0;i<dynamicWeld.length;i+=4){final weight=dynamicWeld[i+2],encoded=dynamicWeld[i+3],vertex=(encoded*8192).round();if(dynamicWeld[i].abs()>4||dynamicWeld[i+1].abs()>4||weight<0||weight>1||encoded<0||encoded>=1||(encoded*8192-vertex).abs()>1e-5||vertex>=g.vertices.length||encoded<previous)return false;previous=encoded;}}
        if(g._frozen710&&g.skin737==null)checked717.add(g);
      }
      // All per-occurrence plane flags, sizes, and limits are still counted.
      hasGrid=hasGrid||a!=null;grids.add(a);
      hasLattice=hasLattice||l!=null;lattices.add(l);
      hasCurve=hasCurve||(a!=null&&(a[3]==4||a[3]==15));hasNested=hasNested||(a!=null&&a[3]==5);hasThree=hasThree||(a!=null&&a[3]==6);hasPath688=hasPath688||(a!=null&&a[3]==7);hasWeld694=hasWeld694||(a!=null&&(a[3]==8||a[3]==13));hasWide=hasWide||w!=null;wideLattices.add(w);
      hasLarge=hasLarge||large!=null;largeBlocks.add(large);hasDynamicWeld=hasDynamicWeld||dynamicWeld!=null;dynamicWeldBlocks.add(dynamicWeld);hasSkin737=hasSkin737||skin!=null;skinBlocks737.add(skin);
      total+=k;size+=n*20+k*4;dynamicSize+=24+n*12;return total<=300000&&size<=8*1024*1024;
    }
    for(final p in parts){final t=p['texture'],b=p['blend'],m=p['masks'];if(t is! int||t<=0||b is! int||!PuppetMeshWire656.blendIds.contains(b)||m is! List<Map<String,dynamic>>||m.length>32)return null;size+=24;if(!geometry(p['geometry'],false))return null;
      for(final a in m){final t=a['texture'],mode=a['mode'],threshold=a['threshold'];if(++maskCount>256||(t!=null&&(t is! int||t<=0))||mode is! int||mode<0||mode>1||threshold is! double||!threshold.isFinite||threshold<0||threshold>1)return null;size+=28;if(!geometry(a['geometry'],true))return null;}}
    if(size>8*1024*1024)return null;
    final t=ByteData(size),d=ByteData(dynamicSize);var at=0,dy=0;
    void u32(int x){t.setUint32(at,x,Endian.little);at+=4;}
    void u64(int x){t.setUint64(at,x,Endian.little);at+=8;}
    final topologyBytes=t.buffer.asUint8List(),bodyBytes=d.buffer.asUint8List();
    // All planes are draw-major (Part followed by masks), including zero
    // slots for ordinary geometry. Allocate only planes selected by the ABI.
    if(hasDynamicWeld||hasSkin737){hasGrid=true;hasLattice=true;hasWide=true;hasLarge=true;}
    final extra=hasGrid?Uint8List(grids.length*64):null;
    final lattice=(hasLattice||hasWide||hasLarge)?Uint8List(lattices.length*160):null;
    final wide=(hasWide||hasLarge)?Uint8List(wideLattices.length*576):null;
    final large=hasLarge?Uint8List(largeBlocks.length*2560):null;
    final planes=[extra,lattice,wide,large];
    final planeViews=[for(final p in planes) p==null?null:ByteData.sublistView(p)];
    const strides=[64,160,576,2560];
    var slot=0;
    void emitExtensions711(PuppetAffineGeometry659 g,_AffineFragment710? cached){
      final values=[g.grid661,g.lattice662,g.lattice663,g.large695];
      for(var j=0;j<planes.length;j++){
        final out=planes[j],v=values[j];
        if(out==null||v==null)continue; // zero-filled absent slot
        final offset=slot*strides[j],bytes=cached?.extensions711[j];
        if(bytes!=null){out.setRange(offset,offset+bytes.length,bytes);}
        else{final view=planeViews[j]!;for(var i=0;i<v.length;i++){view.setFloat32(offset+i*4,v[i],Endian.little);}}
      }
      slot++;
    }
    void geom(PuppetAffineGeometry659 g){
      final cached=memo710?._get(g);
      if(cached!=null){
        topologyBytes.setRange(at,at+cached.topology.length,cached.topology);at+=cached.topology.length;
        bodyBytes.setRange(dy,dy+cached.body.length,cached.body);dy+=cached.body.length;
        emitExtensions711(g,cached);return;
      }
      final start=at,begin=dy;
      for(final x in g.rows){d.setFloat32(dy,x,Endian.little);dy+=4;}
      for(final a in g.vertices){t.setFloat32(at+8,a[2],Endian.little);t.setFloat32(at+12,a[3],Endian.little);at+=20;
        d.setFloat32(dy,a[0],Endian.little);d.setFloat32(dy+4,a[1],Endian.little);d.setFloat32(dy+8,a[4],Endian.little);dy+=12;
      }
      for(final i in g.indices){u32(i);}
      final fragment=memo710!=null&&g._frozen710&&g.weldTerms733==null&&g.skin737==null?memo710._put(g,Uint8List.sublistView(topologyBytes,start,at),Uint8List.sublistView(bodyBytes,begin,dy)):null;
      emitExtensions711(g,fragment);
    }
    u32(0x32424d50);u32(320);u32(180);u32(parts.length);
    for(final p in parts){final g=p['geometry'] as PuppetAffineGeometry659,m=p['masks'] as List<Map<String,dynamic>>;u64(p['texture'] as int);u32(g.vertices.length);u32(g.indices.length);u32(m.length);u32(p['blend'] as int);geom(g);
      for(final a in m){final g=a['geometry'] as PuppetAffineGeometry659;u64((a['texture'] as int?)??0);u32(a['mode'] as int);u32(g.vertices.length);u32(g.indices.length);t.setFloat64(at,a['threshold'] as double,Endian.little);at+=8;geom(g);}}
    assert(at==size&&dy==dynamicSize&&slot==grids.length);
    Uint8List? dynamicWeldBytes;
    if(hasDynamicWeld||hasSkin737){
      final bytes=BytesBuilder(copy:false);var dynamicBytes=0;
      for(final terms in dynamicWeldBlocks){
        final count=terms?.length??0;
        if(count%4!=0||count~/4>6000)return null;
        dynamicBytes+=4+count*4;if(dynamicBytes>8*1024*1024)return null;
        final header=ByteData(4)..setUint32(0,count~/4,Endian.little);bytes.add(header.buffer.asUint8List());
        if(terms!=null){final packed=ByteData(terms.length*4);for(var i=0;i<terms.length;i++)packed.setFloat32(i*4,terms[i],Endian.little);bytes.add(packed.buffer.asUint8List());}
      }
      dynamicWeldBytes=bytes.takeBytes();
    }
    Uint8List? skinBytes;
    if(hasSkin737){
      final bytes=BytesBuilder(copy:false);var totalSkinBytes=0;
      for(final skin in skinBlocks737){
        final header=ByteData(32);
        if(skin==null){bytes.add(header.buffer.asUint8List());totalSkinBytes+=32;continue;}
        if(!skin.valid||skin.clipFromRig==null||skin.clipFromRig!.length!=4)return null;
        final points=skin.points.length~/4,sources=skin.sources.length~/20;
        header.setUint32(0,points,Endian.little);header.setUint32(4,sources,Endian.little);header.setUint32(8,skin.influences,Endian.little);header.setUint32(12,skin.linear?1:0,Endian.little);
        for(var i=0;i<4;i++)header.setFloat32(16+i*4,skin.clipFromRig![i],Endian.little);
        bytes.add(header.buffer.asUint8List());
        final payload=ByteData((skin.points.length+skin.sources.length)*4);var at=0;
        for(final v in [...skin.points,...skin.sources]){payload.setFloat32(at,v,Endian.little);at+=4;}
        bytes.add(payload.buffer.asUint8List());totalSkinBytes+=32+payload.lengthInBytes;
        if(totalSkinBytes>8*1024*1024)return null;
      }
      skinBytes=bytes.takeBytes();
    }
    return PuppetAffinePacket659(topologyBytes,bodyBytes,width,height,grids661:extra,lattices662:lattice,lattices663:wide,large695:large,dynamicWeld733:dynamicWeldBytes,skinBytes737:skinBytes,hasSkin737:hasSkin737,curve668:hasCurve,nested674:hasNested,nested686:hasThree,nestedPath688:hasPath688,weld694:hasWeld694);
  }
  int get packetLength711=>20+body.length+(grids661?.length??0)+(lattices662?.length??0)+(lattices663?.length??0)+(large695?.length??0)+(dynamicWeld733?.length??0)+(skinBytes737?.length??0);
  /// Write directly to a synchronous native-call buffer, or to a Dart array.
  /// The destination is fully initialized; no ownership of it is retained.
  void writePacket711(Uint8List bytes,int token){
    if(bytes.length!=packetLength711)throw ArgumentError('PMD packet length');
    final d=ByteData.sublistView(bytes);
    d.setUint32(0,hasSkin737?0x46444d50:dynamicWeld733!=null?0x45444d50:large695!=null?0x44444d50:weld694?0x43444d50:nestedPath688?0x42444d50:nested686?0x41444d50:nested674?0x39444d50:curve668?0x38444d50:lattices663!=null?0x37444d50:lattices662!=null?0x36444d50:grids661==null?0x34444d50:0x35444d50,Endian.little);
    d.setUint64(4,token,Endian.little);d.setUint32(12,width,Endian.little);d.setUint32(16,height,Endian.little);
    var at=20;
    for(final part in [body,grids661,lattices662,lattices663,large695,dynamicWeld733,skinBytes737]){
      if(part==null)continue;
      bytes.setRange(at,at+part.length,part);at+=part.length;
    }
    assert(at==bytes.length);
  }
  Uint8List packet(int token){final bytes=Uint8List(packetLength711);writePacket711(bytes,token);return bytes;}
}
