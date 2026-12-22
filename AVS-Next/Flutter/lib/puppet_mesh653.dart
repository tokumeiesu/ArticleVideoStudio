import 'dart:ffi';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:ffi/ffi.dart';
import 'platform/native_library.dart';
import 'puppet_document.dart';
import 'puppet_composite615.dart';
import 'puppet_mesh_wire656.dart';
import 'puppet_mesh_wire657.dart';
import 'puppet_mesh_static658.dart';
import 'puppet_affine659.dart';
import 'puppet_skin628.dart';
import 'puppet_grid_deformer612.dart';
import 'puppet_pose606.dart';
import 'puppet_path614.dart';
import 'puppet_nested_gpu674.dart';
import 'puppet_nested_gpu686.dart';
import 'puppet_welding673.dart';
import 'puppet_weld_gpu694.dart';
import 'puppet_gpu_memo709.dart';

const puppetMeshPrefix653='avs-puppet-mesh://';
/// The common engine resolves rig hierarchy and canonical admission data.
/// Eligible direct Grid and Path DepthBone targets travel as PMDF source
/// packets; the native renderer computes cage/control-point offsets and
/// consumes them in the same-device vertex stage without a CPU readback.
class NativePuppetMesh653 {
  late final _lib=openNativeLibrary();
  late final _texture=_lib.lookupFunction<Uint64 Function(Pointer<Uint8>,Uint32,Uint32,Uint32),int Function(Pointer<Uint8>,int,int,int)>('avs_next_puppet_mesh_texture653');
  late final _frame=_lib.lookupFunction<Uint64 Function(Pointer<Uint8>,Uint32),int Function(Pointer<Uint8>,int)>('avs_next_puppet_mesh_frame656'); // avs_next_puppet_mesh_frame653 remains a legacy native JSON ABI.
  late final _indexedFrame=_lib.lookupFunction<Uint64 Function(Pointer<Uint8>,Uint32),int Function(Pointer<Uint8>,int)>('avs_next_puppet_mesh_frame657');
  late final _topology658=_lib.lookupFunction<Uint64 Function(Pointer<Uint8>,Uint32),int Function(Pointer<Uint8>,int)>('avs_next_puppet_mesh_topology658');
  late final _dynamic658=_lib.lookupFunction<Uint64 Function(Pointer<Uint8>,Uint32),int Function(Pointer<Uint8>,int)>('avs_next_puppet_mesh_dynamic658');
  late final _affine659=_lib.lookupFunction<Uint64 Function(Pointer<Uint8>,Uint32),int Function(Pointer<Uint8>,int)>('avs_next_puppet_mesh_affine659');
  late final _release=_lib.lookupFunction<Void Function(Uint64),void Function(int)>('avs_next_puppet_mesh_release653');
  late final _skinCapability737=_lib.lookupFunction<Uint32 Function(),int Function()>('avs_next_puppet_gpu_skin737_capability');
  late final int gpuCapability737=_skinCapability737();
  bool get supportsGpuSkin737=>gpuCapability737==1;
  bool get supportsNativeMesh653=>gpuCapability737>0;
  int _copy(Uint8List bytes,int Function(Pointer<Uint8>,int) send){final ptr=calloc<Uint8>(bytes.length);try{ptr.asTypedList(bytes.length).setAll(0,bytes);return send(ptr,bytes.length);}finally{calloc.free(ptr);}}
  Future<int> texture(ui.Image image)async{
    final bytes=await image.toByteData(format:ui.ImageByteFormat.rawStraightRgba);if(bytes==null)return 0;
    return _copy(bytes.buffer.asUint8List(bytes.offsetInBytes,bytes.lengthInBytes),(p,n)=>_texture(p,n,image.width,image.height));
  }
  int frame(int width,int height,List<Map<String,dynamic>> parts,{PuppetTopologyLease658? topology658}){
    final indexed=PuppetMeshWire657.encode(width,height,parts);
    if(indexed!=null){
      if(topology658!=null){try{
        final split=PuppetMeshStatic658.split(indexed);
        if(!PuppetMeshStatic658.same(topology658.template,split.topology)||topology658.token==0){
          topology658.clear(release);
          final token=_copy(split.topology,_topology658);
          if(token!=0){topology658.token=token;topology658.template=split.topology;}
        }
        if(topology658.token!=0){final token=_copy(split.packet(topology658.token),_dynamic658);if(token!=0)return token;topology658.clear(release);}
      }on ArgumentError{topology658.clear(release);/* Older native ABI. */}}
      try{final token=_copy(indexed,_indexedFrame);if(token!=0)return token;}on ArgumentError{/* Older native ABI. */}
    }
    final bytes=PuppetMeshWire656.encode(width,height,parts);if(bytes==null)return 0;return _copy(bytes,_frame);
  }
  int affineFrame659(int width,int height,List<Map<String,dynamic>> parts,PuppetTopologyLease658 lease,{PuppetAffinePacketMemo710? memo710}){
    final split=PuppetAffinePacket659.encode(width,height,parts,memo710:memo710);if(split==null)return 0;
    try{
      if(!PuppetMeshStatic658.same(lease.template,split.topology)||lease.token==0){lease.clear(release);final token=_copy(split.topology,_topology658);if(token==0)return 0;lease.token=token;lease.template=split.topology;}
      // The synchronous FFI call consumes the bytes before returning. Avoid
      // an intermediate concatenated Dart packet and its full native copy.
      final length=split.packetLength711,ptr=malloc<Uint8>(length);
      try{split.writePacket711(ptr.asTypedList(length),lease.token);final token=_affine659(ptr,length);if(token==0)lease.clear(release);return token;}
      finally{malloc.free(ptr);}
    }on ArgumentError{lease.clear(release);return 0;}
  }
  void release(int token)=>_release(token);
}

/// Standard RGBA blending with ordered Mask / DodgeMask coverage.
/// Unsupported modes retain the whole-model fallback. All geometry uses one projection.
class PuppetMeshPlan653 {
  static List<(int,List<List<double>>)>? build(PuppetDocument posed,PuppetDocument framing){
    final plan=buildMasked654(posed,framing);
    if(plan==null||plan.any((p)=>p.$3.isNotEmpty))return null;
    return [for(final p in plan)(p.$1,p.$2)];
  }
  static List<(int,List<List<double>>,List<(int?,int,double,List<List<double>>)>)>? buildMasked654(PuppetDocument posed,PuppetDocument framing){
    final plan=buildBlend655(posed,framing);
    if(plan==null||plan.any((p)=>p.$4!=0))return null;
    return [for(final p in plan)(p.$1,p.$2,p.$3)];
  }
  static List<(int,List<List<double>>,List<(int?,int,double,List<List<double>>)>,int)>? buildBlend655(PuppetDocument posed,PuppetDocument framing){
    final parts=posed.parts.where((p)=>p.mesh!=null&&p.opacity>0&&p.raw['type']!='Mask').toList()..sort((a,b){final z=a.z.compareTo(b.z);return z==0?a.index.compareTo(b.index):z;});
    if(parts.length>256)return null;
    for(final p in parts){if(PuppetComposite615.issue(posed,p)!=null||!PuppetComposite615.modes.containsKey(PuppetComposite615.blendId(p.raw)))return null;}
    final points=[for(final p in framing.parts.where((p)=>p.mesh!=null))...p.worldVertices];
    if(points.isEmpty)return parts.isEmpty?[]:null;
    double x0=points[0],x1=x0,y0=points[1],y1=y0;
    for(var i=0;i<points.length;i+=2){x0=math.min(x0,points[i]);x1=math.max(x1,points[i]);y0=math.min(y0,points[i+1]);y1=math.max(y1,points[i+1]);}
    final scale=math.min(748/math.max(1e-9,x1-x0),412/math.max(1e-9,y1-y0));
    var count=0,maskCount=0;
    List<List<double>>? vertices(PuppetPart p,{bool solid=false,bool mask=false}){
      final xy=p.worldVertices,uv=solid?<double>[]:puppetNumbers(p.mesh!['uvs']),idx=p.indices;
      if((!solid&&xy.length!=uv.length)||idx.length%3!=0||idx.any((i)=>i<0||i>=xy.length~/2))return null;
      count+=idx.length;if(count>300000)return null;
      final v=<List<double>>[];
      for(final i in idx){final x=(xy[2*i]-(x0+x1)/2)*scale/384,y=-(xy[2*i+1]-(y0+y1)/2)*scale/216;if(!x.isFinite||!y.isFinite||x.abs()>1e8||y.abs()>1e8)return null;v.add([x,y,solid?0.0:uv[2*i].clamp(0,1).toDouble(),solid?0.0:uv[2*i+1].clamp(0,1).toDouble(),mask?1.0:p.opacity.clamp(0,1).toDouble()]);}
      return v;
    }
    final result=<(int,List<List<double>>,List<(int?,int,double,List<List<double>>)>,int)>[];
    for(final p in parts){
      final v=vertices(p);if(v==null)return null;if(v.isEmpty)continue;
      final masks=<(int?,int,double,List<List<double>>) >[],seen=<(Object?,int)>{};
      for(final link in PuppetComposite615.links(p.raw)){
        final mode=PuppetComposite615.maskMode(link['mode']);if(!seen.add((link['source'],mode)))continue;
        final source=PuppetComposite615.source(posed,p,link),solid=source.raw['type']=='Mask';
        final mv=vertices(source,solid:solid,mask:true);if(mv==null||++maskCount>256)return null;
        // Empty positive masks still affect the initial coverage clear value.
        masks.add((solid?null:source.textureIndex,mode,solid?0.0:PuppetComposite615.threshold(source.raw),mv));
      }
      result.add((p.textureIndex,v,masks,PuppetComposite615.blendId(p.raw)!));
    }
    return result;
  }
  static PuppetAffinePlan664? buildAffine659(PuppetDocument posed,PuppetDocument framing,{PuppetDocument? gridSource661,Map<int,List<double>> directGridOffsets661=const {},Map<int,List<double>> nestedOwn674=const {},Map<int,PuppetSkinGpuPacket737> gpuBonePackets737=const {},PuppetDocument? pathSource666,Map<int,List<double>> pathAffine666=const {},Map<int,PuppetCurveTransport668> pathCurve668=const {},PuppetDocument? weldSource694,Map<int,List<PuppetWeldTerm694>> weldTerms694=const {},PuppetGpuMemo709? gpuMemo709}){
    final parts=posed.parts.where((p)=>p.mesh!=null&&p.opacity>0&&p.raw['type']!='Mask').toList()..sort((a,b){final z=a.z.compareTo(b.z);return z==0?a.index.compareTo(b.index):z;});
    if(parts.length>256)return null;
    for(final p in parts){if(PuppetComposite615.issue(posed,p)!=null||!PuppetComposite615.modes.containsKey(PuppetComposite615.blendId(p.raw)))return null;}
    // Stream the same world coordinates in the same order instead of
    // materializing a model-wide flattened point array on every plan.
    double x0=0,x1=0,y0=0,y1=0;var found717=false;
    for(final p in framing.parts.where((p)=>p.mesh!=null)){
      final points=p.worldVertices;
      for(var i=0;i<points.length;i+=2){
        if(!found717){x0=x1=points[i];y0=y1=points[i+1];found717=true;}
        x0=math.min(x0,points[i]);x1=math.max(x1,points[i]);y0=math.min(y0,points[i+1]);y1=math.max(y1,points[i+1]);
      }
    }
    if(!found717)return parts.isEmpty?[]:null;
    final scale=math.min(748/math.max(1e-9,x1-x0),412/math.max(1e-9,y1-y0));
    var count=0,maskCount=0;
    List<List<num>> curveKey(PuppetCurveTransport668 c)=>[
      [c.spline?1:0,c.parent688==null?0:1,c.fused723==null?0:1,c.pair724==null?0:1],c.matrix,
      [for(final v in c.points)...[v.dx,v.dy]],
      [for(final (t,a,b) in c.frames)...[t,a,b]],
      if(c.parent688!=null)...curveKey(c.parent688!),
      if(c.fused723!=null)...curveKey(c.fused723!),
      if(c.pair724!=null)...curveKey(c.pair724!.first),
      if(c.pair724!=null)c.pair724!.input725??c.matrix,
      if(c.pair724!=null)[c.pair724!.prefix726==null?0:1],
      if(c.pair724?.prefix726!=null)...curveKey(c.pair724!.prefix726!),
      if(c.pair724?.middleInput726!=null)c.pair724!.middleInput726!,
      if(c.pair724?.middleRest726!=null)[for(final (t,a,u) in c.pair724!.middleRest726!)...[t,a.dx,a.dy,u.dx,u.dy]],
      if(c.pair724!=null)[for(final (t,a,u) in c.pair724!.rest)...[t,a.dx,a.dy,u.dx,u.dy]],
    ];
    PuppetAffineGeometry659? computeVertices664(PuppetPart p,{bool solid=false,bool mask=false}){
      final xy=p.vertices,uv=solid?<double>[]:puppetNumbers(p.mesh!['uvs']),idx=p.indices;
      // Exact per-draw inputs: independent of other animated Parts. The
      // reference pose, UV/topology, projection and opacity are all included.
      PuppetAffineGeometry659? memo(String kind,List<List<num>> Function() extra,PuppetAffineGeometry659? Function() build){
        if(gpuMemo709==null)return build();
        final List<List<num>> inputs;
        try{inputs=[xy,uv,idx,p.matrix,[(x0+x1)/2,(y0+y1)/2,scale,mask?1.0:p.opacity],...extra()];}on FormatException{return build();}
        return gpuMemo709.resolve((p.index,solid,mask,kind),inputs,build);
      }
      List<List<num>> cageKey(PuppetPart cage){
        final spec=PuppetGridDeformer612.read(cage);
        return [[cage.raw['dynamic']==true?1:0],cage.matrix,spec.x,spec.y,nestedOwn674[cage.index]!];
      }
      // Candidate uses the immutable pre-weld pose, never a stale cage candidate.
      final terms=weldTerms694[p.index];
      if(weldSource694!=null&&terms!=null){
        final source=weldSource694.parts[p.index];
        final g=memo('weld',()=>[source.vertices,source.matrix,[for(final (i,x,y,w) in terms)...[i,x,y,w]]],()=>PuppetWeldGpu694.build(source,p,terms,uv,idx,(x0+x1)/2,(y0+y1)/2,scale,mask?1.0:p.opacity,solid:solid));
        if(g!=null)return g;
      }
      // For nested Grid trees, the immediate cage already contains the
      // accumulated ancestor deformation. The same shader is sufficient for
      // its leaf; do not apply any ancestor a second time.
      final parent=p.parent,pre=gridSource661;
      if(pre!=null&&parent!=null&&directGridOffsets661.containsKey(parent)&&p.raw['type']=='Part'){
        final grid=pre.parts[parent],child=pre.parts[p.index],authored=framing.parts[p.index];
        final sample=child.vertices,base=authored.vertices;
        bool same717(){
          if(sample.length!=base.length)return false;
          for(var i=0;i<sample.length;i++){if(sample[i]!=base[i])return false;}
          return true;
        }
        if(grid.raw['dynamic']==true||same717()){
          final spec=PuppetGridDeformer612.read(grid);
          final outer=grid.parent;
          final grand=outer==null?null:pre.parts[outer].parent;
          if(grand!=null&&outer!=null&&nestedOwn674.containsKey(grand)&&nestedOwn674.containsKey(outer)&&nestedOwn674.containsKey(parent)&&PuppetGridDeformer612.root631(pre,grand)==grand){
            final cages=[pre.parts[grand],pre.parts[outer],grid];
            final three=memo('grid3',()=>[sample,directGridOffsets661[parent]!,for(final cage in cages)...cageKey(cage)],()=>PuppetNestedGpu686.build(cages,p,sample,xy,uv,idx,nestedOwn674,directGridOffsets661[parent]!, (x0+x1)/2,(y0+y1)/2,scale,mask?1.0:p.opacity,solid:solid));
            if(three!=null)return three;
          }
          if(outer!=null&&nestedOwn674.containsKey(outer)&&nestedOwn674.containsKey(parent)&&pre.parts[outer].raw['type']=='GridDeformer'&&PuppetGridDeformer612.root631(pre,outer)==outer){
            final nested=memo('grid2',()=>[sample,directGridOffsets661[parent]!,...cageKey(pre.parts[outer]),...cageKey(grid)],()=>PuppetNestedGpu674.build(pre.parts[outer],grid,p,sample,xy,uv,idx,nestedOwn674[outer]!,nestedOwn674[parent]!,directGridOffsets661[parent]!, (x0+x1)/2,(y0+y1)/2,scale,mask?1.0:p.opacity,solid:solid));
            if(nested!=null)return nested;
          }
          final skin=gpuBonePackets737[parent];
          final g=skin==null
            ?memo('grid',()=>[sample,grid.matrix,spec.x,spec.y,directGridOffsets661[parent]!],()=>(spec.x.length==2&&spec.y.length==2?PuppetAffineGeometry659.gridQuad661:PuppetAffineGeometry659.gridLattice662)(sample,xy,uv,idx,p.matrix,grid.matrix,spec.x,spec.y,directGridOffsets661[parent]!, (x0+x1)/2,(y0+y1)/2,scale,mask?1.0:p.opacity,solid:solid))
            :PuppetAffineGeometry659.gridLattice662(sample,xy,uv,idx,p.matrix,grid.matrix,spec.x,spec.y,directGridOffsets661[parent]!, (x0+x1)/2,(y0+y1)/2,scale,mask?1.0:p.opacity,solid:solid,skin737:skin);
          if(g!=null)return g;if(skin!=null)return null;
        }
      }
      final curve=pathCurve668[p.index];
      final pathSkin=p.parent==null?null:gpuBonePackets737[p.parent];
      if(pathSkin!=null&&(p.raw['type']!='Part'||curve==null||!pathSkin.pathControls))return null;
      final pathMatrix=pathAffine666[p.index];
      if(pathSkin==null&&pathSource666!=null&&pathMatrix!=null&&p.raw['type']=='Part'){
        final sample=pathSource666.parts[p.index].vertices;
        final g=memo('rigid-path',()=>[sample,pathMatrix],()=>PuppetAffineGeometry659.pathAffineChecked666(sample,xy,uv,idx,pathMatrix,p.matrix,(x0+x1)/2,(y0+y1)/2,scale,mask?1.0:p.opacity,solid:solid));
        if(g!=null)return g;
      }
      if(curve!=null&&p.raw['type']=='Part'){final g=pathSkin==null
        ?memo('curve',()=>curveKey(curve),()=>PuppetAffineGeometry659.pathCurveChecked668(curve,xy,uv,idx,p.matrix,(x0+x1)/2,(y0+y1)/2,scale,mask?1.0:p.opacity,solid:solid))
        :PuppetAffineGeometry659.pathCurveChecked668(curve,xy,uv,idx,p.matrix,(x0+x1)/2,(y0+y1)/2,scale,mask?1.0:p.opacity,solid:solid,skin737:pathSkin);
        if(g!=null)return g;if(pathSkin!=null)return null;}
      if(pathSkin!=null)return null;
      return memo('affine',()=>const <List<num>>[],(){return PuppetAffineGeometry659.build(xy,uv,idx,p.matrix,(x0+x1)/2,(y0+y1)/2,scale,mask?1.0:p.opacity,solid:solid);});
    }
    // A mask may be referenced by several Parts, or both Mask and DodgeMask.
    // Geometry is identical for those uses; mode/threshold remain per link.
    final geometryCache664=<(int,bool,bool),PuppetAffineGeometry659?>{};
    PuppetAffineGeometry659? vertices(PuppetPart p,{bool solid=false,bool mask=false}){
      final key=(p.index,solid,mask);
      final g=geometryCache664.putIfAbsent(key,()=>computeVertices664(p,solid:solid,mask:mask));
      if(g==null)return null;
      // Count all draw occurrences, not just unique cached geometries.
      count+=g.indices.length;if(count>300000)return null;
      return g;
    }
    final result=<(int,PuppetAffineGeometry659,List<(int?,int,double,PuppetAffineGeometry659)>,int)>[];
    var partPosition727=0;
    // Reserve ordinary mask slots globally before admitting extra coverage draws.
    var spareMask729=256-parts.fold<int>(0,(sum,p)=>sum+PuppetComposite615.links(p.raw).map((link)=>(link['source'],PuppetComposite615.maskMode(link['mode']))).toSet().length);
    for(final p in parts){
      partPosition727++;
      // Splitting special blends or a masked Part would apply the composition
      // more than once. Only plain source-over draws are equivalent when
      // emitted consecutively in the original triangle order.
      final curve727=pathCurve668[p.index];
      final spare727=256-result.length-(parts.length-partPosition727);
      if(curve727!=null&&(curve727.pair724!=null||curve727.fused723?.pair724!=null)&&PuppetComposite615.blendId(p.raw)==0&&PuppetComposite615.links(p.raw).isEmpty&&
          !weldTerms694.containsKey(p.index)&&!directGridOffsets661.containsKey(p.parent)&&!pathAffine666.containsKey(p.index)&&spare727>=2){
        final xy=p.vertices,uv=puppetNumbers(p.mesh!['uvs']),idx=p.indices,maxDraws=math.min(32,spare727);
        List<PuppetAffineGeometry659>? build()=>PuppetAffineGeometry659.pathBatches727(curve727,xy,uv,idx,p.matrix,(x0+x1)/2,(y0+y1)/2,scale,p.opacity,maxDraws:maxDraws);
        final chunks=gpuMemo709==null?build():gpuMemo709.resolveBatch727((p.index,false,false,'curve-batches727'),[xy,uv,idx,p.matrix,[(x0+x1)/2,(y0+y1)/2,scale,p.opacity,maxDraws],...curveKey(curve727)],build);
        if(chunks!=null&&count+p.indices.length<=300000){
          count+=p.indices.length;
          for(final g in chunks){result.add((p.textureIndex,g,<(int?,int,double,PuppetAffineGeometry659)>[],0));}
          continue;
        }
      }
      final v=vertices(p);if(v==null)return null;if(v.indices.isEmpty)continue;
      final masks=<(int?,int,double,PuppetAffineGeometry659) >[],seen=<(Object?,int)>{};
      final links729=PuppetComposite615.links(p.raw);
      final reserved729=links729.map((link)=>(link['source'],PuppetComposite615.maskMode(link['mode']))).toSet().length;
      for(final link in links729){
        final mode=PuppetComposite615.maskMode(link['mode']);if(!seen.add((link['source'],mode)))continue;
        final source=PuppetComposite615.source(posed,p,link),solid=source.raw['type']=='Mask';
        final curve=pathCurve668[source.index];
        final maxDraws=math.min(32-reserved729-(masks.length-(seen.length-1))+1,spareMask729+1);
        if(curve!=null&&maxDraws>=2&&!weldTerms694.containsKey(source.index)&&!directGridOffsets661.containsKey(source.parent)&&!pathAffine666.containsKey(source.index)){
          final xy=source.vertices,uv=solid?<double>[]:puppetNumbers(source.mesh!['uvs']),idx=source.indices;
          List<PuppetAffineGeometry659>? build()=>PuppetAffineGeometry659.pathBatches727(curve,xy,uv,idx,source.matrix,(x0+x1)/2,(y0+y1)/2,scale,1.0,maxDraws:maxDraws,solid:solid);
          final batches=gpuMemo709==null?build():gpuMemo709.resolveBatch727((source.index,solid,true,'coverage-batches729'),[xy,uv,idx,source.matrix,[(x0+x1)/2,(y0+y1)/2,scale,1.0,maxDraws],...curveKey(curve)],build);
          if(batches!=null&&count+idx.length<=300000&&maskCount+batches.length<=256){
            count+=idx.length;maskCount+=batches.length;spareMask729-=batches.length-1;
            for(final g in batches){masks.add((solid?null:source.textureIndex,mode,solid?0.0:PuppetComposite615.threshold(source.raw),g));}
            continue;
          }
        }
        final mv=vertices(source,solid:solid,mask:true);if(mv==null||++maskCount>256)return null;
        // Empty positive masks still affect the initial coverage clear value.
        masks.add((solid?null:source.textureIndex,mode,solid?0.0:PuppetComposite615.threshold(source.raw),mv));
      }
      result.add((p.textureIndex,v,masks,PuppetComposite615.blendId(p.raw)!));
    }
    return result;
  }
}

/// Read-only render-owned pose cache. Resolution does not affect canonical
/// geometry. Never retain native frame tokens; those remain per request.
typedef PuppetAffinePlan664 = List<(int,PuppetAffineGeometry659,List<(int?,int,double,PuppetAffineGeometry659)>,int)>;
class PuppetAffinePlanCache664 {
  PuppetPose606? _pose;
  PuppetDocument? _framing;
  PuppetAffinePlan664? _plan;
  int builds664=0;
  final gpuMemo709=PuppetGpuMemo709();
  PuppetAffinePlan664? resolve(PuppetPose606 pose,PuppetDocument framing){
    if(identical(_pose,pose)&&identical(_framing,framing))return _plan;
    if(!identical(_framing,framing))gpuMemo709.clear();
    final plan=PuppetMeshPlan653.buildAffine659(pose.document,framing,gridSource661:pose.gridSource661,directGridOffsets661:pose.directGridOffsets661,nestedOwn674:pose.nestedOwn674,gpuBonePackets737:pose.gpuBonePackets737,pathSource666:pose.pathSource666,pathAffine666:pose.pathAffine666,pathCurve668:pose.pathCurve668,weldSource694:pose.weldSource694,weldTerms694:pose.weldTerms694,gpuMemo709:gpuMemo709);
    _pose=pose;_framing=framing;_plan=plan;builds664++;return plan;
  }
  void clear(){_pose=null;_framing=null;_plan=null;builds664=0;gpuMemo709.clear();}
}
