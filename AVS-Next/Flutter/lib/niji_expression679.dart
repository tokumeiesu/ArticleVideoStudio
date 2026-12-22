import 'dart:math' as math;

// A bounded numeric subset of nijiexpose tracking/expr.cpp. No Lua VM,
// statements, arbitrary calls, external access, or imported executable code.
typedef _Eval679 = double? Function(Map<String,double>,double);
class NijiExpression679 {
  NijiExpression679._(this._eval,this.sources);
  final _Eval679 _eval;
  final Set<String> sources;
  static const sourceFunctions={'BLEND':'Blendshape','BONE_X':'BonePosX','BONE_Y':'BonePosY','BONE_Z':'BonePosZ','ROLL':'BoneRotRoll','PITCH':'BoneRotPitch','YAW':'BoneRotYaw'};
  static NijiExpression679? parse(String source){
    if(source.isEmpty||source.length>1024||source.contains('--'))return null;
    try{final parser=_Parser679(source);final result=parser.expr(0);parser.space();if(parser.pos!=source.length)return null;return NijiExpression679._(result,Set.unmodifiable(parser.sources));}on FormatException{return null;}
  }
  double? evaluate(Map<String,double> signals,double time){
    final result=_eval(signals,time);return result!=null&&result.isFinite?result:null;
  }
}
class _Parser679 {
  _Parser679(this.source);
  final String source;
  int pos=0,nodes=0;
  final sources=<String>{};
  void space(){while(pos<source.length&&source.codeUnitAt(pos)<=32)pos++;}
  bool take(String s){space();if(!source.startsWith(s,pos))return false;pos+=s.length;return true;}
  Never bad()=>throw const FormatException('unsupported expression');
  void bound(int depth){if(depth>32||++nodes>256)bad();}
  String? token(RegExp re){space();final m=re.matchAsPrefix(source,pos);if(m==null)return null;pos=m.end;return m.group(0);}
  _Eval679 expr(int depth){bound(depth);var left=term(depth+1);while(true){final op=take('+')?'+':take('-')?'-':null;if(op==null)return left;bound(depth);left=binary(left,term(depth+1),op);}}
  _Eval679 term(int depth){bound(depth);var left=unary(depth+1);while(true){final op=take('*')?'*':take('/')?'/':take('%')?'%':null;if(op==null)return left;bound(depth);left=binary(left,unary(depth+1),op);}}
  _Eval679 unary(int depth){bound(depth);if(take('-')){final a=unary(depth+1);return (s,t){final v=a(s,t);return v==null?null:-v;};}return power(depth+1);}
  _Eval679 power(int depth){bound(depth);final a=primary(depth+1);return take('^')?binary(a,unary(depth+1),'^'):a;}
  _Eval679 binary(_Eval679 a,_Eval679 b,String op)=>(s,t){final x=a(s,t),y=b(s,t);if(x==null||y==null)return null;return switch(op){'+'=>x+y,'-'=>x-y,'*'=>x*y,'/'=>y==0?null:x/y,'%'=>y==0?null:x-y*(x/y).floorToDouble(),'^'=>math.pow(x,y).toDouble(),_=>null};};
  _Eval679 primary(int depth){
    bound(depth);
    if(take('(')){final v=expr(depth+1);if(!take(')'))bad();return v;}
    final literal=token(RegExp(r'(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?'));
    if(literal!=null){final v=double.tryParse(literal);if(v==null||!v.isFinite)bad();return (s,t)=>v;}
    final name=token(RegExp(r'[A-Za-z_][A-Za-z_0-9]*'));if(name==null||!take('('))bad();
    final type=NijiExpression679.sourceFunctions[name];
    if(type!=null){space();final quote=take('"')?'"':take("'")?"'":null;if(quote==null)bad();final end=source.indexOf(quote,pos);if(end<0)bad();final key=source.substring(pos,end);pos=end+1;if(key.isEmpty||key.length>128||key.contains('\\')||!take(')'))bad();final full='$type:$key';sources.add(full);return (s,t)=>s[full];}
    if(name=='time'){if(!take(')'))bad();return (s,t)=>t;}
    const arities={'sin':1,'cos':1,'tan':1,'psin':1,'pcos':1,'ptan':1,'usin':1,'ucos':1,'utan':1,'abs':1,'sqrt':1,'floor':1,'ceil':1,'round':1,'sign':1,'min':2,'max':2,'clamp':3,'lerp':3,'cubic':5,'atan2':2,'degrees':1,'radians':1};
    final n=arities[name];if(n==null)bad();final args=<_Eval679>[];for(var i=0;i<n;i++){if(i>0&&!take(','))bad();args.add(expr(depth+1));}if(!take(')'))bad();
    return (s,t){final v=<double>[];for(final arg in args){final a=arg(s,t);if(a==null||!a.isFinite)return null;v.add(a);}final x=v[0];
      switch(name){
        case 'sin':return math.sin(x);case 'cos':return math.cos(x);case 'tan':return math.tan(x);
        case 'psin':return math.sin(x).clamp(0.0,1.0).toDouble();case 'pcos':return math.cos(x).clamp(0.0,1.0).toDouble();case 'ptan':return math.tan(x).clamp(0.0,1.0).toDouble();
        case 'usin':return (1+math.sin(x))/2;case 'ucos':return (1+math.cos(x))/2;case 'utan':return (1+math.tan(x))/2;
        case 'abs':return x.abs();case 'sqrt':return math.sqrt(x);case 'floor':return x.floorToDouble();case 'ceil':return x.ceilToDouble();case 'round':return x.roundToDouble();case 'sign':return x.sign;
        case 'min':return math.min(x,v[1]);case 'max':return math.max(x,v[1]);case 'clamp':return v[1]>v[2]?null:x.clamp(v[1],v[2]).toDouble();case 'lerp':return x*(1-v[2])+v[1]*v[2];
        case 'cubic':final u=v[4],q=u*u,c=q*u;return (2*c-3*q+1)*x+(c-2*q+u)*v[1]+(-2*c+3*q)*v[2]+(c-q)*v[3];
        case 'atan2':return math.atan2(x,v[1]);case 'degrees':return x*180/math.pi;case 'radians':return x*math.pi/180;
      }return null;
    };
  }
}
