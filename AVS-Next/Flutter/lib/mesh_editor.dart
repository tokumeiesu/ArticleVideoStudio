import 'avs_language822.dart';
import 'blender_tools844.dart';
import 'blender_mesh842.dart';
import 'material_context_menu.dart';
import 'dart:math' as math;
import 'dart:convert';
import 'dart:ui' as ui;
import 'nomad_iconography896.dart';
import 'dart:typed_data';
import 'package:file_selector/file_selector.dart';
import 'mesh_texture.dart';
import 'modeling_chrome.dart';
import 'mesh_texture_paint.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'workspace_shortcuts.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/foundation.dart' show compute;
import 'mesh_environment.dart';
import 'mesh_shader_graph.dart';
import 'core.dart';
import 'color_circle.dart';
import 'mesh_uv.dart';
part 'mesh_modal_transform.dart';
part 'mesh_workbench_navigation.dart';
part 'mesh_logical_topology.dart';
part 'mesh_catmull_clark.dart';
part 'mesh_geometry_nodes849.dart';
part 'geometry_instances850.dart';
part 'mesh_geometry_editor849.dart';
part 'mesh_weights.dart';
part 'mesh_convex_bevel.dart';
part 'mesh_curve.dart';
part 'mesh_curve_capture.dart';
part 'mesh_path_deform.dart';
part 'mesh_knife.dart';
part 'mesh_chain_knife.dart';
part 'mesh_viewport_knife.dart';
part 'mesh_convex_boolean.dart';
part 'mesh_shadow.dart';
part 'mesh_surface_paint.dart';
part 'mesh_sculpt.dart';
part 'mesh_armature.dart';
part 'mesh_shape_keys852.dart';
part 'mesh_shape_animation853.dart';
part 'mesh_skin.dart';
part 'mesh_action_stack860.dart';
part 'mesh_action_exchange861.dart';
part 'mesh_action_retarget862.dart';
part 'mesh_action_strip859.dart';
part 'mesh_bone_animation857.dart';
part 'mesh_ik.dart';
part 'mesh_weight_paint.dart';

/// Persisted render camera and camera-relative directional light. Independent of editor orbit.
class MeshRenderSettings {
  const MeshRenderSettings({this.perspective=false,this.pitch=0,this.yaw=0,this.lightYaw=-24.22774531795417,this.lightPitch=28.685402014118925,this.ambient=.25,this.specular=0,this.roughness=.5,this.emission=0,this.unlit=false,this.pbr=false,this.metallic=0,this.occlusion=1,this.opacity=1,this.ior=1.5,this.transmission=0,this.environmentStrength=1,this.environmentYaw=0,this.shadowStrength=0,this.shadowBias=.08,this.exposure=0,this.toneMap=0,this.environmentBackground=false});
  static const distance=16.0;
  final bool perspective,unlit,pbr,environmentBackground;
  final int toneMap;
  final double exposure;
  final double pitch,yaw,lightYaw,lightPitch,ambient,specular,roughness,emission,metallic,occlusion,opacity,ior,transmission,environmentStrength,environmentYaw,shadowStrength,shadowBias;
  factory MeshRenderSettings.parse(Object? raw){
    const keys=['perspective','pitch','yaw','lightYaw','lightPitch','ambient'];
    const optional=['specular','roughness','emission','unlit','pbr','metallic','occlusion','opacity','ior','transmission','environmentStrength','environmentYaw','shadowStrength','shadowBias','exposure','toneMap','environmentBackground'];
    if(raw is! Map||!keys.every(raw.containsKey)||!raw.keys.every((k)=>keys.contains(k)||optional.contains(k))||raw['perspective'] is! bool||(raw.containsKey('unlit')&&raw['unlit'] is! bool)||(raw.containsKey('pbr')&&raw['pbr'] is! bool)||(raw.containsKey('environmentBackground')&&raw['environmentBackground'] is! bool)||(raw.containsKey('toneMap')&&(raw['toneMap'] is! int||!(const [0,1,2]).contains(raw['toneMap']))))throw const FormatException('AVSM レンダー設定不正');
    double val(String k,double lo,double hi){final x=raw[k];if(x is! num||!x.isFinite||x<lo||x>hi)throw const FormatException('AVSM レンダー設定範囲不正');return x.toDouble();}
    return MeshRenderSettings(perspective:raw['perspective'] as bool,pitch:val('pitch',-180,180),yaw:val('yaw',-180,180),lightYaw:val('lightYaw',-180,180),lightPitch:val('lightPitch',-90,90),ambient:val('ambient',0,1),specular:raw.containsKey('specular')?val('specular',0,1):0,roughness:raw.containsKey('roughness')?val('roughness',0,1):.5,emission:raw.containsKey('emission')?val('emission',0,1):0,unlit:raw['unlit']==true,pbr:raw['pbr']==true,metallic:raw.containsKey('metallic')?val('metallic',0,1):0,occlusion:raw.containsKey('occlusion')?val('occlusion',0,1):1,opacity:raw.containsKey('opacity')?val('opacity',0,1):1,ior:raw.containsKey('ior')?val('ior',1,2.5):1.5,transmission:raw.containsKey('transmission')?val('transmission',0,1):0,environmentStrength:raw.containsKey('environmentStrength')?val('environmentStrength',0,4):1,environmentYaw:raw.containsKey('environmentYaw')?val('environmentYaw',-180,180):0,shadowStrength:raw.containsKey('shadowStrength')?val('shadowStrength',0,1):0,shadowBias:raw.containsKey('shadowBias')?val('shadowBias',.005,.5):.08,exposure:raw.containsKey('exposure')?val('exposure',-8,8):0,toneMap:raw.containsKey('toneMap')?raw['toneMap'] as int:0,environmentBackground:raw['environmentBackground']==true);
  }
  Json toJson()=>{'perspective':perspective,'pitch':pitch,'yaw':yaw,'lightYaw':lightYaw,'lightPitch':lightPitch,'ambient':ambient,if(specular!=0)'specular':specular,if(roughness!=.5)'roughness':roughness,if(emission!=0)'emission':emission,if(unlit)'unlit':true,if(pbr)'pbr':true,if(metallic!=0)'metallic':metallic,if(occlusion!=1)'occlusion':occlusion,if(opacity!=1)'opacity':opacity,if(ior!=1.5)'ior':ior,if(transmission!=0)'transmission':transmission,if(environmentStrength!=1)'environmentStrength':environmentStrength,if(environmentYaw!=0)'environmentYaw':environmentYaw,if(shadowStrength!=0)'shadowStrength':shadowStrength,if(shadowBias!=.08)'shadowBias':shadowBias,if(exposure!=0)'exposure':exposure,if(toneMap!=0)'toneMap':toneMap,if(environmentBackground)'environmentBackground':true};
  MeshRenderSettings edit({bool? perspective,double? pitch,double? yaw,double? lightYaw,double? lightPitch,double? ambient,double? specular,double? roughness,double? emission,bool? unlit,bool? pbr,double? metallic,double? occlusion,double? opacity,double? ior,double? transmission,double? environmentStrength,double? environmentYaw,double? shadowStrength,double? shadowBias,double? exposure,int? toneMap,bool? environmentBackground})=>MeshRenderSettings(perspective:perspective??this.perspective,pitch:pitch??this.pitch,yaw:yaw??this.yaw,lightYaw:lightYaw??this.lightYaw,lightPitch:lightPitch??this.lightPitch,ambient:ambient??this.ambient,specular:specular??this.specular,roughness:roughness??this.roughness,emission:emission??this.emission,unlit:unlit??this.unlit,pbr:pbr??this.pbr,metallic:metallic??this.metallic,occlusion:occlusion??this.occlusion,opacity:opacity??this.opacity,ior:ior??this.ior,transmission:transmission??this.transmission,environmentStrength:environmentStrength??this.environmentStrength,environmentYaw:environmentYaw??this.environmentYaw,shadowStrength:shadowStrength??this.shadowStrength,shadowBias:shadowBias??this.shadowBias,exposure:exposure??this.exposure,toneMap:toneMap??this.toneMap,environmentBackground:environmentBackground??this.environmentBackground);
  double toneDisplay(double value){final x=math.max(0.0,value)*math.pow(2,exposure).toDouble();final mapped=toneMap==1?x/(1+x):toneMap==2?x*(2.51*x+.03)/(x*(2.43*x+.59)+.14):x;final c=mapped.clamp(0.0,1.0).toDouble();return c<=.0031308?12.92*c:1.055*math.pow(c,1/2.4).toDouble()-.055;}
  List<int> backgroundColor(MeshEnvironment env,double x,double y){final a=(x-480)/1472,b=(270-y)/1472,len=math.sqrt(a*a+b*b+1);return env.sample([a/len,b/len,-1/len],0,yaw:yaw,pitch:pitch,environmentYaw:environmentYaw).map((v)=>(255*toneDisplay(v)).round()).toList();}
  List<double> get light{if(lightYaw==-24.22774531795417&&lightPitch==28.685402014118925)return [-.36,.48,.8];final a=lightYaw*math.pi/180,b=lightPitch*math.pi/180;return [math.sin(a)*math.cos(b),math.sin(b),math.cos(a)*math.cos(b)];}
  List<int> shade(List<double> normal,double len,List<int> rgb,{MeshEnvironment? environment,double visibility=1}){
    if(unlit)return List<int>.of(rgb);
    if(pbr)return shadePbr(normal.map((x)=>x/len).toList(),rgb,environment:environment,visibility:visibility);
    final l=light;final diffuse=(List.generate(3,(i)=>normal[i]*l[i]).reduce((a,b)=>a+b)/len).clamp(0.0,1.0);
    final intensity=ambient+(1-ambient)*diffuse*visibility;
    final h=[l[0],l[1],l[2]+1];final hl=math.sqrt(h.fold<double>(0,(s,x)=>s+x*x));
    final shine=specular>0&&diffuse>0&&hl>1e-6?specular*math.pow((List.generate(3,(i)=>normal[i]*h[i]).reduce((a,b)=>a+b)/(len*hl)).clamp(0.0,1.0),128-124*roughness):0;
    return rgb.map((x)=>(x*(intensity+emission)+255*shine*visibility).clamp(0.0,255.0).round()).toList();
  }
  List<int> shadePbr(List<double> n,List<int> rgb,{MeshEnvironment? environment,double visibility=1}){
    double dot(List<double> a,List<double> b)=>List.generate(3,(i)=>a[i]*b[i]).reduce((a,b)=>a+b);
    double lin(double x)=>x<=.04045?x/12.92:math.pow((x+.055)/1.055,2.4).toDouble();
    final l=light,v=[0.0,0.0,1.0],hv=[l[0],l[1],l[2]+1];final hl=math.sqrt(dot(hv,hv));final h=hl>1e-6?hv.map((x)=>x/hl).toList():v;
    final nl=math.max(0.0,dot(n,l)),nv=math.max(0.0,dot(n,v)),nh=dot(n,h).clamp(0.0,1.0),vh=dot(v,h).clamp(0.0,1.0);
    final rough=math.max(.045,roughness),a=rough*rough,a2=a*a,denom=(1-nh*nh)+nh*nh*a2,d=a2/math.max(math.pi*denom*denom,1e-12),k=(rough+1)*(rough+1)/8;
    double g(double x)=>x/(x*(1-k)+k);final vis=g(nl)*g(nv)/math.max(4*nl*nv,1e-6);
    final diffuse=environment?.diffuse(n,yaw:yaw,pitch:pitch,environmentYaw:environmentYaw);
    final reflected=environment?.specular([2*n[2]*n[0],2*n[2]*n[1],2*n[2]*n[2]-1],roughness,yaw:yaw,pitch:pitch,environmentYaw:environmentYaw);
    final ab=environment?.brdf(nv,roughness);
    List<double>? transmitted;
    if(environment!=null&&transmission>0&&environmentStrength>0){final front=n[2]>=0;final normal=front?n:n.map((x)=>-x).toList();final eta=front?1/ior:ior;final cos=normal[2];final k=1-eta*eta*(1-cos*cos);if(k>=0){final ray=List<double>.generate(3,(i)=>-eta*v[i]+(eta*cos-math.sqrt(k))*normal[i]);transmitted=environment.sample(ray,roughness*7,yaw:yaw,pitch:pitch,environmentYaw:environmentYaw);}}
    return List.generate(3,(i){final c=lin(rgb[i]/255),f0=math.pow((ior-1)/(ior+1),2).toDouble()*(1-metallic)+c*metallic,f=f0+(1-f0)*math.pow(1-vh,5).toDouble();final direct=nl>0&&nv>0?((1-f)*(1-metallic)*c/math.pi+d*vis*f)*nl*(1-ambient)*math.pi:0.0;final fenv=ab==null?0.0:(f0*ab[0]+ab[1]).clamp(0.0,1.0);final indirect=diffuse==null?ambient*occlusion*c*(1-metallic):ambient*occlusion*environmentStrength*(diffuse[i]*(1-fenv)*c*(1-metallic)+(nv>0?reflected![i]*fenv:0));final surface=direct*visibility+indirect,t=transmitted;final weight=transmission*(1-metallic)*(1-f0);final mixed=t==null?surface:surface*(1-weight)+t[i]*c*environmentStrength*weight;return (255*toneDisplay(mixed+c*emission)).round();});
  }
  Offset project(List<double> p,Size size){final factor=perspective?distance/(distance-p[2]):1.0;return const MeshView().project([p[0]*factor,p[1]*factor,p[2]],size);}
}

/// Slot zero inherits the original document RGB and render material.
class MeshMaterial {
  MeshMaterial(List<int> rgb,{this.name,this.specular=0,this.roughness=.5,this.emission=0,this.unlit=false,this.pbr=false,this.metallic=0,this.occlusion=1,this.opacity=1,this.ior=1.5,this.transmission=0,this.texture,this.ormMap,this.normalMap,this.normalStrength=1,this.shaderGraph}):rgb=List.unmodifiable(rgb);
  final String? name;
  final List<int> rgb;
  final MeshTexture? texture,ormMap,normalMap;
  final MeshShaderGraph? shaderGraph;
  final double normalStrength;
  final double specular,roughness,emission,metallic,occlusion,opacity,ior,transmission;
  final bool unlit,pbr;
  factory MeshMaterial.parse(Object? raw){
    if(raw is! Map||!raw.keys.every((k)=>['name','rgb','specular','roughness','emission','unlit','texture','pbr','metallic','occlusion','opacity','ior','transmission','orm_map','normal_map','normal_strength','shader_graph'].contains(k))||!['rgb','specular','roughness','emission','unlit'].every(raw.containsKey)||raw['unlit'] is! bool||(raw.containsKey('pbr')&&raw['pbr'] is! bool))throw const FormatException('AVSM 材質不正');
    final name=raw['name'];
    if(raw.containsKey('name')&&(name is! String||name.trim()!=name||name.isEmpty||utf8.encode(name).length>128||
       name.runes.any((c)=>c<32||c>=127&&c<=159)))throw const FormatException('AVSM 材質名不正');
    final rgb=raw['rgb'];if(rgb is! List||rgb.length!=3||rgb.any((x)=>x is! int||x<0||x>255))throw const FormatException('AVSM 材質色不正');
    double unit(String k){final v=raw[k];if(v is! num||!v.isFinite||v<0||v>1)throw const FormatException('AVSM 材質範囲不正');return v.toDouble();}
    double opticalIor(Object? v){if(v is! num||!v.isFinite||v<1||v>2.5)throw const FormatException('AVSM IOR範囲不正');return v.toDouble();}
    final normal=raw.containsKey('normal_map')?MeshTexture.parse(raw['normal_map']):null;final strength=raw.containsKey('normal_strength')?raw['normal_strength']:1;
    if(strength is! num||!strength.isFinite||strength<0||strength>2||(normal==null&&strength!=1))throw const FormatException('AVSM 法線強度不正');
    return MeshMaterial(rgb.cast<int>(),name:name as String?,specular:unit('specular'),roughness:unit('roughness'),emission:unit('emission'),unlit:raw['unlit'] as bool,pbr:raw['pbr']==true,metallic:raw.containsKey('metallic')?unit('metallic'):0,occlusion:raw.containsKey('occlusion')?unit('occlusion'):1,opacity:raw.containsKey('opacity')?unit('opacity'):1,ior:raw.containsKey('ior')?opticalIor(raw['ior']):1.5,transmission:raw.containsKey('transmission')?unit('transmission'):0,texture:raw.containsKey('texture')?MeshTexture.parse(raw['texture']):null,ormMap:raw.containsKey('orm_map')?MeshTexture.parse(raw['orm_map']):null,normalMap:normal,normalStrength:strength.toDouble(),shaderGraph:raw.containsKey('shader_graph')?MeshShaderGraph.parse(raw['shader_graph']):null);
  }
  Json toJson()=>{if(name!=null)'name':name,'rgb':rgb,'specular':specular,'roughness':roughness,'emission':emission,'unlit':unlit,if(pbr)'pbr':true,if(metallic!=0)'metallic':metallic,if(occlusion!=1)'occlusion':occlusion,if(opacity!=1)'opacity':opacity,if(ior!=1.5)'ior':ior,if(transmission!=0)'transmission':transmission,if(texture!=null)'texture':texture!.toJson(),if(ormMap!=null)'orm_map':ormMap!.toJson(),if(normalMap!=null)'normal_map':normalMap!.toJson(),if(normalStrength!=1)'normal_strength':normalStrength,if(shaderGraph!=null)'shader_graph':shaderGraph!.toJson()};
  MeshMaterial edit({List<int>? rgb,double? specular,double? roughness,double? emission,bool? unlit,bool? pbr,double? metallic,double? occlusion,double? opacity,double? ior,double? transmission})=>MeshMaterial(rgb??this.rgb,name:name,specular:specular??this.specular,roughness:roughness??this.roughness,emission:emission??this.emission,unlit:unlit??this.unlit,pbr:pbr??this.pbr,metallic:metallic??this.metallic,occlusion:occlusion??this.occlusion,opacity:opacity??this.opacity,ior:ior??this.ior,transmission:transmission??this.transmission,texture:texture,ormMap:ormMap,normalMap:normalMap,normalStrength:normalStrength,shaderGraph:shaderGraph);
  MeshMaterial withTexture(MeshTexture? value)=>MeshMaterial(rgb,name:name,specular:specular,roughness:roughness,emission:emission,unlit:unlit,pbr:pbr,metallic:metallic,occlusion:occlusion,opacity:opacity,ior:ior,transmission:transmission,texture:value,ormMap:ormMap,normalMap:normalMap,normalStrength:normalStrength,shaderGraph:shaderGraph);
  MeshMaterial named845(String value)=>MeshMaterial.parse({...toJson(),'name':value.trim()});
  MeshRenderSettings apply(MeshRenderSettings r)=>r.edit(specular:specular,roughness:roughness,emission:emission,unlit:unlit,pbr:pbr,metallic:metallic,occlusion:occlusion,opacity:opacity,ior:ior,transmission:transmission);
  Color get color=>Color.fromARGB(255,rgb[0],rgb[1],rgb[2]);
}
/// Indexed triangle mesh. Schema 1 uses a preset; schema 2 persists edited geometry.
/// Single non-destructive displacement stage. Height pixels are linear data, not sRGB.
class MeshDisplacement {
  const MeshDisplacement(this.image,{this.strength=.2,this.midpoint=.5,this.enabled=true});
  final MeshTexture image;
  final double strength,midpoint;
  final bool enabled;
  factory MeshDisplacement.parse(Object? raw){
    if(raw is! Map||raw.length!=4||!['image','strength','midpoint','enabled'].every(raw.containsKey))throw const FormatException('ディスプレイスメント形式不正');
    final a=raw['strength'],b=raw['midpoint'],e=raw['enabled'];
    if(a is! num||!a.isFinite||a.abs()>2||b is! num||!b.isFinite||b<0||b>1||e is! bool)throw const FormatException('ディスプレイスメント範囲不正');
    final image=MeshTexture.parse(raw['image']);if(image.width>256||image.height>256)throw const FormatException('高さ画像は256×256以下');
    return MeshDisplacement(image,strength:a.toDouble(),midpoint:b.toDouble(),enabled:e);
  }
  Json toJson()=>{'image':image.toJson(),'strength':strength,'midpoint':midpoint,'enabled':enabled};
  MeshDisplacement edit({double? strength,double? midpoint,bool? enabled})=>MeshDisplacement(image,strength:strength??this.strength,midpoint:midpoint??this.midpoint,enabled:enabled??this.enabled);
  List<List<double>> evaluate(List<List<double>> points,List<List<int>> faces,List<Offset> uv){
    if(!enabled||strength==0)return points;
    final n=List.generate(points.length,(_)=>[0.0,0.0,0.0]),h=List<double>.filled(points.length,0),w=List<double>.filled(points.length,0);
    for(var i=0;i<faces.length;i++){
      final face=faces[i],normal=MeshDocument.normal(points,face),area=math.sqrt(MeshDocument.dot(normal,normal));
      for(var j=0;j<3;j++){final k=face[j],rgb=image.sample(uv[3*i+j]);final height=(.2126*rgb[0]+.7152*rgb[1]+.0722*rgb[2])/255;
        for(var a=0;a<3;a++){n[k][a]+=normal[a];}h[k]+=area*height;w[k]+=area;}
    }
    final out=List.generate(points.length,(i){if(w[i]==0)return List<double>.of(points[i]);final len=math.sqrt(MeshDocument.dot(n[i],n[i]));if(len<=1e-6)throw const FormatException('頂点法線を計算できません');final d=(h[i]/w[i]-midpoint)*strength;return List.generate(3,(a)=>points[i][a]+n[i][a]/len*d);});
    if(out.expand((p)=>p).any((x)=>!x.isFinite||x.abs()>4))throw const FormatException('変形後の座標が範囲外です');
    for(final f in faces){final a=MeshDocument.normal(points,f),b=MeshDocument.normal(out,f);if(MeshDocument.dot(a,b)<=0||MeshDocument.dot(b,b)<=1e-12)throw const FormatException('面が反転・退化します。強度を下げてください');}
    return out;
  }
}

/// Bounded topology stages. Each stage retains face-corner UV and material provenance.
class MeshModifier {
  const MeshModifier(this.kind,{this.axis=0,this.offset=2.5,this.count=2,this.enabled=true,this.path,this.operand,this.graph849});
  final String kind;
  final int axis,count;
  final double offset;
  final bool enabled;
  final List<List<double>>? path;
  final MeshBooleanOperand? operand;
  final GeometryGraph849? graph849;
  factory MeshModifier.parse(Object? raw){
    if(raw is! Map||raw.length!=5+(raw.containsKey('path')?1:0)+(raw.containsKey('operand')?1:0)+(raw.containsKey('graph849')?1:0)||!['kind','axis','offset','count','enabled'].every(raw.containsKey))throw const FormatException('モディファイア形式不正');
    final k=raw['kind'],a=raw['axis'],o=raw['offset'],c=raw['count'],e=raw['enabled'];
    if(k is! String||!['mirror','array','subdivide','loop','catmull_clark','smooth','solidify','bevel_box','bevel_round_box','convex_bevel','curve_bend','curve_path','mesh_boolean','boolean_union','boolean_difference','boolean_intersection','weld_distance','decimate','geometry_nodes849'].contains(k)||a is! int||a<0||a>2||o is! num||!o.isFinite||o.abs()>8||c is! int||c<1||c>8||e is! bool||((k=='weld_distance'||k=='decimate')&&(o<.0001||o>1))||(k=='convex_bevel'&&(o<.001||o>1))||(k=='curve_bend'&&(o.abs()>.5||c!=1))||(k=='catmull_clark'&&(o<0||o>1||c>4))||(k=='mirror'&&o.abs()>4)||(k=='array'&&c>1&&o.abs()<1e-6)||(k=='smooth'&&(o<0||o>1))||((k=='solidify'||k=='bevel_box'||k=='bevel_round_box')&&(o<.01||o>1)))throw const FormatException('モディファイア設定範囲不正');
    if(k=='curve_path'&&(c!=1||o<.05||o>2||!raw.containsKey('path'))||k!='curve_path'&&raw.containsKey('path'))throw const FormatException('経路変形設定不正');
    if(k=='mesh_boolean'&&(o!=0||c!=1||!raw.containsKey('operand'))||k!='mesh_boolean'&&raw.containsKey('operand'))throw const FormatException('ブーリアン設定不正');
    if(k=='geometry_nodes849'&&(a!=0||o!=0||c!=1||!raw.containsKey('graph849'))||k!='geometry_nodes849'&&raw.containsKey('graph849'))throw const FormatException('Geometry Nodes: モディファイア設定');
    return MeshModifier(k,axis:a,offset:o.toDouble(),count:c,enabled:e,path:k=='curve_path'?MeshPathDeform.parse(raw['path']):null,operand:k=='mesh_boolean'?MeshBooleanOperand.parse(raw['operand']):null,graph849:k=='geometry_nodes849'?GeometryGraph849.parse(raw['graph849']):null);
  }
  Json toJson()=>{'kind':kind,'axis':axis,'offset':offset,'count':count,'enabled':enabled,if(path!=null)'path':path,if(operand!=null)'operand':operand!.toJson(),if(graph849!=null)'graph849':graph849!.toJson()};
  MeshModifier edit({int? axis,double? offset,int? count,bool? enabled,List<List<double>>? path,GeometryGraph849? graph849})=>MeshModifier(kind,axis:axis??this.axis,offset:offset??this.offset,count:count??this.count,enabled:enabled??this.enabled,path:path??this.path,operand:operand,graph849:graph849??this.graph849);
  String get label=>switch(kind){'geometry_nodes849'=>'ジオメトリノード','mirror'=>'ミラー','array'=>'配列','loop'=>'Loop サブディビジョン','catmull_clark'=>'Catmull–Clark サブディビジョン','smooth'=>'スムーズ','solidify'=>'ソリッド化','bevel_box'=>'ベベル（直方体）','bevel_round_box'=>'丸み付きベベル（直方体）','convex_bevel'=>'ベベル（凸多面体）','curve_bend'=>'円弧カーブ変形','curve_path'=>'カーブ経路変形','mesh_boolean'=>'非破壊凸多面体ブーリアン','boolean_union'=>'直方体 合成','boolean_difference'=>'直方体 差分','boolean_intersection'=>'直方体 交差','weld_distance'=>'距離で結合','decimate'=>'短辺ポリゴン削減',_=>'三角形細分化'};
  /// Exact box chamfer (StudioMeshFix61.BevelBox). Reject unsupported inputs rather than dropping UV/material assignments.
  (List<double>,List<double>) boxBounds(MeshDocument d){
    const invalid=FormatException('軸平行の基本直方体と外向き面が必要です');
    final vs=d.vertices,fs=d.faces;if(vs.length!=8||fs.length!=12)throw invalid;
    final lo=List.generate(3,(a)=>vs.map((p)=>p[a]).reduce(math.min)),hi=List.generate(3,(a)=>vs.map((p)=>p[a]).reduce(math.max));
    int bits(List<double> p,List<double> low,List<double> high){var b=0;for(var a=0;a<3;a++){if(p[a]==high[a]){b|=1<<a;}else if(p[a]!=low[a]){throw invalid;}}return b;}
    final ids=vs.map((p)=>bits(p,lo,hi)).toList();if(ids.toSet().length!=8)throw invalid;
    final base=MeshDocument.initial().edit(primitive:'cube'),baseIds=base.vertices.map((p)=>bits(p,[-1,-1,-1],[1,1,1])).toList();
    String key(List<List<int>> f,List<int> b)=>(f.map((t)=>(t.map((i)=>b[i]).toList()..sort()).join(',')).toList()..sort()).join(';');
    if(key(fs,ids)!=key(base.faces,baseIds))throw invalid;
    final center=List.generate(3,(a)=>(hi[a]+lo[a])*.5);
    for(final f in fs){if(MeshDocument.dot(MeshDocument.normal(vs,f),List.generate(3,(a)=>vs[f[0]][a]-center[a]))<=0)throw invalid;}
    return (lo,hi);
  }
  MeshDocument bevelBox(MeshDocument d,{int segments=1}){
    if(segments<1||segments>8)throw const FormatException('ベベル分割数の範囲外');
    final (lo,hi)=boxBounds(d);
    if(List.generate(3,(a)=>hi[a]-lo[a]).any((x)=>2*offset>=x))throw const FormatException('ベベル幅は最短辺の半分未満');
    final sideFaces=List<int>.filled(6,0),sideUv=List<List<Offset>>.generate(6,(_)=>List.filled(4,Offset.zero));
    for(var a=0;a<3;a++){for(var side=0;side<2;side++){final key=2*a+side,plane=side==0?lo[a]:hi[a],ids=[for(var i=0;i<d.faces.length;i++)if(d.faces[i].every((j)=>d.vertices[j][a]==plane))i];if(ids.length!=2||d.slotAt(ids[0])!=d.slotAt(ids[1]))throw const FormatException('ベベルには直方体の各側面で同じ材質が必要です');sideFaces[key]=ids[0];
      if(d.uv!=null){final u=(a+1)%3,w=(a+2)%3,corners=List<Offset?>.filled(4,null);for(final i in ids){for(var j=0;j<3;j++){final p=d.vertices[d.faces[i][j]],k=(p[u]==hi[u]?1:0)+(p[w]==hi[w]?2:0),value=d.uv![3*i+j],old=corners[k];if(old!=null&&((old.dx-value.dx).abs()>1e-8||(old.dy-value.dy).abs()>1e-8))throw const FormatException('側面内にUVシームがあります');corners[k]=value;}}final points=corners.map((p)=>p!).toList(),diff=points[1]+points[2]-points[0]-points[3];if(diff.dx.abs()>1e-8||diff.dy.abs()>1e-8)throw const FormatException('ベベルには側面のアフィンUVが必要です');sideUv[key]=points;}
    }}
    final slots=<int>[],coords=d.uv==null?null:<Offset>[];
    double sign(int c,int a)=>(c&(1<<a))!=0?1.0:-1.0;
    final v=<List<double>>[],f=<List<int>>[];
    final ids=<(int,int,int,int),int>{};
    for(var c=0;c<8;c++){final weights=segments==1?[[1,0,0],[0,1,0],[0,0,1]]:[for(var i=0;i<=segments;i++)for(var j=0;j<=segments-i;j++)[i,j,segments-i-j]];for(final w in weights){final length=math.sqrt(w.fold<int>(0,(sum,x)=>sum+x*x));ids[(c,w[0],w[1],w[2])]=v.length;v.add(List.generate(3,(a)=>w[a]==segments?(sign(c,a)>0?hi[a]:lo[a]):(sign(c,a)>0?hi[a]-offset:lo[a]+offset)+sign(c,a)*offset*w[a]/length));}}
    int vertex(int c,List<int> w)=>ids[(c,w[0],w[1],w[2])]!;
    int axisVertex(int c,int a)=>vertex(c,List.generate(3,(k)=>a==k?segments:0));
    void polygon(List<int> ids,List<double> n){
      final a=n.indexWhere((x)=>x!=0),side=2*a+(n[a]>0?1:0),uAxis=(a+1)%3,wAxis=(a+2)%3,uv=sideUv[side];
      final center=List.generate(3,(a)=>ids.fold<double>(0,(s,i)=>s+v[i][a])/ids.length);n=MeshUv.unit(n);final u=MeshUv.unit(MeshUv.cross(n,n[0].abs()<.8?[1,0,0]:[0,1,0])),w=MeshUv.cross(n,u);
      double angle(int i){final d=MeshUv.sub(v[i],center);return math.atan2(MeshUv.dot(d,w),MeshUv.dot(d,u));}
      ids.sort((a,b)=>angle(a).compareTo(angle(b)));final first=ids.indexOf(ids.reduce(math.min));ids=[...ids.skip(first),...ids.take(first)];for(var i=1;i<ids.length-1;i++){final face=[ids[0],ids[i],ids[i+1]];f.add(face);slots.add(d.slotAt(sideFaces[side]));if(coords!=null){for(final j in face){final x=((v[j][uAxis]-lo[uAxis])/(hi[uAxis]-lo[uAxis])).clamp(0.0,1.0).toDouble(),y=((v[j][wAxis]-lo[wAxis])/(hi[wAxis]-lo[wAxis])).clamp(0.0,1.0).toDouble();coords.add(uv[0]+(uv[1]-uv[0])*x+(uv[2]-uv[0])*y);}}}
    }
    for(var a=0;a<3;a++){for(final s in [-1.0,1.0]){final n=[0.0,0.0,0.0];n[a]=s;polygon([for(var c=0;c<8;c++)if(sign(c,a)==s)axisVertex(c,a)],n);}}
    for(var a=0;a<3;a++){for(var b=a+1;b<3;b++){for(final sa in [-1.0,1.0]){for(final sb in [-1.0,1.0]){final n=[0.0,0.0,0.0];n[a]=sa;n[b]=sb;for(var t=0;t<segments;t++){final w=[0,0,0];w[a]=segments-t;w[b]=t;final next=List<int>.of(w);next[a]--;next[b]++;polygon([for(var c=0;c<8;c++)if(sign(c,a)==sa&&sign(c,b)==sb)...[vertex(c,w),vertex(c,next)]],n);}}}}}
    for(var c=0;c<8;c++){final n=List.generate(3,(a)=>sign(c,a));int point(int i,int j)=>vertex(c,[i,j,segments-i-j]);for(var i=0;i<segments;i++){for(var j=0;j<segments-i;j++){polygon([point(i,j),point(i+1,j),point(i,j+1)],n);if(i+j+1<segments)polygon([point(i+1,j),point(i+1,j+1),point(i,j+1)],n);}}}
    return d.geometry(v,f,assignments:slots,uvMapping:coords);
  }
  MeshDocument booleanBox(MeshDocument d){
    final (lo,hi)=boxBounds(d);
    if(d.uv!=null||List.generate(d.faces.length,d.slotAt).toSet().length!=1)throw const FormatException('直方体ブーリアンは単一材質・UVなし限定です');
    final center=List.generate(3,(a)=>(lo[a]+hi[a])*.5+(a==axis?offset:0.0)),half=count*.25,low=center.map((x)=>x-half).toList(),high=center.map((x)=>x+half).toList();
    if([...low,...high].any((x)=>x< -4||x>4))throw const FormatException('演算用直方体が座標範囲外です');
    final q=List.generate(3,(a)=><double>{lo[a],hi[a],low[a],high[a]}.toList()..sort());
    for(final v in q){for(var i=1;i<v.length;i++){if(v[i]-v[i-1]<.002)throw const FormatException('演算境界が近すぎます');}}
    final n=q.map((v)=>v.length-1).toList();
    bool inside(List<int> p,List<double> l,List<double> h)=>List.generate(3,(a)=>q[a][p[a]]>=l[a]&&q[a][p[a]+1]<=h[a]).every((x)=>x);
    bool filled(List<int> p){for(var a=0;a<3;a++){if(p[a]<0||p[a]>=n[a])return false;}final a=inside(p,lo,hi),b=inside(p,low,high);return kind=='boolean_union'?a||b:kind=='boolean_difference'?a&&!b:a&&b;}
    final v=<List<double>>[],f=<List<int>>[],ids=<(int,int,int),int>{};
    for(var x=0;x<n[0];x++){for(var y=0;y<n[1];y++){for(var z=0;z<n[2];z++){final p=[x,y,z];if(!filled(p))continue;for(var a=0;a<3;a++){for(final sign in [-1,1]){final adjacent=List<int>.of(p);adjacent[a]+=sign;if(filled(adjacent))continue;final u=(a+1)%3,w=(a+2)%3,face=<int>[];for(final (du,dw) in [(0,0),(1,0),(1,1),(0,1)]){final k=List<int>.of(p);k[a]+=sign>0?1:0;k[u]+=du;k[w]+=dw;face.add(ids.putIfAbsent((k[0],k[1],k[2]),(){final id=v.length;v.add(List.generate(3,(j)=>q[j][k[j]]));return id;}));}final r=sign<0?face.reversed.toList():face;f.addAll([[r[0],r[1],r[2]],[r[0],r[2],r[3]]]);}}}}}
    if(f.isEmpty)throw const FormatException('ブーリアン結果が空です');
    final edges=<(int,int),List<int>>{},links=List.generate(v.length,(_)=><(int,int)>[]);for(final t in f){for(var i=0;i<3;i++){final a=t[i],b=t[(i+1)%3],c=t[(i+2)%3];edges.putIfAbsent(a<b?(a,b):(b,a),()=>[]).add(a<b?1:-1);links[a].add((b,c));}}
    if(edges.values.any((e)=>e.length!=2||e[0]+e[1]!=0))throw const FormatException('非多様体の辺が発生しました');for(final link in links){final seen=<int>{link.first.$1};while(true){final before=seen.length;for(final (a,b) in link){if(seen.contains(a))seen.add(b);if(seen.contains(b))seen.add(a);}if(before==seen.length)break;}if(link.any((e)=>!seen.contains(e.$1)||!seen.contains(e.$2)))throw const FormatException('非多様体の頂点が発生しました');}
    return d.geometry(v,f,assignments:List.filled(f.length,d.slotAt(0)));
  }
  MeshDocument evaluate(MeshDocument d){
    if(!enabled)return d;
    if(kind=='geometry_nodes849')return graph849!.evaluate(d);
    if(kind=='catmull_clark')return MeshCatmullClark.evaluate(d,offset,count);
    if(kind=='convex_bevel')return MeshConvexBevel.modifier(d,axis,offset,count);
    if(kind=='curve_bend')return MeshCurveTube.bend(d,axis,offset);
    if(kind=='curve_path')return MeshPathDeform.evaluate(d,axis,offset,path!);
    if(!d.weights.isEmpty&&kind!='smooth')throw const FormatException('属性継承未対応のモディファイアです。クリース・ウェイトを先に解除してください');
    if(kind=='mesh_boolean')return operand!.evaluate(d,axis);
    if(kind=='weld_distance')return d.weldDistance({for(var i=0;i<d.vertices.length;i++)i},offset);
    if(kind=='decimate')return d.decimate(offset,count*16);
    if(kind=='bevel_box')return bevelBox(d);
    if(kind=='bevel_round_box')return bevelBox(d,segments:count);
    if(kind.startsWith('boolean_'))return booleanBox(d);
    final v=d.vertices.map((p)=>List<double>.of(p)).toList(),f=<List<int>>[],slots=<int>[],coords=d.uv==null?null:<Offset>[];
    void add(List<int> ids,int src,List<Offset>? uv){
      if(f.length>=MeshDocument.maxFaces)throw const FormatException('評価後の面数上限');
      f.add(ids);slots.add(d.slotAt(src));if(coords!=null)coords.addAll(uv!);
    }
    List<Offset>? uvAt(int i)=>d.uv?.sublist(3*i,3*i+3);
    int vertex(List<double> p){if(v.length>=MeshDocument.maxVertices)throw const FormatException('評価後の頂点数上限');v.add(p);return v.length-1;}
    // Directed incidence is also used to reject inconsistent/non-manifold edges.
    final incidence=<(int,int),List<(int,int,int,int)>>{};
    final neighbours=List.generate(v.length,(_)=><int>{}),boundary=List.generate(v.length,(_)=><int>{});
    if(['loop','smooth','solidify'].contains(kind)){
      for(var i=0;i<d.faces.length;i++){final t=d.faces[i];for(var j=0;j<3;j++){
        final a=t[j],b=t[(j+1)%3],c=t[(j+2)%3];neighbours[a].add(b);neighbours[b].add(a);
        incidence.putIfAbsent(a<b?(a,b):(b,a),()=>[]).add((a,b,c,i));
      }}
      for(final e in incidence.values){if(e.length>2||(e.length==2&&e[0].$1==e[1].$1))throw const FormatException('非多様体または面方向不一致');if(e.length==1){boundary[e[0].$1].add(e[0].$2);boundary[e[0].$2].add(e[0].$1);}}
      if(boundary.any((n)=>n.isNotEmpty&&n.length!=2))throw const FormatException('境界が分岐しています');
    }
    void checkMove(List<List<double>> before,List<List<double>> after){
      for(final t in d.faces){final a=MeshDocument.normal(before,t),b=MeshDocument.normal(after,t);if(MeshDocument.dot(a,b)<=0||MeshDocument.dot(b,b)<=1e-12)throw const FormatException('変形で面が反転・退化します');}
    }
    if(kind=='smooth'){
      for(var pass=0;pass<count;pass++){
        final before=v.map((p)=>List<double>.of(p)).toList();
        for(var i=0;i<v.length;i++){final n=neighbours[i];if(n.isEmpty||boundary[i].isNotEmpty)continue;
          v[i]=List.generate(3,(a)=>before[i][a]*(1-offset)+offset*(n.toList()..sort()).fold<double>(0,(sum,j)=>sum+before[j][a])/n.length);}
        checkMove(before,v);
      }
      return d.geometry(v,d.faces);
    }
    if(kind=='solidify'){
      if(!incidence.values.any((e)=>e.length==1))throw const FormatException('ソリッド化は開いた面に対応します');
      final normals=List.generate(v.length,(_)=>[0.0,0.0,0.0]);
      for(final t in d.faces){final n=MeshDocument.normal(d.vertices,t);for(final i in t){for(var a=0;a<3;a++){normals[i][a]+=n[a];}}}
      final back=<List<double>>[];
      for(var i=0;i<d.vertices.length;i++){final p=d.vertices[i],n=normals[i],len=math.sqrt(MeshDocument.dot(n,n));if(len<=1e-12)throw const FormatException('厚み方向を計算できません');
        v[i]=List.generate(3,(a)=>p[a]+n[a]/len*offset*.5);back.add(List.generate(3,(a)=>p[a]-n[a]/len*offset*.5));}
      checkMove(d.vertices,v);checkMove(d.vertices,back);final size=v.length;for(final p in back){vertex(p);}
      for(var i=0;i<d.faces.length;i++){final t=d.faces[i],u=uvAt(i);add(t,i,u);add([t[0]+size,t[2]+size,t[1]+size],i,u==null?null:[u[0],u[2],u[1]]);}
      for(final e in incidence.values){if(e.length!=1)continue;final (a,b,_,i)=e.single;
        add([b,a,a+size],i,const [Offset(1,1),Offset(0,1),Offset.zero]);add([b,a+size,b+size],i,const [Offset(1,1),Offset.zero,Offset(1,0)]);}
      return d.geometry(v,f,assignments:slots,uvMapping:coords);
    }
    if(kind=='loop'){
      // Loop surface subdivision on the original triangular topology, one level per stage.
      for(var i=0;i<v.length;i++){final p=d.vertices[i],n=neighbours[i],rim=boundary[i];if(n.isEmpty)continue;
        if(rim.isNotEmpty){v[i]=List.generate(3,(a)=>.75*p[a]+.125*(rim.toList()..sort()).fold<double>(0,(s,j)=>s+d.vertices[j][a]));}
        else{final k=n.length;if(k<3)throw const FormatException('Loop 頂点の接続不正');final beta=((.625-math.pow(.375+.25*math.cos(2*math.pi/k),2))/k).toDouble();
          v[i]=List.generate(3,(a)=>(1-k*beta)*p[a]+beta*(n.toList()..sort()).fold<double>(0,(s,j)=>s+d.vertices[j][a]));}
      }
    }
    if(kind=='mirror'){
      final map=List<int>.generate(d.vertices.length,(i){final p=d.vertices[i];if(p[axis]==offset)return i;final q=List<double>.of(p);q[axis]=2*offset-p[axis];return vertex(q);});
      for(var i=0;i<d.faces.length;i++)add(d.faces[i],i,uvAt(i));
      for(var i=0;i<d.faces.length;i++){final t=d.faces[i],u=uvAt(i);if(t.every((j)=>map[j]==j))continue;add([map[t[0]],map[t[2]],map[t[1]]],i,u==null?null:[u[0],u[2],u[1]]);}
    }else if(kind=='array'){
      for(var copy=0;copy<count;copy++){
        final start=copy*d.vertices.length;
        if(copy>0){for(final p in d.vertices){final q=List<double>.of(p);q[axis]+=copy*offset;vertex(q);}}
        for(var i=0;i<d.faces.length;i++)add(d.faces[i].map((j)=>j+start).toList(),i,uvAt(i));
      }
    }else{
      final edges=<(int,int),int>{};
      int mid(int a,int b)=>edges.putIfAbsent(a<b?(a,b):(b,a),(){
        final e=incidence[a<b?(a,b):(b,a)];return vertex(List.generate(3,(i)=>kind=='loop'&&e!=null&&e.length==2 ? .375*(d.vertices[a][i]+d.vertices[b][i])+.125*(d.vertices[e[0].$3][i]+d.vertices[e[1].$3][i]):(d.vertices[a][i]+d.vertices[b][i])*.5));});
      for(var i=0;i<d.faces.length;i++){
        final t=d.faces[i],a=t[0],b=t[1],c=t[2],ab=mid(a,b),bc=mid(b,c),ca=mid(c,a),u=uvAt(i);
        final children=[[a,ab,ca],[ab,b,bc],[ca,bc,c],[ab,bc,ca]];
        final local=u==null?null:[u[0],u[1],u[2],(u[0]+u[1])*.5,(u[1]+u[2])*.5,(u[2]+u[0])*.5];
        const indices=[[0,3,5],[3,1,4],[5,4,2],[3,4,5]];
        for(var j=0;j<4;j++){if(kind=='loop'&&MeshDocument.dot(MeshDocument.normal(d.vertices,t),MeshDocument.normal(v,children[j]))<=0)throw const FormatException('Loop 面が反転します');add(children[j],i,local==null?null:indices[j].map((k)=>local[k]).toList());}
      }
    }
    return d.geometry(v,f,assignments:slots,uvMapping:coords);
  }
}

class MeshDocument {
  MeshDocument(this.primitive,List<double> rotation,List<double> scale,List<int> rgb,{List<List<double>>? vertices,List<List<int>>? faces,this.render,this.smoothAngle=0,this.sculptMask898=const [],List<MeshMaterial> slots=const [],List<int> faceSlots=const [],List<Offset>? uv,this.texture,this.normalMap,this.normalStrength=1,this.ormMap,this.environment,this.shaderGraph,this.displacement,List<MeshModifier> modifiers=const [],List<List<int>>? logicalFaces,this.weights=const MeshWeights(),this.curveRecipe,this.armature,this.skin,this.shapeKeys852=const [],Set<(int,int)> uvSeams=const {}}):uvSeams=Set.unmodifiable(uvSeams),logicalFaces=logicalFaces==null?null:List.unmodifiable(logicalFaces.map((g)=>List<int>.unmodifiable(g))),modifiers=List.unmodifiable(modifiers),uv=uv==null?null:List.unmodifiable(uv),slots=List.unmodifiable(slots),faceSlots=List.unmodifiable(faceSlots),rotation=List.unmodifiable(rotation),scale=List.unmodifiable(scale),rgb=List.unmodifiable(rgb),_vertices=vertices==null?null:List.unmodifiable(vertices.map((v)=>List<double>.unmodifiable(v))),_faces=faces==null?null:List.unmodifiable(faces.map((f)=>List<int>.unmodifiable(f)));
  final MeshArmature? armature;
  final MeshSkin? skin;
  final List<MeshShapeKey852> shapeKeys852;
  bool get canUseShapeKeys852=>displacement==null&&curveRecipe==null;
  bool get hasDeformation855=>skin!=null||shapeKeys852.isNotEmpty;
  bool get canBind855=>displacement==null&&curveRecipe==null;
  MeshDocument withSkin(MeshSkin? value){final j=toJson()..remove('skin');if(value!=null)j['skin']=value.toJson();return MeshDocument.parse(j);}
  String editSkinGuard(String? primitive){if(primitive!=null&&shapeKeys852.isNotEmpty)throw const FormatException('先にシェイプキーを削除してください');if(primitive!=null&&skin!=null)throw const FormatException('先にスキンを解除してください');return primitive??this.primitive;}
  MeshDocument withArmature(MeshArmature rig){if(skin!=null)throw const FormatException('先にスキンを解除してください');final j=toJson()..remove('armature');if(rig.joints.isNotEmpty)j['armature']=rig.toJson();return MeshDocument.parse(j);}
  final Set<(int,int)> uvSeams;
  List<Offset> defaultUv()=>uvSeams.isEmpty?MeshUv.unwrap(vertices,faces):MeshUv.unwrapSeams(vertices,faces,uvSeams);
  MeshDocument withUvSeams(Set<(int,int)> marks){final j=toJson()..remove('uv_seams');if(marks.isNotEmpty){j['uv_seams']=MeshUv.seamJson(marks);j.remove('curve_recipe');}return MeshDocument.parse(j);}
  MeshDocument markUvSeams(Set<int> selected,bool add){if(selected.isEmpty)throw const FormatException('辺を選択してください');final marks=Set<(int,int)>.of(uvSeams),all=edges;for(final i in selected){if(i<0||i>=all.length)throw const FormatException('辺選択不正');final e=all[i];final k=MeshUv.edgeKey(e[0],e[1]);if(add){marks.add(k);}else{marks.remove(k);}}return withUvSeams(marks);}
  final List<List<int>>? logicalFaces;
  final MeshWeights weights;
  final MeshCurveRecipe? curveRecipe;
  MeshDocument withoutCurveRecipe()=>curveRecipe==null?this:MeshDocument.parse(toJson()..remove('curve_recipe'));
  MeshDocument withWeights(MeshWeights value){final j=toJson()..remove('mesh_weights')..remove('curve_recipe');if(!value.isEmpty)j['mesh_weights']=value.toJson();return MeshDocument.parse(j);}
  late final MeshLogicalTopology logicalTopology=MeshLogicalTopology(this);
  static const maxVertices=4096,maxFaces=8192;
  static const maxBytes=16*1024*1024,maxTexturePixels=2*1024*1024;
  final String primitive;
  final List<Offset>? uv;
  final MeshTexture? texture;
  final MeshTexture? normalMap,ormMap;
  final MeshEnvironment? environment;
  final MeshDisplacement? displacement;
  final List<MeshModifier> modifiers;
  bool get hasModifiers=>displacement!=null||modifiers.isNotEmpty;
  int get displacementPixels=>displacement==null?0:displacement!.image.width*displacement!.image.height;
  late final List<List<double>> displacedVertices=displacement?.evaluate(vertices,faces,uv!)??vertices;
  MeshDocument withDisplacement(MeshDisplacement? value){final j=toJson()..remove('displacement');if(value!=null){j['displacement']=value.toJson();if(uv==null)j['uv']=MeshUv.json(defaultUv());}return MeshDocument.parse(j);}
  /// Evaluated copy for rendering or explicit destructive Apply. Base data stays unchanged.
  MeshDocument withModifiers(List<MeshModifier> value){final j=toJson()..remove('modifiers');if(value.isNotEmpty)j['modifiers']=value.map((m)=>m.toJson()).toList();return MeshDocument.parse(j);}
  MeshDocument _baseWithoutModifiers()=>MeshDocument.parse(toJson()..remove('modifiers')..remove('displacement'));
  // Let editor helpers address original vertex indices while the preview runs the full stack.
  MeshDocument shapeBasis855()=>MeshDocument.parse(toJson()..remove('shape_keys852')..remove('skin')..remove('modifiers')..remove('displacement'));
  MeshDocument boundPreview855([int? us]){
    if(!hasDeformation855)return hasModifiers?_baseWithoutModifiers():this;
    final shaped=shapeKeys852.isEmpty?vertices:mixShapes852(us);
    final posed=skin?.at857(us).deform(this,points:shaped)??shaped;
    return shapeBasis855().geometry(posed,faces);
  }
  late final MeshDocument evaluated=evaluate855();
  MeshDocument evaluate855([int? us]){
    if(!hasDeformation855&&!hasModifiers)return this;
    var d=boundPreview855(us);
    if(displacement!=null&&displacement!.enabled&&displacement!.strength!=0)d=d.geometry(displacedVertices,faces);
    for(final m in modifiers){d=m.evaluate(d);}return d;
  }
  MeshDocument applyDisplacement(){if(displacement==null||!displacement!.enabled)throw const FormatException('ディスプレイスメントを有効にしてください');return _baseWithoutModifiers().geometry(displacedVertices,faces).withModifiers(modifiers);}
  MeshDocument applyFirstModifier(){
    if(hasDeformation855)throw const FormatException('シェイプキー／アーマチュアを保持するため、後段モディファイアは非破壊で使用してください');
    if(displacement!=null)throw const FormatException('先にディスプレイスメントを適用または解除してください');
    if(modifiers.isEmpty||!modifiers.first.enabled)throw const FormatException('先頭モディファイアを有効にしてください');
    return modifiers.first.evaluate(_baseWithoutModifiers()).withModifiers(modifiers.skip(1).toList());
  }

  final MeshShaderGraph? shaderGraph;
  MeshDocument withEnvironment(MeshEnvironment? value){final j=toJson()..remove('environment');if(value!=null)j['environment']=value.toJson();return MeshDocument.parse(j);}
  final double normalStrength;
  bool get hasShaderGraph=>shaderGraph!=null||slots.any((m)=>m.shaderGraph!=null);
  bool get hasOptics=>renderSettings.opacity!=1||renderSettings.ior!=1.5||renderSettings.transmission!=0||slots.any((m)=>m.opacity!=1||m.ior!=1.5||m.transmission!=0);
  bool get hasDataMaps=>normalMap!=null||ormMap!=null||slots.any((m)=>m.normalMap!=null||m.ormMap!=null);
  bool get hasLiveGraph=>shaderGraph?.live==true||slots.any((m)=>m.shaderGraph?.live==true);
  bool get hasTextures=>hasLiveGraph||hasDataMaps||texture!=null||slots.any((m)=>m.texture!=null);
  MeshTexture? ownNormal(int slot)=>slot==0?normalMap:slots[slot-1].normalMap;
  double ownNormalStrength(int slot)=>slot==0?normalStrength:slots[slot-1].normalStrength;
  MeshTexture? normalAt(int face)=>materialAt(face)?.normalMap??normalMap;
  double normalStrengthAt(int face)=>materialAt(face)?.normalMap!=null?materialAt(face)!.normalStrength:normalStrength;
  MeshTexture? ownOrm(int slot)=>slot==0?ormMap:slots[slot-1].ormMap;
  MeshTexture? ormAt(int face)=>ownOrm(slotAt(face));
  MeshDocument withNormalMap(MeshTexture? map,{double strength=1,int slot=0})=>_withDataMap('normal_map',map,slot,strength:strength);
  MeshDocument withOrmMap(MeshTexture? map,{int slot=0})=>_withDataMap('orm_map',map,slot);
  MeshDocument _withDataMap(String key,MeshTexture? map,int slot,{double strength=1}){
    if(slot<0||slot>slots.length)throw const FormatException('材質選択不正');
    final j=toJson();final target=slot==0?j:slots[slot-1].toJson();
    target.remove(key);if(key=='normal_map')target.remove('normal_strength');
    if(map!=null){target[key]=map.toJson();if(key=='normal_map'&&strength!=1)target['normal_strength']=strength;
      if(key=='orm_map'){if(slot==0){j['render']=renderSettings.edit(pbr:true).toJson();}else{target['pbr']=true;}}
      if(uv==null)j['uv']=MeshUv.json(defaultUv());}
    if(slot!=0){final next=slots.map((m)=>m.toJson()).toList();next[slot-1]=target;j['palette']={'slots':next,'faces':faceSlots};}
    return MeshDocument.parse(j);
  }
  MeshTexture? ownTexture(int slot)=>slot==0?texture:slots[slot-1].texture;
  int textureSlotAt(int face){final slot=slotAt(face);return ownTexture(slot)!=null?slot:0;}
  Map<int,MeshTexture> get textureMaps=>{if(texture!=null)0:texture!,for(var i=0;i<slots.length;i++)if(slots[i].texture!=null)i+1:slots[i].texture!};
  int get graphImagePixels=>(shaderGraph?.imagePixels??0)+slots.fold<int>(0,(sum,m)=>sum+(m.shaderGraph?.imagePixels??0));
  int get texturePixels=>displacementPixels+graphImagePixels+textureMaps.values.fold<int>(0,(s,t)=>s+t.width*t.height)+[normalMap,ormMap,for(final m in slots)...[m.normalMap,m.ormMap]].whereType<MeshTexture>().fold<int>(0,(s,t)=>s+t.width*t.height);
  MeshDocument withTexture(MeshTexture? value,{int slot=0}){if(slot<0||slot>slots.length)throw const FormatException('材質選択不正');final j=toJson();if(slot==0){j.remove('texture');if(value!=null)j['texture']=value.toJson();}else{final next=List<MeshMaterial>.of(slots);next[slot-1]=next[slot-1].withTexture(value);j['palette']={'slots':next.map((m)=>m.toJson()).toList(),'faces':faceSlots};}if(value!=null&&uv==null)j['uv']=MeshUv.json(defaultUv());return MeshDocument.parse(j);}
  MeshDocument withUv(List<Offset>? points){final j=toJson()..remove('uv')..remove('curve_recipe');if(points!=null){j['uv']=MeshUv.json(points);}else if(hasTextures||displacement!=null){throw const FormatException('先にテクスチャを解除してください');}return MeshDocument.parse(j);}
  final List<MeshMaterial> slots;
  final List<int> faceSlots;
  int slotAt(int face)=>faceSlots.isEmpty?0:faceSlots[face];
  MeshMaterial? materialAt(int face)=>slotAt(face)==0?null:slots[slotAt(face)-1];
  MeshDocument withPalette(List<MeshMaterial> values,List<int> assignment){final j=toJson();if(values.length<slots.length||assignment.length!=faces.length||List.generate(assignment.length,(i)=>i).any((i)=>i>=faces.length||assignment[i]!=slotAt(i)))j.remove('curve_recipe');j['palette']={'slots':values.map((m)=>m.toJson()).toList(),'faces':assignment};return MeshDocument.parse(j);}
  final MeshRenderSettings? render;
  final double smoothAngle;
  final List<double> sculptMask898;
  List<double> get editableMask898=>sculptMask898.isEmpty?List<double>.filled(vertices.length,0):sculptMask898;
  MeshDocument withSculptMask898(List<double> mask){
    if(mask.length!=vertices.length||mask.any((v)=>!v.isFinite||v<0||v>1))throw const FormatException('Invalid sculpt mask');
    final json=toJson()..remove('sculpt_mask898');
    if(mask.any((v)=>v>0))json['sculpt_mask898']=mask;
    return MeshDocument.parse(json);
  }
  MeshRenderSettings get renderSettings=>render??const MeshRenderSettings();
  MeshDocument withRender(MeshRenderSettings? value)=>MeshDocument(primitive,rotation,scale,rgb,vertices:_vertices,faces:_faces,render:value,smoothAngle:smoothAngle,sculptMask898:sculptMask898,slots:slots,faceSlots:faceSlots,uv:uv,texture:texture,normalMap:normalMap,normalStrength:normalStrength,ormMap:ormMap,environment:environment,shaderGraph:shaderGraph,displacement:displacement,modifiers:modifiers,logicalFaces:logicalFaces,weights:weights,curveRecipe:curveRecipe,uvSeams:uvSeams,armature:armature,skin:skin,shapeKeys852:shapeKeys852);
  final List<double> rotation,scale;
  final List<int> rgb;
  final List<List<double>>? _vertices;
  final List<List<int>>? _faces;
  bool get custom=>_vertices!=null;
  factory MeshDocument.initial()=>MeshDocument('cube',[25,35,0],[1,1,1],[156,105,215]);
  factory MeshDocument.parse(Object? raw){
    if(raw is Map&&(raw.containsKey('gltf_actions867')||raw.containsKey('action_nla868')))raw=Map.of(raw)..remove('gltf_actions867')..remove('action_nla868');
    if(raw is! Map||raw['schema'] is! int||![1,2].contains(raw['schema'])||!['cube','pyramid','cylinder','sphere'].contains(raw['primitive']))throw const FormatException('AVSM形式不正');
    final custom=raw['schema']==2;
    if(raw.length!=(custom?7:5)+(raw.containsKey('render')?1:0)+(raw.containsKey('palette')?1:0)+(raw.containsKey('smooth_angle')?1:0)+(raw.containsKey('sculpt_mask898')?1:0)+(raw.containsKey('uv')?1:0)+(raw.containsKey('texture')?1:0)+(raw.containsKey('normal_map')?1:0)+(raw.containsKey('normal_strength')?1:0)+(raw.containsKey('orm_map')?1:0)+(raw.containsKey('environment')?1:0)+(raw.containsKey('shader_graph')?1:0)+(raw.containsKey('displacement')?1:0)+(raw.containsKey('modifiers')?1:0)+(raw.containsKey('logical_faces')?1:0)+(raw.containsKey('mesh_weights')?1:0)+(raw.containsKey('curve_recipe')?1:0)+(raw.containsKey('uv_seams')?1:0)+(raw.containsKey('armature')?1:0)+(raw.containsKey('skin')?1:0)+(raw.containsKey('shape_keys852')?1:0)||!raw.keys.every((k)=>['schema','primitive','rotation','scale','rgb','render','palette','smooth_angle','sculpt_mask898','uv','texture','normal_map','normal_strength','orm_map','environment','shader_graph','displacement','modifiers','logical_faces','mesh_weights','curve_recipe','uv_seams','armature','skin','shape_keys852',if(custom)...['vertices','faces']].contains(k)))throw const FormatException('AVSM項目不正');
    List<double> triple(Object? v,double lo,double hi){if(v is! List||v.length!=3||v.any((x)=>x is! num||!x.isFinite||x<lo||x>hi))throw const FormatException('AVSM座標範囲不正');return v.map((x)=>(x as num).toDouble()).toList();}
    final rgb=raw['rgb'];if(rgb is! List||rgb.length!=3||rgb.any((x)=>x is! int||x<0||x>255))throw const FormatException('AVSM色不正');
    List<List<double>>? vertices;List<List<int>>? faces;
    if(custom){final vs=raw['vertices'],fs=raw['faces'];if(vs is! List||vs.length<3||vs.length>maxVertices||fs is! List||fs.isEmpty||fs.length>maxFaces)throw const FormatException('AVSMメッシュ上限');
      final points=vs.map((v)=>triple(v,-4,4)).toList();vertices=points;
      faces=fs.map((f){if(f is! List||f.length!=3||f.any((i)=>i is! int||i<0||i>=points.length)||f.toSet().length!=3)throw const FormatException('AVSM面インデックス不正');final ids=f.cast<int>();final n=normal(points,ids);if(n.fold<double>(0,(s,x)=>s+x*x)<=1e-12)throw const FormatException('面が退化します');return ids;}).toList();
    }
    final slots=<MeshMaterial>[],assignment=<int>[];
    if(raw.containsKey('palette')){final p=raw['palette'];if(p is! Map||p.length!=2||p['slots'] is! List||p['faces'] is! List)throw const FormatException('AVSM 材質スロット不正');final ms=p['slots'] as List,fs=p['faces'] as List;final count=custom?faces!.length:(switch(raw['primitive']){'cube'=>12,'pyramid'=>6,'cylinder'=>48,_=>120});if(ms.isEmpty||ms.length>15||fs.length!=count||fs.any((i)=>i is! int||i<0||i>ms.length))throw const FormatException('AVSM 面材質割当不正');slots.addAll(ms.map(MeshMaterial.parse));assignment.addAll(fs.cast<int>());}
    final angle=raw.containsKey('smooth_angle')?raw['smooth_angle']:0;if(angle is! num||!angle.isFinite||angle<0||angle>180)throw const FormatException('AVSM スムーズ角度不正');
    final texture=raw.containsKey('texture')?MeshTexture.parse(raw['texture']):null;
    final normalMap=raw.containsKey('normal_map')?MeshTexture.parse(raw['normal_map']):null;
    final strength=raw.containsKey('normal_strength')?raw['normal_strength']:1;
    if(strength is! num||!strength.isFinite||strength<0||strength>2||(normalMap==null&&strength!=1))throw const FormatException('AVSM 法線強度不正');
    final ormMap=raw.containsKey('orm_map')?MeshTexture.parse(raw['orm_map']):null;
    final graph=raw.containsKey('shader_graph')?MeshShaderGraph.parse(raw['shader_graph']):null;
    final graphPixels=(graph?.imagePixels??0)+slots.fold<int>(0,(sum,m)=>sum+(m.shaderGraph?.imagePixels??0));
    final maps=[texture,normalMap,ormMap,for(final m in slots)...[m.texture,m.normalMap,m.ormMap]].whereType<MeshTexture>();
    if((maps.isNotEmpty||graph?.live==true||slots.any((m)=>m.shaderGraph?.live==true))&&!raw.containsKey('uv'))throw const FormatException('AVSM テクスチャにはUVが必要です');
    if(graphPixels+maps.fold<int>(0,(s,t)=>s+t.width*t.height)>maxTexturePixels)throw const FormatException('AVSM テクスチャ合計は2097152画素まで');
    final stack=<MeshModifier>[];if(raw.containsKey('modifiers')){final value=raw['modifiers'];if(value is! List||value.isEmpty||value.length>8)throw const FormatException('モディファイアは1～8個');stack.addAll(value.map(MeshModifier.parse));}
    if(stack.any((m)=>m.operand!=null&&m.operand!.material>slots.length))throw const FormatException('ブーリアン材質番号不正');
    final modifier=raw.containsKey('displacement')?MeshDisplacement.parse(raw['displacement']):null;
    if(modifier!=null&&(!raw.containsKey('uv')||graphPixels+maps.fold<int>(0,(s,t)=>s+t.width*t.height)+modifier.image.width*modifier.image.height>maxTexturePixels))throw const FormatException('高さ画像にはUVと画像容量が必要です');
    final logicalFaces=raw.containsKey('logical_faces')?MeshLogicalTopology.readPartition(raw['logical_faces'],faces??MeshDocument.initial().edit(primitive:raw['primitive'] as String).faces):null;
    final source=MeshDocument.initial().edit(primitive:raw['primitive'] as String);
    final weights=raw.containsKey('mesh_weights')?MeshWeights.parse(raw['mesh_weights'],faces??source.faces,vertices?.length??source.vertices.length,logicalFaces):const MeshWeights();
    final uvSeams=raw.containsKey('uv_seams')?MeshUv.parseSeams(raw['uv_seams'],faces??source.faces):const <(int,int)>{};
    if(uvSeams.isNotEmpty&&(raw.containsKey('curve_recipe')||stack.any((m)=>m.enabled&&!['smooth','curve_bend','curve_path'].contains(m.kind))))throw const FormatException('UVシームを保持できないカーブ・モディファイアです');
    final rig=raw.containsKey('armature')?MeshArmature.parse(raw['armature']):null;
    final skin=raw.containsKey('skin')?MeshSkin.parse(raw['skin'],rig,vertices?.length??source.vertices.length):null;
    if(skin!=null&&(modifier!=null||raw.containsKey('curve_recipe')))throw const FormatException('スキンと手続きカーブ・画像ディスプレイスメントは同時使用できません');
    final rawMask898=raw['sculpt_mask898'];
    if(raw.containsKey('sculpt_mask898')&&(rawMask898 is! List||
       rawMask898.length!=(vertices?.length??source.vertices.length)||
       rawMask898.any((v)=>v is! num||!v.isFinite||v<0||v>1)))throw const FormatException('Invalid sculpt mask');
    final mask898=rawMask898==null?const <double>[]:
      List<double>.unmodifiable((rawMask898 as List).map((x)=>(x as num).toDouble()));
    final result=MeshDocument(raw['primitive'] as String,triple(raw['rotation'],-180,180),triple(raw['scale'],.25,1.5),rgb.cast<int>(),vertices:vertices,faces:faces,render:raw.containsKey('render')?MeshRenderSettings.parse(raw['render']):null,slots:slots,faceSlots:assignment,smoothAngle:angle.toDouble(),sculptMask898:mask898,uv:raw.containsKey('uv')?MeshUv.parse(raw['uv'],3*(custom?faces!.length:(switch(raw['primitive']){'cube'=>12,'pyramid'=>6,'cylinder'=>48,_=>120}))):null,texture:texture,normalMap:normalMap,normalStrength:strength.toDouble(),ormMap:ormMap,environment:raw.containsKey('environment')?MeshEnvironment.parse(raw['environment']):null,shaderGraph:graph,displacement:modifier,modifiers:stack,logicalFaces:logicalFaces,weights:weights,uvSeams:uvSeams,armature:rig,skin:skin,shapeKeys852:raw.containsKey('shape_keys852')?MeshShapeKey852.parseAll(raw['shape_keys852'],vertices?.length??source.vertices.length):const [],curveRecipe:raw.containsKey('curve_recipe')?MeshCurveRecipe.parse(raw['curve_recipe']):null);
    result.curveRecipe?.validate(result);
    if(modifier!=null){result.displacedVertices;}
    if(result.shapeKeys852.isNotEmpty&&!result.canUseShapeKeys852)throw const FormatException('シェイプキーと手続きカーブ・画像ディスプレイスメントは同時使用できません');
    for(var i=0;i<result.shapeKeys852.length;i++){result.targetShape852(i);}
    if(stack.isNotEmpty||skin!=null||result.shapeKeys852.isNotEmpty){result.evaluated;} // Validate evaluated geometry before accepting the edit.
    return result;
  }
  Json toJson()=>{'schema':custom?2:1,'primitive':primitive,'rotation':rotation,'scale':scale,'rgb':rgb,if(custom)'vertices':_vertices,if(custom)'faces':_faces,if(render!=null)'render':render!.toJson(),if(smoothAngle!=0)'smooth_angle':smoothAngle,if(sculptMask898.isNotEmpty)'sculpt_mask898':sculptMask898,if(uv!=null)'uv':MeshUv.json(uv!),if(uvSeams.isNotEmpty)'uv_seams':MeshUv.seamJson(uvSeams),if(armature!=null&&armature!.joints.isNotEmpty)'armature':armature!.toJson(),if(skin!=null)'skin':skin!.toJson(),if(shapeKeys852.isNotEmpty)'shape_keys852':shapeKeys852.map((v)=>v.toJson()).toList(),if(texture!=null)'texture':texture!.toJson(),if(normalMap!=null)'normal_map':normalMap!.toJson(),if(normalStrength!=1)'normal_strength':normalStrength,if(ormMap!=null)'orm_map':ormMap!.toJson(),if(environment!=null)'environment':environment!.toJson(),if(shaderGraph!=null)'shader_graph':shaderGraph!.toJson(),if(displacement!=null)'displacement':displacement!.toJson(),if(modifiers.isNotEmpty)'modifiers':modifiers.map((m)=>m.toJson()).toList(),if(logicalFaces!=null)'logical_faces':logicalFaces,if(!weights.isEmpty)'mesh_weights':weights.toJson(),if(curveRecipe!=null)'curve_recipe':curveRecipe!.toJson(),if(slots.isNotEmpty)'palette':{'slots':slots.map((m)=>m.toJson()).toList(),'faces':faceSlots}};
  MeshDocument edit({String? primitive,List<double>? rotation,List<double>? scale,List<int>? rgb})=>MeshDocument(editSkinGuard(primitive),rotation??this.rotation,scale??this.scale,rgb??this.rgb,vertices:primitive==null?_vertices:null,faces:primitive==null?_faces:null,render:render,smoothAngle:smoothAngle,sculptMask898:primitive==null?sculptMask898:const [],slots:primitive==null?slots:const [],faceSlots:primitive==null?faceSlots:const [],uv:primitive==null?uv:null,texture:primitive==null?texture:null,normalMap:primitive==null?normalMap:null,normalStrength:primitive==null?normalStrength:1,ormMap:primitive==null?ormMap:null,environment:environment,shaderGraph:primitive!=null&&shaderGraph?.live==true?null:shaderGraph,displacement:primitive==null?displacement:null,modifiers:primitive==null?modifiers:const [],logicalFaces:primitive==null?logicalFaces:null,weights:primitive==null?weights:const MeshWeights(),curveRecipe:primitive==null?curveRecipe:null,uvSeams:primitive==null?uvSeams:const {},armature:armature,skin:skin,shapeKeys852:shapeKeys852);
  List<List<double>> get vertices=>_vertices??((primitive=='cylinder'||primitive=='sphere')?roundPreset(primitive).$1:[[-1,-1,-1],[1,-1,-1],[1,-1,1],[-1,-1,1],if(primitive=='cube')...[[-1,1,-1],[1,1,-1],[1,1,1],[-1,1,1]]else [0,1,0]]);
  List<List<int>> get faces=>_faces??((primitive=='cylinder'||primitive=='sphere')?roundPreset(primitive).$2:[[0,1,2],[0,2,3],if(primitive=='cube')...[[4,7,6],[4,6,5],[0,4,5],[0,5,1],[1,5,6],[1,6,2],[2,6,7],[2,7,3],[3,7,4],[3,4,0]]else ...[[0,4,1],[1,4,2],[2,4,3],[3,4,0]]]);
  /// Closed indexed surfaces: shared ring vertices, no duplicated seam or poles.
  static (List<List<double>>,List<List<int>>) roundPreset(String primitive){
    const sides=12;final rings=primitive=='sphere'?5:2;
    final v=<List<double>>[[0,1,0]];final f=<List<int>>[];
    for(var r=0;r<rings;r++){
      final theta=math.pi*(r+1)/(rings+1);final radius=primitive=='sphere'?math.sin(theta):1.0;final y=primitive=='sphere'?math.cos(theta):(r==0?1.0:-1.0);
      for(var i=0;i<sides;i++){final a=2*math.pi*i/sides;v.add([radius*math.cos(a),y,radius*math.sin(a)]);}
    }
    final bottom=v.length;v.add([0,-1,0]);
    for(var i=0;i<sides;i++){final j=(i+1)%sides;f.add([0,1+j,1+i]);for(var r=0;r<rings-1;r++){final a=1+r*sides+i,b=1+r*sides+j,c=a+sides,d=b+sides;f.add([a,b,d]);f.add([a,d,c]);}f.add([bottom,1+(rings-1)*sides+i,1+(rings-1)*sides+j]);}
    return (v,f);
  }
  // Deterministic cluster merge: remap corners by source face, preserving UV seams and material slots.
  MeshDocument _remapTopology(List<int> parent,List<List<double>> points,List<Offset?> overrides){
    final v=<List<double>>[],f=<List<int>>[],assignments=<int>[],coords=uv==null?null:<Offset>[];
    final ids=List<int>.filled(parent.length,0);for(var i=0;i<parent.length;i++){if(parent[i]==i){ids[i]=v.length;v.add(points[i]);}}
    final seen=<(int,int,int)>{},edges=<(int,int),List<int>>{},links=List.generate(v.length,(_)=><int,List<int>>{});
    for(var i=0;i<faces.length;i++){final old=faces[i],t=old.map((j)=>ids[parent[j]]).toList();if(t.toSet().length!=3)continue;
      final k=t.toList()..sort();if(!seen.add((k[0],k[1],k[2])))throw const FormatException('結合後に面が重複します');
      final a=normal(vertices,old),b=normal(v,t);if(dot(a,b)<=0||dot(b,b)<=1e-12)throw const FormatException('結合後に面が反転・退化します');
      f.add(t);assignments.add(slotAt(i));if(coords!=null){for(var j=0;j<3;j++){coords.add(overrides[old[j]]??uv![3*i+j]);}}
      for(var j=0;j<3;j++){final a=t[j],b=t[(j+1)%3],c=t[(j+2)%3];edges.putIfAbsent(a<b?(a,b):(b,a),()=>[]).add(a<b?1:-1);links[a].putIfAbsent(b,()=>[]).add(c);links[a].putIfAbsent(c,()=>[]).add(b);}
    }
    if(f.isEmpty||edges.values.any((e)=>e.length>2||(e.length==2&&e[0]+e[1]!=0)))throw const FormatException('空メッシュまたは非多様体の辺');
    for(final link in links){if(link.isEmpty)continue;if(link.values.any((n)=>n.length>2))throw const FormatException('頂点の接続が分岐します');final visited=<int>{},todo=[link.keys.first];while(todo.isNotEmpty){final i=todo.removeLast();if(visited.add(i))todo.addAll(link[i]!);}if(visited.length!=link.length)throw const FormatException('頂点の面接続が分離します');}
    return geometry(v,f,assignments:assignments,uvMapping:coords);
  }
  static double _distance2(List<double> a,List<double> b){var sum=0.0;for(var k=0;k<3;k++){final d=a[k]-b[k];sum+=d*d;}return sum;}
  MeshDocument weldDistance(Set<int> selected,double distance,{bool center=false}){
    final n=vertices.length;if(selected.length<2||selected.any((i)=>i<0||i>=n)||!distance.isFinite||distance<.0001||distance>1)throw const FormatException('結合する頂点・距離が不正です');
    final parent=List<int>.generate(n,(i)=>i),order=selected.toList()..sort((a,b){final c=vertices[a][0].compareTo(vertices[b][0]);return c==0?a.compareTo(b):c;});
    int root(int i){while(parent[i]!=i){parent[i]=parent[parent[i]];i=parent[i];}return i;}
    void join(int a,int b){final x=root(a),y=root(b);parent[math.max(x,y)]=math.min(x,y);}
    if(center){for(final i in order.skip(1)){join(order.first,i);}}else{for(var i=0;i<order.length;i++){final a=order[i];for(var j=i+1;j<order.length;j++){final b=order[j];if(vertices[b][0]-vertices[a][0]>distance)break;if(_distance2(vertices[a],vertices[b])<=distance*distance)join(a,b);}}}
    var changed=false;for(var i=0;i<n;i++){parent[i]=root(i);if(parent[i]!=i)changed=true;}if(!changed)return this;
    final points=List.generate(n,(_)=>[0.0,0.0,0.0]),sizes=List<int>.filled(n,0);for(var i=0;i<n;i++){final r=parent[i];sizes[r]++;for(var a=0;a<3;a++){points[r][a]+=vertices[i][a];}}for(var i=0;i<n;i++){if(sizes[i]>0){for(var a=0;a<3;a++){points[i][a]/=sizes[i];}}}
    return _remapTopology(parent,points,List<Offset?>.filled(n,null));
  }
  MeshDocument decimate(double distance,int budget){
    if(!distance.isFinite||distance<.0001||distance>1||budget<1||budget>128)throw const FormatException('削減設定範囲不正');
    final n=vertices.length;final edges=<(int,int),List<(int,int)>>{},neighbours=List.generate(n,(_)=><int>{}),incident=List.generate(n,(_)=><int>[]),locked=List<bool>.filled(n,false),mat=List<int?>.filled(n,null),chart=List<Offset?>.filled(n,null);
    for(var i=0;i<faces.length;i++){final t=faces[i];for(var j=0;j<3;j++){final a=t[j],b=t[(j+1)%3],c=t[(j+2)%3];incident[a].add(i);neighbours[a].add(b);neighbours[b].add(a);edges.putIfAbsent(a<b?(a,b):(b,a),()=>[]).add((a,c));if(mat[a]!=null&&mat[a]!=slotAt(i))locked[a]=true;mat[a]=slotAt(i);if(uv!=null){final u=uv![3*i+j];if(chart[a]!=null&&chart[a]!=u)locked[a]=true;chart[a]=u;}}}
    for(final entry in edges.entries){final (a,b)=entry.key;final e=entry.value;if(e.length!=2||e[0].$1==e[1].$1){locked[a]=true;locked[b]=true;}}
    final candidates=<(double,int,int)>[];for(final entry in edges.entries){final (a,b)=entry.key;final e=entry.value;if(locked[a]||locked[b]||e.length!=2||mat[a]!=mat[b])continue;final common=neighbours[a].intersection(neighbours[b]);if(common.length!=2||!common.contains(e[0].$2)||!common.contains(e[1].$2)||e[0].$2==e[1].$2)continue;final len=_distance2(vertices[a],vertices[b]);if(len<=distance*distance)candidates.add((len,a,b));}
    candidates.sort((x,y){final d=x.$1.compareTo(y.$1),a=x.$2.compareTo(y.$2);return d!=0?d:a!=0?a:x.$3.compareTo(y.$3);});
    final parent=List<int>.generate(n,(i)=>i),points=vertices.map((p)=>List<double>.of(p)).toList(),overrides=List<Offset?>.filled(n,null),used=List<bool>.filled(n,false);var done=0;
    for(final (_,a,b) in candidates){if(done>=budget)break;if(used[a]||used[b])continue;final p=List.generate(3,(k)=>(vertices[a][k]+vertices[b][k])*.5),local={...incident[a],...incident[b]},seen=<(int,int,int)>{};var valid=true;
      for(final i in local){final t=faces[i],f=t.map((j)=>j==b?a:j).toList();if(f.toSet().length!=3)continue;final key=f.toList()..sort();final q=f.map((j)=>j==a?p:vertices[j]).toList(),before=normal(vertices,t),after=normal(q,[0,1,2]);if(!seen.add((key[0],key[1],key[2]))||dot(before,after)<=0||dot(after,after)<=1e-12){valid=false;break;}}
      if(!valid)continue;parent[b]=a;points[a]=p;if(chart[a]!=null&&chart[b]!=null){final m=(chart[a]!+chart[b]!)*.5;overrides[a]=m;overrides[b]=m;}used[a]=true;used[b]=true;for(final j in [...neighbours[a],...neighbours[b]]){used[j]=true;}done++;
    }
    return done==0?this:_remapTopology(parent,points,overrides);
  }
  // Oriented boundary edges: preserve the source face direction and reject
  // ambiguous/non-manifold edge incidence before generating new surfaces.
  Map<(int,int),(int,int,int)> _boundaries(List<List<int>> fs,{bool closed=false}){
    final incidence=_edgeIncidence(fs),out=<(int,int),(int,int,int)>{};
    final seen=<(int,int,int)>{},links=<int,Map<int,List<int>>>{};
    for(final t in fs){final key=t.toList()..sort();if(!seen.add((key[0],key[1],key[2])))throw const FormatException('面が重複しています');for(var j=0;j<3;j++){final a=t[j],b=t[(j+1)%3],c=t[(j+2)%3],link=links.putIfAbsent(a,()=>{});link.putIfAbsent(b,()=>[]).add(c);link.putIfAbsent(c,()=>[]).add(b);}}
    for(final link in links.values){if(link.values.any((n)=>n.length>2))throw const FormatException('頂点の接続が分岐しています');final visited=<int>{},todo=[link.keys.first];while(todo.isNotEmpty){final i=todo.removeLast();if(visited.add(i))todo.addAll(link[i]!);}if(visited.length!=link.length)throw const FormatException('頂点の接続が分離しています');}
    for(final entry in incidence.entries){final e=entry.value;final (a,b)=entry.key;
      if(e.length>2||(e.length==2&&e[0].$2==e[1].$2))throw const FormatException('非多様体または面方向が不正です');
      if(e.length==1){if(closed)throw const FormatException('閉じたメッシュが必要です');out[entry.key]=e[0].$2?(a,b,e[0].$1):(b,a,e[0].$1);}
    }return out;
  }
  Set<int> boundaryEdges(){final b=_boundaries(faces),e=edges;return {for(var i=0;i<e.length;i++)if(b.containsKey((e[i][0],e[i][1])))i};}
  // One simple convex planar boundary; reverse the neighboring face winding.
  List<int> _capLoop(Iterable<(int,int,int)> boundary){
    final next=<int,int>{},incoming=<int>{};for(final (a,b,_) in boundary){if(next.containsKey(b)||!incoming.add(a))throw const FormatException('境界が分岐しています');next[b]=a;}
    if(next.length<3||!next.keys.every(incoming.contains))throw const FormatException('閉じた境界を選択してください');
    final start=next.keys.reduce((a,b)=>math.min(a,b)),loop=<int>[start];var i=next[start]!;
    while(i!=start){if(loop.length>=next.length)throw const FormatException('境界が閉じていません');loop.add(i);i=next[i]!;}
    if(loop.length!=next.length)throw const FormatException('単一の境界ループを選択してください');return loop;
  }
  void _appendCap(List<List<double>> v,List<List<int>> f,List<int> slots,List<Offset>? coords,List<int> loop,int material){
    final center=List.generate(3,(k)=>loop.fold<double>(0,(sum,i)=>sum+v[i][k])/loop.length);
    final relative=loop.map((i)=>MeshUv.sub(v[i],center)).toList(),n=[0.0,0.0,0.0];
    for(var i=0;i<loop.length;i++){final c=MeshUv.cross(relative[i],relative[(i+1)%loop.length]);for(var k=0;k<3;k++){n[k]+=c[k];}}
    if(dot(n,n)<=1e-12)throw const FormatException('穴の面積が不足しています');final normal=unit(n,[0,0,1]);
    if(relative.any((p)=>dot(p,normal).abs()>1e-6))throw const FormatException('平面上の穴を選択してください');
    // Every vertex must lie inside every oriented boundary half-plane. This
    // rejects concavity and self-crossing loops while permitting collinear cuts.
    for(var i=0;i<loop.length;i++){final a=relative[i],b=relative[(i+1)%loop.length],edge=MeshUv.sub(b,a);
      for(final p in relative){if(dot(MeshUv.cross(edge,MeshUv.sub(p,a)),normal)<-1e-8)throw const FormatException('凸形状の境界が必要です');}
      if(dot(MeshUv.cross(a,b),normal)<=1e-9)throw const FormatException('境界が退化しています');
    }
    // Reject a coplanar existing face whose interior centroid is in the cap.
    // This catches closing an already-filled planar sheet; it is not a general
    // surface intersection solver.
    for(final t in f){final q=t.map((i)=>MeshUv.sub(v[i],center)).toList();if(q.any((p)=>dot(p,normal).abs()>1e-6))continue;final p=List.generate(3,(k)=>(q[0][k]+q[1][k]+q[2][k])/3);var inside=true;for(var i=0;i<relative.length;i++){final a=relative[i],b=relative[(i+1)%relative.length];if(dot(MeshUv.cross(MeshUv.sub(b,a),MeshUv.sub(p,a)),normal)<=1e-9){inside=false;break;}}if(inside)throw const FormatException('穴埋め面が既存の平面と重なります');}
    final axis=unit(MeshUv.sub(relative[1],relative[0]),[1,0,0]),other=MeshUv.cross(normal,axis);
    final mapped=relative.map((p)=>Offset(dot(p,axis),dot(p,other))).toList();
    final minX=mapped.map((p)=>p.dx).reduce(math.min),maxX=mapped.map((p)=>p.dx).reduce(math.max),minY=mapped.map((p)=>p.dy).reduce(math.min),maxY=mapped.map((p)=>p.dy).reduce(math.max);
    final extent=math.max(maxX-minX,maxY-minY);Offset map(Offset p)=>Offset((p.dx-minX)/extent,(p.dy-minY)/extent);
    if(loop.length==3){f.add(loop);slots.add(material);coords?.addAll(mapped.map(map));return;}
    if(v.length+1>maxVertices||f.length+loop.length>maxFaces)throw const FormatException('メッシュ上限');
    final m=v.length;v.add(center);
    for(var i=0;i<loop.length;i++){final j=(i+1)%loop.length;f.add([loop[i],loop[j],m]);slots.add(material);coords?.addAll([map(mapped[i]),map(mapped[j]),map(Offset.zero)]);}
  }
  MeshDocument _compactEdit(List<List<double>> v,List<List<int>> f,List<int> slots,List<Offset>? coords){
    if(f.isEmpty||f.length>maxFaces)throw const FormatException('面が残りません、またはメッシュ上限');
    final used=f.expand((x)=>x).toSet().toList()..sort();if(used.length>maxVertices)throw const FormatException('メッシュ上限');
    final ids={for(var i=0;i<used.length;i++)used[i]:i};return geometry(used.map((i)=>v[i]).toList(),f.map((t)=>t.map((i)=>ids[i]!).toList()).toList(),assignments:slots,uvMapping:coords);
  }
  MeshDocument deleteFaces(Set<int> selected){
    if(selected.isEmpty||selected.any((i)=>i<0||i>=faces.length))throw const FormatException('面選択不正');
    final keep=[for(var i=0;i<faces.length;i++)if(!selected.contains(i))i];
    return _compactEdit(vertices,keep.map((i)=>faces[i]).toList(),keep.map(slotAt).toList(),uv==null?null:[for(final i in keep)...uv!.skip(3*i).take(3)]);
  }
  MeshDocument deleteElements(MeshMode mode,Set<int> selected){
    if(mode==MeshMode.face)return deleteFaces(selected);
    if(mode==MeshMode.part)return deleteParts(selected);
    if(mode!=MeshMode.vertex&&mode!=MeshMode.edge)throw const FormatException('編集モードで選択してください');
    final e=edges,limit=mode==MeshMode.vertex?vertices.length:e.length;
    if(selected.isEmpty||selected.any((i)=>i<0||i>=limit))throw const FormatException('要素選択不正');
    final remove=<int>{for(var i=0;i<faces.length;i++)if(mode==MeshMode.vertex?faces[i].any(selected.contains):selected.any((j)=>faces[i].contains(e[j][0])&&faces[i].contains(e[j][1])))i};
    return deleteFaces(remove);
  }
  MeshDocument fillBoundary(Set<int> selection,{required bool vertexMode,int material=0}){
    if(material<0||material>slots.length||selection.isEmpty)throw const FormatException('境界または材質選択不正');
    final all=_boundaries(faces),e=edges;
    if(selection.any((i)=>i<0||i>=(vertexMode?vertices.length:e.length)))throw const FormatException('境界選択不正');
    final chosen=vertexMode?all.values.where((x)=>selection.contains(x.$1)&&selection.contains(x.$2)).toList():selection.map((i)=>all[(e[i][0],e[i][1])]??(throw const FormatException('境界辺のみ選択してください'))).toList();
    final loop=_capLoop(chosen);if(vertexMode&&(loop.length!=selection.length||!loop.every(selection.contains)))throw const FormatException('境界頂点のみ選択してください');
    final v=vertices.map((x)=>List<double>.of(x)).toList(),f=faces.map((x)=>List<int>.of(x)).toList(),m=List<int>.generate(f.length,slotAt),coords=uv==null?null:List<Offset>.of(uv!);
    _appendCap(v,f,m,coords,loop,material);_boundaries(f);return _compactEdit(v,f,m,coords);
  }
  // Boundary-only edge sweep (legacy SweepEdges479): share the duplicated
  // endpoints between selected neighboring edges and preserve source materials.
  MeshDocument extrudeBoundary(Set<int> selected,int axis,double delta){
    final all=_boundaries(faces),e=edges;if(selected.isEmpty||axis<0||axis>2||!delta.isFinite||delta.abs()<1e-6||delta.abs()>4||selected.any((i)=>i<0||i>=e.length))throw const FormatException('境界辺または押し出し量が不正です');
    final chosen=(selected.toList()..sort()).map((i)=>all[(e[i][0],e[i][1])]??(throw const FormatException('境界辺のみ選択してください'))).toList();
    final v=vertices.map((p)=>List<double>.of(p)).toList(),f=faces.map((t)=>List<int>.of(t)).toList(),m=List<int>.generate(f.length,slotAt),coords=uv==null?null:List<Offset>.of(uv!),ids=<int,int>{};
    int duplicate(int i)=>ids.putIfAbsent(i,(){if(v.length>=maxVertices)throw const FormatException('メッシュ上限');final id=v.length,p=List<double>.of(vertices[i]);p[axis]+=delta;v.add(p);return id;});
    if(f.length+2*chosen.length>maxFaces)throw const FormatException('メッシュ上限');
    for(final (a,b,source) in chosen){final x=duplicate(a),y=duplicate(b);f.addAll([[b,a,x],[b,x,y]]);m.addAll([slotAt(source),slotAt(source)]);coords?.addAll([const Offset(1,0),Offset.zero,const Offset(0,1),const Offset(1,0),const Offset(0,1),const Offset(1,1)]);}
    _boundaries(f);return _compactEdit(v,f,m,coords);
  }
  // Triangle-level bisect (legacy Bisect489). Cache intersection position by
  // undirected edge; interpolate UV independently on each face corner.
  MeshDocument bisect(int axis,double offset,int side,{bool cap=false,int material=0}){
    if(axis<0||axis>2||!offset.isFinite||offset.abs()>4||side.abs()>1||(cap&&side==0)||material<0||material>slots.length)throw const FormatException('切断設定不正');
    if(cap)_boundaries(faces,closed:true);
    final v=vertices.map((p)=>List<double>.of(p)).toList(),f=<List<int>>[],m=<int>[],coords=uv==null?null:<Offset>[];
    final d=vertices.map((p){final x=p[axis]-offset;return x.abs()<=1e-9?0.0:x;}).toList(),cuts=<(int,int),int>{};
    (int,Offset) corner(int face,int j)=>(faces[face][j],uv?[3*face+j]??Offset.zero);
    (int,Offset) intersection((int,Offset) a,(int,Offset) b){final da=d[a.$1],db=d[b.$1];if(da==0)return a;if(db==0)return b;final t=da/(da-db),key=(math.min(a.$1,b.$1),math.max(a.$1,b.$1));final id=cuts.putIfAbsent(key,(){final i=v.length;final p=List.generate(3,(k)=>vertices[a.$1][k]+(vertices[b.$1][k]-vertices[a.$1][k])*t);p[axis]=offset;v.add(p);return i;});return (id,a.$2+(b.$2-a.$2)*t);}
    void emit(List<(int,Offset)> p,int source){for(var j=1;j+1<p.length;j++){final tri=[p[0],p[j],p[j+1]];f.add(tri.map((x)=>x.$1).toList());m.add(slotAt(source));coords?.addAll(tri.map((x)=>x.$2));}}
    var changed=false;
    for(var i=0;i<faces.length;i++){
      final p=List.generate(3,(j)=>corner(i,j)),pos=p.any((x)=>d[x.$1]>0),neg=p.any((x)=>d[x.$1]<0);
      if(pos&&neg){changed=true;for(final sign in [if(side>=0)1,if(side<=0)-1]){final out=<(int,Offset)>[];
        void add((int,Offset) x){if(out.isEmpty||out.last.$1!=x.$1)out.add(x);}
        for(var j=0;j<3;j++){final a=p[j],b=p[(j+1)%3],inside=sign*d[a.$1]>=0,next=sign*d[b.$1]>=0;if(inside)add(a);if(inside!=next)add(intersection(a,b));}
        if(out.length>1&&out.first.$1==out.last.$1)out.removeLast();emit(out,i);
      }}else if((side==1&&neg)||(side==-1&&pos)){changed=true;}else{emit(p,i);}
      if(f.length>maxFaces||v.length>maxVertices*2)throw const FormatException('切断後のメッシュ上限');
    }
    if(!changed)return this;if(f.isEmpty)throw const FormatException('切断後に面が残りません');
    if(cap){final b=_boundaries(f);if(b.isNotEmpty){if(b.values.any((x)=>(v[x.$1][axis]-offset).abs()>1e-8||(v[x.$2][axis]-offset).abs()>1e-8))throw const FormatException('切断面以外の境界があります');
      _appendCap(v,f,m,coords,_capLoop(b.values),material);}_boundaries(f,closed:true);}
    else{_boundaries(f);}
    return _compactEdit(v,f,m,coords);
  }
  // A single convex planar patch; one material and one affine UV chart.
  // Keep seams outside the patch, reject discontinuities within it.
  (List<int>,List<double>,Offset Function(List<double>),int) _planarPatch(Set<int> selected,{bool allowConcave=false}){
    if(selected.isEmpty||selected.any((i)=>i<0||i>=faces.length))throw const FormatException('面を選択してください');
    final ordered=selected.toList()..sort(),fs=ordered.map((i)=>faces[i]).toList(),border=_boundaries(fs),loop=_capLoop(border.values).reversed.toList();
    if(fs.expand((t)=>t).toSet().length!=loop.length||fs.length!=loop.length-2)throw const FormatException('内部頂点や穴のない単一面領域が必要です');
    final seed=fs.first,o=vertices[seed[0]],a=MeshUv.sub(vertices[seed[1]],o),b=MeshUv.sub(vertices[seed[2]],o),n=MeshUv.unit(MeshUv.cross(a,b)),mat=slotAt(ordered.first);
    final aa=dot(a,a),ab=dot(a,b),bb=dot(b,b),den=aa*bb-ab*ab;
    if(den<=1e-12)throw const FormatException('面が退化しています');
    Offset map(List<double> p){if(uv==null)return Offset.zero;final d=MeshUv.sub(p,o),da=dot(d,a),db=dot(d,b),s=(da*bb-db*ab)/den,t=(db*aa-da*ab)/den,i=3*ordered.first;return uv![i]+(uv![i+1]-uv![i])*s+(uv![i+2]-uv![i])*t;}
    for(final i in ordered){if(slotAt(i)!=mat||dot(MeshUv.unit(normal(vertices,faces[i])),n)<1-1e-8)throw const FormatException('同じ材質・同じ方向の平面が必要です');for(var j=0;j<3;j++){final p=vertices[faces[i][j]];if(dot(MeshUv.sub(p,o),n).abs()>1e-6)throw const FormatException('平面を選択してください');if(uv!=null&&(map(p)-uv![3*i+j]).distance>1e-7)throw const FormatException('連続したアフィンUVが必要です');}}
    if(!allowConcave){_convexLoop(loop,n);}else{
      // Explicit saved planar disks may have concave or collinear boundaries.
      // Verify simple boundary and oriented area; do not broaden convex-only edit tools.
      final u=MeshUv.unit(a),v=MeshUv.cross(n,u),extent=loop.map((i)=>math.sqrt(_distance2(vertices[i],o))).reduce(math.max);
      Offset project(int i){final d=MeshUv.sub(vertices[i],o);return Offset(dot(d,u)/extent,dot(d,v)/extent);}
      final q=loop.map(project).toList();var area=0.0;
      for(var i=0;i<q.length;i++){final x=q[i],y=q[(i+1)%q.length],z=q[(i+2)%q.length];if((x-y).distance<=1e-8||(MeshKnife.cross(x,y,z).abs()<=1e-9&&((y-x).dx*(z-y).dx+(y-x).dy*(z-y).dy)<=0))throw const FormatException('境界が退化しています');area+=x.dx*y.dy-x.dy*y.dx;
        for(var j=i+2;j<q.length;j++){if(i==0&&j==q.length-1)continue;if(MeshKnife.hit(x,y,q[j],q[(j+1)%q.length]))throw const FormatException('境界が自己交差しています');}}
      final sum=fs.fold<double>(0,(s,f)=>s+MeshKnife.cross(project(f[0]),project(f[1]),project(f[2])));
      if(area<=1e-9||(area-sum).abs()>1e-7*math.max(1.0,area))throw const FormatException('面積が一致しません');
    }
    return (loop,n,map,mat);
  }
  void _convexLoop(List<int> loop,List<double> n){
    for(var i=0;i<loop.length;i++){final a=vertices[loop[i]],b=vertices[loop[(i+1)%loop.length]],c=vertices[loop[(i+2)%loop.length]],e=MeshUv.sub(b,a);
      if(dot(MeshUv.cross(e,MeshUv.sub(c,b)),n)<=1e-8)throw const FormatException('厳密な凸境界が必要です');
      for(final j in loop){if(dot(MeshUv.cross(e,MeshUv.sub(vertices[j],a)),n)<-1e-8)throw const FormatException('凸境界が必要です');}
    }
  }
  // Port of Inset446: constant local-space distance from each boundary edge.
  MeshDocument insetFaces(Set<int> selected,double width){
    if(!width.isFinite||width<=1e-5||width>2)throw const FormatException('インセット幅が不正です');
    _boundaries(faces);final (loop,n,map,mat)=_planarPatch(selected);final count=loop.length;
    if(vertices.length+count>maxVertices||faces.length+2*count>maxFaces)throw const FormatException('メッシュ上限');
    final inward=List.generate(count,(i)=>MeshUv.unit(MeshUv.cross(n,MeshUv.sub(vertices[loop[(i+1)%count]],vertices[loop[i]]))));
    final inner=List.generate(count,(i){final prev=inward[(i+count-1)%count],next=inward[i],den=1+dot(prev,next);if(den<1e-6)throw const FormatException('インセット境界が不正です');return List.generate(3,(k)=>vertices[loop[i]][k]+(prev[k]+next[k])*width/den);});
    for(var i=0;i<count;i++){for(var j=0;j<count;j++){if(dot(MeshUv.sub(inner[i],vertices[loop[j]]),inward[j])<width-1e-8)throw const FormatException('インセット幅が大きすぎます');}if(dot(MeshUv.sub(inner[(i+1)%count],inner[i]),MeshUv.sub(vertices[loop[(i+1)%count]],vertices[loop[i]]))<=1e-8)throw const FormatException('インセット面がつぶれています');}
    final v=[...vertices,...inner],ids={for(var i=0;i<count;i++)loop[i]:vertices.length+i},f=<List<int>>[],m=<int>[],coords=uv==null?null:<Offset>[];
    void add(List<int> t){f.add(t);m.add(mat);coords?.addAll(t.map((j)=>map(v[j])));}
    for(var i=0;i<faces.length;i++){if(selected.contains(i)){add(faces[i].map((j)=>ids[j]!).toList());}else{f.add(faces[i]);m.add(slotAt(i));coords?.addAll(uv!.skip(3*i).take(3));}}
    for(var i=0;i<count;i++){final a=loop[i],b=loop[(i+1)%count],x=ids[a]!,y=ids[b]!;add([a,b,y]);add([a,y,x]);}
    _boundaries(f);return geometry(v,f,assignments:m,uvMapping:coords);
  }
  // Rotate the diagonal of two coplanar triangles without changing their surface.
  MeshDocument rotateEdge(int index){
    final e=edges;if(index<0||index>=e.length)throw const FormatException('辺を選択してください');_boundaries(faces);
    final a=e[index][0],b=e[index][1],hits=_edgeIncidence(faces)[(a,b)]!;
    if(hits.length!=2)throw const FormatException('共有辺を選択してください');final selected=hits.map((x)=>x.$1).toSet();final (loop,_,map,mat)=_planarPatch(selected);
    if(loop.length!=4)throw const FormatException('凸四角形が必要です');final start=loop.indexWhere((i)=>i!=a&&i!=b),q=List.generate(4,(i)=>loop[(start+i)%4]);
    if(e.any((x)=>x.contains(q[0])&&x.contains(q[2])))throw const FormatException('回転先の辺が既に存在します');
    final f=faces.map((t)=>List<int>.of(t)).toList(),m=List<int>.generate(f.length,slotAt),coords=uv==null?null:List<Offset>.of(uv!),order=selected.toList()..sort();
    f[order[0]]=[q[0],q[1],q[2]];f[order[1]]=[q[0],q[2],q[3]];for(final i in order){m[i]=mat;if(coords!=null){for(var j=0;j<3;j++){coords[3*i+j]=map(vertices[f[i][j]]);}}}
    _boundaries(f);return geometry(vertices,f,assignments:m,uvMapping:coords);
  }
  // Conforming selected-edge subdivision: every incident face uses the same
  // midpoint position, while its own corner UVs preserve chart discontinuities.
  MeshDocument splitEdges(Set<int> selected){
    final e=edges;if(selected.isEmpty||selected.any((i)=>i<0||i>=e.length))throw const FormatException('分割する辺を選択してください');_boundaries(faces);
    if(vertices.length+selected.length>maxVertices)throw const FormatException('メッシュ上限');
    final v=vertices.map((p)=>List<double>.of(p)).toList(),ids=<(int,int),int>{};
    for(final i in (selected.toList()..sort())){final a=e[i][0],b=e[i][1];ids[(a,b)]=v.length;v.add(List.generate(3,(k)=>(vertices[a][k]+vertices[b][k])*.5));}
    final f=<List<int>>[],m=<int>[],coords=uv==null?null:<Offset>[];
    for(var i=0;i<faces.length;i++){final t=faces[i],p=List.generate(3,(j)=>uv?[3*i+j]??Offset.zero),mid=List<int?>.generate(3,(j)=>ids[(math.min(t[j],t[(j+1)%3]),math.max(t[j],t[(j+1)%3]))]),chart=<int,Offset>{for(var j=0;j<3;j++)t[j]:p[j]};
      for(var j=0;j<3;j++){if(mid[j]!=null)chart[mid[j]!]=(p[j]+p[(j+1)%3])*.5;}
      void add(List<int> t){f.add(t);m.add(slotAt(i));coords?.addAll(t.map((j)=>chart[j]!));if(f.length>maxFaces)throw const FormatException('メッシュ上限');}
      final count=mid.whereType<int>().length;
      if(count==0){add(t);}else if(count==3){final a=mid[0]!,b=mid[1]!,c=mid[2]!;add([t[0],a,c]);add([a,t[1],b]);add([c,b,t[2]]);add([a,b,c]);}
      else if(count==1){final j=mid.indexWhere((x)=>x!=null),a=t[j],b=t[(j+1)%3],c=t[(j+2)%3],x=mid[j]!;add([a,x,c]);add([x,b,c]);}
      else{final j=(mid.indexOf(null)+1)%3,a=t[j],b=t[(j+1)%3],c=t[(j+2)%3],x=mid[j]!,y=mid[(j+1)%3]!;add([a,x,c]);add([x,y,c]);add([x,b,y]);}
    }
    _boundaries(f);return geometry(v,f,assignments:m,uvMapping:coords);
  }
  // Bridge two equal convex planar loops, related by perpendicular translation.
  // Restrict correspondence to avoid twisting or accidentally crossing rings.
  MeshDocument bridgeBoundaries(Set<int> selected,{int material=0}){
    final e=edges,all=_boundaries(faces);if(selected.length<6||selected.any((i)=>i<0||i>=e.length)||material<0||material>slots.length)throw const FormatException('二つの境界ループを選択してください');
    final remaining=<int,(int,int,int)>{};for(final i in selected){final x=all[(e[i][0],e[i][1])]??(throw const FormatException('境界辺のみ選択してください'));if(remaining.containsKey(x.$1))throw const FormatException('境界が分岐しています');remaining[x.$1]=x;}
    final rings=<List<int>>[];while(remaining.isNotEmpty){final start=remaining.keys.reduce(math.min),group=<(int,int,int)>[];var i=start;do{final x=remaining.remove(i);if(x==null)throw const FormatException('閉じた境界を選択してください');group.add(x);i=x.$2;}while(i!=start);rings.add(_capLoop(group));}
    if(rings.length!=2||rings[0].length!=rings[1].length)throw const FormatException('同数の辺を持つ二つの境界が必要です');final a=rings[0],b=rings[1].reversed.toList(),count=a.length;
    final n=MeshUv.unit(normal(vertices,a.take(3).toList())),o=vertices[a.first];_convexLoop(a,n);
    if(a.any((i)=>dot(MeshUv.sub(vertices[i],o),n).abs()>1e-6))throw const FormatException('平面の境界が必要です');
    List<int>? matched;
    for(var shift=0;shift<count;shift++){final q=List.generate(count,(i)=>b[(i+shift)%count]),delta=MeshUv.sub(vertices[q.first],o),dist=dot(delta,n),tangent=List.generate(3,(k)=>delta[k]-n[k]*dist);if(dist.abs()<1e-5||dot(tangent,tangent)>1e-12)continue;
      if(List.generate(count,(i)=>_distance2(MeshUv.sub(vertices[q[i]],vertices[a[i]]),delta)).every((d)=>d<=1e-12)){matched=q;break;}}
    if(matched==null)throw const FormatException('平行・同形・同位置対応の境界のみブリッジできます');final q=matched;
    if(faces.length+2*count>maxFaces)throw const FormatException('メッシュ上限');
    final f=faces.map((t)=>List<int>.of(t)).toList(),m=List<int>.generate(f.length,slotAt),coords=uv==null?null:List<Offset>.of(uv!);
    final lengths=List<double>.generate(count,(i)=>math.sqrt(_distance2(vertices[a[i]],vertices[a[(i+1)%count]]))),total=lengths.fold<double>(0,(s,x)=>s+x);var u=0.0;
    for(var i=0;i<count;i++){final j=(i+1)%count,w=i==count-1?1.0:u+lengths[i]/total;f.addAll([[a[i],a[j],q[j]],[a[i],q[j],q[i]]]);m.addAll([material,material]);coords?.addAll([Offset(u,0),Offset(w,0),Offset(w,1),Offset(u,0),Offset(w,1),Offset(u,1)]);u=w;}
    _boundaries(f);return geometry(vertices,f,assignments:m,uvMapping:coords);
  }
  /// Split selected triangles at their centroids without altering shared boundary edges.
  MeshDocument subdivideFaces(Set<int> selected){
    final v=vertices.map((p)=>List<double>.of(p)).toList(),f=faces.map((p)=>List<int>.of(p)).toList();
    if(selected.isEmpty||selected.any((i)=>i<0||i>=f.length))throw const FormatException('面選択不正');
    if(v.length+selected.length>maxVertices||f.length+2*selected.length>maxFaces)throw const FormatException('メッシュ上限');
    final assignments=List<int>.generate(f.length,slotAt);
    final coords=uv==null?null:List<Offset>.of(uv!);
    final ordered=selected.toList()..sort();
    for(final i in ordered){final a=f[i][0],b=f[i][1],c=f[i][2],m=v.length;v.add(List.generate(3,(j)=>(v[a][j]+v[b][j]+v[c][j])/3));f[i]=[a,b,m];f.add([b,c,m]);f.add([c,a,m]);assignments.addAll([slotAt(i),slotAt(i)]);if(coords!=null){final a=coords[3*i],b=coords[3*i+1],c=coords[3*i+2],m=(a+b+c)/3.0;coords[3*i+2]=m;coords.addAll([b,c,m,c,a,m]);}}
    return geometry(v,f,assignments:assignments,uvMapping:coords);
  }
  /// Connected components of referenced vertices, stable by lowest vertex index.
  /// Coincident but unshared vertices remain independent; loose vertices are excluded.
  late final List<List<int>> components = _computeComponents();
  List<List<int>> _computeComponents() {
    final parent=List<int>.generate(vertices.length,(i)=>i);
    int root(int i){while(parent[i]!=i){parent[i]=parent[parent[i]];i=parent[i];}return i;}
    void join(int a,int b){final x=root(a),y=root(b);if(x!=y)parent[math.max(x,y)]=math.min(x,y);}
    final used=<int>{};
    for(final f in faces){used.addAll(f);join(f[0],f[1]);join(f[0],f[2]);}
    final groups=<int,List<int>>{};
    for(final i in used.toList()..sort()){groups.putIfAbsent(root(i),()=>[]).add(i);}
    final result=groups.values.toList()..sort((a,b)=>a.first.compareTo(b.first));return List.unmodifiable(result.map((g)=>List<int>.unmodifiable(g)));
  }
  /// Transform each selected connected part around its own vertex centroid.
  MeshDocument transformParts(Set<int> selected,int axis,double amount,{required bool scaling}){
    final groups=components;
    if(selected.isEmpty||selected.any((i)=>i<0||i>=groups.length)||axis<0||axis>2||!amount.isFinite||(scaling&&amount<=0))throw const FormatException('形状変形不正');
    final v=vertices.map((p)=>List<double>.of(p)).toList();
    final a=(axis+1)%3,b=(axis+2)%3,c=math.cos(amount*math.pi/180),s=math.sin(amount*math.pi/180);
    for(final index in selected){final ids=groups[index];final center=List<double>.generate(3,(j)=>ids.fold<double>(0,(sum,i)=>sum+v[i][j])/ids.length);
      for(final i in ids){if(scaling){v[i][axis]=center[axis]+(v[i][axis]-center[axis])*amount;}else{final x=v[i][a]-center[a],y=v[i][b]-center[b];v[i][a]=center[a]+c*x-s*y;v[i][b]=center[b]+s*x+c*y;}}
    }
    return geometry(v,faces);
  }
  // Legacy schema-1 geometry must keep its exact vertex indices. New UI
  // primitives use explicit topology so re-opening them never regenerates it.
  static MeshDocument createPrimitive842(String preset)=>
    MeshDocument.initial().edit(rotation:[0,0,0]).replacePrimitive895(preset);
  MeshDocument replacePrimitive895(String preset){
    if(preset!='pyramid'&&!blenderShapes842.containsKey(preset))throw const FormatException('Unsupported mesh primitive');
    final compatible=['sphere','cylinder','cube','pyramid'].contains(preset)?preset:'cube';
    final base=edit(primitive:compatible),data=blenderCustomMesh842(preset);
    final doc=data==null?base:base.geometry(data.$1,data.$2,logicalMapping:blenderLogicalFaces895(preset));
    final angle=switch(preset){
      'sphere'||'icosphere'||'torus'=>180.0,
      'cylinder'||'cone'=>30.0,
      _=>0.0,
    };
    return doc.withSmoothAngle(angle);
  }
  MeshDocument appendPrimitive(String preset){
    if(uv!=null)throw const FormatException('UVを保持した形状追加は未対応です。UVを解除してから追加してください');
    final source=createPrimitive842(preset);
    final v=vertices.map((p)=>List<double>.of(p)).toList(),f=faces.map((p)=>List<int>.of(p)).toList();
    if(v.length+source.vertices.length>maxVertices||f.length+source.faces.length>maxFaces)throw const FormatException('メッシュ上限');
    final offset=v.length;
    // Place a small new shape at local X=2; user can move it independently.
    v.addAll(source.vertices.map((p)=>[p[0]*.5+2,p[1]*.5,p[2]*.5]));
    final faceOffset=f.length;
    f.addAll(source.faces.map((face)=>face.map((i)=>i+offset).toList()));
    final partition=<List<int>>[
      for(final group in (logicalFaces??logicalTopology.groups.map((g)=>g.triangles))) List<int>.of(group),
      for(final group in (source.logicalFaces??source.logicalTopology.groups.map((g)=>g.triangles))) group.map((j)=>j+faceOffset).toList(),
    ];
    return geometry(v,f,assignments:[for(var i=0;i<faces.length;i++)slotAt(i),
      ...List<int>.filled(source.faces.length,0)],logicalMapping:partition);
  }
  MeshDocument duplicateParts(Set<int> selected,int axis,double delta){
    if(axis<0||axis>2||!delta.isFinite)throw const FormatException('複製移動不正');
    final ids=selectionVertices(MeshMode.part,selected);if(ids.isEmpty)throw const FormatException('形状を選択してください');
    final indices=[for(var i=0;i<faces.length;i++)if(ids.contains(faces[i][0]))i];final source=indices.map((i)=>faces[i]).toList();
    if(vertices.length+ids.length>maxVertices||faces.length+source.length>maxFaces)throw const FormatException('メッシュ上限');
    final v=vertices.map((p)=>List<double>.of(p)).toList(),f=faces.map((p)=>List<int>.of(p)).toList(),remap=<int,int>{};
    for(final i in ids.toList()..sort()){remap[i]=v.length;final p=List<double>.of(v[i]);p[axis]+=delta;v.add(p);}
    for(final face in source){f.add(face.map((i)=>remap[i]!).toList());}return geometry(v,f,assignments:[for(var i=0;i<faces.length;i++)slotAt(i),...indices.map(slotAt)],uvMapping:uv==null?null:[...uv!,for(final i in indices)...uv!.skip(3*i).take(3)]);
  }
  MeshDocument deleteParts(Set<int> selected){
    final ids=selectionVertices(MeshMode.part,selected);if(ids.isEmpty)throw const FormatException('形状を選択してください');
    final indices=[for(var i=0;i<faces.length;i++)if(!ids.contains(faces[i][0]))i];final remaining=indices.map((i)=>faces[i]).toList();if(remaining.isEmpty)throw const FormatException('最後の形状は削除できません');
    final keep=remaining.expand((f)=>f).toSet().toList()..sort();
    final remap={for(var i=0;i<keep.length;i++)keep[i]:i};
    return geometry(keep.map((i)=>vertices[i]).toList(),remaining.map((f)=>f.map((i)=>remap[i]!).toList()).toList(),assignments:indices.map(slotAt).toList(),uvMapping:uv==null?null:[for(final i in indices)...uv!.skip(3*i).take(3)]);
  }
  Set<int> selectionVertices(MeshMode mode,Set<int> selected){
    final items=mode==MeshMode.vertex?List.generate(vertices.length,(i)=>[i]):mode==MeshMode.edge?edges:mode==MeshMode.face?faces:mode==MeshMode.part?components:<List<int>>[];
    if(selected.any((i)=>i<0||i>=items.length))throw const FormatException('要素選択不正');
    return <int>{for(final i in selected)...items[i]};
  }
  static List<double> normal(List<List<double>> v,List<int> f){final a=v[f[0]],b=v[f[1]],c=v[f[2]];final u=List.generate(3,(i)=>b[i]-a[i]),w=List.generate(3,(i)=>c[i]-a[i]);return [u[1]*w[2]-u[2]*w[1],u[2]*w[0]-u[0]*w[2],u[0]*w[1]-u[1]*w[0]];}
  MeshDocument withSmoothAngle(double angle)=>MeshDocument.parse({...toJson(),'smooth_angle':angle});
  static double dot(List<double> a,List<double> b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2];
  static List<double> unit(List<double> n,List<double> fallback){final l=math.sqrt(dot(n,n));return l>1e-12?n.map((x)=>x/l).toList():List<double>.of(fallback);}
  Map<(int,int),List<(int,bool)>> _edgeIncidence(List<List<int>> fs){final edges=<(int,int),List<(int,bool)>>{};for(var i=0;i<fs.length;i++){for(var j=0;j<3;j++){final a=fs[i][j],b=fs[i][(j+1)%3];edges.putIfAbsent((math.min(a,b),math.max(a,b)),()=>[]).add((i,a<b));}}return edges;}
  /// Shared-edge, area-weighted corner fans. Vertex-only contact does not smooth.
  late final List<List<List<double>>> cornerNormals=List.unmodifiable(_cornerNormals().map((f)=>List<List<double>>.unmodifiable(f.map((n)=>List<double>.unmodifiable(n)))));
  List<List<List<double>>> _cornerNormals(){
    final v=vertices,f=faces;final raw=f.map((face)=>normal(v,face)).toList();final units=raw.map((n)=>unit(n,[0,0,1])).toList();
    if(smoothAngle==0)return [for(final n in units)[n,n,n]];
    final parents=List<int>.generate(f.length*3,(i)=>i);
    int root(int i){while(parents[i]!=i){parents[i]=parents[parents[i]];i=parents[i];}return i;}
    final threshold=math.cos(smoothAngle*math.pi/180);
    for(final entry in _edgeIncidence(f).entries){final list=entry.value;if(list.length!=2)continue;final i=list[0].$1,j=list[1].$1;if(dot(units[i],units[j])+1e-6<threshold)continue;for(final k in [entry.key.$1,entry.key.$2]){final a=root(i*3+f[i].indexOf(k)),b=root(j*3+f[j].indexOf(k));parents[b]=a;}}
    final sums=List.generate(parents.length,(_)=>[0.0,0.0,0.0]);for(var i=0;i<parents.length;i++){final r=root(i);for(var j=0;j<3;j++){sums[r][j]+=raw[i~/3][j];}}
    return List.generate(f.length,(i)=>List.generate(3,(j)=>unit(sums[root(i*3+j)],units[i])));
  }
  MeshDocument flipNormals(Set<int> selected){
    final f=faces;if(selected.isEmpty||selected.any((i)=>i<0||i>=f.length))throw const FormatException('面を選択してください');
    return geometry(vertices,[for(var i=0;i<f.length;i++)if(selected.contains(i))[f[i][0],f[i][2],f[i][1]]else f[i]],assignments:List.generate(f.length,slotAt),uvMapping:uv==null?null:[for(var i=0;i<f.length;i++)... (selected.contains(i)?[uv![3*i],uv![3*i+2],uv![3*i+1]]:uv!.skip(3*i).take(3))]);
  }
  /// Port of Recalculate481: only whole closed components can be oriented.
  MeshDocument recalculateNormals(Set<int> selected,{bool inside=false}){
    final f=faces,v=vertices;if(selected.isEmpty||selected.any((i)=>i<0||i>=f.length))throw const FormatException('面を選択してください');
    final links=List.generate(f.length,(_)=><(int,bool)>[]);
    for(final list in _edgeIncidence(f).values){if(!list.any((e)=>selected.contains(e.$1)))continue;if(list.length!=2||list.any((e)=>!selected.contains(e.$1)))throw const FormatException('閉じた連結メッシュ全体を選択してください');final a=list[0],b=list[1];links[a.$1].add((b.$1,a.$2==b.$2));links[b.$1].add((a.$1,a.$2==b.$2));}
    final flips=<int,bool>{},reverse=<int>{};
    for(final seed in selected.toList()..sort()){
      if(flips.containsKey(seed))continue;final component=[seed];flips[seed]=false;
      for(var q=0;q<component.length;q++){final i=component[q];for(final edge in links[i]){final expected=flips[i]!=edge.$2;if(flips.containsKey(edge.$1)){if(flips[edge.$1]!=expected)throw const FormatException('面の向きを統一できません');}else{flips[edge.$1]=expected;component.add(edge.$1);}}}
      final origin=v[f[seed][0]];List<double> relative(int i)=>List.generate(3,(k)=>v[i][k]-origin[k]);var volume=0.0;
      for(final i in component){final a=relative(f[i][0]),b=relative(f[i][1]),c=relative(f[i][2]);volume+=(flips[i]!?-1:1)*dot(a,[b[1]*c[2]-b[2]*c[1],b[2]*c[0]-b[0]*c[2],b[0]*c[1]-b[1]*c[0]]);}
      if(volume.abs()<1e-12)throw const FormatException('内外を判定できません');final invert=(volume<0)!=inside;for(final i in component){if(flips[i]!=invert)reverse.add(i);}
    }
    return reverse.isEmpty?this:flipNormals(reverse);
  }
  MeshDocument geometry(List<List<double>> v,List<List<int>> f,{List<int>? assignments,List<Offset>? uvMapping,List<List<int>>? logicalMapping,MeshWeights? weightMapping}){
    if(skin!=null)throw const FormatException('先にスキンを解除してください');
    if(uv!=null&&uvMapping==null&&(f.length!=faces.length||List.generate(f.length,(i)=>i).any((i)=>f[i].join(',')!=faces[i].join(','))))throw const FormatException('手動UVを保持できない形状変更です。先にUVを解除してください');
    if(slots.isNotEmpty&&assignments==null&&(f.length!=faces.length||List.generate(f.length,(i)=>i).any((i)=>f[i].join(',')!=faces[i].join(','))))throw const FormatException('面材質の対応が必要です');
    final same=f.length==faces.length&&List.generate(f.length,(i)=>i).every((i)=>f[i][0]==faces[i][0]&&f[i][1]==faces[i][1]&&f[i][2]==faces[i][2]);
    if(shapeKeys852.isNotEmpty&&(!same||v.length!=vertices.length))throw const FormatException('シェイプキーの頂点対応を保持できる形状編集のみ可能です');
    if(uvSeams.isNotEmpty&&(!same||v.length!=vertices.length))throw const FormatException('UVシームを解除してから形状の接続を変更してください');
    final j=toJson()..remove('logical_faces')..remove('mesh_weights')..remove('curve_recipe');final partition=logicalMapping??(same?logicalFaces:null);
    if(!weights.isEmpty&&weightMapping==null&&(!same||v.length!=vertices.length))throw const FormatException('属性継承未対応の形状編集です。クリース・ウェイトを先に解除してください');
    if(!same||v.length!=vertices.length)j.remove('sculpt_mask898');
    final marks=weightMapping??weights;
    return MeshDocument.parse({...j,'schema':2,'vertices':v,'faces':f,if(partition!=null)'logical_faces':partition,if(!marks.isEmpty)'mesh_weights':marks.toJson(),if(uvMapping!=null)'uv':MeshUv.json(uvMapping),if(slots.isNotEmpty)'palette':{'slots':slots.map((m)=>m.toJson()).toList(),'faces':assignments??faceSlots}});
  }
  MeshDocument addMaterial(){if(slots.length>=15)throw const FormatException('材質は標準を含め16個まで');final r=renderSettings;return withPalette([...slots,MeshMaterial(rgb,specular:r.specular,roughness:r.roughness,emission:r.emission,unlit:r.unlit,pbr:r.pbr,metallic:r.metallic,occlusion:r.occlusion,opacity:r.opacity,ior:r.ior,transmission:r.transmission)],List.generate(faces.length,slotAt));}
  MeshShaderGraph? graphAtSlot(int slot)=>slot==0?shaderGraph:slots[slot-1].shaderGraph;
  ShaderSurface surfaceAtSlot(int slot){final m=slot==0?null:slots[slot-1],r=renderSettings;return ShaderSurface(m?.rgb??rgb,m?.metallic??r.metallic,m?.roughness??r.roughness,m?.emission??r.emission,m?.opacity??r.opacity,occlusion:m?.occlusion??r.occlusion);}
  MeshDocument withShaderGraph(int slot,MeshShaderGraph? graph){
    if(slot<0||slot>slots.length)throw const FormatException('材質選択不正');
    final j=toJson(),target=slot==0?j:slots[slot-1].toJson();
    target.remove('shader_graph');
    if(graph!=null){final s=graph.evaluate();
      // Reject an over-budget bake before allocating the new images.
      int pixels(MeshTexture? t)=>t==null?0:t.width*t.height;
      var projected=texturePixels-(graphAtSlot(slot)?.imagePixels??0)+graph.imagePixels;
      if(!graph.live&&graph.spatialColor)projected+=MeshShaderGraph.bakeSize*MeshShaderGraph.bakeSize-pixels(ownTexture(slot));
      if(!graph.live&&graph.spatialOrm){final old=ownOrm(slot);projected+=(math.max(MeshShaderGraph.bakeSize,old?.width??0)*math.max(MeshShaderGraph.bakeSize,old?.height??0)).toInt()-pixels(old);}
      if(projected>maxTexturePixels)throw const FormatException('ベイク後の画像合計は2097152画素まで');
      target['shader_graph']=graph.toJson();target['rgb']=graph.spatialColor?[255,255,255]:s.rgb;
      if(!graph.live&&graph.spatialColor){target['texture']=graph.bakeBaseColor().toJson();}
      if(!graph.live&&graph.spatialOrm){target['orm_map']=graph.bakeOrm(ownOrm(slot)).toJson();}
      if(graph.spatialOutputs&&uv==null)j['uv']=MeshUv.json(defaultUv());
      final metal=graph.spatialMetallic?1.0:s.metallic,rough=graph.spatialRoughness?1.0:s.roughness;
      if(slot==0){j['render']=renderSettings.edit(pbr:true,unlit:false,metallic:metal,roughness:rough,emission:s.emission,opacity:s.opacity,occlusion:graph.outputs.length==6?s.occlusion:null).toJson();}
      else{target.addAll({'pbr':true,'unlit':false,'metallic':metal,'roughness':rough,'emission':s.emission,'opacity':s.opacity,if(graph.outputs.length==6)'occlusion':s.occlusion});}
    }
    if(slot!=0){final next=slots.map((m)=>m.toJson()).toList();next[slot-1]=target;j['palette']={'slots':next,'faces':faceSlots};}
    return MeshDocument.parse(j);
  }
  MeshDocument updateMaterial(int slot,MeshMaterial value){if(slot<1||slot>slots.length)throw const FormatException('材質選択不正');final next=List<MeshMaterial>.of(slots);next[slot-1]=value;return withPalette(next,List.generate(faces.length,slotAt));}
  MeshDocument addNamedMaterial845({int? duplicate}){
    if(slots.length>=15)throw const FormatException('材質は標準を含め最大16件です');
    if(duplicate!=null&&(duplicate<1||duplicate>slots.length))throw const FormatException('材質選択不正');
    final stem=duplicate==null?'Material':slots[duplicate-1].name??'Material';
    final used={for(final m in slots)if(m.name!=null)m.name};
    var name=stem;
    for(var i=1;used.contains(name)||(duplicate!=null&&name==stem);i++){
      final head=String.fromCharCodes(stem.runes.take(25));
      name='$head.${i.toString().padLeft(3,'0')}';
    }
    if(duplicate==null){
      final next=addMaterial();
      final m=next.slots.last.edit(pbr:true,unlit:false);
      return next.updateMaterial(next.slots.length,m.named845(name));
    }
    return withPalette([...slots,slots[duplicate-1].named845(name)],List.generate(faces.length,slotAt));
  }
  MeshDocument assignMaterial(Set<int> selected,int slot){if(selected.isEmpty||slot<0||slot>slots.length||selected.any((i)=>i<0||i>=faces.length))throw const FormatException('面または材質選択不正');if(slots.isEmpty)return this;return withPalette(slots,List.generate(faces.length,(i)=>selected.contains(i)?slot:slotAt(i)));}
  /// Reorder a Blender-style material slot without changing its visual assignments.
  MeshDocument moveMaterialSlot844(int from,int to){
    if(from<1||to<1||from>slots.length||to>slots.length)throw const FormatException('材質選択不正');
    if(from==to)return this;
    if(modifiers.any((m)=>m.operand!=null))throw const FormatException('非破壊ブーリアンの材質番号を保持するため、先に適用または解除してください');
    final order=List<int>.generate(slots.length,(i)=>i+1)..removeAt(from-1)..insert(to-1,from);
    final lookup={0:0,for(var i=0;i<order.length;i++)order[i]:i+1};
    final json=toJson();
    json['palette']={'slots':[for(final old in order)slots[old-1].toJson()],
      'faces':List.generate(faces.length,(i)=>lookup[slotAt(i)]!)};
    if(curveRecipe case final recipe?)json['curve_recipe']=[
      for(final spline in recipe.splines){...spline.toJson(),'material':lookup[spline.material]!}
    ];
    return MeshDocument.parse(json);
  }
  MeshDocument removeMaterial(int slot){if(modifiers.any((m)=>m.operand!=null))throw const FormatException('非破壊ブーリアンの材質番号を保持するため、先に適用または解除してください');if(slot<1||slot>slots.length)throw const FormatException('材質選択不正');final next=List<MeshMaterial>.of(slots)..removeAt(slot-1);if(next.isEmpty){final json=toJson()..remove('palette')..remove('curve_recipe');return MeshDocument.parse(json);}return withPalette(next,List.generate(faces.length,(i){final old=slotAt(i);return old==slot?0:old>slot?old-1:old;}));}

  MeshDocument translate(Set<int> selected,int axis,double delta){if(selected.isEmpty||axis<0||axis>2||selected.any((i)=>i<0||i>=vertices.length))throw const FormatException('頂点選択不正');final v=vertices.map((p)=>List<double>.of(p)).toList();for(final i in selected){v[i][axis]+=delta;}return geometry(v,faces);}
  /// Replace the selected triangle with a translated cap, adding six side triangles.
  MeshDocument extrude(int faceIndex,double distance){if(faceIndex<0||faceIndex>=faces.length||!distance.isFinite||distance<=0)throw const FormatException('面選択不正');final v=vertices.map((p)=>List<double>.of(p)).toList();final f=faces.map((p)=>List<int>.of(p)).toList();if(v.length+3>maxVertices||f.length+6>maxFaces)throw const FormatException('メッシュ上限');final old=f[faceIndex];final n=normal(v,old);final len=math.sqrt(n.fold<double>(0,(s,x)=>s+x*x));final first=v.length;for(final i in old){v.add(List.generate(3,(j)=>v[i][j]+n[j]/len*distance));}final cap=[first,first+1,first+2];f[faceIndex]=cap;for(var i=0;i<3;i++){final j=(i+1)%3;f.add([old[i],old[j],cap[j]]);f.add([old[i],cap[j],cap[i]]);}return geometry(v,f,assignments:[for(var i=0;i<faces.length;i++)slotAt(i),...List<int>.filled(6,slotAt(faceIndex))]);}
  List<List<int>> get edges{final keys=<String>{};final result=<List<int>>[];for(final f in faces){for(var i=0;i<3;i++){final a=f[i],b=f[(i+1)%3];final lo=math.min(a,b),hi=math.max(a,b);if(keys.add('$lo:$hi'))result.add([lo,hi]);}}return result;}
  List<double> transform(List<double> p){
    final a=rotation.map((x)=>x*math.pi/180).toList();var x=p[0]*scale[0],y=p[1]*scale[1],z=p[2]*scale[2];
    final y1=y*math.cos(a[0])-z*math.sin(a[0]),z1=y*math.sin(a[0])+z*math.cos(a[0]);y=y1;z=z1;
    final x2=x*math.cos(a[1])+z*math.sin(a[1]),z2=-x*math.sin(a[1])+z*math.cos(a[1]);x=x2;z=z2;
    return [x*math.cos(a[2])-y*math.sin(a[2]),x*math.sin(a[2])+y*math.cos(a[2]),z];
  }
  Color get color=>Color.fromARGB(255,rgb[0],rgb[1],rgb[2]);
}
/// Pure JSON worker: no UI, native handle, or file access in the isolate.
Json bakeShaderGraphWorker(Json request){
  final base=MeshDocument.parse(request['document']);
  return base.withShaderGraph(request['slot'] as int,MeshShaderGraph.parse(request['graph'])).toJson();
}

MeshDocument meshNumericTransform(MeshDocument doc,Set<int> ids,String operation,int axis,double amount,{bool uniform=false,bool objectMode=false}){
  if(!['move','rotate','scale'].contains(operation)||ids.isEmpty||axis<0||axis>2||!amount.isFinite||ids.any((i)=>i<0||i>=doc.vertices.length))throw const FormatException('変形入力不正');
  if(operation=='move')return doc.translate(ids,axis,amount);
  if(operation=='scale'&&amount<=0)throw const FormatException('倍率は正の数を指定してください');
  if(objectMode){final values=List<double>.of(operation=='rotate'?doc.rotation:doc.scale);for(var i=0;i<3;i++){if(i==axis||uniform){values[i]=operation=='rotate'?((values[i]+amount+180)%360)-180:values[i]*amount;}}return MeshDocument.parse((operation=='rotate'?doc.edit(rotation:values):doc.edit(scale:values)).toJson());}
  final vertices=doc.vertices.map((v)=>List<double>.of(v)).toList();final center=List<double>.generate(3,(a)=>ids.fold<double>(0,(sum,i)=>sum+vertices[i][a])/ids.length);
  for(final i in ids){final v=vertices[i];if(operation=='scale'){for(var a=0;a<3;a++){if(uniform||a==axis)v[a]=center[a]+(v[a]-center[a])*amount;}}else if(operation=='rotate'){final a=(axis+1)%3,b=(axis+2)%3,rad=amount*math.pi/180,x=v[a]-center[a],y=v[b]-center[b];v[a]=center[a]+x*math.cos(rad)-y*math.sin(rad);v[b]=center[b]+x*math.sin(rad)+y*math.cos(rad);}else{throw const FormatException('変形種別不正');}}
  return doc.geometry(vertices,doc.faces);
}
enum MeshMode { object,vertex,edge,face,part }
/// Editor-only camera. Never serialized into AVSM or applied to export geometry.
class MeshView {
  const MeshView({this.pitch=0,this.yaw=0,this.zoom=1,this.pan=Offset.zero});
  final double pitch,yaw,zoom;
  final Offset pan;
  MeshView edit({double? pitch,double? yaw,double? zoom,Offset? pan})=>MeshView(pitch:pitch??this.pitch,yaw:yaw??this.yaw,zoom:zoom??this.zoom,pan:pan??this.pan);
  List<double> transform(List<double> p){
    final a=yaw*math.pi/180,b=pitch*math.pi/180;
    final x=p[0]*math.cos(a)+p[2]*math.sin(a),z=-p[0]*math.sin(a)+p[2]*math.cos(a);
    return [x,p[1]*math.cos(b)-z*math.sin(b),p[1]*math.sin(b)+z*math.cos(b)];
  }
  Offset project(List<double> p,Size size)=>size.center(Offset.zero)+pan+Offset(p[0]*92,-p[1]*92)*(math.min(size.width/960,size.height/540)*zoom);
  Offset localAxis(MeshDocument doc,int axis,Size size){
    final unit=List<double>.generate(3,(i)=>i==axis?1.0:0.0);
    return project(transform(doc.transform(unit)),size)-project([0,0,0],size);
  }
}
Offset meshProject(List<double> p,Size size)=>const MeshView().project(p,size);
/// Convert total screen drag to local mesh units. End-on axes are not draggable.
double? meshAxisDelta(Offset drag,Offset axis){
  if(axis.distanceSquared<16)return null;
  return (drag.dx*axis.dx+drag.dy*axis.dy)/axis.distanceSquared;
}
enum MeshDragTool { orbit,pan,x,y,z }
/// Picking uses projected geometry and front-most depth for overlapping candidates.
int? meshPick(MeshDocument doc,MeshMode mode,Offset point,Size size,{MeshView view=const MeshView(),bool logical=false}){
  if(mode==MeshMode.object)return null;
  if(mode==MeshMode.part){final hit=meshPick(doc,MeshMode.face,point,size,view:view);if(hit==null)return null;final vertex=doc.faces[hit].first;final part=doc.components.indexWhere((ids)=>ids.contains(vertex));return part<0?null:part;}
  final v=doc.vertices.map((p)=>view.transform(doc.transform(p))).toList(),p=v.map((x)=>view.project(x,size)).toList();
  int? best;var distance=double.infinity,depth=double.negativeInfinity;
  void consider(int i,double d,double z){if(d<=12&&(d<distance-0.5||((d-distance).abs()<=0.5&&z>depth))){best=i;distance=d;depth=z;}}
  if(mode==MeshMode.vertex){for(var i=0;i<p.length;i++)consider(i,(p[i]-point).distance,v[i][2]);}
  if(mode==MeshMode.edge){final edges=doc.edges;for(var i=0;i<edges.length;i++){if(logical&&doc.logicalTopology.isHidden(edges[i]))continue;final a=edges[i][0],b=edges[i][1];final d=p[b]-p[a],rel=point-p[a];final t=d.distanceSquared<1e-9?0.0:((rel.dx*d.dx+rel.dy*d.dy)/d.distanceSquared).clamp(0.0,1.0).toDouble();consider(i,(p[a]+d*t-point).distance,v[a][2]*(1-t)+v[b][2]*t);}}
  if(mode==MeshMode.face){double cross2(Offset a,Offset b)=>a.dx*b.dy-a.dy*b.dx;final faces=doc.faces;for(var i=0;i<faces.length;i++){final a=faces[i][0],b=faces[i][1],c=faces[i][2];final u=p[b]-p[a],w=p[c]-p[a],r=point-p[a];final area=cross2(u,w);if(area.abs()<1e-9)continue;final t=cross2(r,w)/area,k=cross2(u,r)/area;if(t>=-1e-7&&k>=-1e-7&&t+k<=1+1e-7)consider(i,0,v[a][2]*(1-t-k)+v[b][2]*t+v[c][2]*k);}}
  return best;
}
/// Workbench cursor picking uses the exact projection used to paint the
/// visible mesh and grid. It never opens a second renderer to place a cursor.
List<double>? workbenchCursorPoint931(MeshDocument doc,MeshView view,Offset point,Size size,List<double> previous,{bool surfaceOnly=false}){
 if(size.isEmpty||!size.isFinite||!point.isFinite||!(Offset.zero&size).contains(point))return null;
 final vertices=doc.vertices.map(doc.transform).toList(growable:false);
 final rotated=vertices.map(view.transform).toList(growable:false);
 final pixels=rotated.map((p)=>view.project(p,size)).toList(growable:false);
 double cross(Offset a,Offset b)=>a.dx*b.dy-a.dy*b.dx;
 List<double>? bounded(List<double> m){
   // Display is Y-up; persisted scene coordinates are Blender Z-up.
   final world=[m[0],-m[2],m[1]];
   return world.every((v)=>v.isFinite&&v.abs()<=1000)?world:null;
 }
 var depth=double.negativeInfinity;
 List<double>? surface;
 for(final face in doc.faces){
   final a=face[0],b=face[1],c=face[2],u=pixels[b]-pixels[a],v=pixels[c]-pixels[a],q=point-pixels[a];
   final den=cross(u,v);if(den.abs()<1e-7)continue;
   final j=cross(q,v)/den,k=cross(u,q)/den,i=1-j-k;
   if(i< -1e-8||j< -1e-8||k< -1e-8)continue;
   final z=rotated[a][2]*i+rotated[b][2]*j+rotated[c][2]*k;
   if(z<=depth)continue;
   depth=z;surface=List.generate(3,(x)=>vertices[a][x]*i+vertices[b][x]*j+vertices[c][x]*k);
 }
 if(surface!=null)return bounded(surface);
 if(surfaceOnly)return null;
 final axes=modelingGridAxes(view.yaw,view.pitch);
 // First intersect the visible grid. At an almost edge-on angle use the
 // best-conditioned view-aligned world plane through the current cursor.
 final origin=view.project(view.transform(const [0,0,0]),size);
 Offset axis(int i)=>view.project(view.transform(modelingAxisVector(i)),size)-origin;
 List<double>? plane((int,int) ab,List<double> base){
   final a=axis(ab.$1),b=axis(ab.$2),den=cross(a,b);
   if(den.abs()<math.max(1e-7,a.distance*b.distance*.015))return null;
   final q=point-view.project(view.transform(base),size),u=cross(q,b)/den,v=cross(a,q)/den;
   final x=modelingAxisVector(ab.$1),y=modelingAxisVector(ab.$2);
   return bounded(List.generate(3,(i)=>base[i]+x[i]*u+y[i]*v));
 }
 final floor=plane(axes,const [0,0,0]);if(floor!=null)return floor;
 final planes=[(0,1),(1,2),(2,0)]..sort((a,b)=>cross(axis(b.$1),axis(b.$2)).abs().compareTo(cross(axis(a.$1),axis(a.$2)).abs()));
 return plane(planes.first,modelingWorldToMesh(previous));
}

class MeshEditor extends StatefulWidget{
  const MeshEditor({super.key,required this.initial,this.pathSources=const [],this.onApply,this.enabled=true,this.onObjectFocus,this.onObjectCommand,this.workbenchHeader,this.workbenchAddMenu,this.workbenchSceneMenus=const [],this.workbenchAuxiliary,this.workbenchSceneSettings,this.workbenchCursor=const [0,0,0],this.onCameraView,this.onWorkbenchCursor931,this.workbenchOutliner,this.workbenchPose,this.workbenchPhysics,this.workbenchRender,this.workbenchWorld,this.workbenchOutput,this.objectName,this.shapeTarget852=false,this.shapeClock853});final MeshDocument initial;
  final ValueChanged<List<double>>? onWorkbenchCursor931;
 final Widget? workbenchHeader,workbenchAddMenu,workbenchOutliner,workbenchPose,workbenchPhysics,workbenchRender,workbenchWorld,workbenchOutput;
  final List<Widget> workbenchSceneMenus;
  final String? workbenchAuxiliary;
  final Json? workbenchSceneSettings;
  final List<double> workbenchCursor;
  final VoidCallback? onCameraView;
  final String? objectName;
  final bool shapeTarget852;
  final ShapeClock853? shapeClock853;
  final Future<void> Function(MeshDocument)? onApply;
  final bool enabled;
  final VoidCallback? onObjectFocus;
  final ValueChanged<String>? onObjectCommand;
  final List<({String name,Future<MeshDocument> Function() load})> pathSources;
  @override State<MeshEditor> createState()=>_MeshEditorState();
}
class _MeshEditorState extends State<MeshEditor>{
  void refreshShapeEditor852(VoidCallback change){if(mounted)setState(change);}
  bool get shapeTarget852=>widget.shapeTarget852;
  late int activeShape852=widget.initial.shapeKeys852.length==1?0:-1;
  Widget shapeKeysPanel852()=>_shapeKeysPanel852(this);
  late MeshDocument doc;bool wire=false,multi=false,logical=false;int loopCuts=1,bevelSegments=1;double loopSlide=0,vertexSlide=.25,edgeSlide=.25,attributeWeight=1,bevelDepth=.1,bevelAngle=30;int? slideTarget;MeshMode mode=MeshMode.object;Set<int> picked={};String editError='';
  int cutAxis=0,cutSide=0;double cutOffset=0,insetWidth=.1;bool cutCap=false;
  final history=<MeshDocument>[],redo=<MeshDocument>[];
  // Bound history by retained geometry and image size as well as entry count.
  void pushHistory(List<MeshDocument> list,MeshDocument value){list.add(value);while(list.length>32||(list.length>1&&(list.fold<int>(0,(n,d)=>n+d.texturePixels)>8*1024*1024||list.fold<int>(0,(n,d)=>n+(1+d.shapeKeys852.length)*d.vertices.length+d.faces.length+(d.uv?.length??0))>262144))){list.removeAt(0);}}
  MeshView view=const MeshView();MeshDragTool tool=MeshDragTool.orbit;
  bool workbenchCursor931=false;
  MeshDocument? dragBase;Set<int> dragSelection={};Offset dragTotal=Offset.zero,dragAxis=Offset.zero;
  int? dragIndex;
  void beginDrag(Size size){
    if(tool==MeshDragTool.orbit||tool==MeshDragTool.pan||mode==MeshMode.object||picked.isEmpty)return;
    final i=tool.index-MeshDragTool.x.index;
    final a=view.localAxis(doc,i,size);
    if(a.distanceSquared<16){setState(()=>editError='視線方向の軸です。視点を回転してください');return;}
    setState((){dragBase=doc;dragSelection=Set.of(selectedVertices);dragAxis=a;dragIndex=i;dragTotal=Offset.zero;});
  }
  void updateDrag(Offset delta){
    if(dragBase!=null){
      dragTotal+=delta;
      final amount=meshAxisDelta(dragTotal,dragAxis);if(amount==null)return;
      try{final next=amount.abs()<1e-9?dragBase!:dragBase!.translate(dragSelection,dragIndex!,amount);setState((){doc=next;editError='';});}
      on FormatException catch(e){setState(()=>editError=e.message);}return;
    }
    if(tool==MeshDragTool.orbit){setState(()=>view=view.edit(pitch:wrap(view.pitch+delta.dy),yaw:wrap(view.yaw+delta.dx)));}
    if(tool==MeshDragTool.pan){setState(()=>view=view.edit(pan:view.pan+delta));}
  }
  void finishDrag({bool cancel=false}){
    final base=dragBase;if(base==null)return;
    setState((){
      if(cancel){doc=base;}else if(doc!=base){pushHistory(history,base);redo.clear();}
      dragBase=null;dragIndex=null;dragSelection={};editError=!cancel&&base.curveRecipe!=null&&doc.curveRecipe==null?'カーブ設定を解除しました（Undoで復元可能）':'';
    });
  }
  Set<int> get selectedVertices=>doc.selectionVertices(mode,picked);
  int get elementCount=>switch(mode){MeshMode.object=>0,MeshMode.vertex=>doc.vertices.length,MeshMode.edge=>doc.edges.length,MeshMode.face=>doc.faces.length,MeshMode.part=>doc.components.length};
  void pick(int? hit){if(dragBase!=null)return;setState((){final additive=multi||HardwareKeyboard.instance.isShiftPressed;final next=additive?Set<int>.of(picked):<int>{};if(hit!=null){final group=logical&&mode==MeshMode.face?doc.logicalTopology.expand(hit):{hit};if(additive&&group.every(next.contains)){next.removeAll(group);}else{next.addAll(group);}}picked=next;if(picked.isEmpty&&tool.index>=2)tool=MeshDragTool.orbit;editError='';});}
  Set<int> uvPicked={}; bool uvIsland=true,uvMulti=false; Offset uvDrag=Offset.zero; double uvDragFactor=1;
  void geometryEdit(MeshDocument Function() update,{bool clear=false}){if(dragBase!=null)return;try{final next=update();final lost=doc.logicalFaces!=null&&next.logicalFaces==null;final lostCurve=doc.curveRecipe!=null&&next.curveRecipe==null;setState((){pushHistory(history,doc);redo.clear();doc=next;if(clear){uvPicked={};picked={};tool=MeshDragTool.orbit;if(doc.skin!=null)mode=MeshMode.object;}editError=lostCurve?'カーブ設定を解除し通常メッシュに変換しました（Undoで復元可能）':lost?'論理面の保存グループを解除しました（Undoで復元可能）':'';});}on FormatException catch(e){setState(()=>editError=e.message);}}
  void restoreGeometry(List<MeshDocument> from,List<MeshDocument> to){if(dragBase!=null)return;if(from.isEmpty){if(inline&&identical(doc,widget.initial))widget.onObjectCommand?.call(identical(from,history)?'undo':'redo');return;}setState((){pushHistory(to,doc);final previous=from.removeLast();final m=previous.renderSettings;final current=doc.renderSettings;final restored=current.edit(specular:m.specular,roughness:m.roughness,emission:m.emission,unlit:m.unlit,pbr:m.pbr,metallic:m.metallic,occlusion:m.occlusion,opacity:m.opacity,ior:m.ior,transmission:m.transmission,environmentStrength:m.environmentStrength,environmentYaw:m.environmentYaw,exposure:m.exposure,toneMap:m.toneMap,environmentBackground:m.environmentBackground);doc=previous.withRender(doc.render==null&&previous.render==null?null:restored);picked={};uvPicked={};tool=MeshDragTool.orbit;if(doc.skin!=null)mode=MeshMode.object;editError='';});}

  final FocusNode viewportFocus=FocusNode(debugLabel:'3D viewport');
  bool savingInline=false,toolsOpen=true,itemSidebarOpen=false;
  int? navigationPointer; int? ringAxis; double? ringPreviousAngle; double ringTotal=0;
  bool overlayGrid=true;int propertyPage=0; String? gizmoOperation; Offset? gizmoStart;
  bool get workbench=>widget.workbenchOutliner!=null;
  bool get dirty=>!identical(doc,widget.initial);
  // Transient gesture state only: the existing document/history is the sole edit authority.
  String? modalOperation; int? modalAxis; bool modalSnap=false; String modalNumeric='';
  Offset? mousePosition,modalOrigin; Size viewportSize=Size.zero;
  bool modalValid=true,boxArmed=false;
  String selectShape880='box';
  final selectStroke880=<Offset>[];
  double selectRadius880=28;
  void armSelection880(String shape){
    setState((){boxArmed=true;boxStart=null;boxEnd=null;selectStroke880.clear();selectShape880=shape;});
    viewportFocus.requestFocus();
  }

  MeshDocument? lastModalBase,lastModalResult;
  MeshDocument Function(String)? lastModalReplay;
  int? lastAdjustmentCount;String lastCountLabel='';MeshDocument Function(double,int)? lastCountReplay;
  String lastModalValue='',lastAdjustmentLabel='変形量（移動 / 度 / 倍率）';
  bool get canAdjustLast=>lastModalReplay!=null&&identical(doc,lastModalResult)&&history.isNotEmpty&&identical(history.last,lastModalBase)&&dragBase==null;
  Future<void> adjustLastModal()async{
    if(!canAdjustLast){setState(()=>editError='調整できる直前の操作がありません');return;}
    final expected=doc,replay=lastModalReplay!,countReplay=lastCountReplay;var value=lastModalValue,count=lastAdjustmentCount?.toString()??'1';
    final result=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.e5ac600b72aa113d')),content:Column(mainAxisSize:MainAxisSize.min,children:[TextFormField(autofocus:true,initialValue:value,decoration:InputDecoration(labelText:lastAdjustmentLabel),keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true),onChanged:(v)=>value=v),if(countReplay!=null)TextFormField(initialValue:count,decoration:InputDecoration(labelText:lastCountLabel),keyboardType:TextInputType.number,onChanged:(v)=>count=v)]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,value),child: Text(avsMessage822(context,'gui.26f3161d96c7ddfc')))]));
    if(!mounted||result==null||!canAdjustLast||!identical(doc,expected))return;
    try{if(double.tryParse(result)?.isFinite!=true)throw const FormatException('有限の数値を指定してください');final n=int.tryParse(count);if(countReplay!=null&&(n==null||n<1||n>8))throw const FormatException('個数は1〜8');final next=countReplay==null?replay(result):countReplay(double.parse(result),n!);setState((){doc=next;lastModalResult=next;lastModalValue=result;if(countReplay!=null)lastAdjustmentCount=n;redo.clear();editError='';});}on FormatException catch(e){setState(()=>editError=e.message);}
    viewportFocus.requestFocus();
  }
  /// Capture the immutable pre-operation document and selected elements. F9
  /// replaces the latest result without appending another history entry.
  void adjustableGeometry(String label,double value,MeshDocument Function(MeshDocument,Set<int>,double) operation,{bool clear=true,bool allowEmpty=false}){
    if(dragBase!=null||(!allowEmpty&&picked.isEmpty))return;
    final before=doc,ids=Set<int>.of(picked);
    MeshDocument replay(double v){if(!v.isFinite)throw const FormatException('有限の数値を指定してください');return operation(before,ids,v);}
    geometryEdit(()=>replay(value),clear:clear);
    if(identical(before,doc))return;
    lastCountReplay=null;lastAdjustmentCount=null;lastModalBase=before;lastModalResult=doc;lastAdjustmentLabel=label;lastModalValue=value.toString();
    lastModalReplay=(raw){final n=double.tryParse(raw);if(n==null)throw const FormatException('数値不正');return replay(n);};
  }
  void adjustableExtrude(){final useLogical=logical;adjustableGeometry('押し出し距離',.25,(base,ids,v)=>useLogical?base.logicalTopology.extrudeRegion(ids,v):base.extrude(ids.single,v));}
  void adjustableInset()=>adjustableGeometry('インセット幅',insetWidth,(base,ids,v)=>base.insetFaces(ids,v));
  void adjustableBevel(bool weighted){final edge=mode==MeshMode.edge,segments=edge?bevelSegments:1,slot=materialSlot.clamp(0,doc.slots.length).toInt(),before=doc,ids=Set<int>.of(picked);MeshDocument run(double v,int count)=>MeshConvexBevel.apply(before,ids,v,edge:edge,weighted:weighted,segments:count,material:slot);adjustableGeometry('ベベル幅',bevelDepth,(base,ids,v)=>run(v,segments));if(edge&&!identical(before,doc)){lastCountReplay=run;lastAdjustmentCount=segments;lastCountLabel='セグメント数';}}
  void adjustableLoopCut(){final cuts=loopCuts,before=doc,ids=Set<int>.of(picked);MeshDocument run(double v,int count){final ring=before.logicalTopology.edgeRing(ids.first);if(ids.length!=1&&(ring.length!=ids.length||!ring.containsAll(ids)))throw const FormatException('単一の辺または辺リングを選択してください');return before.logicalTopology.loopCut(ring.reduce(math.min),cuts:count,slide:v);}adjustableGeometry('ループカットのスライド',loopSlide,(base,ids,v)=>run(v,cuts));if(!identical(before,doc)){lastCountReplay=run;lastAdjustmentCount=cuts;lastCountLabel='カット数';}}
  bool proportional=false,boundsPivot=false; double influenceRadius=2; int influenceFalloff=0; List<double>? modalInfluence;
  void rebuildInfluence(){modalInfluence=proportional&&mode!=MeshMode.object&&dragBase!=null?meshInfluenceWeights(dragBase!,dragSelection,influenceRadius,influenceFalloff):null;}
  void toggleProportional(){if(mode==MeshMode.object)return;setState((){proportional=!proportional;rebuildInfluence();});if(modalActive)updateModal(mousePosition??modalOrigin!);}

  bool shadePie=false; int viewportShade=2;
  void chooseViewportShade(int value){setState((){viewportShade=value;wire=value==0;shadePie=false;});viewportFocus.requestFocus();}
  void toggleShadePie(){cancelViewportGesture();setState(()=>shadePie=!shadePie);viewportFocus.requestFocus();}
  KeyEventResult shadeKey(KeyEvent e){if(e is KeyDownEvent){final k=e.logicalKey;final option=([LogicalKeyboardKey.digit4,LogicalKeyboardKey.numpad4,LogicalKeyboardKey.arrowLeft].contains(k)?0:[LogicalKeyboardKey.digit6,LogicalKeyboardKey.numpad6,LogicalKeyboardKey.arrowRight].contains(k)?1:[LogicalKeyboardKey.digit2,LogicalKeyboardKey.numpad2,LogicalKeyboardKey.arrowDown].contains(k)?2:[LogicalKeyboardKey.digit8,LogicalKeyboardKey.numpad8,LogicalKeyboardKey.arrowUp].contains(k)?3:null);if(option!=null){chooseViewportShade(option);}else if(k==LogicalKeyboardKey.escape||k==LogicalKeyboardKey.keyZ){setState(()=>shadePie=false);}}return KeyEventResult.handled;} Offset? boxStart,boxEnd;
  bool get modalActive=>modalOperation!=null;
  void startModal(String operation){
    if(dragBase!=null||boxArmed||!widget.enabled||widget.workbenchAuxiliary!=null||savingInline||shaderBaking||doc.skin!=null)return;
    final ids=mode==MeshMode.object?{for(var i=0;i<doc.vertices.length;i++)i}:Set<int>.of(selectedVertices);
    if(ids.isEmpty||viewportSize.isEmpty)return;
    setState((){dragBase=doc;dragSelection=ids;modalOperation=operation;modalAxis=null;modalOrigin=mousePosition??viewportSize.center(Offset.zero);modalNumeric='';modalValid=true;editError='';rebuildInfluence();});
    viewportFocus.requestFocus();
  }
  void updateModal(Offset position){
    if(!modalActive||dragBase==null||modalOrigin==null)return;
    try{
      final next=meshModalTransform(dragBase!,dragSelection,modalOperation!,modalAxis,position-modalOrigin!,view,viewportSize,numeric:modalNumeric,snap:modalSnap,objectMode:mode==MeshMode.object,influence:modalInfluence,boundsPivot:boundsPivot);
      setState((){doc=next;modalValid=true;editError='';});
    }on FormatException catch(e){setState((){doc=dragBase!;modalValid=false;editError=e.message;});}
  }
  void endModal({bool cancel=false}){
    if(!modalActive)return;
    if(!cancel&&!modalValid)return;
    if(!cancel&&dragBase!=null&&!identical(doc,dragBase)&&(modalOperation!='move'||modalAxis!=null||modalNumeric.isNotEmpty)){
      final base=dragBase!,ids=Set<int>.of(dragSelection),operation=modalOperation!,axis=modalAxis,delta=(mousePosition??modalOrigin!)-modalOrigin!,capturedView=view,size=viewportSize,snap=modalSnap,objectMode=mode==MeshMode.object,influence=modalInfluence==null?null:List<double>.of(modalInfluence!),bounds=boundsPivot;
      lastCountReplay=null;lastAdjustmentCount=null;lastModalBase=base;lastModalResult=doc;lastAdjustmentLabel='変形量（移動 / 度 / 倍率）';
      final raw=operation=='rotate'?(delta.dx-delta.dy)*.5:operation=='scale'?math.exp(((delta.dx-delta.dy)/150).clamp(-4.0,4.0).toDouble()):axis==null?0.0:meshAxisDelta(delta,capturedView.localAxis(base,axis,size))??0.0;final step=operation=='rotate'?5.0:0.1;lastModalValue=modalNumeric.isNotEmpty?modalNumeric:(snap?(raw/step).round()*step:raw).toStringAsFixed(4);
      lastModalReplay=(value)=>meshModalTransform(base,ids,operation,axis,delta,capturedView,size,numeric:value,snap:snap,objectMode:objectMode,influence:influence,boundsPivot:bounds);
    }
    modalOperation=null;modalAxis=null;modalNumeric='';modalOrigin=null;modalInfluence=null;gizmoStart=null;ringAxis=null;ringPreviousAngle=null;ringTotal=0;
    finishDrag(cancel:cancel);
  }
  void cancelViewportGesture(){if(modalActive){endModal(cancel:true);}else if(dragBase!=null){finishDrag(cancel:true);}if(boxArmed||boxStart!=null)setState((){boxArmed=false;boxStart=null;boxEnd=null;});}
  void finishBox(){
    final a=boxStart,b=boxEnd;if(a==null||b==null){setState(()=>boxArmed=false);return;}
    final ids=switch(selectShape880){
      'circle'=>meshRegionSelection880(doc,mode,(p)=>meshCircleStrokeContains880(selectStroke880,p,selectRadius880),viewportSize,view:view,logical:logical),
      'lasso'=>meshRegionSelection880(doc,mode,(p)=>meshLassoContains880(selectStroke880,p),viewportSize,view:view,logical:logical),
      _=>meshBoxSelection(doc,mode,Rect.fromPoints(a,b),viewportSize,view:view,logical:logical),
    };
    setState((){picked=HardwareKeyboard.instance.isShiftPressed?{...picked,...ids}:ids;multi=true;boxArmed=false;boxStart=null;boxEnd=null;selectStroke880.clear();tool=MeshDragTool.orbit;});
  }
  KeyEventResult modalKey(KeyEvent e){
    if(e is! KeyDownEvent&&e is! KeyRepeatEvent)return KeyEventResult.handled;
    final k=e.logicalKey,hw=HardwareKeyboard.instance;
    if(k==LogicalKeyboardKey.escape){endModal(cancel:true);return KeyEventResult.handled;}
    if(k==LogicalKeyboardKey.enter||k==LogicalKeyboardKey.numpadEnter){endModal();return KeyEventResult.handled;}
    final axis=[LogicalKeyboardKey.keyX,LogicalKeyboardKey.keyY,LogicalKeyboardKey.keyZ].indexOf(k);
    if(axis>=0&&e is KeyDownEvent){setState(()=>modalAxis=modalAxis==axis?null:axis);}
    else if(k==LogicalKeyboardKey.keyO&&e is KeyDownEvent){toggleProportional();return KeyEventResult.handled;}
    else if(k==LogicalKeyboardKey.tab&&hw.isShiftPressed&&e is KeyDownEvent){setState(()=>modalSnap=!modalSnap);}
    else if(k==LogicalKeyboardKey.backspace){if(modalNumeric.isNotEmpty)setState(()=>modalNumeric=modalNumeric.substring(0,modalNumeric.length-1));}
    else if(!hw.isControlPressed&&!hw.isMetaPressed&&!hw.isAltPressed){
      final label=k==LogicalKeyboardKey.numpadDecimal?'.':k==LogicalKeyboardKey.numpadSubtract?'-':k.keyLabel;
      final text=RegExp(r'^[0-9.\-]$').hasMatch(label)?label:(RegExp(r'^Numpad [0-9]$').hasMatch(label)?label.substring(label.length-1):'');
      if(text.isNotEmpty&&modalNumeric.length<16)setState(()=>modalNumeric+=text);
    }
    updateModal(mousePosition??modalOrigin!);return KeyEventResult.handled;
  }
  bool get inline=>widget.onApply!=null;
  @override void dispose(){viewportFocus.dispose();super.dispose();}
  Future<void> confirmEdit()async{
    if(!widget.enabled||savingInline||dragBase!=null||shaderBaking)return;
    if(!inline){Navigator.pop(context,doc);return;}
    if(identical(doc,widget.initial))return;
    setState(()=>savingInline=true);
    try{await widget.onApply!(doc);}catch(e){if(mounted)setState(()=>editError='$e');}
    finally{if(mounted)setState(()=>savingInline=false);}
  }
  void setMeshMode(MeshMode next){if(doc.skin!=null||dragBase!=null)return;setState((){mode=next;picked={};tool=MeshDragTool.orbit;editError='';});}
  void sceneCommand(String command){if(!identical(doc,widget.initial)){setState(()=>editError='先に変更を確定または取り消してください');return;}widget.onObjectCommand?.call(command);}
  void selectAllMesh(bool all){if(dragBase!=null)return;if(mode==MeshMode.object){sceneCommand(all?'selectAll':'deselectAll');return;}setState((){picked=all?Set<int>.from(List.generate(elementCount,(i)=>i)):<int>{};multi=all;tool=MeshDragTool.orbit;});}
  Future<void> numericTransform(String operation)async{
    if(dragBase!=null||!widget.enabled||doc.skin!=null)return;
    final before=doc,ids=mode==MeshMode.object?Set<int>.from(List.generate(doc.vertices.length,(i)=>i)):Set<int>.of(selectedVertices);
    if(ids.isEmpty)return;
    int axis=operation=='rotate'?2:0;bool uniform=operation=='scale';
    final text=TextEditingController(text:operation=='scale'?'1':'0');
    final result=await showDialog<({int axis,double value,bool uniform})>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,update)=>AlertDialog(title:Text(switch(operation){'move'=>avsMessage822(context,'gui.3d2adfec22786df6'),'rotate'=>avsMessage822(context,'gui.6532c1c222bc88db'),_=>avsMessage822(context,'gui.26987a189aa7c2ca')}),content:Column(mainAxisSize:MainAxisSize.min,children:[Wrap(children:[for(var i=0;i<3;i++)ChoiceChip(label:Text('XYZ'[i]),selected:axis==i&&!uniform,onSelected:(_)=>update((){axis=i;uniform=false;})),if(operation=='scale')ChoiceChip(label: Text(avsMessage822(context,'gui.20daf19d842fc952')),selected:uniform,onSelected:(_)=>update(()=>uniform=true))]),TextField(controller:text,autofocus:true,keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true),decoration: InputDecoration(labelText:avsMessage822(context,'gui.910d2d65557aea5d')),onSubmitted:(v){final n=double.tryParse(v);if(n!=null&&n.isFinite)Navigator.pop(ctx,(axis:axis,value:n,uniform:uniform));})]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:(){final n=double.tryParse(text.text);if(n!=null&&n.isFinite)Navigator.pop(ctx,(axis:axis,value:n,uniform:uniform));},child: Text(avsMessage822(context,'gui.27c55bf4ef6632d4')))])));
    text.dispose();if(!mounted||result==null||!identical(doc,before))return;
    geometryEdit(()=>meshNumericTransform(before,ids,operation,result.axis,result.value,uniform:result.uniform,objectMode:mode==MeshMode.object));
    if(mounted)viewportFocus.requestFocus();
  }
  Map<String,VoidCallback> meshCommands()=>{
    '移動 / Move (G)':()=>numericTransform('move'),'回転 / Rotate (R)':()=>numericTransform('rotate'),'拡大縮小 / Scale (S)':()=>numericTransform('scale'),
    '編集モード (Tab)':()=>setMeshMode(mode==MeshMode.object?MeshMode.vertex:MeshMode.object),
    '全選択 (A)':()=>selectAllMesh(true),'選択解除 (Alt+A)':()=>selectAllMesh(false),
    if(mode!=MeshMode.object)'範囲選択 (B)':()=>armSelection880('box'),
    'スナップ切替 (Shift+Tab)':()=>setState(()=>modalSnap=!modalSnap),
    '全体表示 (Home)':()=>setState(()=>view=const MeshView(pitch:25,yaw:35)),
    'シェーディング (Z)':toggleShadePie,
    '最後の操作を調整 (F9)':adjustLastModal,
    'Undo (Ctrl+Z)':()=>restoreGeometry(history,redo),'Redo (Ctrl+Shift+Z)':()=>restoreGeometry(redo,history),
    if(mode==MeshMode.face&&picked.isNotEmpty)...{
      if(logical||picked.length==1)'面を押し出し (E)':adjustableExtrude,
      '面をインセット (I)':adjustableInset,
      '面を削除 (Delete)':()=>geometryEdit(()=>doc.deleteFaces(picked),clear:true),
    },
    if(mode==MeshMode.edge&&picked.length==1)'ループカット (Ctrl+R)':adjustableLoopCut,
    if((mode==MeshMode.edge||mode==MeshMode.vertex)&&picked.isNotEmpty)'穴埋め (F)':()=>geometryEdit(()=>doc.fillBoundary(picked,vertexMode:mode==MeshMode.vertex,material:materialSlot.clamp(0,doc.slots.length).toInt()),clear:true),
  };
  Future<void> searchMeshCommands()async{
    final commands=meshCommands();String query='';
    final result=await showDialog<String>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,update)=>AlertDialog(title: Text(avsMessage822(context,'gui.177cfed9577852ed')),content:SizedBox(width:420,height:320,child:Column(children:[TextField(autofocus:true,onChanged:(v)=>update(()=>query=v.toLowerCase()),decoration: InputDecoration(prefixIcon:Icon(Icons.search),hintText:avsMessage822(context,'gui.07005c1b617326f9'))),Expanded(child:ListView(children:[for(final name in commands.keys.where((n)=>n.toLowerCase().contains(query)))ListTile(title:Text(name),onTap:()=>Navigator.pop(ctx,name))]))])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e')))])));
    if(mounted&&result!=null){commands[result]?.call();viewportFocus.requestFocus();}
  }
  Future<void> openViewportKnife()async{final before=doc,selection=Set<int>.of(picked);try{final groups=before.logicalTopology.groups.where((g)=>g.triangles.any(selection.contains)).toList();final chain=groups.length>1&&logical?MeshChainKnife(before,selection):null;final single=chain==null?MeshKnife(before,selection):null;final result=await showDialog<MeshDocument>(context:context,builder:(_)=>_ViewportKnifeDialog(before,selection,view,single:single,chain:chain));if(mounted&&result!=null&&identical(doc,before))geometryEdit(()=>result,clear:true);}on FormatException catch(e){if(mounted)setState(()=>editError=e.message);}}
  Future<void> addPrimitiveMenu()async{
    if(widget.onObjectCommand==null||!identical(doc,widget.initial)){setState(()=>editError='先に変更を確定または取り消してください');return;}
    final box=viewportFocus.context?.findRenderObject();final at=box is RenderBox?box.localToGlobal(mousePosition??box.size.center(Offset.zero)):Offset.zero;
    final value=await contextChoice(context,at,<PopupMenuEntry<String>>[for(final e in blenderShapes842.entries)PopupMenuItem(value:e.key,child:Text(e.value.$2)),if(widget.workbenchSceneSettings!=null)...[const PopupMenuDivider(),for(final item in const [('point','ライト › ポイント'),('area','ライト › エリア'),('directional','ライト › サン'),('camera','カメラ')])PopupMenuItem(value:item.$1,child:Text(item.$2))]]);
    if(mounted&&value!=null&&widget.enabled)sceneCommand('add:$value');
  }
  bool suppressContextTap=false;
  Future<void> meshContext(Offset global)async{
    if(!widget.enabled||widget.workbenchAuxiliary!=null||savingInline||dragBase!=null||modalActive||boxArmed)return;
    final before=doc,oldMode=mode,commands=meshCommands();
    final actions=<String,VoidCallback>{
      '移動 (G)':()=>startModal('move'),'回転 (R)':()=>startModal('rotate'),'拡大縮小 (S)':()=>startModal('scale'),
      if(mode==MeshMode.object)...{
        'スムーズシェード':()=>geometryEdit(()=>doc.withSmoothAngle(180)),
        'フラットシェード':()=>geometryEdit(()=>doc.withSmoothAngle(0)),
      },
      if(mode==MeshMode.object&&widget.onObjectCommand!=null)...{
        '位置をクリア (Alt+G)':()=>sceneCommand('clear:location'),
        '回転をクリア (Alt+R)':()=>sceneCommand('clear:rotation'),
        '拡縮をクリア (Alt+S)':()=>sceneCommand('clear:scale'),
        '複製 (Shift+D)':()=>sceneCommand('duplicate'),'名前変更 (F2)':()=>sceneCommand('rename'),
        '追加 (Shift+A)':addPrimitiveMenu,'全選択 (A)':()=>selectAllMesh(true),'選択解除 (Alt+A)':()=>selectAllMesh(false),'コピー (Ctrl+C)':()=>sceneCommand('copy'),'貼り付け (Ctrl+V)':()=>sceneCommand('paste'),'削除 (Delete)':()=>sceneCommand('delete'),
      },
      if(mode!=MeshMode.object)...{
        'サークル選択 (C)':()=>armSelection880('circle'),
        'なげなわ選択':()=>armSelection880('lasso'),
        for(final e in commands.entries)e.key:e.value,
        if(mode==MeshMode.face&&picked.isNotEmpty&&!doc.hasModifiers&&doc.skin==null)'ナイフ (K)':openViewportKnife,
        if(mode==MeshMode.face&&picked.isNotEmpty)'細分化（面中心分割）':()=>geometryEdit(()=>doc.subdivideFaces(picked),clear:true),
        if((mode==MeshMode.edge||mode==MeshMode.vertex)&&picked.isNotEmpty&&doc.logicalFaces!=null)'ベベル (Ctrl+B)':()=>adjustableBevel(false),
        if((mode==MeshMode.vertex||mode==MeshMode.edge||mode==MeshMode.part)&&picked.isNotEmpty)'${mode==MeshMode.vertex?'頂点と接続面':mode==MeshMode.edge?'辺と接続面':'独立形状'}を削除 (Delete)':()=>geometryEdit(()=>doc.deleteElements(mode,picked),clear:true),
      },
    };
    final action=await contextChoice(context,global,[for(final label in actions.keys)PopupMenuItem(value:label,child:Text(label))]);
    if(!mounted||action==null||!identical(before,doc)||oldMode!=mode||!widget.enabled)return;
    viewportFocus.requestFocus();try{actions[action]?.call();}catch(e){setState(()=>editError='$e');}
  }
  KeyEventResult meshKey(FocusNode node,KeyEvent e){
    if(shortcutEventReservedForInput(e))return KeyEventResult.ignored;
    if(modalActive)return modalKey(e);
    if(workbenchPointerTool932&&e.logicalKey==LogicalKeyboardKey.escape&&e is KeyDownEvent){setState((){workbenchCursor931=false;workbenchTool932=null;currentInk932=null;});return KeyEventResult.handled;}
    if(shadePie)return shadeKey(e);
    if(widget.workbenchAuxiliary!=null){if(e is KeyDownEvent&&e.logicalKey==LogicalKeyboardKey.numpad0&&widget.onCameraView!=null&&!dirty){widget.onCameraView!.call();}return KeyEventResult.handled;}
    if(!widget.enabled||savingInline)return [LogicalKeyboardKey.delete,LogicalKeyboardKey.keyX,LogicalKeyboardKey.f2].contains(e.logicalKey)?KeyEventResult.handled:KeyEventResult.ignored;
    if(boxArmed){if(e.logicalKey==LogicalKeyboardKey.escape&&e is KeyDownEvent)cancelViewportGesture();return KeyEventResult.handled;}
    final k=e.logicalKey,hw=HardwareKeyboard.instance,ctrl=hw.isControlPressed||hw.isMetaPressed,shift=hw.isShiftPressed,alt=hw.isAltPressed;
    VoidCallback? run;
    if(workbench&&!ctrl&&shift&&alt&&k==LogicalKeyboardKey.keyZ){
      run=()=>setState(()=>overlayGrid=!overlayGrid);
    }else if(workbench&&ctrl&&!shift&&!alt&&[LogicalKeyboardKey.numpad2,LogicalKeyboardKey.numpad4,LogicalKeyboardKey.numpad6,LogicalKeyboardKey.numpad8].contains(k)){
      run=()=>setState(()=>view=view.edit(pan:view.pan+(k==LogicalKeyboardKey.numpad2?const Offset(0,32):k==LogicalKeyboardKey.numpad8?const Offset(0,-32):k==LogicalKeyboardKey.numpad4?const Offset(-32,0):const Offset(32,0))));
    }else if(mode==MeshMode.object&&k==LogicalKeyboardKey.keyI&&!ctrl&&!shift&&widget.onObjectCommand!=null){run=()=>sceneCommand(alt?'pose-key-delete846':'pose-key-insert846');}
    else if(alt&&!ctrl&&!shift&&mode==MeshMode.object&&widget.onObjectCommand!=null&&
       [LogicalKeyboardKey.keyG,LogicalKeyboardKey.keyR,LogicalKeyboardKey.keyS].contains(k)){
      run=()=>sceneCommand('clear:'+ (k==LogicalKeyboardKey.keyG?'location':k==LogicalKeyboardKey.keyR?'rotation':'scale'));
    }
    else if(ctrl&&!alt){if(!shift&&mode==MeshMode.object&&widget.onObjectCommand!=null&&[LogicalKeyboardKey.keyC,LogicalKeyboardKey.keyV,LogicalKeyboardKey.keyX].contains(k)){run=()=>sceneCommand(k==LogicalKeyboardKey.keyC?'copy':k==LogicalKeyboardKey.keyV?'paste':'cut');}else if(!shift&&k==LogicalKeyboardKey.keyI&&mode!=MeshMode.object){run=()=>setState((){picked={for(var i=0;i<elementCount;i++)if(!picked.contains(i))i};multi=true;tool=MeshDragTool.orbit;});}else if(k==LogicalKeyboardKey.keyZ){run=()=>restoreGeometry(shift?redo:history,shift?history:redo);}else if(!shift&&k==LogicalKeyboardKey.keyY){run=()=>restoreGeometry(redo,history);}else if(!shift&&k==LogicalKeyboardKey.keyS){run=confirmEdit;}else if(!shift&&k==LogicalKeyboardKey.keyB&&(mode==MeshMode.edge||mode==MeshMode.vertex)&&picked.isNotEmpty&&doc.logicalFaces!=null){run=()=>adjustableBevel(false);}else if(!shift&&[LogicalKeyboardKey.numpad1,LogicalKeyboardKey.numpad3,LogicalKeyboardKey.numpad7].contains(k)){run=()=>setState(()=>view=view.edit(pitch:k==LogicalKeyboardKey.numpad7?-90:0,yaw:k==LogicalKeyboardKey.numpad1?180:k==LogicalKeyboardKey.numpad3?-90:0));}else if(!shift&&k==LogicalKeyboardKey.keyR&&mode==MeshMode.edge&&picked.length==1){run=meshCommands()['ループカット (Ctrl+R)'];}}
    else if(!ctrl&&shift&&!alt){
      if(k==LogicalKeyboardKey.keyA&&mode==MeshMode.object&&widget.onObjectCommand!=null)run=addPrimitiveMenu;
      if(k==LogicalKeyboardKey.tab)run=()=>setState(()=>modalSnap=!modalSnap);
      if(k==LogicalKeyboardKey.keyN&&normalFaces.isNotEmpty)run=()=>geometryEdit(()=>doc.recalculateNormals(normalFaces));
      if(k==LogicalKeyboardKey.keyD&&mode==MeshMode.object&&widget.onObjectCommand!=null)run=()=>sceneCommand('duplicate');
    }
    else if(!ctrl&&!shift){if(k==LogicalKeyboardKey.keyA){run=()=>selectAllMesh(!alt);}else if(alt&&mode==MeshMode.object&&(k==LogicalKeyboardKey.keyR||k==LogicalKeyboardKey.keyS)){run=()=>geometryEdit(()=>k==LogicalKeyboardKey.keyR?doc.edit(rotation:[0,0,0]):doc.edit(scale:[1,1,1]));}else if(!alt){
      if(k==LogicalKeyboardKey.tab)run=()=>setMeshMode(mode==MeshMode.object?MeshMode.vertex:MeshMode.object);
      else if(k==LogicalKeyboardKey.f3)run=searchMeshCommands;else if(k==LogicalKeyboardKey.f9)run=adjustLastModal;
      else if(k==LogicalKeyboardKey.keyG)run=()=>startModal('move');else if(k==LogicalKeyboardKey.keyR)run=()=>startModal('rotate');else if(k==LogicalKeyboardKey.keyS)run=()=>startModal('scale');
      else if(k==LogicalKeyboardKey.keyO&&mode!=MeshMode.object)run=toggleProportional;
      else if(k==LogicalKeyboardKey.keyC&&mode!=MeshMode.object)run=()=>armSelection880('circle');
 else if(k==LogicalKeyboardKey.keyB&&mode!=MeshMode.object)run=()=>armSelection880('box');

      else if(k==LogicalKeyboardKey.keyZ)run=toggleShadePie;
      else if(k==LogicalKeyboardKey.numpad4||k==LogicalKeyboardKey.numpad6)run=()=>setState(()=>view=view.edit(yaw:wrap(view.yaw+(k==LogicalKeyboardKey.numpad4?-15:15))));
      else if(k==LogicalKeyboardKey.numpad2||k==LogicalKeyboardKey.numpad8)run=()=>setState(()=>view=view.edit(pitch:(view.pitch+(k==LogicalKeyboardKey.numpad2?-15:15)).clamp(-89,89).toDouble()));
      else if(k==LogicalKeyboardKey.numpadAdd||k==LogicalKeyboardKey.numpadSubtract)run=()=>setState(()=>view=view.edit(zoom:(view.zoom*(k==LogicalKeyboardKey.numpadAdd?1.25:.8)).clamp(.5,5).toDouble()));
      else if(k==LogicalKeyboardKey.keyN||k==LogicalKeyboardKey.keyT)run=()=>setState((){if(workbench&&k==LogicalKeyboardKey.keyN){itemSidebarOpen=!itemSidebarOpen;}else{toolsOpen=!toolsOpen;}});
      else if(k==LogicalKeyboardKey.f2&&mode==MeshMode.object&&widget.onObjectCommand!=null)run=()=>sceneCommand('rename');
      else if((k==LogicalKeyboardKey.delete||k==LogicalKeyboardKey.keyX)&&mode==MeshMode.object&&widget.onObjectCommand!=null)run=()=>sceneCommand(k==LogicalKeyboardKey.keyX?'delete':'deleteDirect');
      else if(k==LogicalKeyboardKey.escape)run=(){finishDrag(cancel:true);setState((){picked={};tool=MeshDragTool.orbit;});};
      else if(k==LogicalKeyboardKey.numpad0&&widget.onCameraView!=null&&!dirty)run=(){widget.onCameraView!.call();};
      else if(k==LogicalKeyboardKey.home||k==LogicalKeyboardKey.numpadDecimal)run=()=>frameMesh(selectedOnly:k==LogicalKeyboardKey.numpadDecimal);
      else if(k==LogicalKeyboardKey.numpad1)run=()=>setState(()=>view=view.edit(pitch:0,yaw:0));
      else if(k==LogicalKeyboardKey.numpad3)run=()=>setState(()=>view=view.edit(pitch:0,yaw:90));
      else if(k==LogicalKeyboardKey.numpad7)run=()=>setState(()=>view=view.edit(pitch:90,yaw:0));
      else if(k==LogicalKeyboardKey.digit1&&mode!=MeshMode.object)run=()=>setMeshMode(MeshMode.vertex);
      else if(k==LogicalKeyboardKey.digit2&&mode!=MeshMode.object)run=()=>setMeshMode(MeshMode.edge);
      else if(k==LogicalKeyboardKey.digit3&&mode!=MeshMode.object)run=()=>setMeshMode(MeshMode.face);
      else if(k==LogicalKeyboardKey.keyK&&mode==MeshMode.face&&picked.isNotEmpty&&!doc.hasModifiers&&doc.skin==null)run=openViewportKnife;
      else if(k==LogicalKeyboardKey.keyE)run=meshCommands()['面を押し出し (E)'];else if(k==LogicalKeyboardKey.keyI)run=meshCommands()['面をインセット (I)'];else if(k==LogicalKeyboardKey.keyF)run=meshCommands()['穴埋め (F)'];else if(k==LogicalKeyboardKey.delete||k==LogicalKeyboardKey.keyX){run=mode!=MeshMode.object&&picked.isNotEmpty?()=>geometryEdit(()=>doc.deleteElements(mode,picked),clear:true):null;}
    }}
    if(workbenchPointerTool932&&e is KeyDownEvent&&[LogicalKeyboardKey.tab,LogicalKeyboardKey.keyB,LogicalKeyboardKey.keyC,LogicalKeyboardKey.keyG,LogicalKeyboardKey.keyR,LogicalKeyboardKey.keyS].contains(k)&&!ctrl&&!alt&&!shift)setState((){workbenchCursor931=false;workbenchTool932=null;currentInk932=null;});
    if(run==null){if(mode!=MeshMode.object&&[LogicalKeyboardKey.delete,LogicalKeyboardKey.keyX,LogicalKeyboardKey.f2].contains(k))return KeyEventResult.handled;if(ctrl&&[LogicalKeyboardKey.keyC,LogicalKeyboardKey.keyX,LogicalKeyboardKey.keyV].contains(k))return KeyEventResult.handled;return KeyEventResult.ignored;}if(e is KeyDownEvent){try{run();}catch(err){setState(()=>editError='$err');}}return KeyEventResult.handled;
  }
  @override void initState(){super.initState();doc=widget.initial;if(shapeTarget852)mode=MeshMode.vertex;if(inline)view=const MeshView(pitch:25,yaw:35);if(workbench){viewportShade=1;view=view.edit(zoom:.85);}if(doc.smoothAngle>0&&doc.smoothAngle<180)lastSmoothAngle=doc.smoothAngle;}
  double wrap(double v)=>((v+180)%360)-180;
  void axis(bool rotation,int i,double v){if(dragBase!=null)return;final a=List<double>.of(rotation?doc.rotation:doc.scale);a[i]=v;setState(()=>doc=rotation?doc.edit(rotation:a):doc.edit(scale:a));}
  Widget slider(bool rotation,int i){final value=(rotation?doc.rotation:doc.scale)[i];return Row(children:[SizedBox(width:50,child:Text('${rotation?avsMessage822(context,'gui.cef4c03cb8fd26ec'):avsMessage822(context,'gui.b6d780e2c6873ab3')} ${'XYZ'[i]}')),Expanded(child:Slider(min:rotation?-180:.25,max:rotation?180:1.5,value:value,onChanged:(v)=>axis(rotation,i,v))),SizedBox(width:58,child:Text(rotation?'${value.round()}°':value.toStringAsFixed(2)))]);}
  void changeRender(MeshRenderSettings value){if(dragBase!=null)return;final old=doc.renderSettings;if(old.specular!=value.specular||old.roughness!=value.roughness||old.emission!=value.emission||old.unlit!=value.unlit||old.pbr!=value.pbr||old.metallic!=value.metallic||old.occlusion!=value.occlusion||old.opacity!=value.opacity||old.ior!=value.ior||old.transmission!=value.transmission||old.environmentStrength!=value.environmentStrength||old.environmentYaw!=value.environmentYaw||old.exposure!=value.exposure||old.toneMap!=value.toneMap||old.environmentBackground!=value.environmentBackground){geometryEdit(()=>doc.withRender(value));}else{setState(()=>doc=doc.withRender(value));}}
  Widget renderSlider(String label,double min,double max,double value,ValueChanged<double> onChanged)=>Row(children:[SizedBox(width:94,child:Text(label)),Expanded(child:Slider(min:min,max:max,value:value,onChanged:dragBase!=null?null:onChanged)),SizedBox(width:48,child:Text(value.toStringAsFixed(max<=4?2:0)))]);
  int materialSlot=0;
  MeshDocument? pendingMaterial845;
  Set<int> get materialFaces{
    if(mode==MeshMode.face)return Set.of(picked);
    if(mode==MeshMode.object)return {};
    final vertices=selectedVertices;
    return {for(var i=0;i<doc.faces.length;i++)if(doc.faces[i].every(vertices.contains))i};
  }
  String materialLabel845(int i)=>i==0?'標準':doc.slots[i-1].name??'材質 $i';
  void materialFaceSelect845(int slot,bool add){
    final affected={for(var i=0;i<doc.faces.length;i++)if(doc.slotAt(i)==slot)i};
    // In vertex/edge modes translate existing complete-face selection if needed.
    final prior=materialFaces;
    setState((){
      mode=MeshMode.face;
      picked=add?{...prior,...affected}:prior.difference(affected);
      multi=true;tool=MeshDragTool.orbit;gizmoOperation=null;editError='';
    });
  }
  void newMaterial845({int? duplicate}){
    final before=doc;
    geometryEdit(()=>doc.addNamedMaterial845(duplicate:duplicate));
    if(!identical(before,doc))setState((){pendingMaterial845=null;materialSlot=doc.slots.length;});
  }
  Future<void> renameMaterial845(int slot) async {
    final before=doc;
    final c=TextEditingController(text:materialLabel845(slot));
    final result=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(
      title: Text(avsMessage822(context,'gui.6970be7097eddce8')),
      content:TextField(key:const ValueKey('material-name-845'),controller:c,autofocus:true,maxLength:40,
        onSubmitted:(v)=>Navigator.of(ctx).pop(v)),
      actions:[TextButton(onPressed:()=>Navigator.of(ctx).pop(),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),
        FilledButton(onPressed:()=>Navigator.of(ctx).pop(c.text),child: Text(avsMessage822(context,'gui.ee79f73475ccf6ed')))],
    ));
    WidgetsBinding.instance.addPostFrameCallback((_)=>c.dispose());
    if(!mounted||result==null||!identical(before,doc)||!widget.enabled)return;
    if(doc.slots.any((m)=>m!=doc.slots[slot-1]&&m.name==result.trim())){
      setState(()=>editError='同じ名前のマテリアルが既にあります');return;
    }
    geometryEdit(()=>doc.updateMaterial(slot,doc.slots[slot-1].named845(result)));
  }
  Widget materialControls(){
    final pending=identical(pendingMaterial845,doc);
    final slot=materialSlot.clamp(0,doc.slots.length).toInt();
    final m=pending||slot==0?null:doc.slots[slot-1],selected=materialFaces;
    final enabled=widget.enabled&&dragBase==null&&!shaderBaking&&!savingInline;
    final reorder=enabled&&!pending&&!doc.modifiers.any((m)=>m.operand!=null);
    final canAdd=enabled&&!pending&&doc.slots.length<15;
    final editMode=mode!=MeshMode.object&&doc.skin==null;
    final scheme=Theme.of(context).colorScheme;
    void activate(int i)=>setState((){pendingMaterial845=null;materialSlot=i;});
    void change(MeshMaterial value)=>geometryEdit(()=>doc.updateMaterial(slot,value));
    Widget cell(Widget child)=>SizedBox(width:36,height:36,child:child);
    Widget op(String id,String label,IconData icon,VoidCallback? run)=>cell(IconButton(key:ValueKey('material-$id-845'),
      padding:EdgeInsets.zero,tooltip:label,onPressed:run,icon:Icon(icon,size:18)));
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
       Text(avsMessage822(context,'gui.d83cf0b43ef5f417'),style:TextStyle(fontSize:12,fontWeight:FontWeight.bold)),
      Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Expanded(child:DecoratedBox(decoration:BoxDecoration(color:scheme.surfaceContainerLow,border:Border.all(color:scheme.outlineVariant)),
          child:SizedBox(height:doc.slots.length<2?108:180,
            child:ListView(key:const ValueKey('material-slots-845'),padding:EdgeInsets.zero,
              children:[for(final i in List<int>.generate(doc.slots.length+1,(i)=>i))SizedBox(height:34,
                child:InkWell(key:ValueKey('material-slot-$i-845'),onTap:enabled?()=>activate(i):null,
                  onDoubleTap:enabled&&i!=0?(){activate(i);renameMaterial845(i);}:null,
                  child:ColoredBox(color:!pending&&slot==i?scheme.secondaryContainer:Colors.transparent,
                    child:Padding(padding:const EdgeInsets.symmetric(horizontal:6),
                      child:Row(children:[DecoratedBox(decoration:BoxDecoration(shape:BoxShape.circle,color:i==0?doc.color:doc.slots[i-1].color),
                          child:const SizedBox.square(dimension:14)),const SizedBox(width:6),
                        Expanded(child:Text(materialLabel845(i),maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:12)))]))))),
                if(pending)ColoredBox(color:scheme.secondaryContainer,child: Padding(padding:EdgeInsets.all(7),child:Text(avsMessage822(context,'gui.45cfcbf9f40c96da'),style:TextStyle(fontSize:12)))),
              ])))),
        Column(children:[
          op('slot-add','スロットを追加',Icons.add,canAdd?()=>setState(()=>pendingMaterial845=doc):null),
          op('slot-remove','スロットを削除',Icons.remove,enabled&&(pending||slot>0&&reorder)?(){
            if(pending){setState(()=>pendingMaterial845=null);return;}
            final before=doc;
            geometryEdit(()=>doc.removeMaterial(slot));
            if(!identical(before,doc))activate((slot-1).clamp(0,doc.slots.length));
          }:null),
          if(doc.slots.length>=2)for(final (id,delta,icon) in [('up',-1,Icons.arrow_drop_up),('down',1,Icons.arrow_drop_down)])
            op('slot-$id',delta<0?'スロットを上へ':'スロットを下へ',icon,
              reorder&&slot>0&&slot+delta>=1&&slot+delta<=doc.slots.length?(){
                final before=doc;
                geometryEdit(()=>doc.moveMaterialSlot844(slot,slot+delta));
                if(!identical(before,doc))activate(slot+delta);
              }:null),
        ]),
      ]),
      if(pending)FilledButton(key:const ValueKey('material-new-845'),onPressed:enabled?()=>newMaterial845():null,child: Text(avsMessage822(context,'gui.d06eb2fb46d3919c')))
      else if(m!=null)Row(children:[
        Expanded(child:Text(m.name??materialLabel845(slot),overflow:TextOverflow.ellipsis)),
        op('rename','マテリアル名を変更',Icons.edit,enabled?()=>renameMaterial845(slot):null),
        op('duplicate','マテリアルを複製',Icons.copy,canAdd?()=>newMaterial845(duplicate:slot):null),
      ]),
      if(editMode&&!pending)...[
        Wrap(spacing:4,runSpacing:4,children:[
          OutlinedButton(key:const ValueKey('material-assign-845'),
            onPressed:enabled&&selected.isNotEmpty&&doc.slots.isNotEmpty&&selected.any((i)=>doc.slotAt(i)!=slot)
              ?()=>geometryEdit(()=>doc.assignMaterial(selected,slot)):null,child: Text(avsMessage822(context,'gui.bddf747ed7a99b35'))),
          OutlinedButton(key:const ValueKey('material-select-845'),
            onPressed:enabled&&List.generate(doc.faces.length,doc.slotAt).contains(slot)?()=>materialFaceSelect845(slot,true):null,child: Text(avsMessage822(context,'gui.e5d546893d247b1f'))),
          OutlinedButton(key:const ValueKey('material-deselect-845'),
            onPressed:enabled&&selected.any((i)=>doc.slotAt(i)==slot)?()=>materialFaceSelect845(slot,false):null,child: Text(avsMessage822(context,'gui.41295add2251f9ec'))),
        ]),
        Text(avsFormat822(context,'mesh.selectedFaces',{'selected':selected.length,'total':doc.faces.length}),key:const ValueKey('material-face-count-845'),style:const TextStyle(fontSize:11)),
      ],
      if(workbench)TextButton.icon(key:const ValueKey('material-preview-845'),onPressed:enabled?()=>chooseViewportShade(2):null,
        icon:Icon(viewportShade==2?Icons.radio_button_checked:Icons.contrast,size:16),label: Text(avsMessage822(context,'gui.93bd62647c22d124'))),
      if(!pending)...[
       Text(avsMessage822(context,'gui.630f8856791e1e8b'),style:TextStyle(fontSize:12,fontWeight:FontWeight.bold)),

      shaderGraphControls(slot),
      if(m!=null)...[
        OutlinedButton.icon(onPressed:dragBase!=null?null:()async{final before=doc;final c=await showColorCircle(context,m.color);if(!mounted||c==null||!identical(doc,before))return;final n=c.toARGB32();change(m.edit(rgb:[(n>>16)&255,(n>>8)&255,n&255]));},icon:Container(width:18,height:18,color:m.color),label: Text(avsMessage822(context,'gui.1df7a82dba571398'))),
        renderSlider('不透明度',0,1,m.opacity,(v)=>change(m.edit(opacity:v))),
        if(m.pbr&&!m.unlit)...[renderSlider('IOR（屈折率）',1,2.5,m.ior,(v)=>change(m.edit(ior:v))),renderSlider('環境透過',0,1,m.transmission,(v)=>change(m.edit(transmission:v)))],
        SwitchListTile(title: Text(avsMessage822(context,'gui.0276080a303f4713')),value:m.unlit,onChanged:dragBase!=null?null:(v)=>change(m.edit(unlit:v))),
        if(!m.unlit)...[SwitchListTile(title: Text(avsMessage822(context,'gui.b8c657c2df675964')),value:m.pbr,onChanged:dragBase!=null?null:(v)=>change(m.edit(pbr:v))),if(m.pbr)...[renderSlider('メタリック',0,1,m.metallic,(v)=>change(m.edit(metallic:v))),renderSlider('AO',0,1,m.occlusion,(v)=>change(m.edit(occlusion:v)))],if(!m.pbr)renderSlider('光沢',0,1,m.specular,(v)=>change(m.edit(specular:v))),renderSlider('粗さ',0,1,m.roughness,(v)=>change(m.edit(roughness:v))),renderSlider('自己発光',0,1,m.emission,(v)=>change(m.edit(emission:v)))],
      ],],]);
  }
  bool shaderBaking=false;
  Future<void> applyShaderGraph(MeshDocument before,int slot,MeshShaderGraph graph) async {
    if(shaderBaking||dragBase!=null||!identical(doc,before))return;
    if(!graph.needsBake){geometryEdit(()=>doc.withShaderGraph(slot,graph));return;}
    setState(()=>shaderBaking=true);
    try{
      final result=await compute(bakeShaderGraphWorker,{'document':before.toJson(),'slot':slot,'graph':graph.toJson()});
      if(!mounted)return;
      if(!identical(doc,before)||dragBase!=null){setState(()=>editError='素材が変更されたためベイク結果を破棄しました');return;}
      geometryEdit(()=>MeshDocument.parse(result));
    }catch(e){if(mounted&&identical(doc,before))setState(()=>editError='シェーダーベイク: $e');}
    finally{if(mounted)setState(()=>shaderBaking=false);}
  }
  Widget shaderGraphControls(int slot){final saved=doc.graphAtSlot(slot),current=doc.surfaceAtSlot(slot);final evaluated=saved?.evaluate();
    final stale=saved!=null&&evaluated!=null&&((saved.spatialColor?'255,255,255':evaluated.rgb.join(','))!=current.rgb.join(',')||(saved.spatialMetallic?1.0:evaluated.metallic)!=current.metallic||(saved.spatialRoughness?1.0:evaluated.roughness)!=current.roughness||(!saved.live&&saved.spatialColor&&doc.ownTexture(slot)==null)||(!saved.live&&saved.spatialOrm&&doc.ownOrm(slot)==null)||evaluated.emission!=current.emission||evaluated.opacity!=current.opacity||!(slot==0?doc.renderSettings.pbr:doc.slots[slot-1].pbr)||(slot==0?doc.renderSettings.unlit:doc.slots[slot-1].unlit));
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Wrap(spacing:4,children:[OutlinedButton.icon(onPressed:dragBase!=null||shaderBaking?null:()async{final before=doc;final graph=await showMeshShaderGraph(context,saved??MeshShaderGraph.fromSurface(current),current);if(!mounted||graph==null||!identical(doc,before))return;if(graph.needsBake){final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.04eee6527aac3da3')),content:Text(avsFormat822(context,'format.94b47b2b80496d22',{'v1': (graph.spatialColor?avsMessage822(context,'gui.88c898560a9d6e7b'):'').toString(), 'v2': (graph.spatialOrm?avsMessage822(context,'gui.62bfbc6cecb8166e'):'').toString(), 'v3': (slot==0&&graph.spatialColor?avsMessage822(context,'gui.72de511a337f5174'):'').toString()})),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),TextButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.82474813c3e61c99')))]));if(!mounted||yes!=true||!identical(doc,before))return;}await applyShaderGraph(before,slot,graph);},icon:const Icon(Icons.account_tree_outlined),label: Text(avsMessage822(context,'gui.65a373a36eebe2ce'))),if(saved!=null)TextButton(onPressed:dragBase!=null||shaderBaking?null:()=>geometryEdit(()=>doc.withShaderGraph(slot,null)),child: Text(avsMessage822(context,'gui.a4e35764ebab1f52')))]),if(shaderBaking)const LinearProgressIndicator(),if(shaderBaking) Text(avsMessage822(context,'gui.16442dfaff943a41')),if(stale&&!saved.live) Text(avsMessage822(context,'gui.bde24c8d8829035d')),if(saved?.live==true) Text(avsMessage822(context,'gui.12f56ad2391f0772')),if(saved!=null&&!stale)Text(avsFormat822(context,'format.e53312ccd2ddc8b3',{'v1': (saved.nodes.length).toString(), 'v2': (saved.live?avsMessage822(context,'gui.6756f7d3d0fb2118'):saved.needsBake?avsMessage822(context,'gui.2a86822821d92c3e'):avsMessage822(context,'gui.2819d0f1b757db7d')).toString()}))]);
  }
  double? pendingSmoothAngle;
  double lastSmoothAngle=30;
  Set<int> get normalFaces=>mode==MeshMode.object?{for(var i=0;i<doc.faces.length;i++)i}:materialFaces;
  Widget normalControls(){final angle=doc.smoothAngle;final selected=normalFaces;return ExpansionTile(title: Text(avsMessage822(context,'gui.306caf8beab7662b')),children:[
    Wrap(spacing:4,children:[for(final entry in [('フラット',0.0),('スムーズ',180.0),('角度でスムーズ',lastSmoothAngle)])ChoiceChip(label:Text(entry.$1),selected:entry.$2==angle||(entry.$1=='角度でスムーズ'&&angle>0&&angle<180),onSelected:dragBase!=null?null:(_)=>geometryEdit(()=>doc.withSmoothAngle(entry.$2)))]),
    if(angle>0&&angle<180)Row(children:[ Text(avsMessage822(context,'gui.e4ec897a90983923')),Expanded(child:Slider(min:1,max:179,value:(pendingSmoothAngle??angle).clamp(1.0,179.0).toDouble(),onChanged:dragBase!=null?null:(v)=>setState(()=>pendingSmoothAngle=v),onChangeEnd:dragBase!=null?null:(v){setState((){pendingSmoothAngle=null;lastSmoothAngle=v;});geometryEdit(()=>doc.withSmoothAngle(v));})),Text('${(pendingSmoothAngle??angle).round()}°')]),
    Wrap(spacing:4,children:[OutlinedButton(onPressed:dragBase!=null||selected.isEmpty?null:()=>geometryEdit(()=>doc.flipNormals(selected)),child: Text(avsMessage822(context,'gui.e31a1b290749e992'))),OutlinedButton(onPressed:dragBase!=null||selected.isEmpty?null:()=>geometryEdit(()=>doc.recalculateNormals(selected)),child: Text(avsMessage822(context,'gui.decd7c48508cf9dc'))),OutlinedButton(onPressed:dragBase!=null||selected.isEmpty?null:()=>geometryEdit(()=>doc.recalculateNormals(selected,inside:true)),child: Text(avsMessage822(context,'gui.0afd4f458ef64b15')))]),
     Text(avsMessage822(context,'gui.53787f602cbd1081'))]);}
  Set<int> get activeUvPicked=>uvPicked.where((i)=>doc.uv!=null&&i>=0&&i<doc.uv!.length).toSet();
  void uvPick(Offset point,Size size){final uv=doc.uv;if(uv==null)return;final view=UvView(uv,size);int? hit;var distance=double.infinity;for(var i=0;i<uv.length;i++){final d=(view.project(uv[i])-point).distance;if(d<distance){distance=d;hit=i;}}
    if(uvIsland){double cross(Offset a,Offset b)=>a.dx*b.dy-a.dy*b.dx;for(var i=0;i<uv.length;i+=3){final a=view.project(uv[i]),b=view.project(uv[i+1]),c=view.project(uv[i+2]),area=cross(b-a,c-a);if(area.abs()<1e-9)continue;final u=cross(point-a,c-a)/area,v=cross(b-a,point-a)/area;if(u>=0&&v>=0&&u+v<=1){hit=i;distance=0;break;}}}
    final corner=hit;setState((){if(corner==null||distance>16){if(!uvMulti)uvPicked={};return;}final ids=(uvIsland?MeshUv.islands(doc.faces,uv,seams:doc.uvSeams).firstWhere((g)=>g.contains(corner)):MeshUv.welded(doc.faces,uv,corner,seams:doc.uvSeams)).toSet();if(!uvMulti){uvPicked=ids;}else if(ids.every(uvPicked.contains)){uvPicked.removeAll(ids);}else{uvPicked.addAll(ids);}});
  }
  void uvTransform({Offset offset=Offset.zero,double degrees=0,double scale=1})=>geometryEdit(()=>doc.withUv(MeshUv.transform(doc.uv!,activeUvPicked,offset:offset,degrees:degrees,scale:scale)));
  Future<void> chooseTexture(int slot) async {
    final before=doc;
    try{final file=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'画像',extensions:['png','jpg','jpeg','webp','bmp'],mimeTypes:['image/png','image/jpeg','image/webp','image/bmp'],uniformTypeIdentifiers:['public.image'])]);if(file==null||!mounted||!identical(doc,before))return;
      if(await file.length()>MeshTexture.maxInputBytes)throw const FormatException('画像は16 MiB以下');
      final value=await MeshTexture.fromEncoded(await file.readAsBytes());if(!mounted||!identical(doc,before)||dragBase!=null)return;
      geometryEdit(()=>doc.withTexture(value,slot:slot));
    }catch(e){if(mounted&&identical(doc,before))setState(()=>editError='テクスチャ読み込み: $e');}
  }
  Future<void> chooseNormalMap({required bool bump,required int slot,bool orm=false,int? channel}) async {
    final before=doc;
    try{final file=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'法線・高さ・PBR画像',extensions:['png','jpg','jpeg','webp','bmp'],mimeTypes:['image/png','image/jpeg','image/webp','image/bmp'],uniformTypeIdentifiers:['public.image'])]);
      if(file==null||!mounted||!identical(doc,before))return;
      if(await file.length()>MeshTexture.maxInputBytes)throw const FormatException('画像は16 MiB以下');
      final image=await MeshTexture.fromEncoded(await file.readAsBytes(),dataMap:true);
      if(!mounted||!identical(doc,before)||dragBase!=null)return;
      final value=bump?image.toNormalMap():channel!=null?MeshTexture.packOrmChannel(doc.ownOrm(slot),image,channel):image;
      geometryEdit(()=>orm?doc.withOrmMap(value,slot:slot):doc.withNormalMap(value,strength:doc.ownNormalStrength(slot),slot:slot));
    }catch(e){if(mounted&&identical(doc,before))setState(()=>editError='データ画像読み込み: $e');}
  }
  Future<void> chooseDisplacement() async {
    final before=doc;
    try{final file=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'高さ画像',extensions:['png','jpg','jpeg','webp','bmp'],mimeTypes:['image/png','image/jpeg','image/webp','image/bmp'],uniformTypeIdentifiers:['public.image'])]);
      if(file==null||!mounted||!identical(doc,before))return;
      if(await file.length()>MeshTexture.maxInputBytes)throw const FormatException('画像は16 MiB以下');
      final image=await MeshTexture.fromEncoded(await file.readAsBytes(),dataMap:true,dimensionLimit:256);
      if(!mounted||!identical(doc,before)||dragBase!=null)return;
      final old=doc.displacement;
      geometryEdit(()=>doc.withDisplacement(MeshDisplacement(image,strength:old?.strength??.2,midpoint:old?.midpoint??.5,enabled:old?.enabled??true)));
    }catch(e){if(mounted&&identical(doc,before))setState(()=>editError='高さ画像: $e');}
  }
  Widget displacementControls(){final m=doc.displacement;final ready=dragBase==null&&!doc.hasDeformation855;
    return ExpansionTile(title: Text(avsMessage822(context,'gui.1b85935b92e06f3d')),subtitle:Text(m==null?avsMessage822(context,'gui.ad7e1d8deb50265b'):m.enabled?avsMessage822(context,'gui.2d355eb7ea26a2fb'):avsMessage822(context,'gui.ca5805d04da7ce4c')),children:[
      OutlinedButton.icon(onPressed:ready?chooseDisplacement:null,icon:const Icon(Icons.image_outlined),label: Text(avsMessage822(context,'gui.3bcfbaa722f8bed3'))),
      if(m!=null)...[
        Text(avsFormat822(context,'mesh.heightMap.size',{'width':m.image.width,'height':m.image.height})),
        SwitchListTile(title: Text(avsMessage822(context,'gui.c9051992753747b7')),value:m.enabled,onChanged:ready?(v)=>geometryEdit(()=>doc.withDisplacement(m.edit(enabled:v))):null),
        for(final entry in [('強度',m.strength,-2.0,2.0),('中点',m.midpoint,0.0,1.0)])Row(children:[Text('${entry.$1} ${entry.$2.toStringAsFixed(2)}'),for(final delta in [-.05,.05])IconButton(tooltip:delta<0?avsMessage822(context,'gui.716cc5e84f767791'):avsMessage822(context,'gui.afc1639ae31fda06'),onPressed:ready?()=>geometryEdit(()=>doc.withDisplacement(entry.$1=='強度'?m.edit(strength:(entry.$2+delta).clamp(entry.$3,entry.$4).toDouble()):m.edit(midpoint:(entry.$2+delta).clamp(entry.$3,entry.$4).toDouble()))):null,icon:Icon(delta<0?Icons.remove:Icons.add))]),
        Wrap(spacing:4,children:[OutlinedButton(onPressed:ready&&m.enabled?()=>geometryEdit(()=>doc.applyDisplacement(),clear:true):null,child: Text(avsMessage822(context,'gui.7354165cd644e64b'))),TextButton(onPressed:ready?()=>geometryEdit(()=>doc.withDisplacement(null)):null,child: Text(avsMessage822(context,'gui.21c014e6bc9d26ad')))]),
         Text(avsMessage822(context,'gui.0d691249cfb61af2')),
      ]]);
  }
  Future<void> geometryNodes849(int? existing)async{
    if(dragBase!=null)return;
    final before=doc,index=existing??doc.modifiers.length;
    final old=existing==null?null:doc.modifiers[index];
    if(old==null&&index>=8)return;
    List<MeshModifier> stages(GeometryGraph849 g,{bool preview=false}){
      final m=MeshModifier('geometry_nodes849',count:1,offset:0,graph849:g,enabled:preview||old?.enabled!=false);
      return [...before.modifiers.take(index),m,...before.modifiers.skip(index+(old==null?0:1))];
    }
    final result=await showDialog<GeometryGraph849>(context:context,builder:(_)=>GeometryNodesEditor849(
      initial:old?.graph849??GeometryGraph849.initial(),preview:(g)=>before.withModifiers(stages(g,preview:true)).evaluated));
    if(mounted&&identical(doc,before)&&result!=null)geometryEdit(()=>before.withModifiers(stages(result)),clear:true);
  }
  Widget modifierStackControls(){
    final ready=dragBase==null,stack=doc.modifiers;
    void change(List<MeshModifier> next)=>geometryEdit(()=>doc.withModifiers(next),clear:true);
    void replace(int i,MeshModifier m){final next=List<MeshModifier>.of(stack);next[i]=m;change(next);}
    void move(int i,int delta){final next=List<MeshModifier>.of(stack),m=next.removeAt(i);next.insert(i+delta,m);change(next);}
    return ExpansionTile(title: Text(avsMessage822(context,'gui.c694aa61309df8b1')),subtitle:Text(avsFormat822(context,'format.0242a12b663cb977',{'v1': (stack.length).toString(), 'v2': (doc.vertices.length).toString(), 'v3': (doc.evaluated.vertices.length).toString(), 'v4': (doc.evaluated.faces.length).toString(), 'v5': (MeshDocument.maxFaces).toString()})),children:[
       Text(avsMessage822(context,'gui.d1e4d9b6d7a63931')),
      OutlinedButton.icon(onPressed:ready&&stack.length<8?()=>geometryNodes849(null):null,icon:const Icon(Icons.hub_outlined),label: Text(avsMessage822(context,'gui.60b31cb94200e389'))),
      Wrap(spacing:4,children:[for(final k in ['mirror','array','subdivide','loop','catmull_clark','smooth','solidify','bevel_box','bevel_round_box','convex_bevel','curve_bend','curve_path','boolean_union','boolean_difference','boolean_intersection','weld_distance','decimate'])OutlinedButton(onPressed:ready&&stack.length<8?()=>change([...stack,MeshModifier(k,axis:k=='convex_bevel'?(doc.evaluated.weights.edgeBevel.isNotEmpty?2:1):0,offset:k=='mirror'?doc.evaluated.vertices.map((p)=>p[0]).reduce((a,b)=>math.min(a,b)):k=='weld_distance' ? .01 : k=='decimate' ? .5 : k=='curve_path' ? .25 : k=='curve_bend' ? .1 : k=='catmull_clark' ? 0.0 : k=='smooth' ? .3 : (k=='solidify'||k=='bevel_box'||k=='bevel_round_box'||k=='convex_bevel') ? .1 : k.startsWith('boolean_') ? .75 : 2.5,path:k=='curve_path'?MeshPathDeform.initial:null,count:k=='curve_path'||k=='curve_bend'?1:k=='catmull_clark'?1:k=='decimate'?4:k.startsWith('boolean_')?4:k=='bevel_round_box'?3:k=='convex_bevel'?1:2)]):null,child:Text('+ ${MeshModifier(k).label}'))]),
      OutlinedButton.icon(onPressed:ready&&stack.length<8?()async{final before=doc;final m=await showDialog<MeshModifier>(context:context,builder:(_)=>_ConvexBooleanDialog(before.evaluated,materialSlot.clamp(0,before.slots.length).toInt(),widget.pathSources,nonDestructive:true));if(mounted&&m!=null&&identical(doc,before))change([...stack,m]);}:null,icon:const Icon(Icons.merge_type),label: Text(avsMessage822(context,'gui.a51fc6bbe32007c8'))),
      for(var i=0;i<stack.length;i++)...[
        Wrap(crossAxisAlignment:WrapCrossAlignment.center,children:[Text('${i+1}. ${stack[i].label}'),Switch(value:stack[i].enabled,onChanged:ready?(v)=>replace(i,stack[i].edit(enabled:v)):null),IconButton(tooltip:avsMessage822(context,'gui.5fbcf081f9f49a51'),onPressed:ready&&i>0?()=>move(i,-1):null,icon:const Icon(Icons.arrow_upward)),IconButton(tooltip:avsMessage822(context,'gui.a0dfbaae598722b4'),onPressed:ready&&i+1<stack.length?()=>move(i,1):null,icon:const Icon(Icons.arrow_downward)),IconButton(tooltip:avsMessage822(context,'gui.8deafb711f09a3a2'),onPressed:ready?()=>change(List<MeshModifier>.of(stack)..removeAt(i)):null,icon:const Icon(Icons.close))]),
        if(['mirror','array'].contains(stack[i].kind)||stack[i].kind.startsWith('boolean_'))...[
          Wrap(spacing:4,children:[for(var axis=0;axis<3;axis++)ChoiceChip(label:Text(['X','Y','Z'][axis]),selected:stack[i].axis==axis,onSelected:ready?(_)=>replace(i,stack[i].edit(axis:axis)):null)]),
          Wrap(crossAxisAlignment:WrapCrossAlignment.center,children:[Text('${stack[i].kind=='mirror'?avsMessage822(context,'gui.19821eb01e536abf'):stack[i].kind.startsWith('boolean_')?avsMessage822(context,'gui.37cbb3ba587d81d9'):avsMessage822(context,'gui.2ed7cf84d8ff797a')} ${stack[i].offset.toStringAsFixed(2)}'),for(final step in [-.25,.25])IconButton(onPressed:ready?()=>replace(i,stack[i].edit(offset:stack[i].offset+step)):null,icon:Icon(step<0?Icons.remove:Icons.add))]),
          if(stack[i].kind=='array'||stack[i].kind.startsWith('boolean_'))Wrap(crossAxisAlignment:WrapCrossAlignment.center,children:[Text(stack[i].kind=='array'?avsFormat822(context,'format.949f9d56b3baf2c8',{'v1': (stack[i].count).toString()}):avsFormat822(context,'format.9b90d4bc144e7c38',{'v1': ((stack[i].count*.5).toStringAsFixed(1)).toString()})),for(final step in [-1,1])IconButton(onPressed:ready&&stack[i].count+step>=1&&stack[i].count+step<=8?()=>replace(i,stack[i].edit(count:stack[i].count+step)):null,icon:Icon(step<0?Icons.remove:Icons.add))]),
        ],
        if(['weld_distance','decimate'].contains(stack[i].kind))...[
          Wrap(crossAxisAlignment:WrapCrossAlignment.center,children:[Text('${stack[i].kind=='decimate'?avsMessage822(context,'gui.0d770783003f402f'):avsMessage822(context,'gui.d67a9a79d008c115')} ${stack[i].offset.toStringAsFixed(4)}'),for(final factor in [.5,2.0])IconButton(onPressed:ready?()=>replace(i,stack[i].edit(offset:(stack[i].offset*factor).clamp(.0001,1.0).toDouble())):null,icon:Icon(factor<1?Icons.remove:Icons.add))]),
          if(stack[i].kind=='decimate')Wrap(crossAxisAlignment:WrapCrossAlignment.center,children:[Text(avsFormat822(context,'format.1023a18f187f0644',{'v1': (stack[i].count * 16).toString()})),for(final step in [-1,1])IconButton(onPressed:ready&&stack[i].count+step>=1&&stack[i].count+step<=8?()=>replace(i,stack[i].edit(count:stack[i].count+step)):null,icon:Icon(step<0?Icons.remove:Icons.add))]),
        ],
        if(stack[i].kind=='geometry_nodes849')OutlinedButton.icon(onPressed:ready?()=>geometryNodes849(i):null,icon:const Icon(Icons.hub_outlined),label: Text(avsMessage822(context,'gui.c401d10cb821b567'))),
        if(stack[i].kind=='catmull_clark')...[
          Wrap(crossAxisAlignment:WrapCrossAlignment.center,children:[Text(avsFormat822(context,'format.700b2f034a202eca',{'v1': (stack[i].count).toString()})),for(final step in [-1,1])IconButton(onPressed:ready&&stack[i].count+step>=1&&stack[i].count+step<=4?()=>replace(i,stack[i].edit(count:stack[i].count+step)):null,icon:Icon(step<0?Icons.remove:Icons.add))]),
          Wrap(crossAxisAlignment:WrapCrossAlignment.center,children:[Text(avsFormat822(context,'format.0a918692385592ff',{'v1': (stack[i].offset.toStringAsFixed(2)).toString()})),for(final step in [-.1,.1])IconButton(onPressed:ready?()=>replace(i,stack[i].edit(offset:(stack[i].offset+step).clamp(0.0,1.0).toDouble())):null,icon:Icon(step<0?Icons.remove:Icons.add))]),
           Text(avsMessage822(context,'gui.9533dbb7a3e761bb')),
        ],
        if(stack[i].kind=='mesh_boolean')...[
          Wrap(spacing:4,children:[for(var mode=0;mode<3;mode++)ChoiceChip(label:Text(['和','差','積'][mode]),selected:stack[i].axis==mode,onSelected:ready?(_)=>replace(i,stack[i].edit(axis:mode)):null)]),
          Text(avsFormat822(context,'format.aa74b5fe91e33015',{'v1': (stack[i].operand!.mesh.vertices.length).toString(), 'v2': (stack[i].operand!.mesh.faces.length).toString(), 'v3': (stack[i].operand!.material).toString()})),
           Text(avsMessage822(context,'gui.df232fe730538007')),
        ],
        if(stack[i].kind=='curve_path')...[
          Wrap(spacing:4,children:[for(var axis=0;axis<3;axis++)ChoiceChip(label:Text(['X','Y','Z'][axis]),selected:stack[i].axis==axis,onSelected:ready?(_)=>replace(i,stack[i].edit(axis:axis)):null)]),
          Wrap(crossAxisAlignment:WrapCrossAlignment.center,children:[Text(avsFormat822(context,'format.671d26be4de2801f',{'v1': (stack[i].offset.toStringAsFixed(2)).toString()})),for(final step in [-.05,.05])IconButton(onPressed:ready?()=>replace(i,stack[i].edit(offset:(stack[i].offset+step).clamp(.05,2.0).toDouble())):null,icon:Icon(step<0?Icons.remove:Icons.add))]),
          OutlinedButton.icon(onPressed:ready?()async{final before=doc,m=stack[i];final path=await showDialog<List<List<double>>>(context:context,builder:(_)=>_PathDeformDialog(m.path!,widget.pathSources));if(mounted&&path!=null&&identical(doc,before))replace(i,m.edit(path:path));}:null,icon:const Icon(Icons.timeline),label:Text(avsFormat822(context,'format.7e151cfe73c08fc0',{'v1': (stack[i].path!.length).toString()}))),
           Text(avsMessage822(context,'gui.3b397481d6da1a28')),
        ],
        if(stack[i].kind=='curve_bend')...[
          Wrap(spacing:4,children:[for(var axis=0;axis<3;axis++)ChoiceChip(label:Text(['X→Y','Y→Z','Z→X'][axis]),selected:stack[i].axis==axis,onSelected:ready?(_)=>replace(i,stack[i].edit(axis:axis)):null)]),
          Wrap(crossAxisAlignment:WrapCrossAlignment.center,children:[Text(avsFormat822(context,'format.2be6a63b34a3ff2b',{'v1': (stack[i].offset.toStringAsFixed(2)).toString()})),for(final step in [-.05,.05])IconButton(onPressed:ready?()=>replace(i,stack[i].edit(offset:(stack[i].offset+step).clamp(-.5,.5).toDouble())):null,icon:Icon(step<0?Icons.remove:Icons.add))]),
           Text(avsMessage822(context,'gui.5fa0c262b0e80b14')),
        ],
        if(stack[i].kind=='convex_bevel')...[
          Wrap(spacing:4,children:[for(var mode=0;mode<3;mode++)ChoiceChip(label:Text(['全鋭角辺','30°超','ウェイト'][mode]),selected:stack[i].axis==mode,onSelected:ready?(_)=>replace(i,stack[i].edit(axis:mode)):null)]),
          Wrap(crossAxisAlignment:WrapCrossAlignment.center,children:[Text(avsFormat822(context,'format.5f9643d2d1401055',{'v1': (stack[i].offset.toStringAsFixed(3)).toString()})),for(final step in [-.025,.025])IconButton(onPressed:ready?()=>replace(i,stack[i].edit(offset:(stack[i].offset+step).clamp(.001,1.0).toDouble())):null,icon:Icon(step<0?Icons.remove:Icons.add))]),
          Wrap(crossAxisAlignment:WrapCrossAlignment.center,children:[Text(avsFormat822(context,'format.8e02121dea19b8f0',{'v1': (stack[i].count).toString()})),for(final step in [-1,1])IconButton(onPressed:ready&&stack[i].count+step>=1&&stack[i].count+step<=8?()=>replace(i,stack[i].edit(count:stack[i].count+step)):null,icon:Icon(step<0?Icons.remove:Icons.add))]),
           Text(avsMessage822(context,'gui.f8cfdea9118f61ca')),
        ],
        if(['smooth','solidify','bevel_box','bevel_round_box'].contains(stack[i].kind))...[
          Wrap(crossAxisAlignment:WrapCrossAlignment.center,children:[Text('${stack[i].kind=='smooth'?avsMessage822(context,'gui.86df593ea44f8fce'):stack[i].kind.startsWith('bevel_')?avsMessage822(context,'gui.f69d810898a57851'):avsMessage822(context,'gui.3d0ec5606f36290e')} ${stack[i].offset.toStringAsFixed(2)}'),for(final step in [-.05,.05])IconButton(onPressed:ready?()=>replace(i,stack[i].edit(offset:(stack[i].offset+step).clamp(stack[i].kind=='smooth'?0.0:.01,1.0).toDouble())):null,icon:Icon(step<0?Icons.remove:Icons.add))]),
          if(stack[i].kind=='smooth'||stack[i].kind=='bevel_round_box')Wrap(crossAxisAlignment:WrapCrossAlignment.center,children:[Text('${stack[i].kind=="smooth"?avsMessage822(context,'gui.0252ad458a27a3d5'):avsMessage822(context,'gui.4acf2ef20e3f3e4f')} ${stack[i].count}'),for(final step in [-1,1])IconButton(onPressed:ready&&stack[i].count+step>=1&&stack[i].count+step<=8?()=>replace(i,stack[i].edit(count:stack[i].count+step)):null,icon:Icon(step<0?Icons.remove:Icons.add))]),
        ],const Divider(),
      ],
      if(doc.hasDeformation855) Text(avsMessage822(context,'gui.f21a428ef9e05e88')),
      Wrap(spacing:4,children:[OutlinedButton(onPressed:ready&&!doc.hasDeformation855&&doc.displacement==null&&stack.isNotEmpty&&stack.first.enabled?()=>geometryEdit(()=>doc.applyFirstModifier(),clear:true):null,child: Text(avsMessage822(context,'gui.c263b0ff44a37278'))),TextButton(onPressed:ready&&!doc.hasDeformation855&&stack.isNotEmpty?()=>geometryEdit(()=>doc.evaluated,clear:true):null,child: Text(avsMessage822(context,'gui.d98460fbee2762e6')))]),
       Text(avsMessage822(context,'gui.277e1074815975c2'))]);
  }
  double? pendingNormalStrength;
  Widget normalMapControls(){final slot=materialSlot.clamp(0,doc.slots.length).toInt(),map=doc.ownNormal(slot);final strength=doc.ownNormalStrength(slot);return ExpansionTile(title: Text(avsMessage822(context,'gui.ba14f949bc9c624d')),subtitle:Text('${slot==0?avsMessage822(context,'gui.1beaa9fd9186f32d'):avsFormat822(context,'format.ba42cb3a4a952021',{'v1': (slot).toString()})} • ${map==null?(slot==0?avsMessage822(context,'gui.ad7e1d8deb50265b'):avsMessage822(context,'gui.efedfea9142f93d5')):'${map.width} × ${map.height}'}'),children:[
    Wrap(spacing:4,children:[OutlinedButton(onPressed:dragBase==null?()=>chooseNormalMap(bump:false,slot:slot):null,child: Text(avsMessage822(context,'gui.ec5f604eb27c16e7'))),OutlinedButton(onPressed:dragBase==null?()=>chooseNormalMap(bump:true,slot:slot):null,child: Text(avsMessage822(context,'gui.e8880e377f09c297'))),TextButton(onPressed:dragBase==null&&map!=null?()=>geometryEdit(()=>doc.withNormalMap(null,slot:slot)):null,child: Text(avsMessage822(context,'gui.21c014e6bc9d26ad')))]),
    if(map!=null)...[MeshTextureImage(texture:map,builder:(im)=>im==null?const SizedBox(height:90):SizedBox(height:90,child:RawImage(image:im,fit:BoxFit.contain,filterQuality:FilterQuality.none))),
      Row(children:[ Text(avsMessage822(context,'gui.86df593ea44f8fce')),Expanded(child:Slider(min:0,max:2,value:pendingNormalStrength??strength,onChanged:dragBase==null?(v)=>setState(()=>pendingNormalStrength=v):null,onChangeEnd:dragBase==null?(v){setState(()=>pendingNormalStrength=null);geometryEdit(()=>doc.withNormalMap(map,strength:v,slot:slot));}:null)),Text((pendingNormalStrength??strength).toStringAsFixed(2))])],
     Text(avsMessage822(context,'gui.810da3fa1946bc6f'))]);}
  Widget ormControls(){final slot=materialSlot.clamp(0,doc.slots.length).toInt(),map=doc.ownOrm(slot);return ExpansionTile(title: Text(avsMessage822(context,'gui.a56b84090455d6d6')),subtitle:Text('${slot==0?avsMessage822(context,'gui.1beaa9fd9186f32d'):avsFormat822(context,'format.ba42cb3a4a952021',{'v1': (slot).toString()})} • ${map==null?avsMessage822(context,'gui.ad7e1d8deb50265b'):'${map.width} × ${map.height}'}'),children:[
    Wrap(spacing:4,children:[OutlinedButton(onPressed:dragBase==null?()=>chooseNormalMap(bump:false,slot:slot,orm:true):null,child: Text(avsMessage822(context,'gui.dd9a07a823301a43'))),for(final entry in [(0,'AO画像'),(1,'粗さ画像'),(2,'金属度画像')])OutlinedButton(onPressed:dragBase==null?()=>chooseNormalMap(bump:false,slot:slot,orm:true,channel:entry.$1):null,child:Text(entry.$2)),TextButton(onPressed:dragBase==null&&map!=null?()=>geometryEdit(()=>doc.withOrmMap(null,slot:slot)):null,child: Text(avsMessage822(context,'gui.21c014e6bc9d26ad')))]),
    if(map!=null)MeshTextureImage(texture:map,builder:(im)=>im==null?const SizedBox(height:90):SizedBox(height:90,child:RawImage(image:im,fit:BoxFit.contain,filterQuality:FilterQuality.none))),
     Text(avsMessage822(context,'gui.201b41c452b832dc'))]);}
  Future<void> paintTexture(int slot) async {
    final before=doc,source=doc.ownTexture(slot)??doc.texture??MeshTexture.blank();
    if(doc.texturePixels-(doc.ownTexture(slot)==null?0:source.width*source.height)+source.width*source.height>MeshDocument.maxTexturePixels){setState(()=>editError='テクスチャ容量上限。画像を解除してから編集してください');return;}
    final result=await showDialog<MeshTexture>(context:context,builder:(_)=>MeshTexturePaintDialog(initial:source));
    if(!mounted||result==null||!identical(doc,before)||dragBase!=null)return;
    geometryEdit(()=>doc.withTexture(result,slot:slot));
  }
  Future<void> paintSurface(int slot) async {
    if(dragBase!=null)return;
    final before=doc;
    try{
      if(doc.displacement!=null||doc.modifiers.any((m)=>m.enabled))throw const FormatException('3Dペイント前に形状モディファイアを適用または無効にしてください');
      if(doc.graphAtSlot(slot)!=null)throw const FormatException('先に対象材質のシェーダーグラフを解除してください');
      if(!List.generate(doc.faces.length,doc.slotAt).contains(slot))throw const FormatException('対象材質が割り当てられた面がありません');
      final source=doc.ownTexture(slot)??doc.texture??MeshTexture.blank();
      final working=doc.withTexture(source,slot:slot);
      // Validate the projected paint target before opening the transaction.
      MeshSurfacePaint(working,slot,view,const Size(640,480));
      final result=await showDialog<MeshTexture>(context:context,builder:(_)=>_MeshSurfacePaintDialog(working,slot,view));
      if(!mounted||result==null||!identical(doc,before)||dragBase!=null)return;
      geometryEdit(()=>doc.withTexture(result,slot:slot));
    }on FormatException catch(e){if(mounted)setState(()=>editError=e.message);}
  }
  Widget textureControls(){final slot=materialSlot.clamp(0,doc.slots.length).toInt();final own=doc.ownTexture(slot);return ExpansionTile(title: Text(avsMessage822(context,'gui.038869664bb9b9b5')),subtitle:Text('${slot==0?avsMessage822(context,'gui.1beaa9fd9186f32d'):avsFormat822(context,'format.ba42cb3a4a952021',{'v1': (slot).toString()})} • ${own==null?(slot>0?avsMessage822(context,'gui.efedfea9142f93d5'):avsMessage822(context,'gui.ad7e1d8deb50265b')):'${own.width} × ${own.height}'}'),children:[
    Wrap(spacing:4,children:[OutlinedButton.icon(onPressed:dragBase==null?()=>chooseTexture(slot):null,icon:const Icon(Icons.image_outlined),label: Text(avsMessage822(context,'gui.20dd860f3fe323be'))),OutlinedButton.icon(onPressed:dragBase==null?()=>paintTexture(slot):null,icon:const Icon(Icons.brush),label: Text(avsMessage822(context,'gui.630e75e45b641824'))),OutlinedButton.icon(onPressed:dragBase==null?()=>paintSurface(slot):null,icon:const Icon(Icons.brush_outlined),label: Text(avsMessage822(context,'gui.ff7443a753ab9d78'))),TextButton(onPressed:dragBase==null&&own!=null?()=>geometryEdit(()=>doc.withTexture(null,slot:slot)):null,child: Text(avsMessage822(context,'gui.21c014e6bc9d26ad')))]),
    if(own!=null)MeshTextureImage(texture:own,builder:(im)=>im==null?const SizedBox(height:90):SizedBox(height:90,child:RawImage(image:im,fit:BoxFit.contain,filterQuality:FilterQuality.none))),
    Text(avsFormat822(context,'format.7970059e877b6be5',{'v1': (doc.texturePixels).toString(), 'v2': (MeshDocument.maxTexturePixels).toString()})),
  ]);}
  Widget uvControls(){final uv=doc.uv,ids=activeUvPicked;final enabled=dragBase==null;return ExpansionTile(title: Text(avsMessage822(context,'gui.8610462934051335')),subtitle:Text(uv==null?avsMessage822(context,'gui.d05c42ea320a5a5e'): avsFormat822(context,'format.7c2ac0bf264a925c',{'v1': (MeshUv.islands(doc.faces,uv,seams:doc.uvSeams).length).toString(), 'v2': (uv.length).toString()})),children:[
    Text(avsFormat822(context,'format.86035d8e057668d8',{'v1': (doc.uvSeams.length).toString()})),
    Wrap(spacing:4,children:[OutlinedButton(onPressed:enabled&&mode==MeshMode.edge&&picked.isNotEmpty?()=>geometryEdit(()=>doc.markUvSeams(picked,true),clear:true):null,child: Text(avsMessage822(context,'gui.396f65d47c7cfc14'))),OutlinedButton(onPressed:enabled&&mode==MeshMode.edge&&picked.isNotEmpty?()=>geometryEdit(()=>doc.markUvSeams(picked,false),clear:true):null,child: Text(avsMessage822(context,'gui.b9ed21669e4c8459'))),TextButton(onPressed:enabled&&doc.uvSeams.isNotEmpty?()=>geometryEdit(()=>doc.withUvSeams({}),clear:true):null,child: Text(avsMessage822(context,'gui.95b0cac90632d4c0'))),TextButton(onPressed:enabled&&doc.uvSeams.isNotEmpty?()=>setState((){final edges=doc.edges;mode=MeshMode.edge;logical=false;multi=true;tool=MeshDragTool.orbit;picked={for(var i=0;i<edges.length;i++)if(doc.uvSeams.contains(MeshUv.edgeKey(edges[i][0],edges[i][1])))i};}):null,child: Text(avsMessage822(context,'gui.fa54e9f5e0fc8a2f')))]),
    Wrap(spacing:4,children:[OutlinedButton(onPressed:enabled&&uv==null?()=>geometryEdit(()=>doc.withUv(doc.defaultUv()),clear:true):null,child: Text(avsMessage822(context,'gui.29667859ce5c2e03'))),OutlinedButton(onPressed:enabled?()=>geometryEdit(()=>doc.withUv(MeshUv.unwrapSeams(doc.vertices,doc.faces,doc.uvSeams)),clear:true):null,child: Text(avsMessage822(context,'gui.490d96e1d32e6fe0'))),OutlinedButton(onPressed:enabled&&uv!=null?()=>geometryEdit(()=>doc.withUv(MeshUv.pack(doc.faces,uv,seams:doc.uvSeams)),clear:true):null,child: Text(avsMessage822(context,'gui.178bc5d56f42776a'))),TextButton(onPressed:enabled&&uv!=null&&!doc.hasTextures&&doc.displacement==null?()=>geometryEdit(()=>doc.withUv(null),clear:true):null,child: Text(avsMessage822(context,'gui.46f0d5ea80c3d80e')))]),
    if(uv!=null)...[
      Wrap(spacing:4,children:[ChoiceChip(label: Text(avsMessage822(context,'gui.1216ad1b3e6960bd')),selected:uvIsland,onSelected:enabled?(_)=>setState(()=>uvIsland=true):null),ChoiceChip(label: Text(avsMessage822(context,'gui.63d325c44652ee26')),selected:!uvIsland,onSelected:enabled?(_)=>setState(()=>uvIsland=false):null),FilterChip(label: Text(avsMessage822(context,'gui.6437c3183060c2d9')),selected:uvMulti,onSelected:enabled?(v)=>setState(()=>uvMulti=v):null)]),
      AspectRatio(aspectRatio:1.25,child:LayoutBuilder(builder:(context,c){final size=Size(c.maxWidth,c.maxHeight);return GestureDetector(behavior:HitTestBehavior.opaque,onTapUp:enabled?(d)=>uvPick(d.localPosition,size):null,onPanStart:enabled&&ids.isNotEmpty?(_){uvDrag=Offset.zero;uvDragFactor=UvView(uv,size).factor;}:null,onPanUpdate:enabled&&ids.isNotEmpty?(d){setState(()=>uvDrag+=d.delta);}:null,onPanEnd:enabled&&ids.isNotEmpty?(_){final delta=uvDrag;setState(()=>uvDrag=Offset.zero);if(delta!=Offset.zero)uvTransform(offset:Offset(delta.dx,-delta.dy)/uvDragFactor);}:null,onPanCancel:()=>setState(()=>uvDrag=Offset.zero),child:MeshTextureImage(texture:doc.ownTexture(materialSlot.clamp(0,doc.slots.length).toInt())??doc.texture,builder:(im)=>CustomPaint(painter:UvPainter(uv,ids,Theme.of(context).colorScheme,drag:uvDrag,texture:im))));})),
      Wrap(spacing:4,children:[TextButton(onPressed:enabled?()=>setState(()=>uvPicked={for(var i=0;i<uv.length;i++)i}):null,child: Text(avsMessage822(context,'gui.d5d4a81297997a2d'))),TextButton(onPressed:enabled?()=>setState(()=>uvPicked={}):null,child: Text(avsMessage822(context,'gui.751a7815170a05b8'))),TextButton(onPressed:enabled&&materialFaces.isNotEmpty?()=>setState(()=>uvPicked={for(final f in materialFaces)...[3*f,3*f+1,3*f+2]}):null,child: Text(avsMessage822(context,'gui.a4091b943201c333')))]),
      Text(avsFormat822(context,'format.66e7a5f8ef643920',{'v1': (ids.length).toString(), 'v2': (uv.length).toString()})),
      Wrap(spacing:4,children:[for(final entry in const [('U−',Offset(-.05,0)),('U+',Offset(.05,0)),('V−',Offset(0,-.05)),('V+',Offset(0,.05))])OutlinedButton(onPressed:enabled&&ids.isNotEmpty?()=>uvTransform(offset:entry.$2):null,child:Text(entry.$1)),for(final a in [-15.0,15.0])OutlinedButton(onPressed:enabled&&ids.isNotEmpty?()=>uvTransform(degrees:a):null,child:Text(avsFormat822(context,'format.e831c2ddc22eb62c',{'v1': (a.round()).toString()}))),for(final a in [.9,1.1])OutlinedButton(onPressed:enabled&&ids.isNotEmpty?()=>uvTransform(scale:a):null,child:Text(avsFormat822(context,'format.1fe8f33f9d297daf',{'v1': (a).toString()})))]),
       Text(avsMessage822(context,'gui.649ac6eb0cc4b508'))
    ]]);}
  Future<void> chooseEnvironment() async {
    final before=doc;
    try{final file=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'Radiance HDR',extensions:['hdr','rgbe'],uniformTypeIdentifiers:['public.data'])]);
      if(file==null||!mounted||!identical(doc,before))return;
      if(await file.length()>MeshEnvironment.maxInputBytes)throw const FormatException('HDRは32 MiB以下');
      final hex=await compute(MeshEnvironment.importRadiance,await file.readAsBytes());
      if(!mounted||!identical(doc,before)||dragBase!=null)return;
      final value=MeshEnvironment.parse({'rgbe_hex':hex});geometryEdit(()=>doc.withEnvironment(value).withRender(doc.renderSettings.edit(pbr:true)));
    }catch(e){if(mounted&&identical(doc,before))setState(()=>editError='HDR読み込み: $e');}
  }
  Widget environmentControls(){final r=doc.renderSettings,env=doc.environment;return ExpansionTile(title: Text(avsMessage822(context,'gui.6e0c07d705c3ad22')),subtitle:Text(env==null?avsMessage822(context,'gui.ad7e1d8deb50265b'):'128 × 64 • GGX IBL • BRDF LUT'),children:[
    Wrap(spacing:4,children:[OutlinedButton.icon(onPressed:dragBase==null?chooseEnvironment:null,icon:const Icon(Icons.image_outlined),label: Text(avsMessage822(context,'gui.821e6701fa9155fd'))),TextButton(onPressed:dragBase==null&&env!=null?()=>geometryEdit(()=>doc.withEnvironment(null)):null,child: Text(avsMessage822(context,'gui.21c014e6bc9d26ad')))]),
    if(env!=null)...[renderSlider('HDR強度',0,4,r.environmentStrength,(v)=>changeRender(r.edit(environmentStrength:v))),renderSlider('HDR方位',-180,180,r.environmentYaw,(v)=>changeRender(r.edit(environmentYaw:v)))],
     Text(avsMessage822(context,'gui.04674407bf63f79d'))]);}
  Widget renderControls(){final r=doc.renderSettings;return ExpansionTile(title: Text(avsMessage822(context,'gui.22fe290c9c12ee38')),subtitle: Text(avsMessage822(context,'gui.b684abcff559c8e9')),children:[
    AspectRatio(aspectRatio:16/9,child:MeshTextureImages(textures:doc.textureMaps,builder:(im)=>CustomPaint(painter:MeshPainter(doc.evaluated,false,renderPreview:true,textures:im)))),
    SwitchListTile(title: Text(avsMessage822(context,'gui.c807035723475bc3')),subtitle: Text(avsMessage822(context,'gui.d7f36e5ae9b63e2e')),value:r.perspective,onChanged:dragBase!=null?null:(v)=>changeRender(r.edit(perspective:v))),
    renderSlider('カメラ X',-180,180,r.pitch,(v)=>changeRender(r.edit(pitch:v))),
    renderSlider('カメラ Y',-180,180,r.yaw,(v)=>changeRender(r.edit(yaw:v))),
    renderSlider('光の方位',-180,180,r.lightYaw,(v)=>changeRender(r.edit(lightYaw:v))),
    renderSlider('光の仰角',-90,90,r.lightPitch,(v)=>changeRender(r.edit(lightPitch:v))),
    renderSlider('環境光',0,1,r.ambient,(v)=>changeRender(r.edit(ambient:v))),
    SwitchListTile(title: Text(avsMessage822(context,'gui.b47f5bcaa747bb11')),subtitle: Text(avsMessage822(context,'gui.1b25f66071d09635')),value:r.shadowStrength>0,onChanged:dragBase!=null?null:(v)=>changeRender(r.edit(shadowStrength:v?1:0))),
    if(r.shadowStrength>0)...[renderSlider('影の強さ',0,1,r.shadowStrength,(v)=>changeRender(r.edit(shadowStrength:v))),renderSlider('影のバイアス',.005,.5,r.shadowBias,(v)=>changeRender(r.edit(shadowBias:v))), Text(avsMessage822(context,'gui.be6dcf0957a99d41'))],
    environmentControls(),
    SwitchListTile(title: Text(avsMessage822(context,'gui.3e1938866db4568e')),subtitle: Text(avsMessage822(context,'gui.152b292eec4b0d76')),value:r.environmentBackground,onChanged:dragBase!=null||(doc.environment==null&&!r.environmentBackground)?null:(v)=>changeRender(r.edit(environmentBackground:v))),
    renderSlider('露出 EV（PBR・HDR背景）',-8,8,r.exposure,(v)=>changeRender(r.edit(exposure:v))),
    Wrap(spacing:4,children:[for(final item in const [(0,'従来クランプ'),(1,'Reinhard'),(2,'ACES近似')])ChoiceChip(label:Text(item.$2),selected:r.toneMap==item.$1,onSelected:dragBase!=null?null:(_)=>changeRender(r.edit(toneMap:item.$1)))]),
     Text(avsMessage822(context,'gui.704f1a335033a1da')),
    const Divider(), Text(avsMessage822(context,'gui.4858df64d221ca66')),
    renderSlider('不透明度',0,1,r.opacity,(v)=>changeRender(r.edit(opacity:v))),
    if(r.pbr&&!r.unlit)...[renderSlider('IOR（屈折率）',1,2.5,r.ior,(v)=>changeRender(r.edit(ior:v))),renderSlider('環境透過',0,1,r.transmission,(v)=>changeRender(r.edit(transmission:v)))],
     Text(avsMessage822(context,'gui.839ca1342fcc4b04')),
    SwitchListTile(title: Text(avsMessage822(context,'gui.0276080a303f4713')),subtitle: Text(avsMessage822(context,'gui.05cc85b5679624a1')),value:r.unlit,onChanged:dragBase!=null?null:(v)=>changeRender(r.edit(unlit:v))),
    if(!r.unlit)...[
      SwitchListTile(title: Text(avsMessage822(context,'gui.b8c657c2df675964')),value:r.pbr,onChanged:dragBase!=null?null:(v)=>geometryEdit(()=>doc.withRender(r.edit(pbr:v)))),
      if(r.pbr)...[renderSlider('メタリック',0,1,r.metallic,(v)=>changeRender(r.edit(metallic:v))),renderSlider('AO',0,1,r.occlusion,(v)=>changeRender(r.edit(occlusion:v)))],
      if(!r.pbr)renderSlider('光沢',0,1,r.specular,(v)=>changeRender(r.edit(specular:v))),
      renderSlider('粗さ',0,1,r.roughness,(v)=>changeRender(r.edit(roughness:v))),
      renderSlider('自己発光',0,1,r.emission,(v)=>changeRender(r.edit(emission:v))),
    ],
    TextButton(onPressed:dragBase!=null?null:()=>changeRender(r.edit(specular:0,roughness:.5,emission:0,unlit:false,pbr:false,metallic:0,occlusion:1,opacity:1,ior:1.5,transmission:0)),child: Text(avsMessage822(context,'gui.6833eff470e591d2'))),
     Text(avsMessage822(context,'gui.145e352cc6a2e96e')),
    TextButton(onPressed:dragBase!=null?null:()=>setState(()=>doc=doc.withRender(null)),child: Text(avsMessage822(context,'gui.06727f4f384b21a9'))),
     Text(avsMessage822(context,'gui.5813418364c9f589'))]);}
  Widget vertexSlideControls(){
    final start=picked.single,targets=doc.logicalTopology.slideTargets(start),target=targets.contains(slideTarget)?slideTarget:(targets.isEmpty?null:targets.first);
    return ExpansionTile(title: Text(avsMessage822(context,'gui.68abf7148949b31b')),children:[DropdownButton<int>(isExpanded:true,value:target,items:[for(final i in targets)DropdownMenuItem(value:i,child:Text(avsFormat822(context,'format.d65ececeaba83f17',{'v1': (i).toString()})))],onChanged:dragBase!=null?null:(i)=>setState(()=>slideTarget=i)),renderSlider('係数',0,.95,vertexSlide,(v)=>setState(()=>vertexSlide=v)),OutlinedButton(onPressed:dragBase!=null||target==null?null:()=>adjustableGeometry('頂点スライド係数',vertexSlide,(base,ids,v)=>base.logicalTopology.slideVertex(start,target,v),clear:false),child: Text(avsMessage822(context,'gui.a0a3889a6dff1dee'))), Text(avsMessage822(context,'gui.9a95e6bc02166d58'))]);
  }
  String? workbenchTool932;
  final workbenchInk932=<List<Offset>>[];
  final workbenchMeasure932=<List<double>>[];
  List<Offset>? currentInk932;
  bool get workbenchPointerTool932=>workbenchCursor931||workbenchTool932!=null;
  void recordWorkbenchMeasure932(Offset point,Size size){
    final rendered=mode==MeshMode.object?doc.atShapeTime853(widget.shapeClock853?.us):doc;
    final hit=workbenchCursorPoint931(rendered,view,point,size,widget.workbenchCursor,surfaceOnly:true);
    if(hit==null)return;
    setState((){if(workbenchMeasure932.length==2)workbenchMeasure932.clear();workbenchMeasure932.add(hit);});
  }
  bool get canPlaceWorkbenchCursor931=>widget.onWorkbenchCursor931!=null&&workbench&&widget.enabled&&widget.workbenchAuxiliary==null&&!dirty&&!savingInline&&!modalActive&&!boxArmed&&!shadePie;
  void placeWorkbenchCursor931(Offset point,Size size){
    if(!canPlaceWorkbenchCursor931)return;
    final rendered=mode==MeshMode.object?doc.atShapeTime853(widget.shapeClock853?.us):doc;
    final next=workbenchCursorPoint931(rendered,view,point,size,widget.workbenchCursor);
    if(next!=null)widget.onWorkbenchCursor931!(next);
  }
  Widget meshViewport()=>Focus(focusNode:viewportFocus,onKeyEvent:meshKey,onFocusChange:(focused){if(mounted&&!focused){cancelViewportGesture();if(shadePie)setState(()=>shadePie=false);}},child:LayoutBuilder(builder:(context,c){
    final size=Size(c.maxWidth,c.maxHeight);viewportSize=size;
    return Listener(onPointerHover:(e){mousePosition=e.localPosition;if(modalActive&&gizmoStart==null)updateModal(e.localPosition);},
      onPointerDown:(e){mousePosition=e.localPosition;viewportFocus.requestFocus();if((e.buttons&kSecondaryMouseButton)!=0){suppressContextTap=modalActive||boxArmed||shadePie;if(modalActive)endModal(cancel:true);else if(boxArmed)cancelViewportGesture();else if(shadePie)setState(()=>shadePie=false);return;}if((e.buttons&kMiddleMouseButton)!=0){if(!modalActive&&!boxArmed&&!shadePie)navigationPointer=e.pointer;return;}if(modalActive||workbenchPointerTool932)return;widget.onObjectFocus?.call();},
      onPointerMove:(e){if(navigationPointer!=e.pointer||(e.buttons&kMiddleMouseButton)==0||modalActive||boxArmed)return;setState(()=>view=HardwareKeyboard.instance.isShiftPressed?view.edit(pan:view.pan+e.delta):view.edit(pitch:(view.pitch+e.delta.dy).clamp(-90.0,90.0).toDouble(),yaw:wrap(view.yaw+e.delta.dx)));},onPointerUp:(e){if(navigationPointer==e.pointer)navigationPointer=null;},
      onPointerCancel:(_){navigationPointer=null;cancelViewportGesture();},onPointerSignal:(e){
 if(boxArmed&&selectShape880=='circle'&&e is PointerScrollEvent){
  GestureBinding.instance.pointerSignalResolver.register(e,(_)=>setState((){
   selectRadius880=(selectRadius880*math.pow(1.0015,-e.scrollDelta.dy)).clamp(6.0,220.0).toDouble();
   boxEnd=e.localPosition;
  }));return;
 }
 if(modalActive&&proportional&&mode!=MeshMode.object&&e is PointerScrollEvent){GestureBinding.instance.pointerSignalResolver.register(e,(_){setState((){influenceRadius=(influenceRadius*math.pow(1.0015,-e.scrollDelta.dy)).clamp(.05,100).toDouble();rebuildInfluence();});updateModal(mousePosition??modalOrigin!);});return;}if(!modalActive&&!boxArmed&&!shadePie&&e is PointerScrollEvent){GestureBinding.instance.pointerSignalResolver.register(e,(_)=>setState(()=>view=view.edit(zoom:(view.zoom*math.pow(1.0015,-e.scrollDelta.dy)).clamp(.5,5).toDouble())));}},
      child:GestureDetector(behavior:HitTestBehavior.opaque,
        onSecondaryTapUp:(d){if(suppressContextTap){suppressContextTap=false;return;}if(canPlaceWorkbenchCursor931&&HardwareKeyboard.instance.isShiftPressed){placeWorkbenchCursor931(d.localPosition,size);return;}meshContext(d.globalPosition);},
        onLongPressStart:(d){if(!modalActive&&!boxArmed&&!shadePie)meshContext(d.globalPosition);},
        onTapUp:(d){if(shadePie){setState(()=>shadePie=false);return;}if(workbenchCursor931&&!modalActive&&!boxArmed){placeWorkbenchCursor931(d.localPosition,size);return;}if(workbenchTool932!=null&&!modalActive&&!boxArmed){if(workbenchTool932=='measure')recordWorkbenchMeasure932(d.localPosition,size);return;}if(modalActive){updateModal(d.localPosition);endModal();}else if(boxArmed&&selectShape880=='circle'){
   boxStart=d.localPosition;boxEnd=d.localPosition;selectStroke880..clear()..add(d.localPosition);finishBox();
 }else if(!boxArmed&&mode!=MeshMode.object)pick(meshPick(doc,mode,d.localPosition,size,view:view,logical:logical));},
        onPanStart:(d){if(workbenchTool932=='annotate'&&!modalActive&&!boxArmed){setState((){if(workbenchInk932.length>=64)workbenchInk932.removeAt(0);currentInk932=[d.localPosition];workbenchInk932.add(currentInk932!);});return;}if(shadePie||workbenchPointerTool932&&!modalActive&&!boxArmed)return;if(modalActive){updateModal(d.localPosition);}else if(boxArmed){setState((){boxStart=d.localPosition;boxEnd=d.localPosition;selectStroke880..clear()..add(d.localPosition);});}else{beginDrag(size);}},
        onPanUpdate:(d){if(currentInk932!=null){if(currentInk932!.length<4096)setState(()=>currentInk932!.add(d.localPosition));return;}if(shadePie||workbenchPointerTool932&&!modalActive&&!boxArmed)return;mousePosition=d.localPosition;if(modalActive){updateModal(d.localPosition);}else if(boxArmed){setState((){
    boxEnd=d.localPosition;
    if(selectShape880!='box'&&(selectStroke880.isEmpty||(selectStroke880.last-d.localPosition).distanceSquared>=4)){
      if(selectStroke880.length>=256){final short=[for(var i=0;i<selectStroke880.length;i+=2)selectStroke880[i]];selectStroke880..clear()..addAll(short);}
      selectStroke880.add(d.localPosition);
    }
  });}else{updateDrag(d.delta);}},
        onPanEnd:(_){if(currentInk932!=null){currentInk932=null;return;}if(shadePie||workbenchPointerTool932&&!modalActive&&!boxArmed)return;if(modalActive){endModal();}else if(boxArmed){finishBox();}else{finishDrag();}},onPanCancel:(){currentInk932=null;cancelViewportGesture();},
        child:Stack(fit:StackFit.expand,children:[
          MeshTextureImages(textures:doc.textureMaps,builder:(im)=>CustomPaint(painter:MeshPainter(mode==MeshMode.object?doc.atShapeTime853(widget.shapeClock853?.us):doc,wire,mode:mode,picked:picked,view:view,textures:im,logical:logical&&mode!=MeshMode.object,solidPreview:viewportShade==1,viewportLighting:viewportShade==3,workbenchGrid:workbench&&overlayGrid,objectOutline:workbench&&mode==MeshMode.object&&widget.workbenchAuxiliary==null),child:const SizedBox.expand())),
          if(shadePie)Center(child:Material(color:Theme.of(context).colorScheme.surfaceContainerHigh,borderRadius:BorderRadius.circular(24),elevation:4,child:Padding(padding:const EdgeInsets.all(8),child:Column(mainAxisSize:MainAxisSize.min,children:[TextButton(onPressed:()=>chooseViewportShade(3),child: Text(avsMessage822(context,'gui.4dc6c20acb309ba8'))),Row(mainAxisSize:MainAxisSize.min,children:[TextButton(onPressed:()=>chooseViewportShade(0),child: Text(avsMessage822(context,'gui.2ac1eec2a713b64d'))),TextButton(onPressed:()=>setState(()=>shadePie=false),child:const Text('Z')),TextButton(onPressed:()=>chooseViewportShade(1),child: Text(avsMessage822(context,'gui.0b05d0608681051c')))]),TextButton(onPressed:()=>chooseViewportShade(2),child: Text(avsMessage822(context,'gui.76fe200d9245a104')))])))),
          if(boxArmed&&selectShape880!='box'&&(boxEnd??mousePosition)!=null)Positioned.fill(child:IgnorePointer(
      child:CustomPaint(painter:_SelectionOverlay880(selectStroke880,boxEnd??mousePosition!,selectRadius880,selectShape880)))),
    if(selectShape880=='box'&&boxStart!=null&&boxEnd!=null)Positioned.fromRect(rect:Rect.fromPoints(boxStart!,boxEnd!),child:IgnorePointer(child:DecoratedBox(decoration:BoxDecoration(color:Theme.of(context).colorScheme.primary.withAlpha(32),border:Border.all(color:Theme.of(context).colorScheme.primary))))),
          if(modalActive||boxArmed)Positioned(left:8,top:8,right:8,child:IgnorePointer(child:Align(alignment:Alignment.topLeft,child:Material(color:Theme.of(context).colorScheme.surfaceContainerHigh,borderRadius:BorderRadius.circular(10),child:Padding(padding:const EdgeInsets.all(8),child:Text(boxArmed?(selectShape880=='circle'?avsMessage822(context,'gui.e944d4b0b5271b3f'):selectShape880=='lasso'?avsMessage822(context,'gui.6f39e68cb472e937'):avsMessage822(context,'gui.8aaa4986746692ef')):avsFormat822(context,'format.c55123bf891271ad',{'v1': (modalOperation=='move'?avsMessage822(context,'gui.38c6a301de332de0'):modalOperation=='rotate'?avsMessage822(context,'gui.cef4c03cb8fd26ec'):avsMessage822(context,'gui.b6d780e2c6873ab3')).toString(), 'v2': (modalAxis==null?(modalOperation=='rotate'?'Z':modalOperation=='move'&&modalNumeric.isNotEmpty?'X':avsMessage822(context,'gui.d62f2e2df857feec')):'XYZ'[modalAxis!]).toString(), 'v3': (modalNumeric.isEmpty?'':modalNumeric).toString(), 'v4': (proportional&&mode!=MeshMode.object?avsFormat822(context,'format.84b17317f2d26c45',{'v1': (influenceRadius.toStringAsFixed(2)).toString()}):'').toString(), 'v5': (modalSnap?'ON':'OFF').toString()})))))))
        ])));
  }));
  Widget meshControls({bool includeViewport=false})=>SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
    if(!shapeTarget852)shapeKeysPanel852(),
    Wrap(spacing:6,children:[for(final p in const [('cube','立方体'),('pyramid','四角錐'),('cylinder','円柱'),('sphere','球体')])ChoiceChip(label:Text(p.$2),selected:doc.primitive==p.$1,onSelected:(_){if(doc.primitive!=p.$1)geometryEdit(()=>doc.replacePrimitive895(p.$1),clear:true);}),FilterChip(label: Text(avsMessage822(context,'gui.d1d0e76f725d7625')),selected:wire,onSelected:(v)=>chooseViewportShade(v?0:2))]),
    OutlinedButton.icon(onPressed:dragBase!=null||(doc.hasModifiers||doc.skin!=null)?null:()async{final before=doc;final next=await showDialog<MeshDocument>(context:context,builder:(_)=>_CurveTubeDialog(before,materialSlot.clamp(0,before.slots.length).toInt(),widget.pathSources));if(mounted&&next!=null&&identical(doc,before))geometryEdit(()=>next,clear:true);},icon:const Icon(Icons.timeline),label:Text(doc.curveRecipe==null?avsMessage822(context,'gui.42a5d10c5bc4b575'):avsFormat822(context,'format.a2d51cf44ac97468',{'v1': (doc.curveRecipe!.splines.length).toString()}))),
    OutlinedButton.icon(onPressed:dragBase!=null||(doc.hasModifiers||doc.skin!=null)?null:()async{final before=doc;final result=await showDialog<MeshDocument>(context:context,builder:(_)=>_ConvexBooleanDialog(before,materialSlot.clamp(0,before.slots.length).toInt(),widget.pathSources));if(mounted&&result!=null&&identical(doc,before))geometryEdit(()=>result,clear:true);},icon:const Icon(Icons.merge_type),label: Text(avsMessage822(context,'gui.c1f21f98651a2846'))),
    OutlinedButton.icon(onPressed:dragBase!=null||(doc.hasModifiers||doc.skin!=null)?null:()async{final before=doc;final result=await showDialog<MeshDocument>(context:context,builder:(_)=>_MeshSculptDialog(before,view));if(mounted&&result!=null&&identical(doc,before)&&dragBase==null)geometryEdit(()=>result,clear:true);},icon:const Icon(Icons.brush_outlined),label: Text(avsMessage822(context,'gui.2a7183d4beb667ec'))),
    OutlinedButton.icon(onPressed:dragBase!=null||doc.skin!=null?null:()async{final before=doc;final result=await showDialog<MeshDocument>(context:context,builder:(_)=>_MeshArmatureDialog(before,view));if(mounted&&result!=null&&identical(doc,before)&&dragBase==null)geometryEdit(()=>result,clear:true);},icon:const Icon(Icons.account_tree_outlined),label:Text(avsFormat822(context,'format.409e71e6fb7b6ac4',{'v1': (doc.armature?.joints.length ?? 0).toString()}))),
    if(doc.armature!=null)Wrap(spacing:4,children:[if(doc.skin==null)OutlinedButton(onPressed:dragBase!=null||!doc.canBind855?null:()=>geometryEdit(()=>doc.withSkin(MeshSkin.bind(doc)),clear:true),child: Text(avsMessage822(context,'gui.4bf0ed2b32435d6f')))else ...[OutlinedButton(onPressed:dragBase!=null?null:()async{final before=doc;final result=await showDialog<MeshDocument>(context:context,builder:(_)=>_MeshSkinDialog(before,view,clock857:widget.shapeClock853));if(mounted&&result!=null&&identical(doc,before))geometryEdit(()=>result,clear:true);},child: Text(avsMessage822(context,'gui.c9d06cd1444b9e6e'))),TextButton(onPressed:dragBase!=null?null:()=>geometryEdit(()=>doc.withSkin(null),clear:true),child: Text(avsMessage822(context,'gui.8af0734041d5a1fd')))]]),
    if(doc.curveRecipe!=null)TextButton(onPressed:dragBase!=null||(doc.hasModifiers||doc.skin!=null)?null:()=>geometryEdit(()=>doc.withoutCurveRecipe()),child: Text(avsMessage822(context,'gui.b5dab50d7e9d4f51'))),
    Wrap(spacing:5,children:[for(final m in MeshMode.values)ChoiceChip(label:Text(switch(m){MeshMode.object=>avsMessage822(context,'gui.ebd63692c11eb6b6'),MeshMode.vertex=>avsMessage822(context,'gui.0788b266a04a6027'),MeshMode.edge=>avsMessage822(context,'gui.c6774cb8ddf2485d'),MeshMode.face=>avsMessage822(context,'gui.2a1c0e481cf5a264'),MeshMode.part=>avsMessage822(context,'gui.c34c95342488b729')}),selected:mode==m,onSelected:dragBase!=null||doc.skin!=null?null:(_)=>setState((){mode=m;picked={};tool=MeshDragTool.orbit;editError='';}))]),
    Wrap(spacing:4,children:[for(final t in MeshDragTool.values)ChoiceChip(label:Text(switch(t){MeshDragTool.orbit=>avsMessage822(context,'gui.cb60a90c04a861c0'),MeshDragTool.pan=>avsMessage822(context,'gui.60d590833369548e'),MeshDragTool.x=>avsMessage822(context,'gui.b9a3cb7706852ecc'),MeshDragTool.y=>avsMessage822(context,'gui.0720791b6164e78d'),MeshDragTool.z=>avsMessage822(context,'gui.8dcc08fe24d3c708')}),selected:tool==t,onSelected:dragBase!=null||(t.index>=2&&(mode==MeshMode.object||picked.isEmpty))?null:(_)=>setState(()=>tool=t))]),

    if(mode!=MeshMode.object)Wrap(spacing:4,runSpacing:4,children:[FilterChip(label: Text(avsMessage822(context,'gui.68176a452beae8c4')),selected:proportional,onSelected:dragBase!=null?null:(_)=>toggleProportional()),FilterChip(label: Text(avsMessage822(context,'gui.6a7663c42c29681a')),selected:modalSnap,onSelected:dragBase!=null?null:(v)=>setState(()=>modalSnap=v)),ChoiceChip(label: Text(avsMessage822(context,'gui.e097245483630d72')),selected:!boundsPivot,onSelected:dragBase!=null?null:(_)=>setState(()=>boundsPivot=false)),ChoiceChip(label: Text(avsMessage822(context,'gui.e69427e6d0bb8bf2')),selected:boundsPivot,onSelected:dragBase!=null?null:(_)=>setState(()=>boundsPivot=true)),if(proportional)DropdownButton<int>(value:influenceFalloff,items: [DropdownMenuItem(value:0,child:Text(avsMessage822(context,'gui.b515a7e060686b31'))),DropdownMenuItem(value:1,child:Text(avsMessage822(context,'gui.f8fe9a987cf47e71'))),DropdownMenuItem(value:2,child:Text(avsMessage822(context,'gui.9f2bca97ff5c2533')))],onChanged:dragBase!=null?null:(v){if(v!=null)setState(()=>influenceFalloff=v);})]),
    if(includeViewport)AspectRatio(aspectRatio:16/9,child:meshViewport()),
    Row(children:[ Text(avsMessage822(context,'gui.2b8e182f0bf7e169')),Expanded(child:Slider(min:.5,max:5,value:view.zoom,onChanged:dragBase!=null?null:(v)=>setState(()=>view=view.edit(zoom:v)))),Text('${(view.zoom*100).round()}%')]),
    Wrap(spacing:4,children:[for(final p in const [('正面',0.0,0.0),('背面',0.0,180.0),('右',0.0,90.0),('左',0.0,-90.0),('上',90.0,0.0),('下',-90.0,0.0),('斜め',25.0,35.0)])TextButton(onPressed:dragBase!=null?null:()=>setState(()=>view=view.edit(pitch:p.$2,yaw:p.$3)),child:Text(p.$1)),TextButton(onPressed:dragBase!=null?null:()=>setState(()=>view=const MeshView()),child: Text(avsMessage822(context,'gui.d91f7f231a457287')))]),
    if(mode!=MeshMode.object)...[
      FilterChip(label: Text(avsMessage822(context,'gui.4ed2a5b1ffc3a8c5')),selected:logical,onSelected:dragBase!=null?null:(v)=>setState((){logical=v;picked={};tool=MeshDragTool.orbit;})),
      if(logical)Text(avsFormat822(context,'format.ff16853024ceb724',{'v1': (doc.logicalTopology.groups.length).toString(), 'v2': (doc.faces.length).toString(), 'v3': (doc.logicalFaces==null?avsMessage822(context,'gui.aecb6fecf102d17d'):avsMessage822(context,'gui.3e72154f02301ef8')).toString()})),
      if(logical)Wrap(spacing:4,children:[OutlinedButton(onPressed:dragBase!=null||doc.logicalFaces!=null?null:()=>geometryEdit(doc.logicalTopology.freeze,clear:true),child: Text(avsMessage822(context,'gui.440d72e82cbceec2'))),TextButton(onPressed:dragBase!=null||doc.logicalFaces==null?null:()=>geometryEdit(()=>doc.logicalTopology.autoGroups(),clear:true),child: Text(avsMessage822(context,'gui.dc3006f862ad191f')))]),
      if(logical&&mode==MeshMode.face)Wrap(spacing:4,children:[OutlinedButton(onPressed:dragBase!=null||picked.length<2?null:()=>geometryEdit(()=>doc.logicalTopology.joinFaces(picked),clear:true),child: Text(avsMessage822(context,'gui.a871bfaaba68dfa8'))),OutlinedButton(onPressed:dragBase!=null||picked.isEmpty?null:()=>geometryEdit(()=>doc.logicalTopology.triangulate(picked),clear:true),child: Text(avsMessage822(context,'gui.b96362ee75323231')))]),
      if(mode==MeshMode.vertex||mode==MeshMode.edge||!doc.weights.isEmpty)ExpansionTile(title: Text(avsMessage822(context,'gui.2bb45e480f29a6df')),children:[
        Text(avsFormat822(context,'format.9e287f7f7c45e033',{'v1': (doc.weights.edgeCrease.length).toString(), 'v2': (doc.weights.vertexCrease.length).toString(), 'v3': (doc.weights.edgeBevel.length).toString(), 'v4': (doc.weights.vertexBevel.length).toString()})),
         Text(avsMessage822(context,'gui.47d14a6e8d87f8ef')),
        if(mode==MeshMode.vertex||mode==MeshMode.edge)...[
          if(picked.length==1)Text(avsFormat822(context,'format.7693987cb7e90752',{'v1': (doc.weights.at(doc, picked.single, edge: mode == MeshMode.edge, bevel: false).toStringAsFixed(3)).toString(), 'v2': (doc.weights.at(doc, picked.single, edge: mode == MeshMode.edge, bevel: true).toStringAsFixed(3)).toString()})),
          Wrap(spacing:4,children:[for(final bevel in [false,true])TextButton(onPressed:dragBase!=null||picked.length!=1||doc.logicalFaces==null?null:(){try{final ids=doc.weights.similar(doc,picked.single,edge:mode==MeshMode.edge,bevel:bevel);setState((){picked=ids;multi=true;tool=MeshDragTool.orbit;editError='';});}on FormatException catch(e){setState(()=>editError=e.message);}},child:Text(bevel?avsMessage822(context,'gui.40bd8857ed48f5a3'):avsMessage822(context,'gui.1e928541e1e68143')))]),
          renderSlider('値',0,1,attributeWeight,(v)=>setState(()=>attributeWeight=v)),
          Wrap(spacing:4,children:[for(final bevel in [false,true])for(final clear in [false,true])OutlinedButton(onPressed:dragBase!=null||picked.isEmpty||doc.logicalFaces==null?null:()=>geometryEdit(()=>doc.withWeights(doc.weights.edit(doc,picked,clear?0:attributeWeight,edge:mode==MeshMode.edge,bevel:bevel))),child:Text('${bevel?avsMessage822(context,'gui.2914195eb3162a11'):avsMessage822(context,'gui.9c8696a8380629a9')} ${clear?avsMessage822(context,'gui.21c014e6bc9d26ad'):avsMessage822(context,'gui.1275766841c0fe3a')}'))])],
        TextButton(onPressed:dragBase!=null||doc.weights.isEmpty?null:()=>geometryEdit(()=>doc.withWeights(const MeshWeights())),child: Text(avsMessage822(context,'gui.01e0d6cf70ece529')))]),
      if(mode==MeshMode.vertex||mode==MeshMode.edge)ExpansionTile(title: Text(avsMessage822(context,'gui.441fb5a06db9d8f3')),children:[
         Text(avsMessage822(context,'gui.9bcfc6dc61708ab1')),
        renderSlider('切断深さ',.001,1,bevelDepth,(v)=>setState(()=>bevelDepth=v)),
        if(mode==MeshMode.edge)...[renderSlider('セグメント',1,8,bevelSegments.toDouble(),(v)=>setState(()=>bevelSegments=v.round())),renderSlider('角度しきい値',0,180,bevelAngle,(v)=>setState(()=>bevelAngle=v)),OutlinedButton(onPressed:dragBase!=null?null:(){try{final result=MeshConvexBevel.angleEdges(doc,bevelAngle);setState((){picked=result;multi=true;tool=MeshDragTool.orbit;editError='';});}on FormatException catch(e){setState(()=>editError=e.message);}},child: Text(avsMessage822(context,'gui.487b7be41828291e')))],
        Wrap(spacing:4,children:[for(final weighted in [false,true])OutlinedButton(onPressed:dragBase!=null||picked.isEmpty||doc.logicalFaces==null?null:()=>adjustableBevel(weighted),child:Text(weighted?avsMessage822(context,'gui.c4a76b55c70875e6'):avsMessage822(context,'gui.32f76c25d6ab3a69')))])]),
      if(mode==MeshMode.vertex&&picked.length==1)vertexSlideControls(),
      if(mode==MeshMode.edge)ExpansionTile(title: Text(avsMessage822(context,'gui.5ea73ff6a906619b')),children:[renderSlider('係数',-.95,.95,edgeSlide,(v)=>setState(()=>edgeSlide=v)),OutlinedButton(onPressed:dragBase!=null||picked.isEmpty?null:()=>adjustableGeometry('辺スライド係数',edgeSlide,(base,ids,v)=>base.logicalTopology.slideEdges(ids,v),clear:false),child: Text(avsMessage822(context,'gui.580bd637da1e5f71'))), Text(avsMessage822(context,'gui.2420f6f1e76dab62'))]),
      Wrap(spacing:5,children:[FilterChip(label: Text(avsMessage822(context,'gui.6437c3183060c2d9')),selected:multi,onSelected:dragBase!=null?null:(v)=>setState((){multi=v;if(!v&&picked.length>1){picked={};tool=MeshDragTool.orbit;}})),TextButton(onPressed:dragBase!=null?null:()=>setState(()=>picked=logical&&mode==MeshMode.edge?doc.logicalTopology.visibleEdges:{for(var i=0;i<elementCount;i++)i}),child: Text(avsMessage822(context,'gui.89627108d27d8284'))),TextButton(onPressed:picked.isEmpty||dragBase!=null?null:()=>setState((){picked={};tool=MeshDragTool.orbit;}),child: Text(avsMessage822(context,'gui.41295add2251f9ec')))]),
      Text(picked.isEmpty?avsMessage822(context,'gui.ed735edf1e7ed098'):avsFormat822(context,'format.f93af76a1ad01638',{'v1': (picked.length).toString(), 'v2': (elementCount).toString(), 'v3': (selectedVertices.length).toString()})),
      Wrap(spacing:4,children:[for(var i=0;i<3;i++)... [for(final sign in [-1,1])OutlinedButton(onPressed:picked.isEmpty?null:()=>geometryEdit(()=>doc.translate(selectedVertices,i,sign*.1)),child:Text('${'XYZ'[i]} ${sign<0?'−':'+'}0.1'))],if(mode==MeshMode.face)...[OutlinedButton(onPressed:(logical?picked.isEmpty:picked.length!=1)?null:adjustableExtrude,child: Text(avsMessage822(context,'gui.ac3a08c5338c2cb6'))),OutlinedButton(onPressed:picked.isEmpty?null:()=>geometryEdit(()=>doc.subdivideFaces(picked),clear:true),child: Text(avsMessage822(context,'gui.3a3aec7051c0786b')))]]),
      if(mode==MeshMode.vertex||mode==MeshMode.edge||mode==MeshMode.face)...[
        Wrap(spacing:4,children:[OutlinedButton(onPressed:dragBase!=null||selectedVertices.length<2?null:()=>geometryEdit(()=>doc.weldDistance(selectedVertices,.01,center:true),clear:true),child: Text(avsMessage822(context,'gui.feccb9d4ffb5852c'))),for(final distance in [.001,.01,.1])OutlinedButton(onPressed:dragBase!=null||selectedVertices.length<2?null:()=>geometryEdit(()=>doc.weldDistance(selectedVertices,distance),clear:true),child:Text(avsFormat822(context,'format.135b2399ea212693',{'v1': (distance).toString()})))]),
      ],
      if(mode==MeshMode.face)OutlinedButton(onPressed:dragBase!=null||picked.isEmpty?null:()=>geometryEdit(()=>doc.deleteFaces(picked),clear:true),child: Text(avsMessage822(context,'gui.46865fd9448fa129'))),
      if(mode==MeshMode.face)OutlinedButton.icon(onPressed:dragBase!=null||picked.isEmpty||(doc.hasModifiers||doc.skin!=null)?null:()async{final before=doc;try{final knife=MeshKnife(before,picked);final result=await showDialog<MeshDocument>(context:context,builder:(_)=>_KnifeDialog(knife));if(mounted&&result!=null&&identical(doc,before))geometryEdit(()=>result,clear:true);}on FormatException catch(e){if(mounted)setState(()=>editError=e.message);}},icon:const Icon(Icons.content_cut),label: Text(avsMessage822(context,'gui.d7c1ab7e438dd6f8'))),
      if(mode==MeshMode.face)OutlinedButton.icon(onPressed:dragBase!=null||picked.isEmpty||(doc.hasModifiers||doc.skin!=null)?null:openViewportKnife,icon:const Icon(Icons.content_cut),label: Text(avsMessage822(context,'gui.ddb80e93fc69a3a8'))),
      if(mode==MeshMode.face&&logical)OutlinedButton.icon(onPressed:dragBase!=null||picked.length<2||(doc.hasModifiers||doc.skin!=null)?null:()async{final before=doc;try{final chain=MeshChainKnife(before,picked);final result=await showDialog<MeshDocument>(context:context,builder:(_)=>_ChainKnifeDialog(chain));if(mounted&&result!=null&&identical(doc,before))geometryEdit(()=>result,clear:true);}on FormatException catch(e){if(mounted)setState(()=>editError=e.message);}},icon:const Icon(Icons.content_cut),label: Text(avsMessage822(context,'gui.152bb365c8e4e011'))),
      if(mode==MeshMode.face)ExpansionTile(title: Text(avsMessage822(context,'gui.cd6d8d0a7a4f26f9')),children:[renderSlider('幅',.001,1,insetWidth,(v)=>setState(()=>insetWidth=v)),OutlinedButton(onPressed:dragBase!=null||picked.isEmpty?null:adjustableInset,child: Text(avsMessage822(context,'gui.e9027602e2add709'))), Text(avsMessage822(context,'gui.90b965cbb63fa726'))]),
      if(mode==MeshMode.edge)ExpansionTile(title: Text(avsMessage822(context,'gui.6c86019269452537')),children:[
        Text(avsMessage822(context,'gui.b8583bfe1922dc8a')),
        OutlinedButton(onPressed:dragBase!=null||picked.length!=1?null:(){try{final ring=doc.logicalTopology.edgeRing(picked.single);setState((){picked=ring;multi=true;tool=MeshDragTool.orbit;editError='';});}on FormatException catch(e){setState(()=>editError=e.message);}},child: Text(avsMessage822(context,'gui.411d391efccfd547'))),
        OutlinedButton(onPressed:dragBase!=null||picked.length!=1?null:(){try{final loop=doc.logicalTopology.boundaryLoop(picked.single);setState((){picked=loop;multi=true;tool=MeshDragTool.orbit;editError='';});}on FormatException catch(e){setState(()=>editError=e.message);}},child: Text(avsMessage822(context,'gui.a470ff5b361472ea'))),
        Row(children:[ Text(avsMessage822(context,'gui.3fdca76be47ea81b')),Expanded(child:Slider(min:1,max:8,divisions:7,value:loopCuts.toDouble(),onChanged:dragBase!=null?null:(v)=>setState(()=>loopCuts=v.round()))),Text('$loopCuts')]),
        renderSlider('スライド',-.8,.8,loopSlide,(v)=>setState(()=>loopSlide=v)),
        OutlinedButton(onPressed:dragBase!=null||picked.isEmpty?null:adjustableLoopCut,child: Text(avsMessage822(context,'gui.b7dae4e87dfc0f8a')))]),
      if(mode==MeshMode.edge)Wrap(spacing:4,children:[OutlinedButton(onPressed:dragBase!=null||picked.length!=1?null:()=>geometryEdit(()=>doc.rotateEdge(picked.single),clear:true),child: Text(avsMessage822(context,'gui.e1fc400ff9837721'))),OutlinedButton(onPressed:dragBase!=null||picked.isEmpty?null:()=>geometryEdit(()=>doc.splitEdges(picked),clear:true),child: Text(avsMessage822(context,'gui.fbef8551748c44cb'))),OutlinedButton(onPressed:dragBase!=null||picked.length<6?null:()=>geometryEdit(()=>doc.bridgeBoundaries(picked,material:materialSlot.clamp(0,doc.slots.length).toInt()),clear:true),child: Text(avsMessage822(context,'gui.1d75ceb334bf4657')))]),
      if(mode==MeshMode.edge||mode==MeshMode.vertex)Wrap(spacing:4,children:[TextButton(onPressed:dragBase!=null?null:(){try{final b=doc.boundaryEdges();setState((){mode=MeshMode.edge;picked=b;multi=true;tool=MeshDragTool.orbit;editError='';});}on FormatException catch(e){setState(()=>editError=e.message);}},child: Text(avsMessage822(context,'gui.4ab0754990788d0c'))),OutlinedButton(onPressed:dragBase!=null||picked.isEmpty?null:()=>geometryEdit(()=>doc.fillBoundary(picked,vertexMode:mode==MeshMode.vertex,material:materialSlot.clamp(0,doc.slots.length).toInt()),clear:true),child: Text(avsMessage822(context,'gui.219112f7f57524fd')))]),
      if(mode==MeshMode.edge)Wrap(spacing:4,children:[for(var axis=0;axis<3;axis++)for(final sign in [-1,1])OutlinedButton(onPressed:dragBase!=null||picked.isEmpty?null:()=>adjustableGeometry('境界押し出し距離',sign*.25,(base,ids,v)=>base.extrudeBoundary(ids,axis,v)),child:Text(avsFormat822(context,'format.987ff389ee04358d',{'v1': ('XYZ'[axis]).toString(), 'v2': (sign < 0 ? '−' : '+').toString()})))]),
      if(mode!=MeshMode.part)ExpansionTile(title: Text(avsMessage822(context,'gui.e1d6c833cb4e1533')),children:[
        Wrap(spacing:4,children:[for(var i=0;i<3;i++)ChoiceChip(label:Text('XYZ'[i]),selected:cutAxis==i,onSelected:dragBase!=null?null:(_)=>setState(()=>cutAxis=i))]),
        Row(children:[ Text(avsMessage822(context,'gui.7f48581461d06a60')),Expanded(child:Slider(min:-4,max:4,value:cutOffset,onChanged:dragBase!=null?null:(v)=>setState(()=>cutOffset=v))),Text(cutOffset.toStringAsFixed(2))]),
        Wrap(spacing:4,children:[for(final entry in [(0,'両側'),(1,'＋側'),(-1,'−側')])ChoiceChip(label:Text(entry.$2),selected:cutSide==entry.$1,onSelected:dragBase!=null?null:(_)=>setState((){cutSide=entry.$1;if(cutSide==0)cutCap=false;}))]),
        CheckboxListTile(title: Text(avsMessage822(context,'gui.5234ea059557b67e')),value:cutCap,onChanged:dragBase!=null||cutSide==0?null:(v)=>setState(()=>cutCap=v??false)),
        OutlinedButton(onPressed:dragBase!=null?null:(){final a=cutAxis,side=cutSide,cap=cutCap,slot=materialSlot.clamp(0,doc.slots.length).toInt();adjustableGeometry('平面切断位置',cutOffset,(base,ids,v)=>base.bisect(a,v,side,cap:cap,material:slot),allowEmpty:true);},child: Text(avsMessage822(context,'gui.96c07b5d0ce845cd'))),
         Text(avsMessage822(context,'gui.2bf89daf9e915670'))]),
      if(mode==MeshMode.part)...[
        DropdownButton<int>(isExpanded:true,value:picked.length==1?picked.single:null,hint: Text(avsMessage822(context,'gui.696ba50c4a831e1b')),items:[for(var i=0;i<doc.components.length;i++)DropdownMenuItem(value:i,child:Text(avsFormat822(context,'format.801e7dc177cdec41',{'v1': (i + 1).toString(), 'v2': (doc.components[i].length).toString()})))],onChanged:dragBase!=null?null:(i){if(i!=null)pick(i);}),
        Wrap(spacing:4,children:[for(var i=0;i<3;i++)...[
          OutlinedButton(onPressed:picked.isEmpty?null:()=>geometryEdit(()=>doc.transformParts(picked,i,-15,scaling:false)),child:Text(avsFormat822(context,'format.33b22a6e3b14c496',{'v1': ('XYZ'[i]).toString()}))),
          OutlinedButton(onPressed:picked.isEmpty?null:()=>geometryEdit(()=>doc.transformParts(picked,i,15,scaling:false)),child:Text(avsFormat822(context,'format.ef2b9fe05bb4cefe',{'v1': ('XYZ'[i]).toString()}))),
          OutlinedButton(onPressed:picked.isEmpty?null:()=>geometryEdit(()=>doc.transformParts(picked,i,.9,scaling:true)),child:Text(avsFormat822(context,'format.84a4b1ff4db0df93',{'v1': ('XYZ'[i]).toString()}))),
          OutlinedButton(onPressed:picked.isEmpty?null:()=>geometryEdit(()=>doc.transformParts(picked,i,1.1,scaling:true)),child:Text(avsFormat822(context,'format.a0699bd3f0572b99',{'v1': ('XYZ'[i]).toString()}))),
        ],OutlinedButton(onPressed:picked.isEmpty?null:()=>geometryEdit(()=>doc.duplicateParts(picked,0,.5),clear:true),child: Text(avsMessage822(context,'gui.823ed0cfd470faf2'))),OutlinedButton(onPressed:picked.isEmpty?null:()=>geometryEdit(()=>doc.deleteParts(picked),clear:true),child: Text(avsMessage822(context,'gui.b5b050de0d9fcace')))]),
        Wrap(spacing:4,children:[for(final p in const [('cube','立方体'),('pyramid','四角錐'),('cylinder','円柱'),('sphere','球体')])TextButton.icon(onPressed:dragBase!=null?null:()=>geometryEdit(()=>doc.appendPrimitive(p.$1),clear:true),icon:const Icon(Icons.add),label:Text(p.$2))]),
         Text(avsMessage822(context,'gui.980c79b36f069637')),
         Text(avsMessage822(context,'gui.4b6edc17e5284181')),
      ],
    ],
    if(editError.isNotEmpty)Text(editError,style:TextStyle(color:Theme.of(context).colorScheme.error)),
    Wrap(spacing:4,children:[TextButton(onPressed:history.isEmpty?null:()=>restoreGeometry(history,redo),child: Text(avsMessage822(context,'gui.243517fb9c9a81ba'))),TextButton(onPressed:redo.isEmpty?null:()=>restoreGeometry(redo,history),child: Text(avsMessage822(context,'gui.4be6b4729ba9b605'))),TextButton(onPressed:doc.custom?()=>geometryEdit(()=>doc.replacePrimitive895(doc.primitive),clear:true):null,child: Text(avsMessage822(context,'gui.3a99263733464992')))]),
    TextButton(onPressed:dragBase!=null?null:()=>setState(()=>doc=doc.edit(rotation:[0,0,0],scale:[1,1,1])),child: Text(avsMessage822(context,'gui.1750dac033426754'))),
    for(var i=0;i<3;i++)slider(true,i),for(var i=0;i<3;i++)slider(false,i),
    OutlinedButton.icon(onPressed:dragBase!=null?null:()async{final before=doc;final c=await showColorCircle(context,doc.color);if(!mounted||c==null||!identical(doc,before))return;final n=c.toARGB32();geometryEdit(()=>doc.edit(rgb:[(n>>16)&255,(n>>8)&255,n&255]));},icon:Container(width:18,height:18,color:doc.color),label: Text(avsMessage822(context,'gui.44d616c876441f54'))),
    textureControls(),
    uvControls(),
    displacementControls(),
    modifierStackControls(),
    normalControls(),
    normalMapControls(),
    ormControls(),
    materialControls(),
    renderControls(),
    Text(avsFormat822(context,'format.3f4287183f6e79ac',{'v1': (doc.vertices.length).toString(), 'v2': (doc.faces.length).toString(), 'v3': (doc.components.length).toString()})), Text(avsMessage822(context,'gui.2d2b96910e1df81f'))
  ]));
  Widget editorActions()=>Wrap(alignment:WrapAlignment.end,spacing:8,children:[
    if(inline)TextButton(onPressed:!widget.enabled||savingInline||dragBase!=null?null:()=>setState((){doc=widget.initial;history.clear();redo.clear();picked={};editError='';mode=MeshMode.object;tool=MeshDragTool.orbit;}),child: Text(avsMessage822(context,'gui.97c1ec0bdd5f509e')))else TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),
    FilledButton(onPressed:!widget.enabled||savingInline||dragBase!=null||shaderBaking||(inline&&identical(doc,widget.initial))?null:confirmEdit,child:Text(savingInline?avsMessage822(context,'gui.8f287bc8257370eb'):inline?avsMessage822(context,'gui.98bd9228d295c03f'):avsMessage822(context,'gui.27c55bf4ef6632d4')))]);
  Future<void> selectionGroup879()async{
    final box=context.findRenderObject()! as RenderBox;
    final choice=await contextChoice(context,box.localToGlobal(const Offset(50,75)), [
      PopupMenuItem(value:'select',child:Text(avsMessage822(context,'gui.e5d546893d247b1f'))),
      PopupMenuItem(value:'box',child:Text(avsMessage822(context,'gui.30f5d973c36503d9'))),
      PopupMenuItem(value:'circle',child:Text(avsMessage822(context,'gui.2e2f031c5b9a79e3'))),
      PopupMenuItem(value:'lasso',child:Text(avsMessage822(context,'gui.0a5292897e6e096c'))),
    ]);
    if(mounted&&choice!=null)workbenchAction((){
      if(choice=='box'||choice=='circle'||choice=='lasso'){armSelection880(choice);}else{setState((){tool=MeshDragTool.orbit;gizmoOperation=null;});}
    });
  }
  Future<void> searchTransformMenu879()async{
    final overlay=Overlay.of(context).context.findRenderObject()! as RenderBox;
    final box=context.findRenderObject()! as RenderBox;
    final at=overlay.globalToLocal(box.localToGlobal(const Offset(52,55)));
    final op=await showMenu<String>(context:context,position:RelativeRect.fromSize(at&Size.zero,overlay.size),
      items:[for(final (id,label) in const [('move','移動 (G)'),('rotate','回転 (R)'),('scale','拡縮 (S)')])
        PopupMenuItem(value:id,child:Text(label))]);
    if(mounted&&op!=null)workbenchAction(()=>setState(()=>gizmoOperation=op));
  }
  void workbenchAction(VoidCallback action){
    if(modalActive||boxArmed||!widget.enabled||savingInline)return;
    try{viewportFocus.requestFocus();action();}catch(e){setState(()=>editError='$e');}
  }
  Widget workbenchCommands(){
    final enabled=widget.enabled&&!savingInline&&!modalActive&&!boxArmed&&widget.workbenchAuxiliary==null;
    Widget menu(String label,Map<String,VoidCallback> actions)=>modelingMenu<String>(label,[for(final name in actions.keys)PopupMenuItem(value:name,child:Text(name))],(v)=>workbenchAction(actions[v]!),enabled:enabled);
    final commands=meshCommands();
    return modelingHeader(context,[
      modelingMenu<MeshMode>(mode==MeshMode.object?'オブジェクトモード':'編集モード',[ PopupMenuItem(value:MeshMode.object,child:Text(avsMessage822(context,'gui.4b45039737f91f24'))), PopupMenuItem(value:MeshMode.vertex,child:Text(avsMessage822(context,'gui.bf78143cb7e3376b'))), PopupMenuItem(value:MeshMode.part,child:Text(avsMessage822(context,'gui.c34c95342488b729')))],(v)=>workbenchAction(()=>setMeshMode(v)),enabled:enabled),
      if(mode!=MeshMode.object)for(final item in const [(MeshMode.vertex,Icons.fiber_manual_record,'頂点 (1)'),(MeshMode.edge,Icons.horizontal_rule,'辺 (2)'),(MeshMode.face,Icons.crop_square,'面 (3)')])modelingIcon(item.$3,item.$2,enabled?()=>workbenchAction(()=>setMeshMode(item.$1)):null,selected:mode==item.$1),
      menu('ビュー',{'正面 (テンキー1)':()=>setState(()=>view=view.edit(pitch:0,yaw:0)),'右 (テンキー3)':()=>setState(()=>view=view.edit(pitch:0,yaw:90)),'上 (テンキー7)':()=>setState(()=>view=view.edit(pitch:90,yaw:0)),'背面 (Ctrl+テンキー1)':()=>setState(()=>view=view.edit(pitch:0,yaw:180)),'左 (Ctrl+テンキー3)':()=>setState(()=>view=view.edit(pitch:0,yaw:-90)),'下 (Ctrl+テンキー7)':()=>setState(()=>view=view.edit(pitch:-90,yaw:0)),'全体表示 (Home)':()=>frameMesh(selectedOnly:false),'選択をフレームイン (テンキー .)':()=>frameMesh(selectedOnly:true),'サイドバー (N)':()=>setState(()=>itemSidebarOpen=!itemSidebarOpen),'ツールバー (T)':()=>setState(()=>toolsOpen=!toolsOpen),if(widget.onCameraView!=null&&!dirty)'カメラビュー (テンキー0)':(){widget.onCameraView!.call();}}),
      menu('選択',{'全選択 (A)':()=>selectAllMesh(true),'選択解除 (Alt+A)':()=>selectAllMesh(false),if(mode!=MeshMode.object)'範囲選択 (B)':()=>armSelection880('box')}),
      if(widget.workbenchAddMenu!=null)AbsorbPointer(absorbing:dirty||savingInline||shaderBaking||modalActive||boxArmed,child:widget.workbenchAddMenu!),
      menu(mode==MeshMode.object?'オブジェクト':'メッシュ',{'移動 (G)':()=>startModal('move'),'回転 (R)':()=>startModal('rotate'),'拡縮 (S)':()=>startModal('scale'),if(mode==MeshMode.object)...{'複製 (Shift+D)':()=>sceneCommand('duplicate'),'名前変更 (F2)':()=>sceneCommand('rename'),'削除 (Delete)':()=>sceneCommand('delete')},if(mode!=MeshMode.object)for(final e in commands.entries)e.key:e.value,if((mode==MeshMode.edge||mode==MeshMode.vertex)&&picked.isNotEmpty&&doc.logicalFaces!=null)'ベベル (Ctrl+B)':()=>adjustableBevel(false)}),
      for(final item in widget.workbenchSceneMenus)AbsorbPointer(absorbing:dirty||savingInline||shaderBaking||modalActive||boxArmed,child:item),
      modelingMenu<bool>('ピボット',[ PopupMenuItem(value:false,child:Text(avsMessage822(context,'gui.e097245483630d72'))), PopupMenuItem(value:true,child:Text(avsMessage822(context,'gui.3ee965a96a443cdd')))],(v)=>workbenchAction(()=>setState(()=>boundsPivot=v)),enabled:enabled),
      modelingIcon('比例編集 (O)',Icons.blur_circular,enabled&&mode!=MeshMode.object?()=>workbenchAction(toggleProportional):null,selected:proportional),
      modelingIcon('スナップ (Shift+Tab)',Icons.attractions,enabled?()=>workbenchAction(()=>setState(()=>modalSnap=!modalSnap)):null,selected:modalSnap),
      modelingIcon('コマンド検索 (F3)',Icons.search,enabled?()=>workbenchAction(searchMeshCommands):null),
      modelingIcon('直前の操作 (F9)',Icons.tune,enabled&&canAdjustLast?()=>workbenchAction(adjustLastModal):null),
      modelingIcon('Undo',Icons.undo,enabled?()=>workbenchAction(()=>restoreGeometry(history,redo)):null),modelingIcon('Redo',Icons.redo,enabled?()=>workbenchAction(()=>restoreGeometry(redo,history)):null),
    ],trailing:[
      modelingIcon('オーバーレイ',Icons.layers_outlined,()=>setState(()=>overlayGrid=!overlayGrid),selected:overlayGrid),
      for(final item in const [(0,Icons.language,'ワイヤーフレーム'),(1,Icons.circle,'ソリッド'),(2,Icons.contrast,'マテリアルプレビュー'),(3,Icons.light_mode,'レンダープレビュー（照明）')])modelingIcon(item.$3,item.$2,enabled?()=>chooseViewportShade(item.$1):null,selected:viewportShade==item.$1),
    ]);
  }
  void frameMesh({required bool selectedOnly}){
    final ids=selectedOnly&&mode!=MeshMode.object?selectedVertices:<int>{};
    if(selectedOnly&&mode!=MeshMode.object&&ids.isEmpty)return;
    final next=meshFrameView(doc,view,viewportSize,ids:ids);
    setState(()=>view=next);
  }
  Widget sidebarAxis(bool rotation,int i){
    final v=(rotation?doc.rotation:doc.scale)[i];
    return Padding(padding:const EdgeInsets.symmetric(vertical:2),child:Row(children:[SizedBox(width:52,child:Text('${rotation?avsMessage822(context,'gui.cef4c03cb8fd26ec'):avsMessage822(context,'gui.b6d780e2c6873ab3')} ${'XYZ'[i]}',style:const TextStyle(fontSize:11))),Expanded(child:TextFormField(key:ValueKey(('item',rotation,i,v)),initialValue:v.toStringAsFixed(3),style:const TextStyle(fontSize:12),decoration:const InputDecoration(isDense:true,contentPadding:EdgeInsets.symmetric(horizontal:6,vertical:6)),keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true),onFieldSubmitted:(raw){final n=double.tryParse(raw);if(n==null||!n.isFinite||n<(rotation?-180:.25)||n>(rotation?180:1.5)){setState(()=>editError='変形値が範囲外です');return;}if(n==v)return;geometryEdit((){final a=List<double>.of(rotation?doc.rotation:doc.scale);a[i]=n;return rotation?doc.edit(rotation:a):doc.edit(scale:a);});viewportFocus.requestFocus();}))]));
  }
  Widget rotationHandles(MeshDocument base,Offset origin,Size size){
    final rings=meshRotationRings(base,view,size,origin);
    return GestureDetector(behavior:HitTestBehavior.deferToChild,
      onPanDown:(d){ringAxis=meshRingHit(rings,d.localPosition);ringPreviousAngle=ringAxis==null?null:rings[ringAxis!].angle(d.localPosition);ringTotal=0;},
      onPanStart:(d){final a=ringAxis;if(a==null||ringPreviousAngle==null)return;viewportSize=size;mousePosition=origin;startModal('rotate');if(!modalActive)return;gizmoStart=d.globalPosition;setState(()=>modalAxis=a);},
      onPanUpdate:(d){if(gizmoStart==null||!modalActive||ringAxis==null)return;final angle=rings[ringAxis!].angle(d.localPosition),previous=ringPreviousAngle;if(angle==null||previous==null)return;ringTotal+=meshWrappedAngle(angle-previous);ringPreviousAngle=angle;final degrees=ringTotal*180/math.pi;modalNumeric=(modalSnap?(degrees/5).round()*5.0:degrees).toStringAsFixed(5);mousePosition=origin;updateModal(origin);},
      onPanEnd:(_){if(modalActive&&gizmoStart!=null)endModal(cancel:!modalValid);ringAxis=null;ringPreviousAngle=null;},
      onPanCancel:(){if(modalActive&&gizmoStart!=null)endModal(cancel:true);ringAxis=null;ringPreviousAngle=null;},
      onSecondaryTapDown:(_){if(modalActive)endModal(cancel:true);},
      child:CustomPaint(painter:MeshRotationRingPainter(rings,active:modalActive?modalAxis:null)));
  }
  // Reuse the same modal transaction used by G/R/S: no parallel mesh state.
  Widget transformHandles()=>LayoutBuilder(builder:(context,c){
    final size=Size(c.maxWidth,c.maxHeight),base=dragBase??doc;
    final ids=modalActive?dragSelection:mode==MeshMode.object?Set<int>.from(List.generate(base.vertices.length,(i)=>i)):selectedVertices;
    if(ids.isEmpty||size.isEmpty)return const SizedBox.shrink();
    final center=mode==MeshMode.object?const <double>[0,0,0]:meshSelectionCenter(base,ids,bounds:boundsPivot);
    final origin=view.project(view.transform(base.transform(center)),size);
    if(gizmoOperation=='rotate')return rotationHandles(base,origin,size);
    final axes=[for(var i=0;i<3;i++)view.localAxis(base,i,size)];
    final endpoints=[for(final a in axes)a.distanceSquared<16?null:origin+a/a.distance*65];
    return Stack(clipBehavior:Clip.hardEdge,children:[Positioned.fill(child:IgnorePointer(child:CustomPaint(painter:_MeshAxisHandles(origin,endpoints,gizmoOperation!)))),
      for(var i=0;i<3;i++)if(endpoints[i]!=null)Positioned(left:endpoints[i]!.dx-12,top:endpoints[i]!.dy-12,width:24,height:24,child:Tooltip(message:avsFormat822(context,'format.d19a45042d1b4939',{'v1': (gizmoOperation=="move"?avsMessage822(context,'gui.38c6a301de332de0'):gizmoOperation=="rotate"?avsMessage822(context,'gui.cef4c03cb8fd26ec'):avsMessage822(context,'gui.b6d780e2c6873ab3')).toString(), 'v2': ('XYZ'[i]).toString()}),child:GestureDetector(behavior:HitTestBehavior.opaque,
        onPanStart:(d){viewportSize=size;mousePosition=origin;startModal(gizmoOperation!);if(!modalActive)return;gizmoStart=d.globalPosition;setState(()=>modalAxis=i);},
        onPanUpdate:(d){if(gizmoStart==null||!modalActive)return;final point=origin+d.globalPosition-gizmoStart!;mousePosition=point;updateModal(point);},
        onPanEnd:(_){gizmoStart=null;if(modalActive)endModal(cancel:!modalValid);},onPanCancel:(){gizmoStart=null;if(modalActive)endModal(cancel:true);},onSecondaryTapDown:(_){if(modalActive)endModal(cancel:true);},
        child:const SizedBox.expand()))) ]);
  });
  Widget workbenchViewport(){
    final ready=widget.enabled&&!savingInline&&!modalActive&&!boxArmed&&widget.workbenchAuxiliary==null;
    final navigationReady=!savingInline&&!modalActive&&!boxArmed;
    Widget action(String name,IconData icon,VoidCallback? run,{bool selected=false})=>modelingIcon(name,icon,ready&&run!=null?()=>workbenchAction(run):null,selected:selected,color:Colors.white70);
    return Stack(key:const ValueKey("workbench-viewport931"),fit:StackFit.expand,children:[meshViewport(),
      if(overlayGrid&&widget.workbenchSceneSettings!=null)IgnorePointer(child:CustomPaint(painter:ModelingSceneGuides(widget.workbenchSceneSettings!,(p,size)=>view.project(view.transform(p),size),widget.workbenchAuxiliary,cursor:widget.workbenchCursor))),
      if(workbenchInk932.isNotEmpty||workbenchMeasure932.isNotEmpty)IgnorePointer(child:CustomPaint(painter:_WorkbenchMarks932(view,workbenchInk932,workbenchMeasure932))),
      if(workbenchTool932!=null&&!modalActive&&!boxArmed)Positioned(left:52,bottom:21,right:62,child:Row(children:[
        Expanded(child:Text(workbenchTool932=='measure'?(workbenchMeasure932.length==2?avsMessage822(context,'gui.6ef205b7575a3adf')+_workbenchDistance932(workbenchMeasure932).toStringAsFixed(3):avsMessage822(context,'gui.5c0805d612b4654c')): avsMessage822(context,'gui.113bb917f8a07991'),style:const TextStyle(color:Colors.white,fontSize:12))),
        modelingIcon('注釈・測定を消去',Icons.cleaning_services_outlined,()=>setState((){currentInk932=null;workbenchInk932.clear();workbenchMeasure932.clear();}))
      ])),
      if(gizmoOperation!=null&&!boxArmed&&(ready||gizmoStart!=null&&modalActive))Positioned.fill(child:transformHandles()),

      if(toolsOpen&&!modalActive&&!boxArmed)Positioned(left:3,top:4,bottom:4,
        child:BlenderToolShelf844(edit:mode!=MeshMode.object,enabled:ready,
          selected:workbenchCursor931?'cursor':workbenchTool932??gizmoOperation??(tool==MeshDragTool.orbit?'select':null),
          actions:{
                        if(canPlaceWorkbenchCursor931)'cursor':()=>workbenchAction(()=>setState((){workbenchCursor931=!workbenchCursor931;workbenchTool932=null;gizmoOperation=null;})),
            if(!dirty)for(final id in ['annotate','measure'])
              id:()=>workbenchAction(()=>setState((){workbenchCursor931=false;workbenchTool932=workbenchTool932==id?null:id;gizmoOperation=null;})),
            if(!dirty&&widget.onObjectCommand!=null)'add':()=>workbenchAction(addPrimitiveMenu),
            'transform':()=>workbenchAction(searchTransformMenu879),
            if(mode!=MeshMode.object)'selection_group':()=>workbenchAction(selectionGroup879),
            if(mode==MeshMode.edge&&picked.isNotEmpty&&doc.logicalFaces!=null)'edge_slide':
              ()=>workbenchAction(()=>adjustableGeometry('辺スライド係数',edgeSlide,(base,ids,v)=>base.logicalTopology.slideEdges(ids,v),clear:false)),
'select':()=>workbenchAction(()=>setState((){workbenchCursor931=false;workbenchTool932=null;tool=MeshDragTool.orbit;gizmoOperation=null;})),
            if(mode!=MeshMode.object)'box':()=>workbenchAction(()=>armSelection880('box')),
            for(final id in ['move','rotate','scale'])id:()=>workbenchAction(()=>setState((){workbenchCursor931=false;workbenchTool932=null;gizmoOperation=id;})),
            if(meshCommands()['面を押し出し (E)'] case final run?)'extrude':()=>workbenchAction(run),
            if(meshCommands()['面をインセット (I)'] case final run?)'inset':()=>workbenchAction(run),
            if((mode==MeshMode.edge||mode==MeshMode.vertex)&&picked.isNotEmpty&&doc.logicalFaces!=null)'bevel':()=>workbenchAction(()=>adjustableBevel(false)),
            if(meshCommands()['ループカット (Ctrl+R)'] case final run?)'loop':()=>workbenchAction(run),
            if(mode==MeshMode.face&&picked.isNotEmpty&&!doc.hasModifiers&&doc.skin==null)'knife':()=>workbenchAction(openViewportKnife),
          })),
      if(!modalActive&&!boxArmed)Positioned(left:52,top:8,right:90,child:IgnorePointer(child:Text('${modelingViewLabel(view.yaw,view.pitch)}\n${widget.objectName??avsMessage822(context,'gui.cedabc73cb54252b')}',style:const TextStyle(color:Colors.white,fontSize:12),maxLines:2,overflow:TextOverflow.ellipsis))),
      if(!modalActive&&!boxArmed)Positioned(top:5,right:5,child:Material(color:const Color(0xc9252525),borderRadius:BorderRadius.circular(6),child:Column(children:[
        ModelingAxisGizmo(transform:view.transform,onOrbit:navigationReady?(delta)=>setState(()=>view=view.edit(pitch:wrap(view.pitch+delta.dy),yaw:wrap(view.yaw+delta.dx))):null,onAxis:navigationReady?(axis,negative){final target=switch(axis){0=>(0.0,negative?-90.0:90.0),1=>(0.0,negative?0.0:180.0),_=>(negative?-90.0:90.0,0.0)};final same=(view.pitch-target.$1).abs()<.001&&(view.yaw-target.$2).abs()<.001;setState(()=>view=view.edit(pitch:same?-target.$1:target.$1,yaw:same&&target.$1==0?wrap(target.$2+180):target.$2));}:null),
        action('視点回転',Icons.rotate_right,()=>setState(()=>tool=MeshDragTool.orbit),selected:tool==MeshDragTool.orbit),action('視点移動',Icons.pan_tool_outlined,()=>setState(()=>tool=MeshDragTool.pan),selected:tool==MeshDragTool.pan),action('ズームイン',Icons.add,()=>setState(()=>view=view.edit(zoom:(view.zoom*1.25).clamp(.5,5).toDouble()))),action('ズームアウト',Icons.remove,()=>setState(()=>view=view.edit(zoom:(view.zoom*.8).clamp(.5,5).toDouble()))),action('全体表示 (Home)',Icons.fit_screen,()=>frameMesh(selectedOnly:false)),if(widget.onCameraView!=null)modelingIcon('カメラビュー (テンキー0)',Icons.videocam_outlined,dirty||savingInline||modalActive?null:(){widget.onCameraView!.call();},color:Colors.white70)
      ]))),
      if(itemSidebarOpen&&!modalActive&&!boxArmed)Positioned(top:4,right:44,bottom:24,width:206,child:Material(color:const Color(0xf52d3034),borderRadius:BorderRadius.circular(4),child:Theme(data:ThemeData.dark(),child:SingleChildScrollView(padding:const EdgeInsets.all(8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[ Expanded(child:Text(avsMessage822(context,'gui.08f184adf71689ce'),style:TextStyle(fontSize:12,fontWeight:FontWeight.bold))),modelingIcon('閉じる (N)',Icons.close,()=>setState(()=>itemSidebarOpen=false))]),Text(widget.objectName??avsMessage822(context,'gui.cedabc73cb54252b'),style:const TextStyle(fontSize:12)),const Divider(), Text(avsMessage822(context,'gui.f8fa65b4c0c5c6f9'),style:TextStyle(fontSize:11)),AbsorbPointer(absorbing:!ready,child:Column(children:[for(var i=0;i<3;i++)sidebarAxis(true,i),for(var i=0;i<3;i++)sidebarAxis(false,i)]))]))))),
      Positioned(bottom:5,left:52,right:8,child:IgnorePointer(child:Text(avsFormat822(context,'format.b0909f185bcae49d',{'v1': (doc.vertices.length).toString(), 'v2': (doc.edges.length).toString(), 'v3': (doc.faces.length).toString()}),style:const TextStyle(color:Colors.white70,fontSize:11),overflow:TextOverflow.ellipsis)))
    ]);
  }
  Widget workbenchProperties(){
    final scheme=Theme.of(context).colorScheme;
    final localEnabled=widget.enabled&&widget.workbenchAuxiliary==null&&!modalActive&&!boxArmed&&!savingInline;
    final sceneEnabled=(widget.enabled||widget.workbenchAuxiliary!=null)&&!dirty&&!savingInline&&!shaderBaking&&!modalActive&&!boxArmed;
    Widget local(Widget child)=>AbsorbPointer(absorbing:!localEnabled,child:child);
    Widget project(Widget? child)=>AbsorbPointer(absorbing:!sceneEnabled,child:child??const SizedBox.shrink());
    final pages=widget.workbenchAuxiliary!=null?[(4,widget.workbenchAuxiliary=='camera'?'カメラデータ':'ライトデータ',widget.workbenchAuxiliary=='camera'?Icons.videocam_outlined:Icons.lightbulb_outline),(6,'ワールド',Icons.public),(7,'出力',Icons.print_outlined)]:const [(4,'シーン・レンダー',Icons.movie_creation_outlined),(6,'ワールド',Icons.public),(7,'出力',Icons.print_outlined),(0,'オブジェクト・変形',Icons.crop_square),(2,'モディファイア',Icons.build_outlined),(8,'物理演算',Icons.sports_baseball_outlined),(5,'オブジェクトデータ・骨格',Icons.account_tree_outlined),(1,'マテリアル',Icons.contrast),(3,'UV・テクスチャ',Icons.grid_on)];
    final page=pages.any((item)=>item.$1==propertyPage)?propertyPage:pages.first.$1;
    Widget controls=switch(page){
      0=>ListView(padding:const EdgeInsets.all(5),children:[project(widget.workbenchPose),local(ExpansionTile(title: Text(avsMessage822(context,'gui.1d38603a80f9227d')),children:[for(var i=0;i<3;i++)slider(true,i),for(var i=0;i<3;i++)slider(false,i)]))]),
      1=>local(ListView(padding:const EdgeInsets.all(5),children:[materialControls(),if(materialSlot.clamp(0,doc.slots.length)==0)...[OutlinedButton.icon(onPressed:dragBase!=null?null:()async{final before=doc;final c=await showColorCircle(context,doc.color);if(!mounted||c==null||!identical(doc,before))return;final n=c.toARGB32();geometryEdit(()=>doc.edit(rgb:[(n>>16)&255,(n>>8)&255,n&255]));},icon:Container(width:18,height:18,color:doc.color),label: Text(avsMessage822(context,'gui.1121fcb64ca0bbcc'))),renderSlider('粗さ',0,1,doc.renderSettings.roughness,(v)=>changeRender(doc.renderSettings.edit(roughness:v))),renderSlider('メタリック',0,1,doc.renderSettings.metallic,(v)=>changeRender(doc.renderSettings.edit(metallic:v))),],normalControls(),normalMapControls(),ormControls()])),
      2=>local(ListView(padding:const EdgeInsets.all(5),children:[modifierStackControls(),displacementControls()])),
      3=>local(ListView(padding:const EdgeInsets.all(5),children:[uvControls(),textureControls(),normalMapControls(),ormControls()])),
      4=>ListView(padding:const EdgeInsets.all(5),children:[project(widget.workbenchRender),if(widget.workbenchAuxiliary==null)local(renderControls())]),
      8=>ListView(padding:const EdgeInsets.all(5),children:[project(widget.workbenchPhysics)]),
      6=>ListView(padding:const EdgeInsets.all(5),children:[project(widget.workbenchWorld)]),
      7=>ListView(padding:const EdgeInsets.all(5),children:[project(widget.workbenchOutput)]),
      _=>local(meshControls()),
    };
    return Column(children:[modelingPanelTitle(context,pages.firstWhere((e)=>e.$1==page,orElse:()=>pages.first).$2,Icons.tune),Expanded(child:Row(crossAxisAlignment:CrossAxisAlignment.stretch,children:[ColoredBox(color:scheme.surfaceContainerHigh,child:SingleChildScrollView(child:Column(children:[for(final item in pages)modelingIcon(item.$2,item.$3,()=>setState(()=>propertyPage=item.$1),selected:page==item.$1)]))),Expanded(child:controls)]))]);
  }
  Widget integratedWorkbench(){
    return Column(children:[if(widget.workbenchHeader!=null)AbsorbPointer(absorbing:dirty||savingInline||shaderBaking||modalActive||boxArmed,child:widget.workbenchHeader!),workbenchCommands(),Expanded(child:ModelingWorkbench(viewport:workbenchViewport(),outliner:AbsorbPointer(absorbing:dirty||savingInline||shaderBaking||modalActive||boxArmed,child:widget.workbenchOutliner!),properties:workbenchProperties())),
      if(editError.isNotEmpty)Text(editError,style:TextStyle(color:Theme.of(context).colorScheme.error,fontSize:12)),
      if(dirty||savingInline)LayoutBuilder(builder:(ctx,c)=>c.maxWidth<460?editorActions():Row(children:[ Expanded(child:Padding(padding:EdgeInsets.only(left:8),child:Text(avsMessage822(context,'gui.50494c0bfd49a6b6'),style:TextStyle(fontSize:11)))),editorActions()]))]);
  }
  @override Widget build(BuildContext context){
    if(!inline&&shapeTarget852)return shapeTargetDialog852(this);
    if(!inline)return Dialog(insetPadding:const EdgeInsets.symmetric(horizontal:12,vertical:16),child:SizedBox(width:560,height:math.min(760.0,MediaQuery.sizeOf(context).height*.82),child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text(avsMessage822(context,'gui.3f6bd59886d6edec'),style:Theme.of(context).textTheme.titleLarge),const SizedBox(height:8),Expanded(child:meshControls(includeViewport:true)),const SizedBox(height:8),editorActions()]))));
    if(workbench)return integratedWorkbench();
    return AbsorbPointer(absorbing:!widget.enabled||savingInline,child:Column(children:[
      AbsorbPointer(absorbing:modalActive||boxArmed,child:SizedBox(height:40,child:FittedBox(fit:BoxFit.scaleDown,child:Row(children:[DropdownButton<MeshMode>(value:mode,items:[for(final m in MeshMode.values)DropdownMenuItem(value:m,child:Text(switch(m){MeshMode.object=>avsMessage822(context,'gui.4b45039737f91f24'),MeshMode.vertex=>avsMessage822(context,'gui.0788b266a04a6027'),MeshMode.edge=>avsMessage822(context,'gui.c6774cb8ddf2485d'),MeshMode.face=>avsMessage822(context,'gui.2a1c0e481cf5a264'),MeshMode.part=>avsMessage822(context,'gui.c34c95342488b729')}))],onChanged:(m){if(m!=null)setMeshMode(m);}),IconButton(tooltip:avsMessage822(context,'gui.5d25ce000b7483cb'),onPressed:searchMeshCommands,icon:const Icon(Icons.search)),IconButton(tooltip:avsMessage822(context,'gui.c225005525f2ce80'),onPressed:()=>numericTransform('move'),icon:const Icon(Icons.open_with)),IconButton(tooltip:avsMessage822(context,'gui.34176b934fb50d49'),onPressed:()=>numericTransform('rotate'),icon:const Icon(Icons.rotate_right)),IconButton(tooltip:avsMessage822(context,'gui.bc2ad2c1da5a44f7'),onPressed:()=>numericTransform('scale'),icon:const Icon(Icons.aspect_ratio)),IconButton(tooltip:avsMessage822(context,'gui.28170b8b37a19815'),isSelected:shadePie,onPressed:toggleShadePie,icon:const Icon(Icons.grid_on)),IconButton(tooltip:avsMessage822(context,'gui.aa968e40f54a5b17'),isSelected:toolsOpen,onPressed:()=>setState(()=>toolsOpen=!toolsOpen),icon:const Icon(Icons.tune)),IconButton(tooltip:'Undo',onPressed:history.isEmpty?null:()=>restoreGeometry(history,redo),icon:const Icon(Icons.undo)),IconButton(tooltip:'Redo',onPressed:redo.isEmpty?null:()=>restoreGeometry(redo,history),icon:const Icon(Icons.redo))])))),
      Expanded(child:LayoutBuilder(builder:(ctx,c){if(!toolsOpen)return meshViewport();if(c.maxWidth>=720)return Row(children:[Expanded(child:meshViewport()),SizedBox(width:280,child:AbsorbPointer(absorbing:modalActive||boxArmed,child:meshControls()))]);return Column(children:[Expanded(child:meshViewport()),Expanded(child:AbsorbPointer(absorbing:modalActive||boxArmed,child:meshControls()))]);})),
      if(editError.isNotEmpty)Text(editError,style:TextStyle(color:Theme.of(context).colorScheme.error)),editorActions()
    ]));
  }
}
/// Approximate mesh editor preview. The final render uses Rust per-pixel depth tests.
double _workbenchDistance932(List<List<double>> p)=>math.sqrt(List.generate(3,(i)=>math.pow(p[0][i]-p[1][i],2).toDouble()).reduce((a,b)=>a+b));
class _WorkbenchMarks932 extends CustomPainter{
  _WorkbenchMarks932(this.view,this.ink,this.points);
  final MeshView view;
  final List<List<Offset>> ink;
  final List<List<double>> points;
  @override void paint(Canvas canvas,Size size){
    final pen=Paint()..color=const Color(0xff69caff)..strokeWidth=2..style=PaintingStyle.stroke..strokeCap=StrokeCap.round;
    for(final line in ink){for(var i=1;i<line.length;i++){canvas.drawLine(line[i-1],line[i],pen);}}
    pen.color=const Color(0xffffdd68);
    final p=[for(final item in points)view.project(view.transform(modelingWorldToMesh(item)),size)];
    if(p.length==2)canvas.drawLine(p[0],p[1],pen);
    for(final v in p){canvas.drawCircle(v,5,pen);}
  }
  @override bool shouldRepaint(covariant _WorkbenchMarks932 oldDelegate)=>true;
}
class MeshPainter extends CustomPainter{
  MeshPainter(this.doc,this.wire,{this.mode=MeshMode.object,Set<int> picked=const {},this.view=const MeshView(),this.renderPreview=false,this.textures=const {},this.logical=false,this.solidPreview=false,this.viewportLighting=false,this.workbenchGrid=false,this.hideGrid=false,this.objectOutline=false,this.surfaceColor896,this.showSculptMask898=false}):picked=Set.unmodifiable(picked);final MeshDocument doc;final bool wire;final MeshMode mode;final Set<int> picked;final MeshView view;final bool renderPreview,logical,solidPreview,viewportLighting,workbenchGrid,hideGrid,objectOutline,showSculptMask898;final Color? surfaceColor896;final Map<int,ui.Image> textures;
  static List<double> mappedNormal(List<double> n,List<double> faceNormal,List<double> e1,List<double> e2,List<Offset> uv,List<int> sample,double strength){
    if(strength==0)return n;final a=uv[1]-uv[0],b=uv[2]-uv[0],det=a.dx*b.dy-b.dx*a.dy;if(det.abs()<1e-8)return n;
    List<double> cross(List<double> x,List<double> y)=>[x[1]*y[2]-x[2]*y[1],x[2]*y[0]-x[0]*y[2],x[0]*y[1]-x[1]*y[0]];
    final raw=List<double>.generate(3,(i)=>(e1[i]*b.dy-e2[i]*a.dy)/det),bt=List<double>.generate(3,(i)=>(e2[i]*a.dx-e1[i]*b.dx)/det);
    if(MeshDocument.dot(raw,raw)<1e-16||MeshDocument.dot(bt,bt)<1e-16)return n;
    final t=MeshDocument.unit(raw,[1,0,0]),hand=MeshDocument.dot(cross(faceNormal,t),bt)<0?-1.0:1.0,nd=MeshDocument.dot(n,t);
    final projected=List<double>.generate(3,(i)=>t[i]-n[i]*nd);if(MeshDocument.dot(projected,projected)<1e-12)return n;
    final tangent=MeshDocument.unit(projected,[1,0,0]),bitangent=cross(n,tangent);
    final q=sample.map((x)=>((x-128)/127).clamp(-1.0,1.0).toDouble()).toList();
    final result=List<double>.generate(3,(i)=>strength*(q[0]*tangent[i]+q[1]*bitangent[i]*hand)+q[2]*n[i]);
    return MeshDocument.dot(result,result)<=1e-12?n:MeshDocument.unit(result,n);
  }
  @override void paint(Canvas canvas,Size size){
    canvas.clipRect(Offset.zero&size);
    canvas.drawRect(Offset.zero&size,Paint()..color=surfaceColor896??(workbenchGrid?const Color(0xff303030):const Color(0xff24262e)));
    final center=size.center(Offset.zero)+view.pan;
    final r=doc.renderSettings;
    final env=doc.environment;final showBackground=renderPreview&&!wire&&r.environmentBackground&&env!=null;
    if(showBackground){final stepX=size.width/64,stepY=size.height/36;final paint=Paint()..isAntiAlias=false;for(var y=0;y<36;y++){for(var x=0;x<64;x++){final rgb=r.backgroundColor(env, (x+.5)*960/64,(y+.5)*540/36);paint.color=Color.fromARGB(255,rgb[0],rgb[1],rgb[2]);canvas.drawRect(Rect.fromLTRB(x*stepX,y*stepY,(x+1)*stepX,(y+1)*stepY),paint);}}}
    final camera=renderPreview?MeshView(pitch:r.pitch,yaw:r.yaw):view;
    Offset project(List<double> p)=>renderPreview?r.project(p,size):view.project(p,size);
    final v=doc.vertices.map((p)=>camera.transform(doc.transform(p))).toList();
    final lighting=renderPreview?r:viewportLighting?r.edit(pitch:camera.pitch,yaw:camera.yaw):r.edit(pitch:camera.pitch,yaw:camera.yaw,lightYaw:-24.22774531795417,lightPitch:28.685402014118925,ambient:doc.environment==null ? .25 : r.ambient);
    List<double> cameraNormal(List<double> n)=>MeshDocument.unit(camera.transform(doc.transform(List.generate(3,(i)=>n[i]/(doc.scale[i]*doc.scale[i])))),[0,0,1]);
    final faces=doc.faces;final depths=faces.map((t)=>v[t[0]][2]+v[t[1]][2]+v[t[2]][2]).toList();final f=List<int>.generate(faces.length,(i)=>i)..sort((a,b){final order=depths[a].compareTo(depths[b]);return order==0?a.compareTo(b):order;});final projected=v.map(project).toList();
    final shadow=(renderPreview||viewportLighting)&&!wire&&lighting.shadowStrength>0?MeshShadowPreview.build(doc,v,lighting):null;
    final grid=Paint()..color=const Color(0xff41434c)..strokeWidth=1;
    if(!showBackground&&!hideGrid){if(workbenchGrid){paintModelingGrid(canvas,size,(p)=>view.project(view.transform(p),size),view.yaw,view.pitch);}else{canvas.drawLine(Offset(0,center.dy),Offset(size.width,center.dy),grid);canvas.drawLine(Offset(center.dx,0),Offset(center.dx,size.height),grid);}}
    final mask898=showSculptMask898&&doc.sculptMask898.length==doc.vertices.length?doc.sculptMask898:null;
    final shaders={for(final entry in textures.entries)entry.key:ui.ImageShader(entry.value,TileMode.clamp,TileMode.clamp,Float64List.fromList([1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1]),filterQuality:FilterQuality.none)};
    for(final index in f){final face=faces[index];final a=v[face[0]],b=v[face[1]],c=v[face[2]];final u=List.generate(3,(i)=>b[i]-a[i]),w=List.generate(3,(i)=>c[i]-a[i]);final n=[u[1]*w[2]-u[2]*w[1],u[2]*w[0]-u[0]*w[2],u[0]*w[1]-u[1]*w[0]];final l=math.sqrt(n.fold<double>(0,(s,x)=>s+x*x));if(l<1e-9)continue;
      final p=projected[face[0]],q=projected[face[1]],r=projected[face[2]];final path=Path()..moveTo(p.dx,p.dy)..lineTo(q.dx,q.dy)..lineTo(r.dx,r.dy)..close();
      if(solidPreview&&!wire){final rgb=const MeshRenderSettings().shade(n,l,[180,180,180]);canvas.drawPath(path,Paint()..color=Color.fromARGB(255,rgb[0],rgb[1],rgb[2])..style=PaintingStyle.fill..isAntiAlias=false);continue;}
      final key=doc.textureSlotAt(index),im=textures[doc.textureSlotAt(index)];final liveGraph=doc.graphAtSlot(doc.slotAt(index));final live=liveGraph?.live==true&&(doc.materialAt(index)?.pbr??lighting.pbr)&&!(doc.materialAt(index)?.unlit??lighting.unlit);final shader=doc.uv==null||(live&&liveGraph!.spatialColor)?null:shaders[key];
      final material=doc.materialAt(index);final opacity=(material?.opacity??lighting.opacity);if(!wire&&opacity==0&&!(live&&liveGraph!.spatialOpacity))continue;final alpha=(255*opacity).round();final visibility=shadow?.visibility(List<double>.generate(3,(i)=>(a[i]+b[i]+c[i])/3),lighting)??1.0;final rgb=(material?.apply(lighting)??lighting).shade(n,l,material?.rgb??doc.rgb,environment:doc.environment,visibility:visibility);
      if(!wire&&(mask898!=null||live||doc.smoothAngle>0||shader!=null||doc.normalAt(index)!=null||doc.ormAt(index)!=null)){final colors=List.generate(3,(j){final faceNormal=n.map((x)=>x/l).toList();var corner=doc.smoothAngle>0?cameraNormal(doc.cornerNormals[index][j]):faceNormal;final map=doc.normalAt(index);final uv=doc.uv;if(map!=null&&uv!=null){corner=mappedNormal(corner,faceNormal,u,w,uv.sublist(index*3,index*3+3),map.sample(uv[index*3+j]),doc.normalStrengthAt(index));}var settings=material?.apply(lighting)??lighting;final orm=doc.ormAt(index);if(settings.pbr&&!settings.unlit&&orm!=null&&uv!=null){final q=orm.sample(uv[index*3+j]);settings=settings.edit(occlusion:settings.occlusion*q[0]/255,roughness:settings.roughness*q[1]/255,metallic:settings.metallic*q[2]/255);}var color=material?.rgb??doc.rgb;if(live&&uv!=null){final g=liveGraph!,sample=g.evaluate(uv:uv[index*3+j]);if(g.spatialColor)color=sample.rgb;settings=settings.edit(metallic:g.spatialMetallic?sample.metallic:null,roughness:g.spatialRoughness?sample.roughness:null,emission:g.spatialEmission?sample.emission:null,opacity:g.spatialOpacity?sample.opacity:null,occlusion:g.spatialOcclusion?sample.occlusion:null);}final x=settings.shade(corner,1,color,environment:doc.environment,visibility:visibility);final visibility898=mask898==null?1.0:1-.72*mask898[face[j]];return Color.fromARGB((settings.opacity*255).round(),(x[0]*visibility898).round(),(x[1]*visibility898).round(),(x[2]*visibility898).round());});final coords=shader==null?null:List.generate(3,(j){final uv=doc.uv![index*3+j],image=im!;return Offset(uv.dx*image.width,(1-uv.dy)*image.height);});final mesh=ui.Vertices(ui.VertexMode.triangles,[p,q,r],colors:colors,textureCoordinates:coords);final paint=Paint()..color=Colors.white..isAntiAlias=false;if(shader!=null){paint.shader=shader;paint.filterQuality=FilterQuality.none;}canvas.drawVertices(mesh,BlendMode.modulate,paint);mesh.dispose();}else if(!wire||!logical)canvas.drawPath(path,Paint()..color=(wire?Colors.amber:Color.fromARGB(alpha,rgb[0],rgb[1],rgb[2]))..style=(wire?PaintingStyle.stroke:PaintingStyle.fill)..strokeWidth=1..isAntiAlias=false);
    }
    for(final shader in shaders.values){shader.dispose();}
    if(objectOutline&&!wire){
      final edgeFaces=<String,List<int>>{},facing=<bool>[];
      for(var i=0;i<faces.length;i++){
        final t=faces[i],a=projected[t[0]],b=projected[t[1]],c=projected[t[2]];
        facing.add((b.dx-a.dx)*(c.dy-a.dy)-(b.dy-a.dy)*(c.dx-a.dx)<0);
        for(var j=0;j<3;j++){final x=t[j],y=t[(j+1)%3],key=x<y?'$x:$y':'$y:$x';edgeFaces.putIfAbsent(key,()=>[]).add(i);}
      }
      final outline=Paint()..color=const Color(0xffffa349)..strokeWidth=1.3;
      for(final e in edgeFaces.entries){if(e.value.length==1||e.value.any((i)=>facing[i])&&e.value.any((i)=>!facing[i])){final ids=e.key.split(':').map(int.parse).toList();canvas.drawLine(projected[ids[0]],projected[ids[1]],outline);}}
    }

    if(wire&&logical){for(final e in doc.edges){if(!doc.logicalTopology.isHidden(e))canvas.drawLine(project(v[e[0]]),project(v[e[1]]),Paint()..color=Colors.amber..strokeWidth=1);}}
    if(mode!=MeshMode.object){
      final selected=Paint()..color=Colors.amber..strokeWidth=3..style=PaintingStyle.stroke;
      final guide=Paint()..color=const Color(0xffa0a5b0)..strokeWidth=.8;
      if(mode==MeshMode.vertex){for(var i=0;i<v.length;i++){canvas.drawCircle(project(v[i]),picked.contains(i)?5:3,Paint()..color=picked.contains(i)?Colors.amber:const Color(0xffc8cbd3));}}
      if(mode==MeshMode.edge){final edges=doc.edges;for(var i=0;i<edges.length;i++){final e=edges[i];if(logical&&doc.logicalTopology.isHidden(e))continue;canvas.drawLine(project(v[e[0]]),project(v[e[1]]),picked.contains(i)?selected:doc.uvSeams.contains(MeshUv.edgeKey(e[0],e[1]))?(Paint()..color=Colors.redAccent..strokeWidth=2.5):guide);}}
      if(mode==MeshMode.part){final ids=doc.selectionVertices(mode,picked);for(final f in doc.faces){if(!ids.contains(f.first))continue;final a=project(v[f[0]]),b=project(v[f[1]]),c=project(v[f[2]]);final path=Path()..moveTo(a.dx,a.dy)..lineTo(b.dx,b.dy)..lineTo(c.dx,c.dy)..close();canvas.drawPath(path,Paint()..color=Colors.amber.withValues(alpha:.22));canvas.drawPath(path,selected);}}
      if(mode==MeshMode.face){for(final e in doc.edges){if(logical&&doc.logicalTopology.isHidden(e))continue;canvas.drawLine(project(v[e[0]]),project(v[e[1]]),guide);}for(final index in picked){final f=doc.faces[index];final a=project(v[f[0]]),b=project(v[f[1]]),c=project(v[f[2]]);final path=Path()..moveTo(a.dx,a.dy)..lineTo(b.dx,b.dy)..lineTo(c.dx,c.dy)..close();canvas.drawPath(path,Paint()..color=Colors.amber.withValues(alpha:.28));if(!logical){canvas.drawPath(path,selected);}else{for(var j=0;j<3;j++){final e=[f[j],f[(j+1)%3]];if(!doc.logicalTopology.isHidden(e))canvas.drawLine(project(v[e[0]]),project(v[e[1]]),selected);}}}}
    }
    // Local axes at selected vertices' centroid. Drag tool is chosen explicitly,
    // so no conflicting gesture detector is layered over the picking surface.
    if(mode!=MeshMode.object&&picked.isNotEmpty){
      final ids=doc.selectionVertices(mode,picked);
      final origin=project(List<double>.generate(3,(i)=>ids.fold<double>(0,(s,id)=>s+v[id][i])/ids.length));
      const colors=[Colors.redAccent,Colors.greenAccent,Colors.lightBlueAccent];
      for(var i=0;i<3;i++){
        final a=view.localAxis(doc,i,size);if(a.distanceSquared<16)continue;
        final tip=origin+a/a.distance*36;
        canvas.drawLine(origin,tip,Paint()..color=colors[i]..strokeWidth=2);
        canvas.drawCircle(tip,3,Paint()..color=colors[i]);
        final label=TextPainter(text:TextSpan(text:'XYZ'[i],style:TextStyle(color:colors[i],fontSize:11)),textDirection:TextDirection.ltr)..layout();label.paint(canvas,tip+const Offset(4,-6));label.dispose();
      }
    }
  }
  @override bool shouldRepaint(covariant MeshPainter oldDelegate)=>oldDelegate.doc!=doc||oldDelegate.wire!=wire||oldDelegate.logical!=logical||oldDelegate.mode!=mode||oldDelegate.picked!=picked||oldDelegate.view!=view||oldDelegate.renderPreview!=renderPreview||oldDelegate.solidPreview!=solidPreview||oldDelegate.viewportLighting!=viewportLighting||oldDelegate.workbenchGrid!=workbenchGrid||oldDelegate.hideGrid!=hideGrid||oldDelegate.surfaceColor896!=surfaceColor896||oldDelegate.showSculptMask898!=showSculptMask898||oldDelegate.objectOutline!=objectOutline||oldDelegate.textures!=textures;
}

Future<MeshDocument?> openMeshSculpt(BuildContext context,MeshDocument doc,MeshView view)=>showDialog<MeshDocument>(context:context,builder:(_)=>_MeshSculptDialog(doc,view));
Future<MeshDocument?> openMeshArmature(BuildContext context,MeshDocument doc,MeshView view)=>showDialog<MeshDocument>(context:context,builder:(_)=>_MeshArmatureDialog(doc,view));
Future<MeshDocument?> openMeshSkin(BuildContext context,MeshDocument doc,MeshView view,{int? time855,ShapeClock853? clock857})=>showDialog<MeshDocument>(context:context,builder:(_)=>_MeshSkinDialog(doc,view,time855:time855,clock857:clock857));

class EmptyModelingGrid extends CustomPainter{
  const EmptyModelingGrid();
  @override void paint(Canvas canvas,Size size){canvas.clipRect(Offset.zero&size);canvas.drawRect(Offset.zero&size,Paint()..color=const Color(0xff303030));const view=MeshView(pitch:25,yaw:35);paintModelingGrid(canvas,size,(p)=>view.project(view.transform(p),size),view.yaw,view.pitch);}
  @override bool shouldRepaint(covariant EmptyModelingGrid oldDelegate)=>false;
}

/// Empty folder remains an editable 3D space even after deleting the last mesh.
class EmptySceneViewport extends StatefulWidget{
 const EmptySceneViewport({super.key,this.settings,this.cursor=const [0,0,0],this.selected,this.onAdd,this.onCamera});
 final Json? settings;final List<double> cursor;final String? selected;final ValueChanged<Offset>? onAdd;final VoidCallback? onCamera;
 @override State<EmptySceneViewport> createState()=>_EmptySceneViewportState();
}
class _EmptySceneViewportState extends State<EmptySceneViewport>{
 final focus=FocusNode();MeshView view=const MeshView(pitch:25,yaw:35);Offset? last;
 @override void dispose(){focus.dispose();super.dispose();}
 void add(){final box=context.findRenderObject();if(box is RenderBox)widget.onAdd?.call(box.localToGlobal(last??box.size.center(Offset.zero)));}
 @override Widget build(BuildContext context)=>Focus(focusNode:focus,onKeyEvent:(_,e){if(e is! KeyDownEvent||shortcutEventReservedForInput(e))return KeyEventResult.ignored;final k=e.logicalKey,hw=HardwareKeyboard.instance;
   if(k==LogicalKeyboardKey.keyA&&hw.isShiftPressed&&widget.onAdd!=null){add();return KeyEventResult.handled;}if(k==LogicalKeyboardKey.numpad0&&widget.onCamera!=null){widget.onCamera!.call();return KeyEventResult.handled;}
   if(k==LogicalKeyboardKey.home){setState(()=>view=const MeshView(pitch:25,yaw:35));return KeyEventResult.handled;}return KeyEventResult.ignored;
 },child:Listener(onPointerDown:(e){focus.requestFocus();last=e.localPosition;},onPointerSignal:(e){if(e is PointerScrollEvent)setState(()=>view=view.edit(zoom:(view.zoom*(e.scrollDelta.dy > 0 ? 0.8 : 1.25)).clamp(.25,5).toDouble()));},child:GestureDetector(behavior:HitTestBehavior.opaque,onSecondaryTapUp:widget.onAdd==null?null:(d)=>widget.onAdd!.call(d.globalPosition),onLongPressStart:widget.onAdd==null?null:(d)=>widget.onAdd!.call(d.globalPosition),onPanUpdate:(d)=>setState(()=>view=view.edit(yaw:view.yaw+d.delta.dx,pitch:(view.pitch+d.delta.dy).clamp(-90.0,90.0).toDouble())),child:Stack(fit:StackFit.expand,children:[
   CustomPaint(painter:_EmptyScenePainter(view)),if(widget.settings!=null)IgnorePointer(child:CustomPaint(painter:ModelingSceneGuides(widget.settings!,(p,size)=>view.project(view.transform(p),size),widget.selected,cursor:widget.cursor))),
   Positioned(left:12,top:10,child:IgnorePointer(child:Text(modelingViewLabel(view.yaw,view.pitch),style:const TextStyle(color:Colors.white,fontSize:12)))),
   Positioned(right:5,top:5,child:Column(children:[ModelingAxisGizmo(transform:view.transform,onOrbit:(d)=>setState(()=>view=view.edit(yaw:view.yaw+d.dx,pitch:(view.pitch+d.dy).clamp(-90.0,90.0).toDouble())),onAxis:(axis,negative)=>setState(()=>view=view.edit(pitch:axis==2?(negative?-90:90):0,yaw:axis==0?(negative?-90:90):axis==1?(negative?0:180):0))),modelingIcon('全体表示 (Home)',Icons.fit_screen,()=>setState(()=>view=const MeshView(pitch:25,yaw:35)),color:Colors.white70),if(widget.onCamera!=null)modelingIcon('カメラビュー (テンキー0)',Icons.videocam_outlined,widget.onCamera,color:Colors.white70)])),
 ]))));
}
class _EmptyScenePainter extends CustomPainter{
 const _EmptyScenePainter(this.view);final MeshView view;
 @override void paint(Canvas c,Size size){c.drawRect(Offset.zero&size,Paint()..color=const Color(0xff303030));paintModelingGrid(c,size,(p)=>view.project(view.transform(p),size),view.yaw,view.pitch);}
 @override bool shouldRepaint(covariant _EmptyScenePainter old)=>old.view!=view;
}

class _MeshAxisHandles extends CustomPainter{
 const _MeshAxisHandles(this.origin,this.ends,this.operation);final Offset origin;final List<Offset?> ends;final String operation;
 @override void paint(Canvas canvas,Size size){
  const colors=[Color(0xffeb5757),Color(0xff6bbd43),Color(0xff4b95ef)];
  for(var i=0;i<3;i++){final end=ends[i];if(end==null)continue;final d=(end-origin)/(end-origin).distance,n=Offset(-d.dy,d.dx);final p=Paint()..color=colors[i]..strokeWidth=2..style=PaintingStyle.stroke;
   canvas.drawLine(origin,end,p);p.style=PaintingStyle.fill;
   if(operation=='move'){canvas.drawPath(Path()..moveTo(end.dx,end.dy)..lineTo((end-d*13+n*5).dx,(end-d*13+n*5).dy)..lineTo((end-d*13-n*5).dx,(end-d*13-n*5).dy)..close(),p);}
   else if(operation=='scale'){canvas.drawRect(Rect.fromCenter(center:end,width:10,height:10),p);}
   else{p.style=PaintingStyle.stroke;canvas.drawCircle(end,7,p);}
  }
  canvas.drawCircle(origin,3,Paint()..color=Colors.white70);
 }
 @override bool shouldRepaint(covariant _MeshAxisHandles old)=>true;
}

class _SelectionOverlay880 extends CustomPainter {
 const _SelectionOverlay880(this.points,this.cursor,this.radius,this.shape);
 final List<Offset> points;final Offset cursor;final double radius;final String shape;
 @override void paint(Canvas c,Size size){
  final pen=Paint()..style=PaintingStyle.stroke..strokeWidth=1.5..color=const Color(0xff66d9ff);
  if(shape=='circle'){c.drawCircle(cursor,radius,pen);return;}
  if(points.length<2)return;
  final path=Path()..moveTo(points.first.dx,points.first.dy);
  for(final point in points.skip(1)){path.lineTo(point.dx,point.dy);}path.close();
  c.drawPath(path,Paint()..color=const Color(0x2466d9ff));c.drawPath(path,pen);
 }
 @override bool shouldRepaint(covariant _SelectionOverlay880 old)=>true;
}
