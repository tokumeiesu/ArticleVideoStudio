import 'puppet_welding673.dart';
import 'dart:math' as math;
import 'dart:typed_data';
import 'puppet_document.dart';
import 'core.dart';

/// Static sampling plan: exact source coordinates, axes and posed matrices.
/// Stores only cell indices and fractions; deformation values remain live.
class _GridSamplePlan660 {
  _GridSamplePlan660(List<double> x,List<double> y,List<double> points,List<double> g,List<double> m)
    :x=Float64List.fromList(x),y=Float64List.fromList(y),points=Float64List.fromList(points),g=Float64List.fromList(g),m=Float64List.fromList(m),cells=Int32List(points.length~/2),fractions=Float64List(points.length);
  final Float64List x,y,points,g,m,fractions;
  final Int32List cells;
  static bool same(List<double> a,List<double> b){if(a.length!=b.length)return false;for(var i=0;i<a.length;i++){if(a[i]!=b[i])return false;}return true;}
  bool matches(List<double> ax,List<double> ay,List<double> xy,List<double> gm,List<double> cm)=>same(x,ax)&&same(y,ay)&&same(g,gm)&&same(m,cm)&&same(points,xy);
}

/// INP1 GridDeformer axes and row-major (y * columns + x) offsets, based
/// on nicxlive core/nodes/grid_deformer.cpp. No serialized preview mutations.
class PuppetGridDeformer612 {
  PuppetGridDeformer612(this.x,this.y);
  final List<double> x,y;
  int get coordinateCount=>x.length*y.length*2;
  // Bounded process-local cache, no model/file references. Exact content
  // comparison also invalidates plans after mesh, lattice or transform edits.
  static const _maxPlans660=16,_maxPoints660=120000;
  static final _plans660=<_GridSamplePlan660>[];
  static int _points660=0;
  static int cacheHits660=0,cacheMisses660=0;
  static int get cachedPoints660=>_points660;
  static void clearCache660(){_plans660.clear();_points660=0;cacheHits660=0;cacheMisses660=0;}
  _GridSamplePlan660? _plan660(List<double> xy,List<double> g,List<double> m,double det){
    final count=xy.length~/2;
    if(count>_maxPoints660||count==0)return null;
    for(var i=_plans660.length-1;i>=0;i--){final p=_plans660[i];if(p.matches(x,y,xy,g,m)){_plans660.removeAt(i);_plans660.add(p);cacheHits660++;return p;}}
    cacheMisses660++;
    final p=_GridSamplePlan660(x,y,xy,g,m);
    for(var i=0;i<xy.length;i+=2){final (gx,gy)=_point660(g,m,det,xy[i],xy[i+1]);final (cell,u,v)=_cell660(gx,gy);p.cells[i~/2]=cell;p.fractions[i]=u;p.fractions[i+1]=v;}
    while(_plans660.isNotEmpty&&(_plans660.length>=_maxPlans660||_points660+count>_maxPoints660)){_points660-=_plans660.removeAt(0).cells.length;}
    _plans660.add(p);_points660+=count;return p;
  }
  static double _det660(List<double> m){final d=m[0]*m[3]-m[1]*m[2];if(!d.isFinite||d.abs()<1e-12)throw const FormatException('Grid逆変換不可');return d;}
  static (double,double) _point660(List<double> g,List<double> m,double d,double a,double b){
    final wx=m[0]*a+m[2]*b+m[4]-g[4],wy=m[1]*a+m[3]*b+m[5]-g[5];
    return ((g[3]*wx-g[2]*wy)/d,(-g[1]*wx+g[0]*wy)/d);
  }
  (int,double,double) _cell660(double px,double py){
    if(!px.isFinite||!py.isFinite)throw const FormatException('Grid変形サイズ不正');
    final (ix,u)=interval(x,px);final (iy,v)=interval(y,py);return ((iy*x.length+ix)*2,u,v);
  }
  (double,double) _blend660(List<double> offsets,int a,double u,double v){
    final b=a+2,c=a+x.length*2,d=c+2;
    double blend(int k)=>offsets[a+k]*(1-u)*(1-v)+offsets[b+k]*u*(1-v)+offsets[c+k]*(1-u)*v+offsets[d+k]*u*v;
    return (blend(0),blend(1));
  }
  static PuppetGridDeformer612 read(PuppetPart node){
    if(node.raw['type']!='GridDeformer')throw const FormatException('GridDeformerではありません');
    List<double> axis(String name){final raw=node.raw[name];if(raw is! List||raw.length<2||raw.length>128||raw.any((v)=>v is! num||!v.isFinite||v.abs()>1e9))throw const FormatException('Grid軸未対応');final a=raw.cast<num>().map((v)=>v.toDouble()).toList();for(var i=1;i<a.length;i++){if(a[i]-a[i-1]<1e-4)throw const FormatException('Grid軸順序不正');}return a;}
    if(node.raw['dynamic']!=null&&node.raw['dynamic'] is! bool)throw const FormatException('Grid dynamic不正');
    final f=node.raw['formation'];if(f!=null&&f!=0&&f!='Bilinear')throw const FormatException('Grid形成方式未対応');
    final grid=PuppetGridDeformer612(axis('grid_axis_x'),axis('grid_axis_y'));
    final depths=node.raw['depths'];if(depths!=null&&(depths is! List||depths.length!=grid.coordinateCount~/2||depths.any((v)=>v is! num||!v.isFinite||v.abs()>1e9)))throw const FormatException('Grid depths不正');
    return grid;
  }
  static bool directScope617(PuppetDocument doc,int index){
    try{doc=PuppetWelding673.scopeDocument(doc);}catch(_){return false;}
    final grid=doc.parts[index];
    bool safe(PuppetPart p)=>p.raw['lockToRoot']!=true&&!p.raw.keys.any((k)=>(k.toLowerCase().contains('depth')&&!(k=='depths'&&p.raw['type']=='GridDeformer'))||k.toLowerCase().contains('weld'));
    if(grid.raw['type']!='GridDeformer'||!safe(grid)||grid.raw['translateChildren']==false)return false;
    var parent=grid.parent;while(parent!=null){final a=doc.parts[parent];if(a.raw['type']!='Node'||!safe(a))return false;parent=a.parent;}
    final children=doc.parts.where((p)=>p.parent==index).toList();
    return children.isNotEmpty&&children.every((p)=>p.raw['type']=='Part'&&p.mesh!=null&&safe(p)&&!doc.parts.any((n)=>n.parent==p.index));
  }
  /// A Grid chain stops propagation at the next Grid (nicxlive
  /// GridDeformer::mustPropagate=false). Only direct Grid/Part children.
  static int root631(PuppetDocument doc,int index){
    var i=index;while(doc.parts[i].parent!=null&&doc.parts[doc.parts[i].parent!].raw['type']=='GridDeformer'){i=doc.parts[i].parent!;}return i;
  }
  static bool nestedScope631(PuppetDocument doc,int index){
    try{
      doc=PuppetWelding673.scopeDocument(doc);
      if(index<0||index>=doc.parts.length||doc.parts[index].raw['type']!='GridDeformer')return false;
      bool safe(PuppetPart p)=>p.raw['lockToRoot']!=true&&p.raw['pinToMesh']!=true&&p.raw['autoResizedMesh']!=true&&!p.raw.keys.any((k)=>k.toLowerCase().contains('weld')||(k.toLowerCase().contains('depth')&&!(k=='depths'&&p.raw['type']=='GridDeformer')));
      final root=root631(doc,index);var parent=doc.parts[root].parent;
      while(parent!=null){final p=doc.parts[parent];if(p.raw['type']!='Node'||!safe(p))return false;parent=p.parent;}
      final children=<int,List<PuppetPart>>{};for(final p in doc.parts){if(p.parent!=null)children.putIfAbsent(p.parent!,()=>[]).add(p);}
      var budget=0,grids=0;
      bool visit(PuppetPart p,int depth){
        if(!safe(p)||depth>8)return false;
        final kids=children[p.index]??const <PuppetPart>[];
        if(p.raw['type']=='Part'){budget+=p.vertices.length;return p.mesh!=null&&kids.isEmpty&&budget<=1000000;}
        if(p.raw['type']!='GridDeformer'||(p.raw['dynamic']!=null&&p.raw['dynamic'] is! bool)||p.raw['translateChildren']==false||p.mesh!=null||kids.isEmpty)return false;
        final spec=read(p);budget+=spec.coordinateCount;grids++;
        return budget<=1000000&&grids<=64&&kids.every((c)=>visit(c,depth+1));
      }
      return visit(doc.parts[root],1)&&grids>1;
    }catch(_){return false;}
  }
  static bool editableScope631(PuppetDocument doc,int index)=>directScope617(doc,index)||nestedScope631(doc,index);
  /// Direct drag of a child cage is nonlinear under a Dynamic parent. Keep
  /// authored numeric editing available rather than pretending delta=screen delta.
  static bool canDragNested632(PuppetDocument doc,int index){
    final parent=doc.parts[index].parent;
    if(parent==null)return true;
    final p=doc.parts[parent];
    return !(p.raw['type']=='GridDeformer'&&p.raw['dynamic']==true);
  }
  List<double> get restPoints631=>[for(final yy in y)for(final xx in x)...[xx,yy]];
  /// Same world/local vector conversion for a child cage and a child mesh.
  List<double> warp631(PuppetPart grid,PuppetPart child,List<double> sampleXY,List<double> current,List<double> offsets){
    if(sampleXY.length!=current.length||current.length.isOdd||offsets.length!=coordinateCount||offsets.any((v)=>!v.isFinite||v.abs()>1e9))throw const FormatException('Grid変形サイズ不正');
    final out=List<double>.of(current),m=child.matrix,g=grid.matrix;
    if(out.isEmpty)return out;
    // Preserve original floating-point operation order and edge snapping.
    // Dynamic samples depend on the posed vertices, so never reuse a plan.
    final gd=_det660(g),md=_det660(m);
    final plan=grid.raw['dynamic']==true?null:_plan660(sampleXY,g,m,gd);
    for(var i=0;i<out.length;i+=2){
      int cell;double u,v;
      if(plan!=null){cell=plan.cells[i~/2];u=plan.fractions[i];v=plan.fractions[i+1];}
      else{final (gx,gy)=_point660(g,m,gd,sampleXY[i],sampleXY[i+1]);(cell,u,v)=_cell660(gx,gy);}
      final (dx,dy)=_blend660(offsets,cell,u,v);
      final wx=g[0]*dx+g[2]*dy,wy=g[1]*dx+g[3]*dy;
      final lx=(m[3]*wx-m[2]*wy)/md,ly=(-m[1]*wx+m[0]*wy)/md;
      out[i]+=lx;out[i+1]+=ly;
      if(!out[i].isFinite||!out[i+1].isFinite||math.max(out[i].abs(),out[i+1].abs())>1e9)throw const FormatException('Grid変形範囲不正');
    }
    return out;
  }
  /// Returns transient leaf vertices and composed cage offsets. No mutations
  /// to authored lattice axes or parameter data, and no partial tree result.
  static (Map<int,List<double>>,Map<int,List<double>>) nestedPose631(PuppetDocument base,PuppetDocument posed,int root,Map<int,List<double>> offsets){
    if(root631(posed,root)!=root||!nestedScope631(posed,root))throw const FormatException('多重Grid未対応');
    final leaves=<int,List<double>>{},cages=<int,List<double>>{},children=<int,List<PuppetPart>>{};
    for(final p in posed.parts){if(p.parent!=null)children.putIfAbsent(p.parent!,()=>[]).add(p);}
    void visit(PuppetPart grid,List<double>? inherited){
      final spec=read(grid),rest=spec.restPoints631,own=offsets[grid.index]??List<double>.filled(rest.length,0);
      if(own.length!=rest.length||own.any((v)=>!v.isFinite||v.abs()>1e9))throw const FormatException('Grid変形サイズ不正');
      final combined=List<double>.generate(rest.length,(i)=>own[i]+(inherited?[i]??0.0));
      if(combined.any((v)=>!v.isFinite||v.abs()>1e9))throw const FormatException('Grid変形範囲不正');
      cages[grid.index]=combined;
      for(final c in children[grid.index]??const <PuppetPart>[]){
        if(c.raw['type']=='GridDeformer'){
          final cp=read(c).restPoints631,delta=offsets[c.index]??List<double>.filled(cp.length,0.0);
          if(delta.length!=cp.length||delta.any((v)=>!v.isFinite||v.abs()>1e9))throw const FormatException('Grid子変形サイズ不正');
          // Dynamic uses the child's own deformation before the parent filter.
          // Static samples authored points. Both add the parent's offset once.
          final sampleXY=grid.raw['dynamic']==true?List<double>.generate(cp.length,(i)=>cp[i]+delta[i]):cp;
          final warped=spec.warp631(grid,c,sampleXY,cp,combined);
          visit(c,List<double>.generate(cp.length,(i)=>warped[i]-cp[i]));
        }else{
          final sampleXY=grid.raw['dynamic']==true?c.vertices:base.parts[c.index].vertices;
          leaves[c.index]=spec.warp631(grid,c,sampleXY,c.vertices,combined);
        }
      }
    }
    visit(posed.parts[root],null);return (leaves,cages);
  }
  /// Insert a zero-offset static outer cage around an existing top-level
  /// Grid. The inner cage, all child nodes, UUIDs and bindings stay intact.
  static bool canWrapOuter631(PuppetDocument doc,int index){
    try{
      if(index<=0||index>=doc.parts.length||doc.extensions.isNotEmpty)return false;
      final p=doc.parts[index];if(p.raw['type']!='GridDeformer'||p.parent==null||root631(doc,index)!=index||!editableScope631(doc,index))return false;
      if(doc.parts[p.parent!].raw['type']!='Node'||p.raw['translateChildren']==false||p.raw['pinToMesh']==true||p.raw['autoResizedMesh']==true)return false;
      final ids=doc.parts.map((n)=>n.raw['uuid']).toList();if(ids.any((v)=>v is! int)||ids.toSet().length!=ids.length)return false;
      if(['automation','animations'].any((k)=>doc.root[k]!=null&&(doc.root[k] is! List||(doc.root[k] as List).isNotEmpty)))return false;
      for(final param in doc.parameters){final bs=param['bindings'];if(bs!=null&&(bs is! List||bs.any((b)=>b is! Map||!ids.contains(b['node']))))return false;}
      // Validate the prospective Grid tree after insertion as well.
      return true;
    }catch(_){return false;}
  }
  static PuppetDocument wrapOuter631(PuppetDocument doc,int index,int divisions){
    if(!canWrapOuter631(doc,index)||divisions<1||divisions>16)throw const FormatException('対応Gridの外側追加のみ対応');
    final child=doc.parts[index],parent=doc.parts[child.parent!],spec=read(child),m=child.matrix,xy=spec.restPoints631,xs=<double>[],ys=<double>[];
    for(var i=0;i<xy.length;i+=2){final a=xy[i],b=xy[i+1];final (x,y)=inverse(parent.matrix,m[0]*a+m[2]*b+m[4],m[1]*a+m[3]*b+m[5]);xs.add(x);ys.add(y);}
    List<double> axis(List<double> v){final lo=v.reduce(math.min),hi=v.reduce(math.max);if(hi-lo<divisions*1e-4)throw const FormatException('Grid範囲が小さすぎます');return List.generate(divisions+1,(i)=>lo+(hi-lo)*i/divisions);}
    final ax=axis(xs),ay=axis(ys),used=<dynamic>{};
    void scan(dynamic raw){if(raw is Map){if(raw.containsKey('uuid'))used.add(raw['uuid']);if(raw.containsKey('groupUUID'))used.add(raw['groupUUID']);for(final v in raw.values){scan(v);}}else if(raw is List){for(final v in raw){scan(v);}}}
    scan(doc.root);var uuid=1;while(used.contains(uuid)){uuid++;}
    final next=doc.editRoot((r){var i=0;void walk(Json node){if(i++==parent.index){final children=node['children'] as List;final j=children.indexWhere((c)=>c is Map&&c['uuid']==child.raw['uuid']);if(j<0)throw const FormatException('Grid親子関係不正');children[j]={'uuid':uuid,'name':'Outer GridDeformer','type':'GridDeformer','enabled':true,'zsort':0.0,'transform':{'trans':[0.0,0.0,0.0],'rot':[0.0,0.0,0.0],'scale':[1.0,1.0]},'lockToRoot':false,'grid_axis_x':ax,'grid_axis_y':ay,'formation':0,'dynamic':false,'children':[children[j]]};return;}for(final c in node['children'] as List? ?? []){walk(c as Json);}}walk(r['nodes'] as Json);});
    if(!nestedScope631(next,index))throw const FormatException('多重Gridの構造・容量が未対応です');return next;
  }
  static (int,double) interval(List<double> a,double p){final clamped=p.clamp(a.first,a.last).toDouble();var lo=0,hi=a.length-1;while(hi-lo>1){final m=(hi+lo)~/2;if(clamped<a[m]){hi=m;}else{lo=m;}}var t=(clamped-a[lo])/(a[hi]-a[lo]);if(t<=1e-4)t=0;else if(t>=1-1e-4)t=1;return (lo,t);}
  (double,double) sample(List<double> offsets,double px,double py){if(offsets.length!=coordinateCount||!px.isFinite||!py.isFinite)throw const FormatException('Grid変形サイズ不正');final (ix,u)=interval(x,px);final (iy,v)=interval(y,py);final a=(iy*x.length+ix)*2,b=a+2,c=a+x.length*2,d=c+2;double blend(int k)=>offsets[a+k]*(1-u)*(1-v)+offsets[b+k]*u*(1-v)+offsets[c+k]*(1-u)*v+offsets[d+k]*u*v;return (blend(0),blend(1));}
  static (double,double) inverse(List<double> m,double x,double y,{bool vector=false}){final d=m[0]*m[3]-m[1]*m[2];if(!d.isFinite||d.abs()<1e-12)throw const FormatException('Grid逆変換不可');final a=x-(vector?0:m[4]),b=y-(vector?0:m[5]);return ((m[3]*a-m[2]*b)/d,(-m[1]*a+m[0]*b)/d);}
  List<double> apply(PuppetPart grid,PuppetPart base,PuppetPart posed,List<double> offsets){
    if(base.raw['type']!='Part'||base.parent!=grid.index||base.mesh==null||posed.mesh==null||base.raw['lockToRoot']==true)throw const FormatException('Gridの直接Partのみ対応');
    // nicxlive dynamic grids sample original + prior deformation, while static
    // grids sample authored vertices. Only direct Part children are supported.
    final xy=grid.raw['dynamic']==true?posed.vertices:base.vertices;
    final current=grid.raw['dynamic']==true?xy:posed.vertices;
    return warp631(grid,posed,xy,current,offsets);
  }
}
