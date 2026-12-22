import 'dart:ffi';
import 'package:ffi/ffi.dart';
import 'platform/native_library.dart';
typedef _PhysicsRunNative639=Int32 Function(Pointer<Float>,Uint32,Pointer<Uint32>,Pointer<Float>);
typedef _PhysicsRunDart639=int Function(Pointer<Float>,int,Pointer<Uint32>,Pointer<Float>);

/// One batch is one topological dependency layer. GPU state is returned once
/// so the next layer can sample its canonical CPU anchor pose.
class PuppetPhysicsGpu639 {
  static final _PhysicsRunDart639? _run=_load();
  static _PhysicsRunDart639? _load(){try{return openNativeLibrary().lookupFunction<_PhysicsRunNative639,_PhysicsRunDart639>('avs_next_physics_batch639');}catch(_){return null;}}
  static bool validBatch(List<List<double>> drivers,List<List<int>> flags){
    final count=drivers.length;return count>=2&&count<=32&&flags.length==count&&drivers.every((d)=>d.length==16&&d.every((v)=>v.isFinite&&v.abs()<=1e9))&&flags.every((f)=>f.length==4&&f[0]>=0&&f[0]<=1&&f[1]>=0&&f[1]<=1&&f[2]==0&&f[3]==0);
  }
  static List<List<double>>? step(List<List<double>> drivers,List<List<int>> flags){
    final count=drivers.length;if(!validBatch(drivers,flags)||_run==null)return null;
    final input=calloc<Float>(count*16),flag=calloc<Uint32>(count*4),output=calloc<Float>(count*12);
    try{
      for(var i=0;i<count;i++){
        input.asTypedList(count*16).setRange(i*16,(i+1)*16,drivers[i]);
        flag.asTypedList(count*4).setRange(i*4,(i+1)*4,flags[i]);
      }
      if(_run!(input,count,flag,output)!=0)return null;
      final values=output.asTypedList(count*12);final result=<List<double>>[];
      for(var i=0;i<count;i++){
        final row=List<double>.generate(12,(j)=>values[i*12+j]);
        if(row.any((v)=>!v.isFinite||v.abs()>1e9))return null;
        result.add(row);
      }
      return result;
    }catch(_){return null;}finally{calloc.free(input);calloc.free(flag);calloc.free(output);}
  }
}
