import 'dart:ui' show Offset;
import 'puppet_welding673.dart';
import 'puppet_document.dart';
import 'puppet_path614.dart';
import 'puppet_path_physics690.dart';

/// Bounded legacy static cage composition and mixed static/dynamic Path
/// filter trees. No interleaved Grid, depth, or coupled physics is inferred.
/// All evaluated geometry is transient.
class PuppetPathNested671 {
  static int root(PuppetDocument doc,int index){
    var i=index;
    while(doc.parts[i].parent!=null&&doc.parts[doc.parts[i].parent!].raw['type']=='PathDeformer'){i=doc.parts[i].parent!;}
    return i;
  }
  static bool _safe(PuppetPart p)=>p.raw['lockToRoot']!=true&&p.raw['pinToMesh']!=true&&p.raw['autoResizedMesh']!=true&&!p.raw.keys.any((k)=>k.toLowerCase().contains('weld')||k.toLowerCase().contains('depth'));
  static bool scope(PuppetDocument doc,int index,{bool requireNested=true}){
    try{
      doc=PuppetWelding673.scopeDocument(doc);
      if(index<0||index>=doc.parts.length||doc.parts[index].raw['type']!='PathDeformer')return false;
      final top=root(doc,index);var parent=doc.parts[top].parent;
      while(parent!=null){final p=doc.parts[parent];if(p.raw['type']!='Node'||!_safe(p))return false;parent=p.parent;}
      final children=<int,List<PuppetPart>>{};
      for(final p in doc.parts){if(p.parent!=null)children.putIfAbsent(p.parent!,()=>[]).add(p);}
      var count=0,vertices=0;
      bool visit(PuppetPart p,int level){
        if(level>8||!_safe(p))return false;
        final kids=children[p.index]??const <PuppetPart>[];
        if(p.raw['type']=='Part'){vertices+=p.vertices.length~/2;return p.mesh!=null&&kids.isEmpty&&vertices<=2000;}
        if(p.raw['type']!='PathDeformer'||p.raw['dynamic_deformation']==true||p.mesh!=null||kids.isEmpty)return false;
        PuppetPath614.read(p);count++;return count<=64&&kids.every((c)=>visit(c,level+1));
      }
      return visit(doc.parts[top],1)&&(!requireNested||count>1);
    }catch(_){return false;}
  }
  /// Mixed trees use the upstream Drawable filter registration order:
  /// Path::build registers parent filters before Node::build visits children;
  /// Deformable runs pre hooks before post hooks, in insertion order.
  /// Keep the legacy all-static cage composition separate. All-dynamic trees,
  /// non-Path intermediate nodes remain excluded. Physics-only drivers retain
  /// authored inputs but apply only the solver residual (721).
  static const mixedDepth720=8; // Includes the terminal Part, as in scope().
  static const mixedPathLimit720=64;
  static const mixedVertexLimit720=2000;
  static bool mixedScope708(PuppetDocument doc,int index){
    try{
      if(index<0||index>=doc.parts.length||doc.parts[index].raw['type']!='PathDeformer')return false;
      final top=root(doc,index),outer=doc.parts[top];
      bool plain(PuppetPart p)=>_safe(p)&&p.raw['physics']==null&&p.raw['physics_only']!=true;
      var drivers=0,count=0,vertices=0;
      var hasStatic=false,hasDynamic=false;
      bool path(PuppetPart p){
        if(!_safe(p)||p.mesh!=null||p.raw['type']!='PathDeformer')return false;
        if(p.raw['physics_only']==true&&(p.raw['physics']==null||p.raw['dynamic_deformation']!=true))return false;
        final spec=PuppetPath614.read(p);
        if(p.raw['physics']!=null){
          if(++drivers>PuppetPathPhysics690.driverLimit719)return false;
          // Validate the driver and its rest segments before admitting a tree.
          PuppetPathMotion690(PuppetPathPhysics690.read(p),spec.points);
        }
        return true;
      }
      if(outer.parent==null)return false;
      var parent=outer.parent;while(parent!=null){final p=doc.parts[parent];if(p.raw['type']!='Node'||!plain(p))return false;parent=p.parent;}
      final children=<int,List<PuppetPart>>{};
      for(final p in doc.parts){if(p.parent!=null)children.putIfAbsent(p.parent!,()=>[]).add(p);}
      List<PuppetPart> kids(PuppetPart p)=>children[p.index]??const <PuppetPart>[];
      bool visit(PuppetPart p,int level){
        if(level>mixedDepth720)return false;
        if(p.raw['type']=='Part'){
          vertices+=p.vertices.length~/2;
          return p.mesh!=null&&plain(p)&&kids(p).isEmpty&&vertices<=mixedVertexLimit720;
        }
        if(!path(p)||++count>mixedPathLimit720||kids(p).isEmpty)return false;
        if(p.raw['dynamic_deformation']==true){hasDynamic=true;}else{hasStatic=true;}
        return kids(p).every((c)=>visit(c,level+1));
      }
      return visit(outer,1)&&count>1&&hasStatic&&hasDynamic;
    }catch(_){return false;}
  }
  /// Pre then post, parent before child within a stage. Use each Path's own
  /// authored correspondence and the previous filter's current leaf vertices.
  /// The terminal filter is always retained for GPU fallback. An optional
  /// rigid-chain candidate can fuse all affine stages or the rigid suffix.
  static (Map<int,List<double>>,Map<int,List<double>>,Map<int,PuppetCurveTransport668>) mixedPose708(PuppetDocument base,PuppetDocument posed,int top,Map<int,List<double>> offsets,{List<double> Function(PuppetPart,List<double>)? pathPhysics690,Map<int,List<double>>? affine723}){
    if(root(posed,top)!=top||!mixedScope708(base,top)||!mixedScope708(posed,top))throw const FormatException('Mixed Path scope');
    final leaves=<int,List<double>>{},cages=<int,List<double>>{},curves=<int,PuppetCurveTransport668>{};
    final children=<int,List<PuppetPart>>{};
    for(final p in posed.parts){if(p.parent!=null)children.putIfAbsent(p.parent!,()=>[]).add(p);}
    List<PuppetPart> kids(PuppetPart p)=>children[p.index]??const <PuppetPart>[];
    final outer=posed.parts[top];
    final active=<int,PuppetPath614>{};
    final prepared724=<int,List<Offset>>{};
    final evaluators725=<int,PuppetPathEvaluator667>{};
    final rigid723=<int,List<double>>{},pendingAffine723=<int,List<double>>{};
    void prepare(PuppetPart path){
      final spec=PuppetPath614.read(path);
      var delta=offsets[path.index]??List<double>.filled(spec.coordinateCount,0.0);
      // Advance each driver once per tree evaluation, not once per leaf.
      // Static filters change leaf vertices, not the dynamic cage's anchor.
      if(pathPhysics690!=null&&path.raw['physics']!=null)delta=pathPhysics690(path,delta);
      else if(path.raw['physics_only']==true)delta=List<double>.filled(spec.coordinateCount,0.0);
      prepared724[path.index]=spec.displaced(delta);cages[path.index]=List<double>.unmodifiable(delta);
      if(delta.any((v)=>v!=0.0)){
        active[path.index]=spec;
        evaluators725[path.index]=PuppetPathEvaluator667(prepared724[path.index]!,spline:spec.spline);
        if(affine723!=null){
          // This is only an optional candidate. Use identity to obtain the
          // world-to-world map independently of each descendant Part.
          try{final m=spec.worldAffine666(path,path,delta,inputWorld723:const <double>[1,0,0,1,0,0],prepared725:prepared724[path.index]);if(m!=null)rigid723[path.index]=m;}on FormatException{/* retain canonical CPU transport */}
        }
      }
      for(final child in kids(path)){if(child.raw['type']=='PathDeformer')prepare(child);}
    }
    prepare(outer);
    void applyLeaf(PuppetPart leaf,List<PuppetPart> chain){
      var xy=leaf.vertices;
      final filters=<PuppetPart>[];
      for(final dynamicMode in [false,true]){
        filters.addAll(chain.where((p)=>active.containsKey(p.index)&&(p.raw['dynamic_deformation']==true)==dynamicMode));
      }
      final lastNonRigid723=filters.lastIndexWhere((p)=>!rigid723.containsKey(p.index));
      var firstNonRigid725=-1;
      for(var i=lastNonRigid723-1;i>=0;i--){if(!rigid723.containsKey(filters[i].index)){firstNonRigid725=i;break;}}
      var thirdStart726=-1;
      for(var i=firstNonRigid725-1;i>=0;i--){if(!rigid723.containsKey(filters[i].index)){thirdStart726=i;break;}}
      final triple726=affine723!=null&&thirdStart726>=0&&leaf.vertices.length<=4000;
      PuppetCurveTransport668? prefix726;
      List<(double,Offset,Offset)>? middleRest726;
      final fuseSuffix723=affine723!=null&&lastNonRigid723>=0&&lastNonRigid723<filters.length-1;
      PuppetCurveTransport668? suffix723,first724;
      List<(double,Offset,Offset)>? rest725;
      // Keep candidates for larger leaves; the renderer may split eligible normal Parts.
      // Masked and special-blend Parts still use the compact or fallback path.
      final pair724=affine723!=null&&firstNonRigid725>=0&&leaf.vertices.length<=4000;
      for(var i=0;i<filters.length;i++){
        final path=filters[i],spec=active[path.index]!,delta=cages[path.index]!;
        xy=spec.transport671(path,base.parts[path.index],base.parts[leaf.index],leaf,null,xy,delta,descendant708:true,prepared724:prepared724[path.index],preparedEvaluator725:evaluators725[path.index],
          gpu668:i==filters.length-1?(data)=>curves[leaf.index]=data:fuseSuffix723&&i==lastNonRigid723?(data)=>suffix723=data:pair724&&i==firstNonRigid725?(data)=>first724=data:triple726&&i==thirdStart726?(data)=>prefix726=data:null,
          rest725:pair724&&i==lastNonRigid723?(frames)=>rest725=frames:triple726&&i==firstNonRigid725?(frames)=>middleRest726=frames:null);
      }
      // Preserve the canonical CPU result and original terminal fallback.
      // Compose only proven rigid stages; admission still compares every vertex.
      if(affine723!=null&&filters.isNotEmpty){
        List<double> compose725(List<double> initial,int start,int end){
          var m=initial;
          for(var i=start;i<end;i++){m=PuppetPath614.composeWorld723(rigid723[filters[i].index]!,m);}
          return m;
        }
        List<double> composeSuffix723(List<double> initial,int start)=>compose725(initial,start,filters.length);
        bool safe723(List<double> m)=>m.every((v)=>v.isFinite&&v.abs()<=1e9);
        if(lastNonRigid723<0){
          final m=composeSuffix723(leaf.matrix,0);
          if(safe723(m))pendingAffine723[leaf.index]=List<double>.unmodifiable(m);
        }else{
          final terminal=curves[leaf.index]!;
          final source=suffix723??terminal;
          final m=composeSuffix723(source.matrix,lastNonRigid723+1);
          if(safe723(m)){
            PuppetPathPair724? pair;
            if(first724!=null&&rest725!=null){
              final first=first724!,middle=compose725(first.matrix,firstNonRigid725+1,lastNonRigid723);
              if(safe723(middle)){
                final prefix=prefix726;
                final prefixMap=prefix==null?null:compose725(prefix.matrix,thirdStart726+1,firstNonRigid725);
                final useTriple=prefix!=null&&prefixMap!=null&&safe723(prefixMap)&&middleRest726!=null;
                pair=PuppetPathPair724(PuppetCurveTransport668(first.points,first.spline,middle,first.frames),rest725!,input725:source.matrix,
                  prefix726:useTriple?PuppetCurveTransport668(prefix.points,prefix.spline,prefixMap,prefix.frames):null,middleRest726:useTriple?middleRest726:null,middleInput726:useTriple?first.matrix:null);
              }
            }
            if(suffix723!=null){
              final fused=PuppetCurveTransport668(source.points,source.spline,m,source.frames,pair724:pair);
              curves[leaf.index]=PuppetCurveTransport668(terminal.points,terminal.spline,terminal.matrix,terminal.frames,fused723:fused);
            }else if(pair!=null){
              curves[leaf.index]=PuppetCurveTransport668(terminal.points,terminal.spline,terminal.matrix,terminal.frames,pair724:pair);
            }
          }
        }
      }
      leaves[leaf.index]=xy;
    }
    void visit(PuppetPart path,List<PuppetPart> ancestors){
      final chain=[...ancestors,path];
      for(final child in kids(path)){
        if(child.raw['type']=='Part'){applyLeaf(child,chain);}else{visit(child,chain);}
      }
    }
    visit(outer,const <PuppetPart>[]);
    affine723?.addAll(pendingAffine723);
    return (leaves,cages,curves);
  }
  /// Parent transport acts once on each child's keyed control polygon. That
  /// polygon becomes the child's effective curve. Leaf PMD8 uses this curve.
  static (Map<int,List<double>>,Map<int,List<double>>,Map<int,PuppetCurveTransport668>) evaluate(PuppetDocument base,PuppetDocument posed,int top,Map<int,List<double>> offsets){
    if(root(posed,top)!=top||!scope(base,top)||!scope(posed,top))throw const FormatException('多重Path構造未対応');
    final leaves=<int,List<double>>{},cages=<int,List<double>>{},curves=<int,PuppetCurveTransport668>{},children=<int,List<PuppetPart>>{};
    for(final p in posed.parts){if(p.parent!=null)children.putIfAbsent(p.parent!,()=>[]).add(p);}
    List<double> rest(PuppetPath614 p)=>[for(final q in p.points)...[q.dx,q.dy]];
    List<double> own(PuppetPart p,PuppetPath614 spec){final v=offsets[p.index]??List<double>.filled(spec.coordinateCount,0.0);spec.displaced(v);return v;}
    void visit(PuppetPart path,List<double> combined,{PuppetCurveTransport668? parent688}){
      final spec=PuppetPath614.read(path);spec.displaced(combined);cages[path.index]=List<double>.unmodifiable(combined);
      for(final child in children[path.index]??const <PuppetPart>[]){
        if(child.raw['type']=='PathDeformer'){
          final cs=PuppetPath614.read(child),authored=rest(PuppetPath614.read(base.parts[child.index])),current=rest(cs),delta=own(child,cs);
          if(authored.length!=current.length)throw const FormatException('Path制御点数変更');
          final keyed=List<double>.generate(current.length,(i)=>current[i]+delta[i]);
          PuppetCurveTransport668? parentData;
          final warped=spec.transport671(path,base.parts[path.index],base.parts[child.index],child,authored,keyed,combined,gpu668:(data)=>parentData=data);
          // Keep at most the last two cage transports for the three-stage
          // GPU candidate. Earlier cages remain folded into the CPU controls.
          final d=parentData!;
          final prior=parent688;
          final grand=prior==null?null:PuppetCurveTransport668(prior.points,prior.spline,prior.matrix,prior.frames);
          visit(child,List<double>.generate(current.length,(i)=>warped[i]-current[i]),parent688:PuppetCurveTransport668(d.points,d.spline,d.matrix,d.frames,parent688:grand));
        }else{
          leaves[child.index]=spec.apply(path,base.parts[path.index],base.parts[child.index],child,combined,gpu668:(data)=>curves[child.index]=data);
          if(parent688!=null){final d=curves[child.index]!;curves[child.index]=PuppetCurveTransport668(d.points,d.spline,d.matrix,d.frames,parent688:parent688);}
        }
      }
    }
    final first=posed.parts[top];visit(first,own(first,PuppetPath614.read(first)));
    return (leaves,cages,curves);
  }
}
