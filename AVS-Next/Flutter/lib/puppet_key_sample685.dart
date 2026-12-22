import 'puppet_sparse684.dart';

/// Non-destructive parameter binding sampler for scalar and vector values.
/// Sparse interpolation is linear in authored values: cache only the geometry
/// of the interpolation, never the editable values or model documents.
class PuppetKeySample685 {
  PuppetKeySample685._(this.xs,this.ys,this.mode,this.width,this.authored,this.flags,this.neutral);
  final List<double> xs,ys;
  final String mode;
  final int width;
  final List<List<double>> authored;
  final List<bool> flags;
  final double neutral;
  static final _plans=<String,List<List<double>>>{};
  static String interpolationMode(dynamic raw){
    final mode=raw==null?'linear':raw is String?raw.toLowerCase():'';
    if(!const {'linear','nearest','step','cubic'}.contains(mode))throw const FormatException('binding interpolation');
    return mode;
  }
  static PuppetKeySample685 read(List<double> xs,List<double> ys,Map binding,int width,List<double> Function(dynamic) decode,{double neutral=0.0}){
    final nx=xs.length,ny=ys.length,grid=binding['values'],defined=binding['isSet'];
    if(nx==0||ny==0||width<1||nx*ny*width>1000000||grid is! List||defined is! List||grid.length!=nx||defined.length!=nx)throw const FormatException('binding grid dimensions');
    final values=<List<double>>[],flags=<bool>[];
    for(var x=0;x<nx;x++){
      final row=grid[x],mask=defined[x];
      if(row is! List||mask is! List||row.length!=ny||mask.length!=ny)throw const FormatException('binding grid row');
      for(var y=0;y<ny;y++){
        final flag=mask[y];if(flag is! bool)throw const FormatException('binding flag');flags.add(flag);
        if(!flag)continue; // Unset payload may be stale: never use it.
        final v=decode(row[y]);if(v.length!=width||v.any((n)=>!n.isFinite||n.abs()>1e9))throw const FormatException('binding key value');values.add(v);
      }
    }
    if(values.isNotEmpty&&values.length!=flags.length&&nx*ny>256)throw const FormatException('sparse grid capacity');
    return PuppetKeySample685._(xs,ys,interpolationMode(binding['interpolate_mode']),width,values,flags,neutral);
  }
  List<List<double>> _plan(){
    final key='${xs.join(',')}/${ys.join(',')}/${flags.map((v)=>v?1:0).join()}';
    final cached=_plans.remove(key);if(cached!=null){_plans[key]=cached;return cached;}
    final nx=xs.length,ny=ys.length,n=authored.length;
    final plan=List.generate(nx*ny,(_)=>List<double>.filled(n,0.0));
    for(var source=0;source<n;source++){
      var index=0;
      final basis=List.generate(nx,(x)=>List<double?>.generate(ny,(y)=>flags[x*ny+y]?(index++==source?1.0:0.0):null));
      final resolved=PuppetSparse684.resolve(xs,ys,basis);
      for(var x=0;x<nx;x++){for(var y=0;y<ny;y++){plan[x*ny+y][source]=resolved[x][y];}}
    }
    if(_plans.length>=8)_plans.remove(_plans.keys.first);
    _plans[key]=plan;return plan;
  }
  /// Upstream clamped Catmull-Rom, step and nearest sampling, using the same
  /// normalized interval coordinates as the existing AVS parameter axes.
  Map<int,double> _axis(int length,(int,int,double) interval){
    final (lo,hi,t)=interval;
    if(lo==hi||mode=='step')return {lo:1.0};
    if(mode=='nearest')return {(t<.5?lo:hi):1.0};
    if(mode=='linear')return {lo:1-t,hi:t};
    final t2=t*t,t3=t2*t;
    final weights=[(-t+2*t2-t3)*.5,(2-5*t2+3*t3)*.5,(t+4*t2-3*t3)*.5,(-t2+t3)*.5];
    final out=<int,double>{};
    for(var i=0;i<4;i++){final k=(lo+i-1).clamp(0,length-1).toInt();out[k]=(out[k]??0.0)+weights[i];}
    return out;
  }
  List<double> sample((int,int,double) x,(int,int,double) y){
    if(authored.isEmpty)return List.filled(width,neutral);
    final wx=_axis(xs.length,x),wy=_axis(ys.length,y),ny=ys.length;
    final dense=authored.length==flags.length;
    final weights=<int,double>{};
    final plan=dense?null:_plan();
    for(final a in wx.entries){for(final b in wy.entries){
      final w=a.value*b.value,k=a.key*ny+b.key;if(w==0)continue;
      if(plan==null){weights[k]=(weights[k]??0.0)+w;}
      else{for(var i=0;i<authored.length;i++){final c=w*plan[k][i];if(c!=0)weights[i]=(weights[i]??0.0)+c;}}
    }}
    final out=List<double>.filled(width,0.0);
    for(final e in weights.entries){final v=authored[e.key];for(var i=0;i<width;i++){out[i]+=v[i]*e.value;}}
    if(out.any((v)=>!v.isFinite||v.abs()>1e9))throw const FormatException('binding sample overflow');
    return out;
  }
}
