import 'dart:math' as math;
import 'core.dart';
import 'puppet_document.dart';
import 'puppet_grid_deformer612.dart';
import 'puppet_physics637.dart';

/// Explicitly selected material and support direction, not automatic anatomy detection.
/// Policy values and support-to-free smooth weighting follow the supplied
/// nijigenerate deterministic physics policy. Ordinary INP1 keys/drivers.
class PuppetAutoPhysics671 {
  static const profiles=<String,(double,double,double)>{
    'hanging':(.22,.14,1.55),'sheet':(.28,.18,1.25),'hair':(.32,.21,1.7),
    'ear':(.30,.19,1.9),'sleeve':(.10,.07,1.55),'frill':(.20,.13,1.75),
  };
  static const anchorBand=.16;
  // Screen/model Y points down. Normal is support -> free; tangent matches
  // ngRigPhysicsFrame: (normal.y, -normal.x).
  static const directions=<String,(double,double)>{'top':(0.0,1.0),'bottom':(0.0,-1.0),'left':(1.0,0.0),'right':(-1.0,0.0)};
  /// All-or-nothing batch, UUIDs remain stable even when drivers insert nodes
  /// before later Parts in the depth-first traversal.
  static PuppetDocument createMany(PuppetDocument doc,Map<int,(String,String,bool)> requests){
    if(requests.isEmpty||requests.length>32||doc.parameters.length+requests.length>2000||doc.parts.length+requests.length>4096)throw const FormatException('Auto-Physics 対象数上限');
    var next=doc;
    for(final e in requests.entries){
      final i=next.parts.indexWhere((p)=>p.raw['uuid']==e.key);
      if(!allowed(next,i))throw FormatException('Auto-Physics 対象不正: ${e.key}');
      next=create(next,i,e.value.$1,direction:e.value.$2,twoEnds:e.value.$3);
    }
    return PuppetDocument.parse(next.encode());
  }
  static bool allowed(PuppetDocument doc,int index)=>PuppetPhysics637.canAutoRotate(doc,index)&&doc.parts[index].vertices.length<=4000&&doc.parts[index].indices.isNotEmpty;
  static double smooth(double v){final t=v.clamp(0.0,1.0).toDouble();return t*t*(3-2*t);}
  static double weight(double t,bool twoEnds){
    if(twoEnds){final s=smooth((t-anchorBand)/(1-2*anchorBand));return 16*s*s*(1-s)*(1-s);}
    return smooth((t-anchorBand)/(1-anchorBand));
  }
  static PuppetDocument create(PuppetDocument doc,int index,String profile,{bool twoEnds=false,String direction='top'}){
    final settings=profiles[profile],normal=directions[direction];
    if(!allowed(doc,index)||settings==null||normal==null)throw const FormatException('Auto-Physics 対象・材質未対応');
    final part=doc.parts[index],world=part.worldVertices,local=part.vertices,idx=part.indices,parent=part.parent!;
    final (nx,ny)=normal;
    final ys=[for(var i=0;i<world.length;i+=2)world[i]*nx+world[i+1]*ny],top=ys.reduce(math.min),bottom=ys.reduce(math.max),length=bottom-top;
    if(!length.isFinite||length<1||length>100000)throw const FormatException('Auto-Physics 固定端範囲不正');
    final weights=[for(final y in ys)weight((y-top)/length,twoEnds)];
    // Protect entire triangles touching the fixed band, using the original
    // weights, not newly protected neighbors (no order dependence).
    final pinned=<int>{};
    for(var i=0;i<idx.length;i+=3){final a=idx[i],b=idx[i+1],c=idx[i+2];if(weights[a]<=1e-12||weights[b]<=1e-12||weights[c]<=1e-12)pinned.addAll([a,b,c]);}
    for(final i in pinned){weights[i]=0;}
    if(weights.where((w)=>w>1e-12).length/weights.length<.025)throw const FormatException('可動頂点不足。先にメッシュを細分化してください');
    List<double> offsets(double x,double y,double gain){
      final (dx,dy)=PuppetGridDeformer612.inverse(part.matrix,length*(settings.$1*x*ny-settings.$2*y*nx)*gain,length*(-settings.$1*x*nx-settings.$2*y*ny)*gain,vector:true);
      return [for(final w in weights)...[dx*w,dy*w]];
    }
    double area(List<double> p,int a,int b,int c)=>(p[b*2]-p[a*2])*(p[c*2+1]-p[a*2+1])-(p[b*2+1]-p[a*2+1])*(p[c*2]-p[a*2]);
    bool safe(List<double> delta){
      final p=List<double>.generate(local.length,(i)=>local[i]+delta[i]);
      if(p.any((v)=>!v.isFinite||v.abs()>1e9))return false;
      for(var i=0;i<idx.length;i+=3){final a=idx[i],b=idx[i+1],c=idx[i+2],before=area(local,a,b,c),after=area(p,a,b,c);if(before.abs()>1e-8&&(!after.isFinite||after/before<.05))return false;}
      return true;
    }
    // All offsets are a scalar vertex weight times one direction. Signed
    // triangle area is affine in that direction, so checking all four
    // corners also protects bilinear interpolation inside the parameter box.
    var gain=1.0;
    bool valid(double g)=>[-1.0,1.0].every((x)=>[-1.0,1.0].every((y)=>safe(offsets(x,y,g))));
    while(gain>=1/128&&!valid(gain)){gain*=.5;}
    if(gain<1/128)throw const FormatException('Auto-Physics 安全な変形を生成できません');
    final added=doc.addParameter608(xy:true,signed:true),param=added.parameters.length-1;
    List<List<double>> pairs(List<double> v)=>[for(var i=0;i<v.length;i+=2)[v[i],v[i+1]]];
    final keyed=added.editRoot((r){final p=(r['param'] as List)[param] as Json;p['name']='Physics / ${part.name} / $profile';p['bindings']=[{'node':part.raw['uuid'],'param_name':'deform','interpolate_mode':'Linear','isSet':List.generate(3,(_)=>List.filled(3,true)),'values':[for(final x in [-1.0,0.0,1.0])[for(final y in [-1.0,0.0,1.0])pairs(offsets(x,y,gain))]]}];});
    final result=PuppetPhysics637.create(keyed,parent,parameter:param,spring:true),driver=result.parts.lastWhere((p)=>p.parent==parent);
    final tangents=[for(var i=0;i<ys.length;i++)if(ys[i]<=top+length*anchorBand)world[2*i]*ny-world[2*i+1]*nx];
    final t=tangents.reduce((a,b)=>a+b)/tangents.length;
    final (ax,ay)=PuppetGridDeformer612.inverse(doc.parts[parent].matrix,top*nx+t*ny,top*ny-t*nx);
    return result.changed(driver.index,(r){r.addAll({'name':'Physics / ${part.name} / $profile','length':length,'frequency':settings.$3,'gravity':1.0,'angle_damping':.2,'length_damping':.2,'transform':{'trans':[ax,ay,0.0],'rot':[0.0,0.0,0.0],'scale':[1.0,1.0]}});});
  }
}
