import 'dart:math' as math;
import 'dart:ui';
import 'core.dart';
import 'puppet_document.dart';
import 'puppet_depth_bake622.dart';
import 'puppet_depth_view620.dart';
import 'puppet_keys609.dart';
import 'puppet_pose606.dart';

/// Batch generation of ordinary INP1 deform keys, not a DepthBone runtime.
/// Zero rotation is at the actual parameter default; asymmetric ranges use
/// independent positive/negative spans. Existing authored keys are kept by default.
class PuppetDepthBatch623 {
  static double factor(PuppetAxis606 axis,double t){
    final value=axis.value(t), delta=value-axis.initial;
    final span=delta<0?axis.initial-axis.min:axis.max-axis.initial;
    return delta==0||span<=0?0.0:(delta/span).clamp(-1.0,1.0).toDouble();
  }
  static (PuppetDocument,int,int) write(PuppetDocument doc,int parameter,int index,{required double yaw,required double pitch,bool replace=false,bool centerPivot=true})=>writeMany(doc,parameter,[index],yaw:yaw,pitch:pitch,replace:replace,centerPivot:centerPivot);

  /// Resources group scope: enumerate only descendant Grid/Path nodes. An
  /// unsupported cage is shown in the dialog, never silently edited.
  static List<int> descendants(PuppetDocument doc,int group){
    if(group<0||group>=doc.parts.length||doc.parts[group].raw['type']!='Node')return [];
    return [for(final p in doc.parts.skip(group+1).takeWhile((p)=>p.depth>doc.parts[group].depth))
      if(const {'GridDeformer','PathDeformer'}.contains(p.raw['type']))p.index];
  }
  static (PuppetDocument,int,int) writeMany(PuppetDocument doc,int parameter,Iterable<int> targets,{required double yaw,required double pitch,bool replace=false,bool centerPivot=true}){
    final indices=targets.toList();
    if(indices.isEmpty||indices.length>64||indices.toSet().length!=indices.length||parameter<0||parameter>=doc.parameters.length||indices.any((i)=>i<0||i>=doc.parts.length))throw const FormatException('Depth batch target selection');
    final key=PuppetKey609(parameter,0,0);final (nx,ny)=key.dimensions(doc);
    var budget=0;
    for(final index in indices){
      if(!PuppetDepthBake622.allowed(doc,index))throw FormatException('Depth batch: unsupported ${doc.parts[index].name}');
      budget+=nx*ny*PuppetKey609.coordinateCount(doc.parts[index]);
      if(nx*ny>256||budget>1000000)throw const FormatException('Depth batch: combined key grid too large');
    }
    final plans=[for(final index in indices)_plan(doc,parameter,index,yaw:yaw,pitch:pitch,replace:replace,centerPivot:centerPivot)];
    final written=plans.fold<int>(0,(sum,p)=>sum+p.generated.length),kept=plans.fold<int>(0,(sum,p)=>sum+p.kept);
    if(written==0)return (doc,0,kept);
    final next=doc.editRoot((root){
      final param=(root['param'] as List)[parameter] as Json;
      final bs=param['bindings'] as List? ?? <dynamic>[];param['bindings']=bs;
      for(final plan in plans){plan.apply(bs);}
    });
    return (next,written,kept);
  }
  static _DepthBatchPlan624 _plan(PuppetDocument doc,int parameter,int index,{required double yaw,required double pitch,bool replace=false,bool centerPivot=true}){
    if(!PuppetDepthBake622.allowed(doc,index)||!yaw.isFinite||!pitch.isFinite||yaw.abs()>math.pi/2||pitch.abs()>math.pi/2)throw const FormatException('Depth batch scope / angle');
    final param=doc.parameters[parameter],ax=PuppetAxis606.read(param,0),ay=param['is_vec2']==true?PuppetAxis606.read(param,1):null;
    final key=PuppetKey609(parameter,0,0);final (nx,ny)=key.dimensions(doc);
    final cage=PuppetDepthCage620.read(doc.parts[index]), n=cage.points.length*2;
    if(nx*ny>256||nx*ny*n>1000000)throw const FormatException('Depth batch: key grid too large');
    final previous=key.binding(doc,index);
    if(previous!=null){
      key.validateGrid(doc,previous);
      final mode=previous['interpolate_mode'];
      if(mode!=null&&!const {'Linear','linear','Nearest','nearest'}.contains(mode))throw const FormatException('Unsupported interpolation');
      // Validate all authored keys, even when retaining them.
      for(var x=0;x<nx;x++){for(var y=0;y<ny;y++){
        if(previous['isSet'][x][y]==true){PuppetKey609(parameter,x,y).offsets(doc,index);}
      }}
    }
    final generated=<int,List<double>>{};var kept=0;
    for(var x=0;x<nx;x++){for(var y=0;y<ny;y++){
      if(!replace&&previous!=null&&previous['isSet'][x][y]==true){kept++;continue;}
      final fx=factor(ax,ax.points[x]),fy=ay==null?fx:factor(ay,ay.points[y]);
      generated[x*ny+y]=PuppetDepthBake622.offsets(cage.points,cage.depths,yaw:yaw*fx,pitch:pitch*fy,pivot:centerPivot?null:Offset.zero);
    }}
    return _DepthBatchPlan624(doc.parts[index].raw['uuid'] as int,nx,ny,n,previous!=null,generated,kept);
  }
}

class _DepthBatchPlan624 {
  _DepthBatchPlan624(this.uuid,this.nx,this.ny,this.n,this.existing,this.generated,this.kept);
  final int uuid,nx,ny,n,kept;
  final bool existing;
  final Map<int,List<double>> generated;
  void apply(List<dynamic> bs){
    if(generated.isEmpty)return;
    List<List<double>> pairs(List<double> v)=>[for(var i=0;i<v.length;i+=2)[v[i],v[i+1]]];
    final b=!existing?<String,dynamic>{'node':uuid,'param_name':'deform','interpolate_mode':'Linear','isSet':List.generate(nx,(_)=>List.filled(ny,false)),'values':List.generate(nx,(_)=>List.generate(ny,(_)=>pairs(List<double>.filled(n,0.0))))}:bs.whereType<Json>().firstWhere((b)=>b['node']==uuid&&b['param_name']=='deform');
    if(!existing)bs.add(b);
    for(final entry in generated.entries){
      final x=entry.key~/ny,y=entry.key%ny,old=b['values'][x][y],value=pairs(entry.value);
      b['values'][x][y]=old is Map?{...old,'vertexOffsets':value}:value;
      b['isSet'][x][y]=true;
    }
  }
}
