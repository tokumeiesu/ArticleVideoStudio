import 'avs_language822.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'youtube_studio_guide.dart';
import 'platform/native_library.dart' as platform;

const youtubeStudioUrl='https://www.youtube.com/livestreaming';
const youtubeRtmpsEndpoint='rtmps://a.rtmps.youtube.com:443/live2/';
// Port of Foundation StudioLiveKeyContractL39u3d9. Opaque key only; no URL.
String? normalizeYouTubeKey(String? value){
  final key=value?.trim()??'';
  return key.length>=8&&key.length<=256&&!RegExp(r'[^a-zA-Z0-9_-]').hasMatch(key)?key:null;
}
bool looksLikeCopiedYouTubeKey(String? value){
  final key=normalizeYouTubeKey(value);if(key==null)return false;
  final groups=key.split('-');return groups.length>=4&&groups.length<=6&&groups.every((g)=>g.length==4&&!RegExp(r'[^a-zA-Z0-9]').hasMatch(g));
}
// Encoder destination is ephemeral; never store or log its result.
String youtubeDestination(String value){final key=normalizeYouTubeKey(value);if(key==null)throw const FormatException('ストリームキーの形式を確認してください');return '$youtubeRtmpsEndpoint$key';}
const youtubeProfiles=<int,String>{360:'360p / 640 × 360',480:'480p / 854 × 480',720:'720p / 1280 × 720',1080:'1080p / 1920 × 1080'};

/// Workspace-owned ephemeral data, deliberately not part of Core or project JSON.
class YouTubeSetupSession extends ChangeNotifier {
  final keyController=TextEditingController();
  final bitrateController=TextEditingController(text:'8000');
  bool _confirmed=false,_autoStudioRequested=false;int _revision=0;String _previous='';
  int height=720,bitrate=8000;
  YouTubeSetupSession(){keyController.addListener(_changed);}
  int get revision=>_revision;
  bool get valid=>normalizeYouTubeKey(keyController.text)!=null;
  bool get confirmed=>_confirmed;
  bool get ready=>valid&&confirmed&&youtubeProfiles.containsKey(height)&&bitrate>=400&&bitrate<=50000;
  void _changed(){if(_previous==keyController.text)return;_previous=keyController.text;_confirmed=false;_revision++;notifyListeners();}
  void confirm(bool value){_confirmed=value&&valid;notifyListeners();}
  void setProfile(int value){if(youtubeProfiles.containsKey(value)){height=value;notifyListeners();}}
  void setBitrate(int value){bitrate=value;notifyListeners();}
  bool claimAutoStudio(){if(_autoStudioRequested||valid)return false;_autoStudioRequested=true;return true;}
  void reset(){_autoStudioRequested=false;_revision++;_confirmed=false;keyController.clear();height=720;bitrate=8000;bitrateController.text='8000';notifyListeners();}
  @override void dispose(){keyController.removeListener(_changed);keyController.dispose();bitrateController.dispose();super.dispose();}
}
Future<bool> _openStudio() async {
  try { if(await const MethodChannel('avs.youtube.studio').invokeMethod<bool>('openAdjacent')==true)return true; } on MissingPluginException { /* target does not expose adjacent launch */ } on PlatformException { /* external browser fallback */ }
  return launchUrl(Uri.parse(youtubeStudioUrl),mode:LaunchMode.externalApplication);
}
Future<String?> _clipboardText() async =>(await Clipboard.getData(Clipboard.kTextPlain))?.text;

class YouTubeSetupPanel extends StatefulWidget {
  const YouTubeSetupPanel({super.key,required this.session,this.openStudio=_openStudio,this.readClipboard=_clipboardText,this.onStart});
  final YouTubeSetupSession session;
  final Future<bool> Function() openStudio;
  final Future<String?> Function() readClipboard;
  final VoidCallback? onStart;
  @override State<YouTubeSetupPanel> createState()=>_YouTubeSetupPanelState();
}
class _YouTubeSetupPanelState extends State<YouTubeSetupPanel> with WidgetsBindingObserver {
  bool autoPaste=false,_armed=false,_left=false,_launching=false,_reading=false;
  int _epoch=0,_launchRevision=0;
  String? _baseline;
  final _returnWindow=Stopwatch();
  String _hint='';
  YouTubeSetupSession get session=>widget.session;
  @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);
    if(platform.studioAdjacentLaunchSupported)WidgetsBinding.instance.addPostFrameCallback((_){
      if(mounted&&WidgetsBinding.instance.lifecycleState==AppLifecycleState.resumed&&session.claimAutoStudio())unawaited(_open());
    });
  }
  void _cancel(){_epoch++;_armed=false;_left=false;_baseline=null;_returnWindow.stop();_returnWindow.reset();}
  @override void dispose(){WidgetsBinding.instance.removeObserver(this);_cancel();super.dispose();}
  @override void didChangeAppLifecycleState(AppLifecycleState state){
    if(!_armed)return;
    if(state==AppLifecycleState.inactive||state==AppLifecycleState.hidden||state==AppLifecycleState.paused){_left=true;}
    if(state==AppLifecycleState.resumed&&_left&&!_launching){unawaited(_autoRead());}
  }
  Future<void> _open() async {
    if(_launching||_reading)return;_cancel();final token=_epoch;
    setState((){_launching=true;_hint='';});
    try{
      if(autoPaste){
        // Explicit opt-in, one baseline read before opening. Never poll in background.
        try{final text=await widget.readClipboard();if(!mounted||token!=_epoch)return;_baseline=looksLikeCopiedYouTubeKey(text)?normalizeYouTubeKey(text):null;_launchRevision=session.revision;_armed=true;_returnWindow.start();}catch(_){_armed=false;}
      }
      if(!mounted||token!=_epoch)return;
      final opened=await widget.openStudio();if(!mounted||token!=_epoch)return;
      if(!opened){_cancel();setState(()=>_hint='YouTube Studio を開けませんでした。ブラウザーで開いてください。');}
    }catch(_){if(mounted&&token==_epoch){_cancel();setState(()=>_hint='YouTube Studio を開けませんでした。');}}
    finally{if(mounted){setState(()=>_launching=false);if(_armed&&_left&&WidgetsBinding.instance.lifecycleState==AppLifecycleState.resumed){unawaited(_autoRead());}}}
  }
  Future<void> _autoRead() async {
    if(!_armed||_reading||!autoPaste)return;
    if(_returnWindow.elapsed>const Duration(minutes:5)||_launchRevision!=session.revision){_cancel();return;}
    final baseline=_baseline,revision=_launchRevision;_cancel();final token=_epoch;
    setState(()=>_reading=true);
    try{
      final text=await widget.readClipboard();
      if(!mounted||token!=_epoch||!autoPaste||revision!=session.revision)return;
      if(normalizeYouTubeKey(text)!=baseline&&looksLikeCopiedYouTubeKey(text)){
        session.keyController.text=normalizeYouTubeKey(text)!;
        session.confirm(false);setState(()=>_hint='コピーしたキー候補を反映しました。配信先・公開範囲を確認してください。');
      }else{setState(()=>_hint='新しいキーを確認できませんでした。貼り付けボタンを使用してください。');}
    }catch(_){if(mounted&&token==_epoch)setState(()=>_hint='自動反映できません。手動で貼り付けてください。');}
    finally{if(mounted)setState(()=>_reading=false);}
  }
  Future<void> _paste() async {
    if(_reading||_launching)return;_cancel();final token=_epoch,revision=session.revision;setState(()=>_reading=true);
    try{final key=normalizeYouTubeKey(await widget.readClipboard());if(!mounted||token!=_epoch||revision!=session.revision)return;
      if(key==null){setState(()=>_hint='キーのみをコピーしてください（URLは不可）。');return;}
      session.keyController.text=key;session.confirm(false);setState(()=>_hint='キーを入力しました（非表示）。');
    }catch(_){if(mounted&&token==_epoch)setState(()=>_hint='貼り付けできません。キー欄に直接入力してください。');}
    finally{if(mounted)setState(()=>_reading=false);}
  }
  @override Widget build(BuildContext context)=>ListenableBuilder(listenable:session,builder:(context,_)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    FilledButton.icon(onPressed:_launching||_reading?null:_open,icon:const Icon(Icons.open_in_new),label: Text(avsMessage822(context,'gui.1541183076032669'))),
    Card.filled(child:Padding(padding:const EdgeInsets.all(8),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Text(avsMessage822(context,'gui.5f506e80aa4a13cd'),style:Theme.of(context).textTheme.titleSmall),
      const SizedBox(height:8),const YouTubeStudioGuide(),
      const SizedBox(height:8), Text(avsMessage822(context,'gui.5e6a40d33e448c09')),
       Text(avsMessage822(context,'gui.9eecc3d8f06d5a68')),
      TextButton.icon(onPressed:()=>showDialog<void>(context:context,builder:(dialogContext)=>Dialog(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:720),child:SingleChildScrollView(child:Padding(padding:const EdgeInsets.all(12),child:Column(mainAxisSize:MainAxisSize.min,children:[const YouTubeStudioGuide(),TextButton(onPressed:()=>Navigator.of(dialogContext).pop(),child: Text(avsMessage822(context,'gui.603bc62f3f34e958')))])))))),icon:const Icon(Icons.zoom_in),label: Text(avsMessage822(context,'gui.264c184894e8895c'))),
    ]))),
    CheckboxListTile(contentPadding:EdgeInsets.zero,value:autoPaste,onChanged:_launching||_reading?null:(v)=>setState((){_cancel();autoPaste=v??false;}),title: Text(avsMessage822(context,'gui.cfee762df72881ed')),subtitle: Text(avsMessage822(context,'gui.6a0ad6617c1f4c0b')),controlAffinity:ListTileControlAffinity.leading),
    TextField(controller:session.keyController,obscureText:true,enableSuggestions:false,autocorrect:false,enableIMEPersonalizedLearning:false,maxLength:256,maxLengthEnforcement:MaxLengthEnforcement.none,decoration: InputDecoration(labelText:avsMessage822(context,'gui.35ec7604ff20a5a8'),counterText:'',filled:true,border:OutlineInputBorder(borderSide:BorderSide.none)),onChanged:(_){_cancel();setState(()=>_hint='');}),
    const SizedBox(height:6),OutlinedButton.icon(onPressed:_reading||_launching?null:_paste,icon:const Icon(Icons.content_paste),label: Text(avsMessage822(context,'gui.540b4fc91e4aef39'))),
    Text(session.valid?avsMessage822(context,'gui.7d264713e1d24d79'):avsMessage822(context,'gui.1dc7b95483556264')),
    if(_hint.isNotEmpty)Text(_hint),
    CheckboxListTile(contentPadding:EdgeInsets.zero,value:session.confirmed,onChanged:session.valid?(v)=>session.confirm(v??false):null,title: Text(avsMessage822(context,'gui.d1c3be429cd3eaaa')),controlAffinity:ListTileControlAffinity.leading),
    Text(avsMessage822(context,'gui.4c5dca10c32b62c7'),style:Theme.of(context).textTheme.labelLarge),
    DropdownButton<int>(isExpanded:true,value:session.height,items:[for(final e in youtubeProfiles.entries)DropdownMenuItem(value:e.key,child:Text(e.value))],onChanged:(v){if(v!=null)session.setProfile(v);}),
    TextFormField(key:const ValueKey('youtube-bitrate'),controller:session.bitrateController,keyboardType:TextInputType.number,inputFormatters:[FilteringTextInputFormatter.digitsOnly,LengthLimitingTextInputFormatter(5)],decoration:InputDecoration(labelText:avsMessage822(context,'gui.f55841a8c14d35e0'),errorText:session.bitrate<400||session.bitrate>50000?avsMessage822(context,'gui.bf35889bb45f7f82'):null,filled:true,border:const OutlineInputBorder(borderSide:BorderSide.none)),onChanged:(v)=>session.setBitrate(int.tryParse(v)??0)),
    const SizedBox(height:8),Text(widget.onStart==null?avsMessage822(context,'gui.a76caa0543c984a8'):avsMessage822(context,'gui.dccac7483b298b70')),
    const SizedBox(height:8),FilledButton(onPressed:session.ready?widget.onStart:null,child:Text(widget.onStart==null?avsMessage822(context,'gui.95b206d8830fb775'):avsMessage822(context,'gui.fb8c7b5735c71e2c'))),
    Text(session.ready?avsMessage822(context,'gui.2a95ea2141154570'):avsMessage822(context,'gui.d3c2d799c8992e05')),
    TextButton(onPressed:(){_cancel();session.reset();setState(()=>_hint='');},child: Text(avsMessage822(context,'gui.dc05f95f27656c66'))),
     Text(avsMessage822(context,'gui.b8114f488faafc90')),
  ]));
}

