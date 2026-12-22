import 'dart:math' as math;
import 'core.dart';
import 'puppet_document.dart';
import 'puppet_pose606.dart';

/// INP1 SimplePhysics settings (Inochi2D 0.8.6 field names).
/// The simulator below is an isolated test of one driver, not live evaluation.
class PuppetPhysics637 {
  const PuppetPhysics637(this.model,this.mapping,this.length,this.gravity,this.frequency,this.angleDamping,this.lengthDamping,this.scaleX,this.scaleY,this.localOnly);
  final String model,mapping;
  final double length,gravity,frequency,angleDamping,lengthDamping,scaleX,scaleY;
  final bool localOnly;
  static const models=['pendulum','spring_pendulum'];
  static const mappings=['angle_length','xy','length_angle','yx'];
  static const noTarget=4294967295;
  static double number(dynamic value,double fallback,double low,double high){
    if(value==null)return fallback;
    if(value is! num||!value.isFinite||value<low||value>high)throw const FormatException('SimplePhysics 数値範囲外');
    return value.toDouble();
  }
  static PuppetPhysics637 read(PuppetPart part){
    final r=part.raw;if(r['type']!='SimplePhysics')throw const FormatException('SimplePhysics ノードではありません');
    final model=r['model_type']??models.first,mapping=r['map_mode']??mappings.first;
    if(!models.contains(model)||!mappings.contains(mapping))throw const FormatException('未対応の物理モデル / Mapping mode');
    final scale=r['output_scale']??[1,1];if(scale is! List||scale.length!=2)throw const FormatException('Output scale');
    if(r['local_only']!=null&&r['local_only'] is! bool)throw const FormatException('Local Transform Lock');
    return PuppetPhysics637(model as String,mapping as String,number(r['length'],100,1,100000),number(r['gravity'],1,0,100),number(r['frequency'],1,.01,30),number(r['angle_damping'],.5,0,5),number(r['length_damping'],.5,0,5),number(scale[0],1,-100,100),number(scale[1],1,-100,100),r['local_only']==true);
  }
  static int? target(PuppetDocument doc,PuppetPart part){
    final id=part.raw['param'];if(id==null||id==noTarget)return null;
    if(id is! int)throw const FormatException('INP1 param UUID 未対応');
    final indices=[for(var i=0;i<doc.parameters.length;i++)if(doc.parameters[i]['uuid']==id)i];
    if(indices.length!=1)throw const FormatException('SimplePhysics の参照先が不明または重複');return indices.single;
  }
  static bool canCreate(PuppetDocument doc,int parent)=>parent>=0&&parent<doc.parts.length&&doc.parts[parent].raw['type']=='Node'&&doc.parts[parent].depth<128&&doc.parts.length<4096&&doc.extensions.isEmpty;
  static PuppetDocument create(PuppetDocument doc,int parent,{int? parameter,bool spring=false}){
    if(!canCreate(doc,parent))throw const FormatException('SimplePhysics は通常Nodeの直下に作成します');
    if(parameter!=null&&(parameter<0||parameter>=doc.parameters.length||doc.parameters[parameter]['uuid'] is! int))throw const FormatException('対象パラメータ不正');
    final node=doc.addNode(parent,'SimplePhysics'),part=node.parts.lastWhere((p)=>p.parent==parent);
    final next=node.changed(part.index,(r)=>r.addAll({'type':'SimplePhysics','param':parameter==null?noTarget:doc.parameters[parameter]['uuid'],'model_type':spring?'spring_pendulum':'pendulum','map_mode':spring?'xy':'angle_length','gravity':1.0,'length':100.0,'frequency':1.0,'angle_damping':.5,'length_damping':.5,'output_scale':[1.0,1.0],'local_only':false}));
    target(next,next.parts[part.index]);return next;
  }
  /// Basic automatic rig: one unrigged Part, its existing rotation pivot,
  /// one signed 1D parameter, full linear scalar keys, and a linked driver.
  static bool canAutoRotate(PuppetDocument doc,int index)=>doc.canWrapGrid613(index)&&doc.parameters.length<2000&&doc.parts.length<4096;
  static PuppetDocument autoRotate(PuppetDocument doc,int index){
    if(!canAutoRotate(doc,index))throw const FormatException('未リグの単一Partのみ簡易Auto-Physics対応');
    final part=doc.parts[index],parent=part.parent!,uuid=part.raw['uuid'];
    final world=part.worldVertices,ys=[for(var i=1;i<world.length;i+=2)world[i]];
    final length=(ys.reduce(math.max)-ys.reduce(math.min)).clamp(1.0,100000.0).toDouble();
    final trans=part.raw['transform'] is Map?(part.raw['transform'] as Map)['trans']:null;
    final x=trans is List&&trans.isNotEmpty?(trans[0] as num).toDouble():0.0,y=trans is List&&trans.length>1?(trans[1] as num).toDouble():0.0;
    final added=doc.addParameter608(xy:false,signed:true),param=added.parameters.length-1;
    final keyed=added.editRoot((r){final p=(r['param'] as List)[param] as Json;p['name']='Physics / ${part.name}';p['bindings']=[{'node':uuid,'param_name':'transform.r.z','interpolate_mode':'Linear','isSet':[[true],[true],[true]],'values':[[-math.pi],[0.0],[math.pi]]}];});
    final result=create(keyed,parent,parameter:param),driver=result.parts.lastWhere((p)=>p.parent==parent);
    return result.changed(driver.index,(r){r['name']='Physics / ${part.name}';r['length']=length;r['transform']={'trans':[x,y,0.0],'rot':[0.0,0.0,0.0],'scale':[1.0,1.0]};});
  }
  static PuppetDocument change(PuppetDocument doc,int index,Json fields){
    const allowed={'param','model_type','map_mode','gravity','length','frequency','angle_damping','length_damping','output_scale','local_only'};
    if(doc.parts[index].raw['type']!='SimplePhysics'||fields.keys.any((k)=>!allowed.contains(k)))throw const FormatException('SimplePhysics 設定不正');
    final next=doc.changed(index,(r)=>r.addAll(fields));read(next.parts[index]);
    if(fields.containsKey('param'))target(next,next.parts[index]);return next;
  }
  static double acceleration(PuppetDocument doc,PuppetPhysics637 spec){
    final p=doc.root['physics'];if(p!=null&&p is! Map)throw const FormatException('モデル物理設定不正');
    final g=number(p is Map?p['gravity']:null,9.8,0,100),ppm=number(p is Map?p['pixelsPerMeter']:null,1000,0,100000);
    final a=g*ppm*spec.gravity;if(a>1e6)throw const FormatException('物理テスト加速度上限');return a;
  }
  /// Synthetic identity-oriented anchor, in model pixels. One driver only.
  (double,double) map(double dx,double dy,{double? localX,double? localY}){
    final distance=math.sqrt(dx*dx+dy*dy),r=distance/length;
    final x=localX??dx,y=localY??dy,local=math.sqrt(x*x+y*y);
    final nx=local>1e-9?x/local:0.0,ny=local>1e-9?y/local:1.0;
    final a=math.atan2(-nx,ny)/math.pi;
    final (u,v)=switch(mapping){'xy'=>(nx*r,1-ny*r),'yx'=>(1-ny*r,nx*r),'length_angle'=>(r,a),_=>(a,r)};
    return (u*scaleX,v*scaleY);
  }
  static Map<int,(double,double)> driven(PuppetDocument doc,int index,Map<int,(double,double)> base,(double,double) output){
    final p=doc.parameters[index],x=PuppetAxis606.read(p,0),y=p['is_vec2']==true?PuppetAxis606.read(p,1):null;
    return {...base,index:(x.normalized(output.$1),y?.normalized(output.$2)??0.0)};
  }
}

/// Bounded RK4 on pendulum angular state or spring Cartesian state.
/// Equations follow the legacy driver; substeps are smaller for stiff springs.
class PuppetPhysicsMotion637 {
  PuppetPhysicsMotion637(this.spec,this.g){reset();}
  final PuppetPhysics637 spec;final double g;
  double ax=0,ay=0,bx=0,by=0,omega=0,vx=0,vy=0;
  void reset(){ax=0;ay=0;bx=0;by=spec.length;omega=0;vx=0;vy=0;}
  static List<double> rk(List<double> s,double h,List<double> Function(List<double>) f){
    List<double> add(List<double> a,List<double> b,double k)=>List.generate(a.length,(i)=>a[i]+b[i]*k);
    final a=f(s),b=f(add(s,a,h/2)),c=f(add(s,b,h/2)),d=f(add(s,c,h));
    return List.generate(s.length,(i)=>s[i]+h*(a[i]+2*b[i]+2*c[i]+d[i])/6);
  }
  void step(double dt,double x,double y){
    if(!dt.isFinite||dt<0||!x.isFinite||!y.isFinite||x.abs()>1e6||y.abs()>1e6)throw const FormatException('物理テスト入力不正');
    dt=dt.clamp(0.0,.05).toDouble();if(dt==0)return;
    final w=2*math.pi*spec.frequency,ratio=g/spec.length,critical=2*math.sqrt(ratio),spring=spec.model=='spring_pendulum';
    final stiffness=math.max(1.0,math.max(math.sqrt(ratio),spring?w:0.0));
    final maxH=math.min(1/240,.3/(stiffness*(1+2*math.max(spec.angleDamping,spec.lengthDamping))));
    final n=(dt/maxH).ceil().clamp(1,10000).toInt(),h=dt/n,oldX=ax,oldY=ay;
    for(var i=1;i<=n;i++){
      ax=oldX+(x-oldX)*i/n;ay=oldY+(y-oldY)*i/n;
      if(!spring){
        final angle=math.atan2(ax-bx,by-ay);
        final state=rk([angle,omega],h,(s)=>[s[1],-ratio*math.sin(s[0])-s[1]*spec.angleDamping*critical]);
        omega=state[1];bx=ax-spec.length*math.sin(state[0]);by=ay+spec.length*math.cos(state[0]);
      }else{
        final rest=spec.length-g/(w*w);
        final state=rk([bx,by,vx,vy],h,(s){
          final dx=s[0]-ax,dy=s[1]-ay,d=math.sqrt(dx*dx+dy*dy),nx=d>1e-9?dx/d:0.0,ny=d>1e-9?dy/d:1.0;
          final radial=s[2]*nx+s[3]*ny,tangent=s[2]*ny-s[3]*nx;
          final r=-(d-rest)*w*w-radial*spec.lengthDamping*2*w,t=-tangent*spec.angleDamping*critical;
          return [s[2],s[3],r*nx+t*ny,g+r*ny-t*nx];
        });
        bx=state[0];by=state[1];vx=state[2];vy=state[3];
      }
      if([bx,by,vx,vy,omega].any((v)=>!v.isFinite||v.abs()>1e9))throw const FormatException('物理演算が発散しました');
    }
  }
  (double,double) get output=>spec.map(bx-ax,by-ay,localX:spec.localOnly?bx:null,localY:spec.localOnly?by:null);
}
