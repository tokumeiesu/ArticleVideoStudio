import 'dart:ffi';
import 'package:ffi/ffi.dart';
import 'platform/native_library.dart';

/// Called only by the key authoring worker. Older libraries and invalid
/// packets return null, preserving the established CPU key path.
class PuppetSkinGpu672 {
  static List<double>? run(List<double> points,List<double> sources,int k,bool linear){
    final n=points.length~/4,m=sources.length~/20;
    if(n<1||n>32768||m<1||m>128||k<1||k>16||points.length!=n*4||sources.length!=m*20||[...points,...sources].any((v)=>!v.isFinite||v.abs()>1e6))return null;
    final p=calloc<Float>(points.length),s=calloc<Float>(sources.length),o=calloc<Float>(n*2);
    try{
      final call=openNativeLibrary().lookupFunction<Int32 Function(Pointer<Float>,Uint32,Pointer<Float>,Uint32,Uint32,Uint32,Pointer<Float>),int Function(Pointer<Float>,int,Pointer<Float>,int,int,int,Pointer<Float>)>('avs_next_depth_skin672');
      p.asTypedList(points.length).setAll(0,points);s.asTypedList(sources.length).setAll(0,sources);
      if(call(p,n,s,m,k,linear?1:0,o)!=0)return null;
      final result=List<double>.of(o.asTypedList(n*2));return result.every((v)=>v.isFinite)?result:null;
    }catch(_){return null;}finally{calloc.free(p);calloc.free(s);calloc.free(o);}
  }
}
