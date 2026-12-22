import 'dart:math' as math;
import 'core.dart';
import 'puppet_document.dart';

/// Resources drag target: move before another row or into a parent. The static
/// 2D frame is kept on reparent; transforms not representable by TRS are refused.
class PuppetHierarchy610 {
  static bool canMove(PuppetDocument d,int source,int target,{bool before=false}){
    if(source<=0||source>=d.parts.length||target<0||target>=d.parts.length||source==target)return false;
    final to=before?d.parts[target].parent:target;if(to==null)return false;
    if(d.parts[source].raw['uuid'] is! int||d.parts[to].raw['uuid'] is! int)return false;
    int? i=to;while(i!=null){if(i==source)return false;i=d.parts[i].parent;}
    if(d.parts[source].parent==to)return true;
    // Reparenting advanced/animated rigs requires the full upstream transform solver.
    if(d.extensions.isNotEmpty||d.parts.any((p)=>!const {'Node','Part'}.contains(p.raw['type'])||p.raw['lockToRoot']==true)||d.parameters.any((p)=>p['bindings'] is List&&(p['bindings'] as List).isNotEmpty))return false;
    return true;
  }
  static PuppetDocument move(PuppetDocument d,int source,int target,{bool before=false}){
    if(!canMove(d,source,target,before:before))throw const FormatException('この階層変更は未対応、または循環参照です');
    final p=d.parts[source],to=d.parts[before?d.parts[target].parent!:target],same=p.parent==to.index;
    final a=to.matrix,b=p.matrix,det=a[0]*a[3]-a[1]*a[2];
    List<double>? local;double? rot,sx,sy;
    if(!same){if(det.abs()<1e-10)throw const FormatException('親の逆変換ができません');
      double x(double x,double y)=>(a[3]*x-a[2]*y)/det;double y(double x,double y)=>(-a[1]*x+a[0]*y)/det;
      local=[x(b[0],b[1]),y(b[0],b[1]),x(b[2],b[3]),y(b[2],b[3]),x(b[4]-a[4],b[5]-a[5]),y(b[4]-a[4],b[5]-a[5])];
      sx=math.sqrt(local[0]*local[0]+local[1]*local[1]);if(sx<1e-10)throw const FormatException('退化した変形');rot=math.atan2(local[1],local[0]);sy=(local[0]*local[3]-local[1]*local[2])/sx;
      if((local[2]+math.sin(rot)*sy).abs()>1e-7||(local[3]-math.cos(rot)*sy).abs()>1e-7)throw const FormatException('せん断を含む階層変更は未対応');
    }
    return d.editRoot((r){final by=<int,Json>{};void walk(Json n){final id=n['uuid'];if(id is! int||by.containsKey(id))throw const FormatException('ノードUUID不正');by[id]=n;for(final child in n['children'] as List? ?? []){walk(child as Json);}}walk(r['nodes'] as Json);
      final node=by[p.raw['uuid']]!,old=by[d.parts[p.parent!].raw['uuid']]!,parent=by[to.raw['uuid']]!;
      (old['children'] as List).remove(node);final children=parent['children'] as List? ?? <dynamic>[];parent['children']=children;
      final at=before?children.indexOf(by[d.parts[target].raw['uuid']]):0;if(at<0)throw const FormatException('移動先不正');children.insert(at,node);
      if(!same){final tr=Map<String,dynamic>.from(node['transform'] as Map? ?? {});final trans=List<dynamic>.of(tr['trans'] as List? ?? [0.0,0.0,0.0]),r=List<dynamic>.of(tr['rot'] as List? ?? [0.0,0.0,0.0]);while(trans.length<3){trans.add(0.0);}while(r.length<3){r.add(0.0);}if(r[0]!=0||r[1]!=0)throw const FormatException('XY回転付きノードは未対応');trans[0]=local![4];trans[1]=local[5];r[2]=rot;tr['trans']=trans;tr['rot']=r;tr['scale']=[sx,sy];node['transform']=tr;node['zsort']=p.z-to.z;}
    });
  }
}
