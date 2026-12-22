import 'dart:math' as math;
import 'core.dart';
import 'puppet_document.dart';

/// Editor-only DepthRigRoot/DepthBone data from nijigenerate's
/// ext/nodes/exdepthbone.d (BSD-2-Clause, see Docs/Nijigenerate-BSD-LICENSE.txt).
/// This does not solve or bake skinning. Existing baked deform bindings survive.
class PuppetBone625 {
  static const types={'DepthRigRoot','DepthBone'};
  static bool validIndex(PuppetDocument d,int i)=>i>=0&&i<d.parts.length;
  static bool unique(PuppetDocument d){final ids=d.parts.map((p)=>p.raw['uuid']).toList();return ids.every((v)=>v is int&&v>0)&&ids.toSet().length==ids.length;}
  static const safeEditExtensions={'com.inochi2d.inochi-session.bindings'};
  static bool editable(PuppetDocument d)=>unique(d)&&d.extensions.keys.every(safeEditExtensions.contains);
  static int? rigOf(PuppetDocument d,int i){if(!validIndex(d,i))return null;int? p=i;while(p!=null){if(d.parts[p].raw['type']=='DepthRigRoot')return p;p=d.parts[p].parent;}return null;}
  static List<PuppetPart> bones(PuppetDocument d,int root)=>d.parts.where((p)=>p.raw['type']=='DepthBone'&&rigOf(d,p.index)==root).toList();
  static List<double> vec(dynamic v){if(v is! List||v.length!=3||v.any((x)=>x is! num||!x.isFinite||x.abs()>1e9))throw const FormatException('DepthBone vector');return v.map((x)=>(x as num).toDouble()).toList();}
  static List<double> head(PuppetPart b)=>vec(b.raw['restHead']??[0,0,0]);
  static List<double> tail(PuppetPart b)=>vec(b.raw['restTail']??[0,100,0]);
  static void check(PuppetDocument d){if(!editable(d))throw const FormatException('UUID重複または未対応vendor extension付きモデルの骨格編集は未対応');}
  static int Function() allocator(PuppetDocument d){final used=<int>{};void scan(dynamic x){if(x is Map){for(final e in x.entries){if((e.key=='uuid'||e.key=='groupUUID')&&e.value is int)used.add(e.value as int);scan(e.value);}}else if(x is List){for(final v in x){scan(v);}}}scan(d.root);var n=1;return (){while(used.contains(n)){n++;}used.add(n);return n++;};}
  static Json node(int id,String name,String type,List<double> trans)=>{'uuid':id,'name':name,'type':type,'enabled':true,'zsort':0.0,'transform':{'trans':trans,'rot':[0.0,0.0,0.0],'scale':[1.0,1.0]},'lockToRoot':false,'children':<dynamic>[]};
  static Json bone(int id,String name,List<double> h,List<double> t,List<double> parentHead){return node(id,name,'DepthBone',[for(var i=0;i<3;i++)h[i]-parentHead[i]])..addAll({'boneId':name,'restHead':h,'restTail':t,'restRoll':0.0,'hingeAxis':[0.0,0.0,1.0],'lockRotation':false,'lockTranslation':false,'allowParentToTargets':true});}
  static bool canRoot(PuppetDocument d,int p)=>validIndex(d,p)&&d.parts[p].raw['type']=='Node'&&rigOf(d,p)==null&&editable(d);
  static bool canBone(PuppetDocument d,int p)=>validIndex(d,p)&&types.contains(d.parts[p].raw['type'])&&rigOf(d,p)!=null&&editable(d);
  static PuppetDocument addRoot(PuppetDocument d,int p){check(d);if(!canRoot(d,p))throw const FormatException('DepthRigRootは通常Nodeの子に作成');final n=node(allocator(d)(),'DepthRigRoot','DepthRigRoot',[0,0,0]);return d.changed(p,(r){r['children']=[...(r['children'] as List? ?? []) ,n];});}
  static PuppetDocument addBone(PuppetDocument d,int p){check(d);if(!canBone(d,p))throw const FormatException('DepthBoneの親が不正');final next=allocator(d)(), parent=d.parts[p],isBone=parent.raw['type']=='DepthBone',h=isBone?tail(parent):<double>[0,0,0],ph=isBone?head(parent):<double>[0,0,0],t=<double>[h[0],h[1]+100,h[2]],n=bone(next,'Bone $next',h,t,ph);return d.changed(p,(r){r['children']=[...(r['children'] as List? ?? []) ,n];});}
  /// Standard template coordinates from ngAddStandardDepthSkeleton. Use the
  /// parent subtree's mesh bounds and inverse planar root transform. Non-planar
  /// transforms are not supported by the existing AVS model evaluator.
  static PuppetDocument standard(PuppetDocument d,int root){check(d);if(!validIndex(d,root)||d.parts[root].raw['type']!='DepthRigRoot'||bones(d,root).isNotEmpty)throw const FormatException('空のDepthRigRootのみ標準骨格追加対応');
    final rig=d.parts[root],parent=rig.parent;if(parent==null)throw const FormatException('DepthRigRoot parent');
    int? ancestor=root;while(ancestor!=null){final a=d.parts[ancestor],tr=a.raw['transform'];if(a.raw['lockToRoot']==true||a.raw['pinToMesh']==true)throw const FormatException('骨格親の特殊拘束');if(tr is Map){final rot=vec(tr['rot']??[0,0,0]),trans=vec(tr['trans']??[0,0,0]);if(rot[0]!=0||rot[1]!=0||trans[2]!=0)throw const FormatException('骨格作成は平面座標のみ対応');}ancestor=a.parent;}
    final parentNode=d.parts[parent],pts=d.parts.skip(parent+1).takeWhile((p)=>p.depth>parentNode.depth).expand((p)=>p.worldVertices).toList();
    var x0=-180.0,x1=180.0,y0=-300.0,y1=300.0;
    if(pts.isNotEmpty){final xs=[for(var i=0;i<pts.length;i+=2)pts[i]],ys=[for(var i=1;i<pts.length;i+=2)pts[i]];final a=xs.reduce(math.min),b=xs.reduce(math.max),c=ys.reduce(math.min),e=ys.reduce(math.max);if(b-a>1e-4&&e-c>1e-4){x0=a;x1=b;y0=c;y1=e;}}
    final m=rig.matrix,det=m[0]*m[3]-m[1]*m[2];if(det.abs()<1e-10)throw const FormatException('骨格の座標変換が特異');
    List<double> p(double x,double y){final a=(x0+x1)/2+x*(x1-x0)-m[4],b=y0+y*(y1-y0)-m[5];return [(m[3]*a-m[2]*b)/det,(-m[1]*a+m[0]*b)/det,0];}
    final next=allocator(d);Json make(String name,Json? parent,double hx,double hy,double tx,double ty){final h=p(hx,hy),t=p(tx,ty),b=bone(next(),name,h,t,parent==null?[0,0,0]:vec(parent['restHead']));if(parent!=null)(parent['children'] as List).add(b);return b;}
    final pelvis=make('Pelvis',null,0,.58,0,.47),spine=make('Spine',pelvis,0,.47,0,.34),chest=make('Chest',spine,0,.34,0,.22),neck=make('Neck',chest,0,.22,0,.16),head=make('Head',neck,0,.16,0,.06);head['allowParentToTargets']=false;
    for(final (side,sign) in [('L',-1.0),('R',1.0)]){final clav=make('Clavicle.$side',chest,0,.25,sign*.14,.25),upper=make('UpperArm.$side',clav,sign*.14,.25,sign*.26,.42),fore=make('Forearm.$side',upper,sign*.26,.42,sign*.31,.58);make('Hand.$side',fore,sign*.31,.58,sign*.33,.64);final thigh=make('Thigh.$side',pelvis,sign*.08,.58,sign*.12,.76),shin=make('Shin.$side',thigh,sign*.12,.76,sign*.12,.94),foot=make('Foot.$side',shin,sign*.12,.94,sign*.18,.98);foot['lockToRoot']=true;}
    return d.changed(root,(r){r['children']=[...(r['children'] as List? ?? []) ,pelvis];});
  }
  static PuppetDocument rest(PuppetDocument d,int i,String field,int axis,double value){check(d);if(!canBone(d,i)||d.parts[i].raw['type']!='DepthBone'||!value.isFinite||value.abs()>1e9||!const {'restHead','restTail','hingeAxis'}.contains(field)||axis<0||axis>2)throw const FormatException('DepthBone rest');final b=d.parts[i],v=field=='restHead'?head(b):field=='restTail'?tail(b):vec(b.raw[field]??[0,0,1]);v[axis]=value;return d.changed(i,(r)=>r[field]=v);}
  static List<Json> bindings(PuppetPart rig){final b=rig.raw['bindings'];if(b==null)return [];if(b is! List||b.any((x)=>x is! Json))throw const FormatException('DepthRig bindings');final out=b.cast<Json>();final ids=out.map((x)=>x['target']).toList();if(ids.any((x)=>x is! int)||ids.toSet().length!=ids.length)throw const FormatException('DepthRig target UUID');return out;}
  static List<int> sources(Json b){final v=b['sourceBoneUuids'];if(v is! List||v.any((x)=>x is! int)||v.toSet().length!=v.length)throw const FormatException('DepthRig source UUID');return v.cast<int>();}
  static PuppetDocument link(PuppetDocument d,int root,int target,int source,{bool remove=false}){check(d);if(!validIndex(d,root)||!validIndex(d,target)||!validIndex(d,source)||d.parts[root].raw['type']!='DepthRigRoot'||d.parts[source].raw['type']!='DepthBone'||rigOf(d,source)!=root||!const {'GridDeformer','PathDeformer'}.contains(d.parts[target].raw['type']))throw const FormatException('DepthRig link');final id=d.parts[target].raw['uuid'],bid=d.parts[source].raw['uuid'] as int,kind=d.parts[target].raw['type']=='GridDeformer'?'grid':'path';
    final old=bindings(d.parts[root]);final at=old.indexWhere((b)=>b['target']==id);if(at<0&&remove)return d;if(at>=0&&old[at]['targetKind']!=kind)throw const FormatException('DepthRig target kind mismatch');
    final prev=at<0?<int>[]:sources(old[at]);if(remove?!prev.contains(bid):prev.contains(bid))return d;
    return d.changed(root,(r){final list=List<dynamic>.of(r['bindings'] as List? ?? []);final b=at<0?<String,dynamic>{'target':id,'targetKind':kind,'sourceBoneUuids':<int>[],'influenceRule':{'maxInfluences':4,'radiusScale':1.0,'minimumRadius':1.0,'falloff':'gaussian'}}:list[at] as Json;final ids=[...prev];if(remove){ids.remove(bid);}else{ids.add(bid);}b['sourceBoneUuids']=ids;
      final settings=b['sourceSettings'];if(settings!=null&&(settings is! List||settings.any((s)=>s is! Map||s['bone'] is! int)))throw const FormatException('DepthRig source settings');
      final oldSettings=settings as List? ?? [];final map=<int,dynamic>{for(final x in oldSettings)(x['bone'] as int):x};if(map.length!=oldSettings.length||map.keys.any((i)=>!prev.contains(i)))throw const FormatException('DepthRig source settings mismatch');
      b['sourceSettings']=[for(final i in ids)map[i]??{'bone':i,'weight':1.0,'depthOffset':0.0,'depthScale':1.0,'rotation':0.0}];
      if(remove){final rule=b['influenceRule'];if(rule is Map){final multipliers=rule['multipliersByBoneUuid'];if(multipliers is Map){multipliers.remove('$bid');multipliers.remove(bid);}}}
      if(ids.isEmpty){list.removeAt(at);}else if(at<0){list.add(b);}r['bindings']=list;});
  }
}
