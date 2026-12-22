import 'dart:convert';
import 'dart:ffi';
import 'package:ffi/ffi.dart';

// Upstream nt_devices invokes its callback synchronously on the calling
// thread. Copy borrowed names before returning; never retain native pointers.
typedef _DeviceCallback698 = Void Function(Int32,Pointer<Uint8>,Pointer<Void>);
class NijiCamera698 {
  const NijiCamera698(this.index,this.name);
  final int index;
  final String name;
  static List<NijiCamera698> enumerate(String library,String sdlPath){
    final sdl=DynamicLibrary.open(sdlPath);
    sdl.lookupFunction<Void Function(),void Function()>('SDL_SetMainReady')();
    final init=sdl.lookupFunction<Bool Function(Uint32),bool Function(int)>('SDL_InitSubSystem');
    final quit=sdl.lookupFunction<Void Function(Uint32),void Function(int)>('SDL_QuitSubSystem');
    const flags=0x00004000|0x00010000;
    final error=calloc<Uint8>(4096);
    NativeCallable<_DeviceCallback698>? callback;
    var initialized=false;
    try{
      if(!init(flags))throw StateError('SDL3 camera initialization failed');
      initialized=true;
      final list=DynamicLibrary.open(library).lookupFunction<Int32 Function(Pointer<NativeFunction<_DeviceCallback698>>,Pointer<Void>,Pointer<Uint8>,Int32),int Function(Pointer<NativeFunction<_DeviceCallback698>>,Pointer<Void>,Pointer<Uint8>,int)>('nt_devices');
      final devices=<NijiCamera698>[];
      final seen=<int>{};
      String? invalid;
      callback=NativeCallable<_DeviceCallback698>.isolateLocal((int index,Pointer<Uint8> name,Pointer<Void> context){
        // Exceptions must never unwind across the C callback.
        try{
          if(index<0||index>63||name==nullptr||!seen.add(index))throw const FormatException('Invalid camera index');
          final bytes=<int>[];
          var terminated=false;
          for(var i=0;i<4096;i++){final c=name[i];if(c==0){terminated=true;break;}bytes.add(c);}
          if(!terminated||bytes.isEmpty)throw const FormatException('Invalid camera name');
          devices.add(NijiCamera698(index,utf8.decode(bytes,allowMalformed:true)));
        }catch(e){invalid='$e';}
      });
      final code=list(callback.nativeFunction,nullptr,error,4096);
      if(code!=1){final bytes=error.asTypedList(4096),end=bytes.indexOf(0);throw StateError('nt_devices: ${utf8.decode(bytes.sublist(0,end<0?4096:end),allowMalformed:true)}');}
      if(invalid!=null)throw FormatException(invalid!);
      devices.sort((a,b)=>a.index.compareTo(b.index));
      return List.unmodifiable(devices);
    }finally{
      callback?.close();
      calloc.free(error);
      if(initialized)quit(flags);
    }
  }
}

/// Optional AVS session-local neutral head offset, not a model binding edit.
/// Preserve Blendshape/Gaze and missing inputs. Wrap angular differences to
/// [-180,180) to avoid a discontinuity at the Euler representation boundary.
class NijiHeadNeutral698 {
  static const position=['BonePosX:Head','BonePosY:Head','BonePosZ:Head'];
  static const rotation=['BoneRotRoll:Head','BoneRotPitch:Head','BoneRotYaw:Head'];
  static Map<String,double>? capture(Map<String,double> raw){
    final out=<String,double>{};
    for(final key in [...position,...rotation]){final v=raw[key];if(v==null||!v.isFinite)return null;out[key]=v;}
    return out;
  }
  static double wrap(double delta)=>(delta+180)%360-180;
  static Map<String,double> apply(Map<String,double> raw,Map<String,double> neutral){
    if(neutral.isEmpty||raw.isEmpty)return raw;
    final out=Map<String,double>.of(raw);
    for(final key in position){if(raw.containsKey(key)&&neutral.containsKey(key))out[key]=raw[key]!-neutral[key]!;}
    for(final key in rotation){if(raw.containsKey(key)&&neutral.containsKey(key))out[key]=wrap(raw[key]!-neutral[key]!);}
    return out;
  }
}
