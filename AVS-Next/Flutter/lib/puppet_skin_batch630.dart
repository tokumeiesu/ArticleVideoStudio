import 'dart:isolate';
import 'core.dart';
import 'puppet_document.dart';
import 'puppet_keys609.dart';
import 'puppet_pose606.dart';
import 'puppet_depth_batch623.dart';
import 'puppet_skin628.dart';

/// Bake independent signed axis endpoint poses, with optional GPU authoring. This is an authoring
/// shortcut, not the upstream persistent DepthBone parameter binding runtime.
/// Endpoint rotations use additive local Euler angles, not IK interpolation.
class PuppetSkinBatch630 {
  static Map<int,SkinPose628> poseAt(double x,double y,Map<int,Map<int,SkinPose628>> endpoints){
    if(!x.isFinite||!y.isFinite||x.abs()>1||y.abs()>1)throw const FormatException('Pose factor');
    final a=endpoints[x<0?0:1]??const <int,SkinPose628>{},b=endpoints[y<0?2:3]??const <int,SkinPose628>{};
    return {for(final id in {...a.keys,...b.keys})id:SkinPose628(
      rotation:(a[id]?.rotation??SkinVec628.zero)*x.abs()+(b[id]?.rotation??SkinVec628.zero)*y.abs(),
      translation:(a[id]?.translation??SkinVec628.zero)*x.abs()+(b[id]?.translation??SkinVec628.zero)*y.abs())};
  }
  static Future<(PuppetDocument,int,int)> writeGpu673(PuppetDocument doc,int parameter,int rig,int target,Map<int,Map<int,SkinPose628>> endpoints,{bool replace=false})=>Isolate.run(()=>write(doc,parameter,rig,target,endpoints,replace:replace,gpu673:true));
  static (PuppetDocument,int,int) write(PuppetDocument doc,int parameter,int rig,int target,Map<int,Map<int,SkinPose628>> endpoints,{bool replace=false,bool gpu673=false}){
    final key=PuppetKey609(parameter,0,0),param=doc.parameters[parameter],ax=PuppetAxis606.read(param,0),ay=param['is_vec2']==true?PuppetAxis606.read(param,1):null;
    final (nx,ny)=key.dimensions(doc);
    final n=PuppetKey609.coordinateCount(doc.parts[target]);
    if(endpoints.isEmpty||endpoints.keys.any((i)=>i<0||i>(ay==null?1:3))||nx*ny>256||n<=0||nx*ny*n>1000000)throw const FormatException('Bone batch scope / capacity');
    // Validate all captured poses, including endpoints not reached by this grid.
    for(final p in endpoints.values){PuppetSkin628.runtime(doc,rig,p);}
    final previous=key.binding(doc,target);
    if(previous!=null){
      key.validateGrid(doc,previous);
      final mode=previous['interpolate_mode'];
      if(mode!=null&&!const {'Linear','linear','Nearest','nearest'}.contains(mode))throw const FormatException('Unsupported interpolation');
    }
    final generated=<int,List<double>>{};var kept=0;
    for(var x=0;x<nx;x++){for(var y=0;y<ny;y++){
      if(previous!=null&&previous['isSet'][x][y]==true){
        final old=PuppetKey609(parameter,x,y).offsets(doc,target);
        if(old.any((v)=>!v.isFinite||v.abs()>1e9))throw const FormatException('Invalid existing key');
        if(!replace){kept++;continue;}
      }
      final fx=PuppetDepthBatch623.factor(ax,ax.points[x]),fy=ay==null?0.0:PuppetDepthBatch623.factor(ay,ay.points[y]);
      final offsets=PuppetSkin628.offsets(doc,rig,target,poseAt(fx,fy,endpoints),gpu672:gpu673);
      if(offsets.length!=n||offsets.any((v)=>!v.isFinite||v.abs()>1e9))throw const FormatException('Invalid generated key');
      generated[x*ny+y]=offsets;
    }}
    if(generated.isEmpty)return (doc,0,kept);
    // Single root clone/commit. Preserve other bindings and object-form metadata.
    List<List<double>> pairs(List<double> v)=>[for(var i=0;i<v.length;i+=2)[v[i],v[i+1]]];
    final uuid=doc.parts[target].raw['uuid'];
    final next=doc.editRoot((root){
      final p=(root['param'] as List)[parameter] as Json,bs=p['bindings'] as List? ?? <dynamic>[];p['bindings']=bs;
      final b=previous==null?<String,dynamic>{'node':uuid,'param_name':'deform','interpolate_mode':'Linear','isSet':List.generate(nx,(_)=>List.filled(ny,false)),'values':List.generate(nx,(_)=>List.generate(ny,(_)=>pairs(List<double>.filled(n,0.0))))}:bs.whereType<Json>().firstWhere((b)=>b['node']==uuid&&b['param_name']=='deform');
      if(previous==null)bs.add(b);
      for(final entry in generated.entries){final x=entry.key~/ny,y=entry.key%ny,old=b['values'][x][y],value=pairs(entry.value);b['values'][x][y]=old is Map?{...old,'vertexOffsets':value}:value;b['isSet'][x][y]=true;}
    });
    return (next,generated.length,kept);
  }
}
