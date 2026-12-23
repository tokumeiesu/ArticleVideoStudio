import 'avs_language822.dart';
import 'environment_niji_tracker697.dart';
import 'environment_tasks.dart';
import 'niji_embedded696.dart';
import 'niji_preview699.dart';
import 'niji_camera698.dart';
import 'niji_tracking_editor680.dart';
import 'package:flutter/services.dart';
import 'niji_vmc676.dart';
import 'puppet_composite615.dart';
import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'puppet_document.dart';
import 'puppet_pose606.dart';
import 'puppet_tga606.dart';
import 'puppet_docks.dart';
import 'niji_session607.dart';
import 'niji_live_physics640.dart';
import 'niji_live_rig641.dart';
import 'platform/native_library.dart' as platform;

/// In-process transparent frame producer. No independent application, window,
/// imported executable script. VMC loopback and embedded camera are opt-in.
class NijiLive607 extends ChangeNotifier with WidgetsBindingObserver {
  NijiLive607._(this.doc):session=NijiSession607(doc),physics=NijiLivePhysics640(doc){WidgetsBinding.instance.addObserver(this);}
  static bool cameraLifecycleAllows701(AppLifecycleState? state,{required bool mobile})=>state!=AppLifecycleState.detached&&(!mobile||(state!=AppLifecycleState.paused&&state!=AppLifecycleState.hidden));
  bool get _cameraAllowed701=>cameraLifecycleAllows701(WidgetsBinding.instance.lifecycleState,mobile:platform.nijiMobileLifecycle);
  @override void didChangeAppLifecycleState(AppLifecycleState state){
    if(_closed||cameraLifecycleAllows701(state,mobile:platform.nijiMobileLifecycle))return;
    // Stop even during asynchronous SDK validation/start. Never auto-resume.
    if(embedded696.active){cameraError698='Camera stopped: app lifecycle changed. Start again to resume.';stopEmbedded696();}
  }
  final PuppetDocument doc;
  NijiSession607 session;
  final NijiLivePhysics640 physics;
  late final NijiLiveRig641 rig;
  final images=<int,ui.Image>{};
  final manual=<int,(double,double)>{};
  final signals=<String,double>{};
  final _eventKeys=<String>{};
  void setEventKey(String key,bool down){if(_closed||!session.eventKeys.contains(key))return;final changed=down?_eventKeys.add(key):_eventKeys.remove(key);if(changed){manual.clear();_dirty=true;notifyListeners();}}
  void clearEventKeys(){if(_eventKeys.isEmpty)return;_eventKeys.clear();_dirty=true;if(!_closed)notifyListeners();}
  bool _closed=false,_busy=false,_dirty=true;
  Uint8List? _last;
  final _clock=Stopwatch()..start();
  int _previous=0;
  RawDatagramSocket? _vmc;
  Timer? _vmcStatus;
  final _vmcSignals=<String,(double,int)>{};
  Map<int,(double,double)> _vmcValues={};
  int _vmcEpoch=0;
  bool _vmcStarting=false;
  String? vmcError;
  String _vmcPortText='${NijiVmc676.port}';
  String get vmcPortText=>_vmcPortText;
  int? get vmcPort=>NijiVmc676.parsePort(_vmcPortText);
  void setVmcPortText(String value){
    if(_closed||vmcStarting||vmcRunning||value==_vmcPortText)return;
    _vmcPortText=value;vmcError=null;notifyListeners();
  }
  late final embedded696=NijiEmbedded696((){if(!_closed){_dirty=true;notifyListeners();}});
  String embeddedDevice696='0';
  bool embeddedFlip696=false;
  List<NijiCamera698>? cameraList698;
  bool cameraLoading698=false;
  String? cameraError698;
  NijiCamera698? get selectedCamera698{
    for(final camera in cameraList698??const <NijiCamera698>[]){if('${camera.index}'==embeddedDevice696)return camera;}return null;
  }
  int? get embeddedIndex696=>selectedCamera698?.index;
  bool get trackingActive696=>vmcRunning||vmcStarting||embedded696.active;
  Map<String,double> get trackingSignals696=>{...vmcSignals,...embedded696.signals};
  void setEmbeddedDevice696(String s){if(_closed||trackingActive696||cameraLoading698)return;embeddedDevice696=s;notifyListeners();}
  void setEmbeddedFlip696(bool v){if(_closed||trackingActive696)return;embeddedFlip696=v;notifyListeners();}
  Future<void> refreshCameras698()async{
    if(_closed||trackingActive696||cameraLoading698)return;
    final previous=selectedCamera698;
    cameraLoading698=true;cameraError698=null;notifyListeners();
    try{
      final cameras=await NijiEmbedded696.listCameras698();if(_closed)return;
      cameraList698=cameras;
      // Retain the exact previous index/name only; a hotplug reorder requires
      // explicit reselection instead of starting an unrelated device.
      if(previous!=null){embeddedDevice696=cameras.any((c)=>c.index==previous.index&&c.name==previous.name)?'${previous.index}':'';}
      else{embeddedDevice696=cameras.length==1?'${cameras.single.index}':'';}
    }catch(e){if(!_closed){cameraList698=null;embeddedDevice696='';cameraError698='$e';}}
    finally{cameraLoading698=false;if(!_closed)notifyListeners();}
  }
  Future<void> startEmbedded696()async{
    final selected=selectedCamera698;
    if(_closed||trackingActive696||cameraLoading698||selected==null||!_cameraAllowed701)return;
    reset();await embedded696.start(device:selected.index,flip:embeddedFlip696,expectedName698:selected.name);
  }
  void calibrateEmbedded698(){if(embedded696.calibrate698()){session.reset();_dirty=true;notifyListeners();}}
  void resetEmbeddedNeutral698(){embedded696.resetNeutral698();session.reset();_dirty=true;notifyListeners();}
  void stopEmbedded696(){embedded696.stop();_vmcValues={};session.reset();_dirty=true;if(!_closed)notifyListeners();}
  bool get vmcReceiving=>vmcRunning&&vmcSignals.isNotEmpty;
  bool get vmcRunning=>_vmc!=null;
  bool get vmcStarting=>_vmcStarting;
  Map<String,double> get vmcSignals=>{for(final e in _vmcSignals.entries)if(_clock.elapsedMilliseconds-e.value.$2<=500)e.key:e.value.$1};
  Future<void> startVmc()async{
    if(_closed||_vmcStarting||vmcRunning||embedded696.active)return;
    final port=vmcPort;if(port==null)return;
    final epoch=++_vmcEpoch;_vmcStarting=true;vmcError=null;notifyListeners();
    try{
      final socket=await RawDatagramSocket.bind(InternetAddress.loopbackIPv4,port,reuseAddress:false,reusePort:false);
      if(_closed||epoch!=_vmcEpoch){socket.close();return;}
      _vmc=socket;manual.clear();signals.clear();_eventKeys.clear();session.reset();_dirty=true;
      final accepted=session.sources.toSet();
      socket.listen((event){
        if(!identical(_vmc,socket)||_closed)return;
        if(event==RawSocketEvent.read){
          for(var i=0;i<32;i++){
            final packet=socket.receive();if(packet==null)break;
            try{for(final e in NijiVmc676.decode(packet.data).entries){if(accepted.contains(e.key))_vmcSignals[e.key]=(e.value,_clock.elapsedMilliseconds);}}on FormatException{/* drop malformed datagram atomically */}
          }
        }
      },onError:(Object e){if(identical(_vmc,socket)){vmcError='$e';stopVmc();}},onDone:(){if(identical(_vmc,socket))stopVmc();});
      _vmcStatus=Timer.periodic(const Duration(milliseconds:250),(_){if(!_closed){_vmcSignals.removeWhere((_,v)=>_clock.elapsedMilliseconds-v.$2>500);notifyListeners();}});
    }catch(e){if(!_closed&&epoch==_vmcEpoch){vmcError='$e';_vmc?.close();_vmc=null;_vmcStatus?.cancel();_vmcStatus=null;_vmcSignals.clear();}}
    finally{if(!_closed&&epoch==_vmcEpoch){_vmcStarting=false;notifyListeners();}}
  }
  void stopVmc({bool notify=true}){
    ++_vmcEpoch;_vmcStarting=false;final old=_vmc;_vmc=null;old?.close();_vmcStatus?.cancel();_vmcStatus=null;_vmcSignals.clear();_vmcValues={};session.reset();_dirty=true;
    if(notify&&!_closed)notifyListeners();
  }
  bool get closed=>_closed;
  static Future<NijiLive607> open(String path)async{
    final f=File(path);if(await f.length()>PuppetDocument.maxBytes)throw const FormatException('INPサイズ上限');
    final doc=PuppetDocument.parse(await f.readAsBytes()),source=NijiLive607._(doc);
    try{await source._load();return source;}catch(_){source.close();rethrow;}
  }
  Future<void> _load()async{
    final parts=doc.parts.where((p)=>p.mesh!=null&&p.raw['type']=='Part').toList();
    if(parts.isEmpty)throw const FormatException('描画可能なメッシュがありません');
    rig=NijiLiveRig641.validate(doc);
    if(doc.parts.any((p)=>(!['Node','Part','Mask'].contains(p.raw['type'])&&!NijiLiveRig641.deformers.contains(p.raw['type'])&&!NijiLiveRig641.metadata.contains(p.raw['type'])&&!puppetPlainPhysics637(p))||(p.raw['type']=='Mask'&&(p.mesh==null||PuppetComposite615.links(p.raw).isNotEmpty))))throw const FormatException('このモデルの特殊ノード・拘束は配信描画未対応です');
    // Do not silently stream an incorrectly composited character.
    for(final p in parts){final issue=PuppetComposite615.issue(doc,p);if(issue!=null)throw FormatException('${p.name}: $issue');
      // Advanced RGBA modes are available in the editor; upstream alpha and
      // multi-target parity are not established, so keep live normal-only.
      if(!puppetNormalBlend614(p.raw))throw const FormatException('特殊合成の実演は互換検証待ちです');
    }
    physics.validate();
    final initial=physics.evaluate(session.defaults(),0);
    if(initial.unsupported>0)throw FormatException('未対応モデルバインディング ${initial.unsupported}件。配信描画を開始できません');
    physics.reset();
    var budget=0;
    for(final index in parts.map((p)=>p.textureIndex).toSet()){
      if(index<0||index>=doc.textureCount)throw const FormatException('テクスチャなし');
      final bytes=doc.textures[index];
      if(doc.textureFormats[index]==1){final (w,h)=PuppetTga606.dimensions(bytes);budget+=w*h*4;if(budget>128*1024*1024)throw const FormatException('テクスチャ容量上限');final decoded=await Isolate.run(()=>PuppetTga606.decode(bytes));final done=Completer<ui.Image>();ui.decodeImageFromPixels(decoded.rgba,w,h,ui.PixelFormat.rgba8888,done.complete);images[index]=await done.future;}
      else{final buffer=await ui.ImmutableBuffer.fromUint8List(bytes);ui.ImageDescriptor? descriptor;ui.Codec? codec;try{descriptor=await ui.ImageDescriptor.encoded(buffer);final w=descriptor.width,h=descriptor.height;budget+=w*h*4;if(w<1||h<1||w>4096||h>4096||budget>128*1024*1024)throw const FormatException('テクスチャ容量上限');codec=await descriptor.instantiateCodec();images[index]=(await codec.getNextFrame()).image;}finally{codec?.dispose();descriptor?.dispose();buffer.dispose();}}
    }
  }
  void applyTracking680(PuppetDocument candidate){
    if(_closed||vmcStarting)throw StateError('Tracking session unavailable');
    final restart=vmcRunning;
    if(restart)stopVmc(notify:false);
    session=NijiSession607(candidate);reset();
    if(restart)unawaited(startVmc());
  }
  Future<void> editTracking680(BuildContext context)async{
    if(_closed||vmcStarting)return;
    final previous=session;
    final candidate=await showNijiTrackingEditor680(context,previous.document,live:true,drivenIds:{for(final i in physics.drivenParameters)if(doc.parameters[i]['uuid'] is int)doc.parameters[i]['uuid'] as int},readSignals:()=>{...signals,...trackingSignals696});
    if(candidate!=null&&!_closed&&!vmcStarting&&identical(previous,session))applyTracking680(candidate);
  }
  void setParameter(int i,(double,double) v){if(_closed||trackingActive696||physics.drivenParameters.contains(i))return;manual[i]=v;_dirty=true;notifyListeners();}
  void setSignal(String key,double value){if(_closed||trackingActive696)return;signals[key]=value;manual.clear();_dirty=true;notifyListeners();}
  void reset(){if(_closed)return;_eventKeys.clear();signals.clear();manual.clear();_vmcSignals.clear();embedded696.clear();_vmcValues={};session.reset();physics.reset();_previous=0;_dirty=true;notifyListeners();}
  Map<int,(double,double)> get values=>{...session.defaults(),if(trackingActive696||signals.isNotEmpty||session.continuousBindings)..._vmcValues,...manual};
  Future<Uint8List> frame()async{
    if(_closed||_busy)throw StateError('実演ソース停止中または処理中');
    // Unchanged poses may reuse a frame only when no physics is running.
    // A stationary anchor still has moving pendulum/spring state.
    if(!_dirty&&!trackingActive696&&signals.isEmpty&&!physics.continuous&&!session.continuousBindings&&_last!=null)return _last!;
    _busy=true;_dirty=false;
    try{
      final now=_clock.elapsedMicroseconds,dt=_previous==0?0.033:(now-_previous)/1000000;_previous=now;
      final values={...session.evaluate({...signals,...trackingSignals696},dt,events:_eventKeys,time:now/1000000),...manual};if(trackingActive696||signals.isNotEmpty||session.continuousBindings)_vmcValues=values;final pose=physics.evaluate(values,now);if(pose.unsupported>0)throw FormatException('未対応モデルバインディング ${pose.unsupported}件');
      final recorder=ui.PictureRecorder();paintPuppetLive607(Canvas(recorder),const Size(768,432),pose.document,doc,images);
      final picture=recorder.endRecording();final ui.Image image;try{image=await picture.toImage(768,432);}finally{picture.dispose();}
      try{final bytes=await image.toByteData(format:ui.ImageByteFormat.rawStraightRgba);if(bytes==null)throw StateError('実演画像取得失敗');return _last=bytes.buffer.asUint8List(bytes.offsetInBytes,bytes.lengthInBytes);}finally{image.dispose();}
    }finally{_busy=false;if(_closed)_release();}
  }
  void _release(){for(final i in images.values){i.dispose();}images.clear();_last=null;}
  void close(){if(_closed)return;_closed=true;WidgetsBinding.instance.removeObserver(this);embedded696.close();stopVmc(notify:false);if(!_busy)_release();notifyListeners();}
  @override void dispose(){close();super.dispose();}
}

Future<void> showNijiLiveControls607(BuildContext context,NijiLive607 source)async{try{await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.7b78ee41bbb740fb')),content:SizedBox(width:420,height:420,child:ListenableBuilder(listenable:source,builder:(context,_){if(source.closed)return  Text(avsMessage822(context,'gui.9dda45542ee0ee2d'));final values=source.values;return ListView(children:[const Text('Tracking'),const Text('VMC Receiver'),TextButton.icon(onPressed:source.vmcStarting?null:()=>source.editTracking680(context),icon:const Icon(Icons.settings),label:const Text('Tracking')),const Text('Address: 127.0.0.1 (UDP)'),TextFormField(key:const ValueKey('niji-vmc-port'),initialValue:source.vmcPortText,enabled:!source.vmcRunning&&!source.vmcStarting&&!source.embedded696.active,keyboardType:TextInputType.number,decoration:InputDecoration(labelText:'Port',errorText:source.vmcPort==null?'1–65535':null),onChanged:source.setVmcPortText),Text(source.vmcReceiving?'Receiving: ${source.vmcSignals.length} mapped signals':source.vmcRunning?'Waiting for mapped signals':source.vmcStarting?'Starting…':'Stopped'),if(source.vmcError!=null)Text(source.vmcError!),TextButton(onPressed:source.vmcStarting||source.embedded696.active?null:source.vmcRunning?()=>source.stopVmc():source.vmcPort==null?null:()=>source.startVmc(),child:Text(source.vmcRunning?'Stop':'Start')), Text(avsMessage822(context,'gui.03dd33855db651df')),const Divider(),_EmbeddedControls696(source:source),const Divider(),Text('Rig: ${source.rig.grids} Grid / ${source.rig.paths} Path / ${source.rig.bones} baked-rig bones'),Text('Physics: ${source.physics.activeCount} drivers (${source.physics.session.pathCount690} Path) / ${source.physics.session.layerCount} stages'),if(source.physics.continuous) Text(avsMessage822(context,'gui.932d3f2c9a408604')),Text(avsFormat822(context,'format.9a19f7fec70d15ec',{'v1': (source.session.bindings.length).toString(), 'v2': (source.session.compoundCount).toString(), 'v3': (source.session.animations.length).toString()})),if(source.session.compoundCount>0)const Text('Compound Binding: Weighted Sum / Weighted Multiply / Ordered'),if(source.session.eventSources.isNotEmpty)_NijiEventControls679(source:source),if(source.session.expressionSources.isNotEmpty)...[const Text('Expression Binding'),for(final b in source.session.expressionSources)Text('${b['expression']}',maxLines:3,overflow:TextOverflow.ellipsis)],if(source.session.unsupportedBindings>0)Text(avsFormat822(context,'format.c9cc0372035e41f9',{'v1': (source.session.unsupportedBindings).toString()})),for(final warning in source.session.warnings)Text(warning),TextButton(onPressed:source.reset,child: Text(avsMessage822(context,'gui.977a356aa37fc207'))),for(final e in values.entries)Builder(builder:(_){final p=source.doc.parameters[e.key],x=PuppetAxis606.read(p,0),y=p['is_vec2']==true?PuppetAxis606.read(p,1):null;if(source.physics.drivenParameters.contains(e.key))return ListTile(dense:true,contentPadding:EdgeInsets.zero,title:Text('${p['name']??'Parameter'}'),subtitle: Text(avsMessage822(context,'gui.157f3b59ba01e11b')),trailing:const Icon(Icons.lock_outline,size:16));return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('${p['name']??'Parameter'}'),Slider(value:e.value.$1,onChanged:source.trackingActive696?null:(v)=>source.setParameter(e.key,(v,e.value.$2)),label:x.value(e.value.$1).toStringAsFixed(2)),if(y!=null)Slider(value:e.value.$2,onChanged:source.trackingActive696?null:(v)=>source.setParameter(e.key,(e.value.$1,v)),label:y.value(e.value.$2).toStringAsFixed(2))]);}),if(source.session.sources.isNotEmpty)const Divider(),for(final key in source.session.sources.where((k)=>!source.session.ratioKeys.contains(k)))Text('$key: ${source.trackingSignals696[key]?.toStringAsFixed(3)??"—"}'),for(final key in source.session.ratioKeys)Builder(builder:(_){final b=source.session.ratioSources.firstWhere((b)=>'${b['sourceType']}:${b['sourceName']}'==key),range=b['inRange'];if(range is! List||range.length!=2||range[0] is! num||range[1] is! num)return const SizedBox.shrink();final a=(range[0] as num).toDouble(),z=(range[1] as num).toDouble();if(!a.isFinite||!z.isFinite||a==z)return const SizedBox.shrink();final lo=a<z?a:z,hi=a<z?z:a;return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(key),Slider(min:lo,max:hi,value:(source.trackingSignals696[key]??source.signals[key]??a).clamp(lo,hi).toDouble(),onChanged:source.trackingActive696?null:(v)=>source.setSignal(key,v))]);})]);})),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.603bc62f3f34e958')))])); }finally{source.clearEventKeys();}}

/// Scope key handling to the explicit event control, not port/text fields.
class _NijiEventControls679 extends StatefulWidget {
  const _NijiEventControls679({required this.source});
  final NijiLive607 source;
  @override State<_NijiEventControls679> createState()=>_NijiEventControls679State();
}
class _NijiEventControls679State extends State<_NijiEventControls679> {
  final _focus=FocusNode();
  final _keyboard=<String>{};
  final _pointers=<int,String>{};
  void _sync(String key)=>widget.source.setEventKey(key,_keyboard.contains(key)||_pointers.containsValue(key));
  void _release(int pointer){final key=_pointers.remove(pointer);if(key!=null)_sync(key);}
  @override void dispose(){final source=widget.source;_focus.dispose();scheduleMicrotask(source.clearEventKeys);super.dispose();}
  @override Widget build(BuildContext context)=>Focus(focusNode:_focus,onFocusChange:(focused){if(!focused){final keys=_keyboard.toList();_keyboard.clear();for(final key in keys){_sync(key);}}},onKeyEvent:(_,event){
    final key=event.logicalKey.keyLabel.toUpperCase();if(!widget.source.session.eventKeys.contains(key))return KeyEventResult.ignored;
    if(event is KeyDownEvent)_keyboard.add(key);else if(event is KeyUpEvent)_keyboard.remove(key);_sync(key);return KeyEventResult.handled;
  },child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    const Text('Event Binding'),TextButton(onPressed:()=>_focus.requestFocus(),child:const Text('KeyPress (A–Z)')),
    Wrap(spacing:6,runSpacing:6,children:[for(final key in widget.source.session.eventKeys)Listener(onPointerDown:(e){_pointers[e.pointer]=key;_sync(key);},onPointerUp:(e)=>_release(e.pointer),onPointerCancel:(e)=>_release(e.pointer),child:Chip(label:Text(key),backgroundColor:widget.source._eventKeys.contains(key)?Theme.of(context).colorScheme.primaryContainer:null))]),
     Text(avsMessage822(context,'gui.f9fca8eab11ed360'))
  ]));
}

/// The same Tracking panel owns both adapters. No camera starts automatically.
class _EmbeddedControls696 extends StatelessWidget {
  const _EmbeddedControls696({required this.source});
  final NijiLive607 source;
  @override Widget build(BuildContext context){
    final tracker=source.embedded696;
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Embedded nijitrack'),
      if(!NijiEmbedded696.supported) Text(avsMessage822(context,'gui.81fa2d5a58eb4ba3'))else ...[
        Row(children:[Expanded(child:DropdownButton<int>(isExpanded:true,value:source.embeddedIndex696,hint:const Text('Camera'),items:[for(final c in source.cameraList698??const <NijiCamera698>[])DropdownMenuItem(value:c.index,child:Text('${c.index}: ${c.name}',overflow:TextOverflow.ellipsis))],onChanged:source.trackingActive696||source.cameraLoading698?null:(v){if(v!=null)source.setEmbeddedDevice696('$v');})),IconButton(tooltip:'Refresh cameras',icon:const Icon(Icons.refresh),onPressed:source.trackingActive696||source.cameraLoading698||NijiEmbedded696.installing697?null:()async{
          if(nijiTrackerSetupSupported697&&!await NijiEmbedded696.sdkPresent697()){
            if(!context.mounted||!await setupNijiTracker697(context))return;
          }
          if(context.mounted&&!source.closed)await source.refreshCameras698();
        })]),
        if(source.cameraLoading698)const LinearProgressIndicator(),
        if(source.cameraError698!=null)Text(source.cameraError698!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
        if(source.cameraList698?.isEmpty==true)const Text('No cameras found'),
        CheckboxListTile(dense:true,contentPadding:EdgeInsets.zero,title:const Text('Flip'),value:source.embeddedFlip696,onChanged:source.trackingActive696?null:(v)=>source.setEmbeddedFlip696(v??false)),
        Text(tracker.stopping?'Stopping…':tracker.receiving?'Receiving: ${tracker.signals.length} signals':tracker.active?(tracker.ready?'Waiting for face':'Starting…'):'Stopped'),
        if(tracker.active&&!tracker.stopping&&tracker.backend706!=null)Text('Inference delegate: ${tracker.backend706}'),
        if(tracker.error!=null)Text(tracker.error!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
        TextButton.icon(icon:Icon(tracker.active?Icons.stop:Icons.videocam_outlined),label:Text(tracker.active?'Stop':'Start'),onPressed:tracker.stopping?null:tracker.active?source.stopEmbedded696:source.trackingActive696||source.cameraLoading698||NijiEmbedded696.installing697||(source.cameraList698!=null&&source.embeddedIndex696==null)?null:()async{
          if(nijiTrackerSetupSupported697&&!await NijiEmbedded696.sdkPresent697()){
            if(!context.mounted||!await setupNijiTracker697(context))return;
          }
          if(!context.mounted||source.closed)return;
          if(source.cameraList698==null){await source.refreshCameras698();return;}
          await source.startEmbedded696();
        }),
        if(tracker.active&&!tracker.stopping&&tracker.previewAvailable699)NijiPreview699(key:ObjectKey(tracker),tracker:tracker),
        if(tracker.active&&tracker.ready&&!tracker.previewAvailable699) Text(avsMessage822(context,'gui.f7be7aaa7316179e')),
        if(tracker.active)...[
          Row(children:[Expanded(child:TextButton(onPressed:tracker.receiving?source.calibrateEmbedded698:null,child:const Text('Calibrate head'))),Expanded(child:TextButton(onPressed:tracker.calibrated698?source.resetEmbeddedNeutral698:null,child:const Text('Reset calibration')))]),
          if(tracker.calibrated698)const Text('Head neutral offset • session only'),
        ],
        if(nijiTrackerSetupSupported697)ListenableBuilder(listenable:environmentTasks,builder:(context,_){final state=environmentTasks.state(nijiTrackerEnvironment697);return state==null?const SizedBox.shrink():Text(state.message);}),
         Text(avsMessage822(context,'gui.e5e915b66f7d2c18')),
      ],
    ]);
  }
}
