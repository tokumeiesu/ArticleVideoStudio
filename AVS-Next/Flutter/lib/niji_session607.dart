import 'niji_expression679.dart';
import 'dart:convert';
import 'dart:math' as math;
import 'core.dart';
import 'puppet_document.dart';
import 'puppet_pose606.dart';

/// nijiexpose native/src/scene/item.cpp, tracking/package.cpp.
/// Read-only extension interpretation: never execute imported Lua or scripts.
class NijiSession607 {
  static const bindingKey='com.inochi2d.inochi-session.bindings';
  static const animationKey='com.inochi2d.inochi-session.animations';
  static const sourceTypes={'Blendshape','BonePosX','BonePosY','BonePosZ','BoneRotRoll','BoneRotPitch','BoneRotYaw'};
  NijiSession607(this.document){
    final extensions=document.extensions;
    List<Json> read(String name){final raw=extensions[name];if(raw==null)return [];try{if(raw.length>4*1024*1024)throw const FormatException('設定容量上限');final v=jsonDecode(utf8.decode(raw));if(v==null)return [];if(v is! List||v.length>4096||v.any((x)=>x is! Json))throw const FormatException('設定配列不正');return v.cast<Json>();}catch(e){warnings.add('$name: $e');return [];}}
    bindings=read(bindingKey);animations=read(animationKey);
  }
  final PuppetDocument document;
  late final List<Json> bindings,animations;
  final warnings=<String>[];
  final _smooth=<String,double>{};
  late final _admitted=bindings.map(supported).toList(growable:false);
  final _expressions=<String,NijiExpression679?>{};
  static bool _eventId(dynamic id)=>id is String&&(id.isEmpty||RegExp(r'^[A-Z]$').hasMatch(id));
  static bool _level(dynamic level)=>level==null||level is num&&level.isFinite;
  static bool _eventValid(Json b){
    final items=b['value_map'];return _level(b['dampenLevel'])&&items is List&&items.length<=256&&items.every((item)=>item is Json&&item['type']=='KeyPress'&&_eventId(item['id'])&&item['value'] is num&&(item['value'] as num).isFinite&&(item['value'] as num).abs()<=1e9);
  }
  void reset()=>_smooth.clear();
  // Compound children use the upstream `type` key, unlike top-level bindings.
  // Bound recursion and total child count before admitting a binding tree.
  static const compoundMethods={'WeightedSum','WeightedMul','Ordered'};
  static bool supported(Json binding){
    var remaining=256;
    bool visit(Json b,int depth,bool child){
      if(depth>8||--remaining<0)return false;
      final type=b[child?'type':'bindingType'];
      if(type=='RatioBinding'){
        bool validRange(dynamic v)=>v is List&&v.length==2&&v.every((n)=>n is num&&n.isFinite&&n.abs()<=1e9);
        final inRange=b['inRange'];final level=b['dampenLevel'];
        return sourceTypes.contains(b['sourceType'])&&b['sourceName'] is String&&validRange(inRange)&&inRange[0]!=inRange[1]&&validRange(b['outRange'])&&(level==null||level is num&&level.isFinite);
      }
      if(type=='EventBinding')return _eventValid(b);
      if(type=='ExpressionBinding')return _level(b['dampenLevel'])&&b['expression'] is String&&NijiExpression679.parse(b['expression'] as String)!=null;
      if(type!='CompoundBinding'||!compoundMethods.contains(b['method']))return false;
      final items=b['binding_map'];
      if(items is! List||items.isEmpty||items.length>256)return false;
      for(final item in items){
        if(item is! Json)return false;
        final w=item['weight'];if(w is! num||!w.isFinite||w.abs()>1e6||!visit(item,depth+1,true))return false;
      }
      return true;
    }
    return visit(binding,0,false);
  }
  Iterable<Json> _leaves(Json b,{bool child=false}) sync* {
    if(b[child?'type':'bindingType']!='CompoundBinding'){yield b;return;}
    for(final item in (b['binding_map'] as List).cast<Json>()){yield* _leaves(item,child:true);}
  }
  late final List<Json> _allLeaves=[for(var i=0;i<bindings.length;i++)if(_admitted[i])..._leaves(bindings[i])];
  late final List<Json> ratioSources=_allLeaves.where((b)=> (b['type']??b['bindingType'])=='RatioBinding'&&(b['sourceName'] as String).isNotEmpty).toList();
  late final List<String> ratioKeys={for(final b in ratioSources)'${b['sourceType']}:${b['sourceName']}'}.toList();
  late final List<Json> eventSources=_allLeaves.where((b)=>(b['type']??b['bindingType'])=='EventBinding').toList();
  late final List<Json> expressionSources=_allLeaves.where((b)=>(b['type']??b['bindingType'])=='ExpressionBinding').toList();
  late final List<String> eventKeys=({for(final b in eventSources)for(final item in (b['value_map'] as List).cast<Json>())if((item['id'] as String).isNotEmpty)item['id'] as String}.toList()..sort());
  NijiExpression679? _expression(String text)=>_expressions.putIfAbsent(text,()=>NijiExpression679.parse(text));
  late final List<String> sources={...ratioKeys,for(final b in expressionSources)...(_expression(b['expression'] as String)?.sources??const <String>{})}.toList();
  bool get continuousBindings=>eventSources.isNotEmpty||expressionSources.isNotEmpty;
  int get unsupportedBindings=>_admitted.where((ok)=>!ok).length;
  int get compoundCount=>[for(var i=0;i<bindings.length;i++)if(_admitted[i]&&bindings[i]['bindingType']=='CompoundBinding')i].length;
  double _number(dynamic v){if(v is! num||!v.isFinite)throw const FormatException('ratio number');return v.toDouble();}
  (double,double) _range(dynamic v){if(v is! List||v.length!=2)throw const FormatException('ratio range');return (_number(v[0]),_number(v[1]));}
  /// Return parameter units, not normalized values: normalization must happen
  /// only after the compound operation. A missing signal is not a zero sample.
  double _dampen(Json b,String path,double target,double dt){
    final level=b['dampenLevel']==null?0.0:_number(b['dampenLevel']).clamp(0.0,10.0).toDouble();
    var value=target;if(level>0){value=target+((_smooth[path]??0)-target)*math.pow(.001,dt.clamp(0.0,1.0)*(11-level)).toDouble();value=(value*10000).round()/10000;}
    _smooth[path]=value;return value;
  }
  double? _sample(Json b,String path,Map<String,double> signals,double dt,PuppetAxis606 ax,Set<String> events,double time,{bool child=false}){
    final type=b[child?'type':'bindingType'];
    if(type=='EventBinding'){
      double? target;
      for(final item in (b['value_map'] as List).cast<Json>()){
        final id=item['id'] as String;
        if(id.isEmpty&&target==null)target=_number(item['value']);
        if(id.isNotEmpty&&events.contains(id)){target=_number(item['value']);break;}
      }
      if(target==null)return null;
      return ax.value(_dampen(b,path,target,dt));
    }
    if(type=='ExpressionBinding'){
      final value=_expression(b['expression'] as String)?.evaluate(signals,time);
      if(value==null||value.abs()>1e9){_smooth.remove(path);return null;}
      return ax.value(_dampen(b,path,value,dt));
    }
    if(b[child?'type':'bindingType']=='RatioBinding'){
      if(b['sourceName']=='')return null;
      final src=signals['${b['sourceType']}:${b['sourceName']}'];
      if(src==null||!src.isFinite){_smooth.remove(path);return null;}
      final (lo,hi)=_range(b['inRange']);final (outLo,outHi)=_range(b['outRange']);if(hi==lo)return null;
      var t=((src-lo)/(hi-lo)).clamp(0.0,1.0).toDouble();if(b['inverse']==true)t=1-t;
      final level=b['dampenLevel']==null?0.0:_number(b['dampenLevel']).clamp(0.0,10.0).toDouble();
      if(level>0){t=t+((_smooth[path]??0)-t)*math.pow(.001,dt.clamp(0.0,1.0)*(11-level)).toDouble();t=(t*10000).round()/10000;}
      _smooth[path]=t;final out=outLo+(outHi-outLo)*t;return out.isFinite?out:null;
    }
    final items=(b['binding_map'] as List).cast<Json>();
    final method=b['method'];var sum=0.0,weightSum=0.0;var active=false;
    for(var i=0;i<items.length;i++){
      final item=items[i];final src=_sample(item,'$path/$i',signals,dt,ax,events,time,child:true);
      if(src==null)continue;active=true;final w=_number(item['weight']);
      if(method=='WeightedSum'){weightSum+=w;sum+=w*src;}
      // Keep the upstream zero-initialized accumulator, even for WeightedMul.
      else if(method=='WeightedMul'){if(w!=0)sum*=w*src;}
      else if(method=='Ordered'&&w>weightSum){sum=src;weightSum=w;}
    }
    if(!active)return null;
    if(method=='WeightedSum'&&weightSum>0)sum/=weightSum;
    return sum.isFinite?sum:null;
  }
  Map<int,(double,double)> defaults(){final out=<int,(double,double)>{};for(var i=0;i<document.parameters.length;i++){try{final p=document.parameters[i],x=PuppetAxis606.read(p,0),y=p['is_vec2']==true?PuppetAxis606.read(p,1):null;out[i]=(x.normalized(x.initial),y?.normalized(y.initial)??0.0);}catch(_){}}return out;}
  /// Source names use the exact serialized type:name. Rotations are degrees,
  /// like nijiexpose. OutRange is in parameter units, not normalized units.
  Map<int,(double,double)> evaluate(Map<String,double> signals,double dt,{Set<String> events=const {},double time=0}){
    final result=defaults();
    for(var i=0;i<bindings.length;i++){
      final b=bindings[i];try{
        if(!_admitted[i])continue;
        final axis=b['axis'];if(axis!=0&&axis!=1)continue;
        final pIndex=document.parameters.indexWhere((p)=>p['uuid']==b['param']);if(pIndex<0)continue;
        final p=document.parameters[pIndex];if(axis==1&&p['is_vec2']!=true)continue;
        final ax=PuppetAxis606.read(p,axis as int);final pos=result[pIndex];if(pos==null)continue;
        final sampled=_sample(b,'$i',signals,dt,ax,events,time);if(sampled==null)continue;
        final v=ax.normalized(sampled);
        result[pIndex]=axis==0?(v,pos.$2):(pos.$1,v);
      }catch(_){/* malformed mapping never changes a different parameter */}
    }return result;
  }
}
