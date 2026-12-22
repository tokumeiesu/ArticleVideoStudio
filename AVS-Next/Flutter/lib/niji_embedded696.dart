import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:math' as math;
import 'package:crypto/crypto.dart';
import 'package:ffi/ffi.dart';
import 'platform/portable_data.dart';
import 'platform/native_library.dart' as platform;
import 'niji_camera698.dart';
import 'niji_mobile703.dart';

// Exact desktop C ABI from nijiexpose native/tracker/embedded.h.
final class NtConfig696 extends Struct {
  external Pointer<Utf8> model;
  @Int32() external int device;
  @Int32() external int flip;
  @Int32() external int preview;
  @Int32() external int width;
  @Int32() external int height;
  @Double() external double fps;
  external Pointer<Utf8> image;
  external Pointer<Utf8> output;
  external Pointer<Utf8> overlay;
  @Int32() external int repeat;
  external Pointer<NativeFunction<Void Function(Int32, Uint32, Pointer<Void>)>> keyCallback;
  external Pointer<Void> keyContext;
}
final class NtBlend696 extends Struct {
  @Array(128) external Array<Uint8> name;
  @Float() external double value;
}
final class NtFrame696 extends Struct {
  @Int64() external int timestampMs;
  @Int32() external int facePresent;
  @Int32() external int blendCount;
  @Array(3) external Array<Float> position;
  @Array(4) external Array<Float> quaternion;
  @Array(64) external Array<NtBlend696> blends;
}

class NijiEmbeddedFrame696 {
  static Map<String,double> decode(NtFrame696 frame){
    if(frame.facePresent==0)return {};
    if(frame.facePresent!=1||frame.blendCount<0||frame.blendCount>64)throw const FormatException('Invalid tracker frame');
    final out=<String,double>{};
    double finite(double v){if(!v.isFinite||v.abs()>1e6)throw const FormatException('Invalid tracker value');return v;}
    for(var i=0;i<frame.blendCount;i++){
      final b=frame.blends[i],name=<int>[];
      var terminated=false;
      for(var j=0;j<128;j++){final c=b.name[j];if(c==0){terminated=true;break;}name.add(c);}
      if(!terminated||name.isEmpty)throw const FormatException('Invalid tracker source name');
      out['Blendshape:${utf8.decode(name)}']=finite(b.value);
    }
    final p=[for(var i=0;i<3;i++)finite(frame.position[i])],q=[for(var i=0;i<4;i++)finite(frame.quaternion[i])];
    final n=math.sqrt(q.fold<double>(0,(a,b)=>a+b*b));if(n<1e-8)throw const FormatException('Invalid tracker quaternion');
    // upstream embedded_frame.hpp: w,-z,x,-y; same Euler convention as VMC.
    final w=q[3]/n,x=-q[2]/n,y=q[0]/n,z=-q[1]/n,k=180/math.pi;
    return {...out,'BonePosX:Head':p[0],'BonePosY:Head':p[1],'BonePosZ:Head':p[2],
      'BoneRotRoll:Head':k*math.atan2(2*(w*x+y*z),1-2*(x*x+y*y)),
      'BoneRotPitch:Head':k*math.asin((2*(w*y-z*x)).clamp(-1.0,1.0)),
      'BoneRotYaw:Head':k*math.atan2(2*(w*z+x*y),1-2*(y*y+z*z))};
  }
}

/// Single owner, opt-in local camera. No external process, OSC, preview window,
/// global keyboard hook, image saving or network calls. Native SDK is optional.
class NijiPreviewFrame699 {
  NijiPreviewFrame699(this.width,this.height,this.rgba){
    if(width<1||width>320||height<1||height>240||rgba.length!=width*height*4)throw const FormatException('Invalid preview RGBA dimensions');
  }
  final int width,height;
  final Uint8List rgba;
}

class NijiEmbedded696 {
  NijiEmbedded696(this.changed);
  final void Function() changed;
  static NijiEmbedded696? _owner;
  static bool get sessionActive=>_owner!=null;
  static bool installing697=false;
  static Future<bool> sdkPresent697()async{
    if(!supported||mobile703)return false;
    final dir=await _sdkDirectory699();
    if(platform.nijiTrackerMacPreviewRequired700&&!dir.endsWith('-preview700'))return false;
    return await File('$dir/${trackerName702}').exists()&&
      await File('$dir/${sdlName702}').exists()&&await File('$dir/face_landmarker.task').exists();
  }
  static Future<String> _sdkDirectory699()async{
    final root=await portableDataRoot(),base='${root.path}/NijiTracker/${platform.nijiTrackerPlatform697}';
    if(await Directory('$base-preview700').exists())return '$base-preview700';
    return await Directory('$base-preview699').exists()?'$base-preview699':base;
  }
  static Future<bool> previewSdkPresent699()async{
    if(!supported||mobile703)return false;
    return (await _sdkDirectory699()).contains('-preview')&&await sdkPresent697();
  }
  static Future<bool> controlsSdkPresent700()async=>supported&&(await _sdkDirectory699()).endsWith('-preview700')&&await sdkPresent697();
  // Listing and capture share a process-wide SDL ownership gate.
  static bool _listing698=false;
  static bool get listing698=>_listing698;
  static Future<(File,File,File)> _validatedSdk698()async{
      final directory=await _sdkDirectory699();
      final controls=directory.endsWith('-preview700');
      if(platform.nijiTrackerMacPreviewRequired700&&!controls)throw StateError('macOS requires the verified preview controls SDK');
      final preview=controls||directory.endsWith('-preview699');
      final lib=File('$directory/${trackerName702}');
      final model=File('$directory/face_landmarker.task');
      final sdl=File('$directory/${sdlName702}');
      if(!await lib.exists()||!await model.exists()||!await sdl.exists())throw StateError('Embedded nijitrack SDK not staged: $directory');
      if(await model.length()>16*1024*1024||(await sha256.bind(model.openRead()).first).toString()!=modelSha)throw const FormatException('Face landmarker model checksum mismatch');
      final record=File('$directory/stage.json');
      if(preview&&!await record.exists())throw const FormatException('Preview SDK stage record missing');
      if(await record.exists()){
        if(await record.length()>32768)throw const FormatException('Tracker stage record too large');
        final info=jsonDecode(await record.readAsString());
        if(preview&&(info is! Map||info['schema']!=(controls?4:3)||(controls&&info['controlsRecipe']!='preview-layers-700')||info['previewSha256']!='f664ccc73693d7cd4a0ad3e2856c873874e59bb081308614b44f10d31aacdeb9'))throw const FormatException('Preview SDK stage record invalid');
        if(info is Map&&(info['schema']==2||info['schema']==3||info['schema']==4)){
          if(info['platform']!=platform.nijiTrackerPlatform697||info['sourceSha256']!='4228120a67969008fc8c3cf2d1245f760407027a0bd6673402669cf238ad2050'||info['proof']!='synthetic-image-inference-no-camera'||info['files'] is! Map)throw const FormatException('Tracker stage record invalid');
          for(final f in [lib,sdl,model]){
            if((await sha256.bind(f.openRead()).first).toString()!=info['files'][f.uri.pathSegments.last])throw const FormatException('Tracker SDK checksum mismatch');
          }
        }
      }
      return (lib,sdl,model);
  }
  static Future<List<NijiCamera698>> listCameras698()async{
    if(!supported||sessionActive||installing697||_listing698)throw StateError('Camera discovery unavailable while tracker is busy');
    _listing698=true;
    try{
      if(mobile703)return await NijiMobile703.cameras();
      final (lib,sdl,_)=await _validatedSdk698();
      final library=lib.path,sdlPath=sdl.path;
      return await Isolate.run(()=>NijiCamera698.enumerate(library,sdlPath));
    }finally{_listing698=false;}
  }
  static String get trackerName702=>platform.nijiTrackerLibraryName702;
  static String get sdlName702=>platform.nijiSdlLibraryName702;
  static bool get mobile703=>platform.nijiTrackerMobileSupported703;
  static bool get supported=>mobile703||platform.nijiTrackerDesktopSupported703;
  Future<void> _cameraPermission702() async {
    if(!platform.nijiTrackerMacPermission702)return;
    final ask=DynamicLibrary.process().lookupFunction<Int32 Function(Int32),int Function(int)>('avs_macos_tracker_permission702');
    var state=ask(1);
    final elapsed=Stopwatch()..start();
    while(state==2&&!_stopping&&!_closed&&elapsed.elapsed< const Duration(seconds:90)){
      await Future<void>.delayed(const Duration(milliseconds:150));state=ask(0);
    }
    if(_stopping||_closed)return;
    if(state!=1)throw StateError(state==2?'Camera permission timed out':'Camera access denied/restricted. Allow AVS in System Settings > Privacy & Security > Camera.');
  }
  static const modelSha='64184e229b263107bc2b804c6625db1341ff2bb731874b0bcc2fe6544e0bc9ff';
  final _clock=Stopwatch()..start();
  Timer? _mobilePoll703;
  bool _mobileBusy703=false;
  int _mobileEpoch703=0;
  int? _mobileOrientation707;
  String? backend706;
  ReceivePort? _events;
  SendPort? _commands;
  Timer? _expiry;
  final _preview699=StreamController<NijiPreviewFrame699?>.broadcast(sync:true);
  Stream<NijiPreviewFrame699?> get previewFrames699=>_preview699.stream;
  bool previewAvailable699=false,previewControls700=false;
  int _previewMode700=3,_previewRevision700=0;
  int get previewMode700=>_previewMode700;
  bool setPreviewMode700(int mode){
    if(!previewControls700||!_active||_stopping||mode<0||mode>3)return false;
    if(mode==_previewMode700)return true;
    _previewMode700=mode;_previewRevision700++;
    _clearPreview699(); // invalidate any image/decode before sending the new mask
    _commands?.send(['preview700',mode,_previewRevision700]);_notify();return true;
  }
  Map<String,double> get diagnosticSignals700=>receiving?Map.unmodifiable(_signals):const {};
  int _previewAt699=-10000;
  void _clearPreview699(){if(_previewAt699!=-10000){_previewAt699=-10000;if(!_preview699.isClosed)_preview699.add(null);}}
  bool _active=false,_stopping=false,_closed=false,_ready=false;
  int _received=-10000,_ui=-10000;
  Map<String,double> _signals={};
  Map<String,double> _neutral698={};
  bool get calibrated698=>_neutral698.isNotEmpty;
  bool calibrate698(){if(!receiving)return false;final next=NijiHeadNeutral698.capture(_signals);if(next==null)return false;_neutral698=next;_notify();return true;}
  void resetNeutral698(){_neutral698={};_notify();}
  String? error;
  bool get active=>_active;
  bool get stopping=>_stopping;
  bool get ready=>_ready;
  bool get receiving=>_active&&!_stopping&&_clock.elapsedMilliseconds-_received<1000&&_signals.isNotEmpty;
  Map<String,double> get signals=>receiving?Map.unmodifiable(NijiHeadNeutral698.apply(_signals,_neutral698)):const {};
  void _notify(){if(!_closed)changed();}
  Future<void> start({required int device,required bool flip,String? expectedName698})async{
    if(_closed||_active)return;
    error=null;
    if(!supported){error='Embedded nijitrack: Windows/Linux x64, macOS/Android arm64 or opt-in iOS arm64 SDK required';_notify();return;}
    if(device<0||device>63){error='Camera index: 0–63';_notify();return;}
    if(_listing698){error='Camera discovery is running';_notify();return;}
    if(installing697){error='Embedded nijitrack setup is running';_notify();return;}
    if(_owner!=null){error='Another Embedded nijitrack session is active';_notify();return;}
    backend706=null;_neutral698={};_previewMode700=3;_previewRevision700=0;_owner=this;_active=true;_stopping=false;_ready=false;_notify();
    if(mobile703){await _startMobile703(device,flip,expectedName698);return;}
    try{
      final (lib,sdl,model)=await _validatedSdk698();
      if(_stopping||_closed){_finish();return;}
      await _cameraPermission702();
      if(_stopping||_closed){_finish();return;}
      final events=ReceivePort();_events=events;
      events.listen((dynamic message){
        if(message is SendPort){_commands=message;if(_stopping||_closed)message.send('stop');return;}
        if(message==null){_finish();return;} // onExit, after nt_stop
        if(message is List&&message.isNotEmpty){
          if(message[0]=='ready'){_ready=true;previewAvailable699=message.length>1&&message[1]==true;previewControls700=message.length>2&&message[2]==true;_notify();}
          if(message[0]=='frame'){
            if(!_stopping&&!_closed){final was=receiving;_signals=Map<String,double>.from(message[1] as Map);_received=_clock.elapsedMilliseconds;if(was!=receiving||_received-_ui>=250){_ui=_received;_notify();}}
            if(!_stopping&&!_closed&&message.length==7&&message[5]==_previewMode700&&message[6]==_previewRevision700){
              try{final p=NijiPreviewFrame699(message[2] as int,message[3] as int,message[4] as Uint8List);_previewAt699=_clock.elapsedMilliseconds;_preview699.add(p);}catch(e){_clearPreview699();}
            }
            _commands?.send('ack');
          }
          if(message[0]=='error'){error='${message[1]}';_signals={};_clearPreview699();_notify();}
          // Unhandled isolate error delivered as [description, stack].
          if(!['ready','frame','error'].contains(message[0])){error='${message[0]}';_signals={};_notify();}
        }
      });
      await Isolate.spawn(_worker,(events.sendPort,lib.path,sdl.path,model.path,device,flip,expectedName698),onExit:events.sendPort,onError:events.sendPort,errorsAreFatal:true);
      if(identical(_events,events))_expiry=Timer.periodic(const Duration(milliseconds:250),(_){if(_signals.isNotEmpty&&!receiving){_signals={};_notify();}if(_clock.elapsedMilliseconds-_previewAt699>=1000)_clearPreview699();});
    }catch(e){error='$e';_finish();}
  }
  Future<void> _startMobile703(int device,bool flip,String? name)async{
    final epoch=++_mobileEpoch703;_mobileOrientation707=null;
    try{
      await NijiMobile703.start(device,flip,name).timeout(const Duration(seconds:90));
      if(epoch!=_mobileEpoch703||_stopping||_closed||!_active)return;
      _ready=true;previewAvailable699=true;previewControls700=true;_notify();
      _mobilePoll703=Timer.periodic(const Duration(milliseconds:100),(_)async{
        if(_mobileBusy703||_stopping||_closed||!_active)return;
        _mobileBusy703=true;
        try{
          final mode=_previewMode700,revision=_previewRevision700;
          final packet=await NijiMobile703.poll(mode:mode,revision:revision);
          if(epoch!=_mobileEpoch703||_stopping||_closed||!_active)return;
          if(packet['active']!=true){error=packet['error']?.toString();stop();return;}
          final orientation=packet['orientation707'];
          if(orientation!=null){
            if(orientation is! int||orientation<0)throw const FormatException('Invalid camera orientation revision');
            if(_mobileOrientation707!=null&&orientation<_mobileOrientation707!)return;
            if(_mobileOrientation707!=null&&orientation!=_mobileOrientation707){
              _neutral698={};clear();_clearPreview699();_notify();
            }
            _mobileOrientation707=orientation;
          }
          if(packet.containsKey('signals')){
            final backend=packet['backend706'];
            backend706=backend is String&&const ['GPU','CPU','CPU fallback'].contains(backend)?backend:null;
            _signals=NijiMobile703.signals(packet['signals']);_received=_clock.elapsedMilliseconds;
            if(NijiMobile703.matchesPreview704(packet,_previewMode700,_previewRevision700)){
              final (w,h,rgba)=NijiMobile703.preview(packet);_previewAt699=_received;_preview699.add(NijiPreviewFrame699(w,h,rgba));
            }
            _notify();
          }else if(_clock.elapsedMilliseconds-_received>=1000){final had=_signals.isNotEmpty;clear();_clearPreview699();if(had)_notify();}
        }catch(e){if(epoch==_mobileEpoch703){error='$e';stop();}}finally{_mobileBusy703=false;}
      });
    }catch(e){if(epoch==_mobileEpoch703&&!_stopping&&_active){error='$e';stop();}}
  }
  Future<void> _stopMobile703()async{
    ++_mobileEpoch703;_mobilePoll703?.cancel();_mobilePoll703=null;
    try{await NijiMobile703.stop();}catch(e){error='$e';}
    finally{_finish();}
  }
  void clear(){_signals={};_received=-10000;}
  void stop(){if(!_active||_stopping)return;_stopping=true;_neutral698={};clear();_clearPreview699();_commands?.send('stop');if(mobile703)unawaited(_stopMobile703());_notify();}
  void close(){if(_closed)return;_closed=true;stop();_preview699.close();}
  void _finish(){backend706=null;_mobilePoll703?.cancel();_mobilePoll703=null;_expiry?.cancel();_expiry=null;_events?.close();_events=null;_commands=null;_neutral698={};clear();_clearPreview699();previewAvailable699=false;previewControls700=false;_active=false;_stopping=false;_ready=false;if(identical(_owner,this))_owner=null;_notify();}

  static void _worker((SendPort,String,String,String,int,bool,String?) args){
    final (out,library,sdlPath,model,device,flip,expectedName)=args;
    final commands=ReceivePort();out.send(commands.sendPort);
    final config=calloc<NtConfig696>(),frame=calloc<NtFrame696>(),err=calloc<Uint8>(4096),path=model.toNativeUtf8(allocator:calloc);
    final pixels=calloc<Uint8>(320*240*4),previewW=calloc<Int32>(),previewH=calloc<Int32>();
    Pointer<Void> handle=nullptr;
    void Function(Pointer<Void>)? stop;
    Timer? poll;
    // SDL3 camera/events are initialized by the host in upstream nijiexpose.
    // This desktop worker owns its own subsystem reference; no global SDL_Quit.
    const flags=0x00004000|0x00010000;
    void Function(int)? quitSdl;
    var sdlReady=false;
    var ended=false,pending=false;
    String errorText(){final bytes=err.asTypedList(4096),end=bytes.indexOf(0);return utf8.decode(bytes.sublist(0,end<0?4096:end),allowMalformed:true);}
    void finish(){if(ended)return;ended=true;poll?.cancel();try{if(handle!=nullptr)stop?.call(handle);}finally{if(sdlReady)quitSdl?.call(flags);commands.close();calloc.free(config);calloc.free(frame);calloc.free(err);calloc.free(path);calloc.free(pixels);calloc.free(previewW);calloc.free(previewH);}}
    try{
      if(sizeOf<NtConfig696>()!=88||sizeOf<NtFrame696>()!=8496||sizeOf<NtBlend696>()!=132)throw StateError('Unsupported nijitrack desktop ABI layout');
      if(expectedName!=null&&!NijiCamera698.enumerate(library,sdlPath).any((c)=>c.index==device&&c.name==expectedName))throw StateError('Camera list changed; refresh and select again');
      final sdl=DynamicLibrary.open(sdlPath);
      sdl.lookupFunction<Void Function(),void Function()>('SDL_SetMainReady')();
      final init=sdl.lookupFunction<Bool Function(Uint32),bool Function(int)>('SDL_InitSubSystem');
      quitSdl=sdl.lookupFunction<Void Function(Uint32),void Function(int)>('SDL_QuitSubSystem');
      if(!init(flags))throw StateError('SDL3 camera initialization failed');
      sdlReady=true;
      final lib=DynamicLibrary.open(library);
      final hasPreview=lib.providesSymbol('nt_start_preview699')&&lib.providesSymbol('nt_preview699');
      final hasControls=hasPreview&&lib.providesSymbol('nt_preview700');
      if((File(library).parent.path.endsWith('-preview699')||File(library).parent.path.endsWith('-preview700'))&&!hasPreview)throw StateError('Preview SDK ABI missing');
      if(File(library).parent.path.endsWith('-preview700')&&!hasControls)throw StateError('Preview controls SDK ABI missing');
      final start=lib.lookupFunction<Pointer<Void> Function(Pointer<NtConfig696>,Pointer<Uint8>,Int32),Pointer<Void> Function(Pointer<NtConfig696>,Pointer<Uint8>,int)>(hasPreview?'nt_start_preview699':'nt_start');
      final readPreview=hasPreview?lib.lookupFunction<Int32 Function(Pointer<Void>,Pointer<Uint8>,Int32,Pointer<Int32>,Pointer<Int32>),int Function(Pointer<Void>,Pointer<Uint8>,int,Pointer<Int32>,Pointer<Int32>)>('nt_preview699'):null;
      final readLayers=hasControls?lib.lookupFunction<Int32 Function(Pointer<Void>,Pointer<Uint8>,Int32,Pointer<Int32>,Pointer<Int32>,Int32),int Function(Pointer<Void>,Pointer<Uint8>,int,Pointer<Int32>,Pointer<Int32>,int)>('nt_preview700'):null;
      var mode=3,revision=0;
      final read=lib.lookupFunction<Int32 Function(Pointer<Void>,Pointer<NtFrame696>,Pointer<Uint8>,Int32),int Function(Pointer<Void>,Pointer<NtFrame696>,Pointer<Uint8>,int)>('nt_poll');
      stop=lib.lookupFunction<Void Function(Pointer<Void>),void Function(Pointer<Void>)>('nt_stop');
      config.ref..model=path..device=device..flip=(flip?1:0)..preview=0..width=640..height=480..fps=30..repeat=1;
      handle=start(config,err,4096);if(handle==nullptr)throw StateError('nt_start: ${errorText()}');
      out.send(['ready',hasPreview,hasControls]);
      commands.listen((message){if(message=='stop')finish();else if(message=='ack')pending=false;else if(hasControls&&message is List&&message.length==3&&message[0]=='preview700'&&message[1] is int&&message[2] is int){final next=message[1] as int,seq=message[2] as int;if(next>=0&&next<=3&&seq>revision){mode=next;revision=seq;}}});
      poll=Timer.periodic(const Duration(milliseconds:33),(_){
        if(ended||pending)return;
        try{
          final code=read(handle,frame,err,4096);
          if(code==2){
            final values=NijiEmbeddedFrame696.decode(frame.ref);pending=true;
            final n=readLayers!=null?readLayers(handle,pixels,320*240*4,previewW,previewH,mode):readPreview?.call(handle,pixels,320*240*4,previewW,previewH)??0;
            if(n>0&&previewW.value>0&&previewW.value<=320&&previewH.value>0&&previewH.value<=240&&n==previewW.value*previewH.value*4){
              out.send(['frame',values,previewW.value,previewH.value,Uint8List.fromList(pixels.asTypedList(n)),mode,revision]);
            }else{out.send(['frame',values]);}
          }
          else if(code==0){out.send(['error','Camera stream ended']);finish();}
          else if(code!=1)throw StateError('nt_poll: ${errorText()}');
        }catch(e){out.send(['error','$e']);finish();}
      });
    }catch(e){out.send(['error','$e']);finish();}
  }
}
