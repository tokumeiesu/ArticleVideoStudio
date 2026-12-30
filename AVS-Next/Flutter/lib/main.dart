import 'export_delivery946.dart' show publishedExportFiles946;
import 'caption_interchange942.dart' show captionSidecar943, withoutRootCaptionClips943, subtitleFile942;
import 'ai_docks.dart' show showAiEditSettings941;
import 'photo_graphic_canvas936.dart';
import 'photo_graphic930.dart';
import 'photo_advanced935.dart';
import 'edit_batch902.dart';
import 'subtitles436.dart' show renderSubtitle437,SubtitleStyle827;
import 'digest_caption_publish912.dart';
import 'digest_multi_captions921.dart';
import 'digest_intro_stage913.dart';
import 'digest_chapter_commit915.dart';
import 'digest_heading_publish916.dart';
import 'intro_narration914.dart';
import 'transcript_highlights909.dart';
import 'narration_plan901.dart';
import 'caption_flow900.dart';
import 'timeline_markers843.dart';
import 'preview_range_model848.dart';
import 'timeline_preview_range848.dart';
import 'scene_key_track846.dart';
import 'scene_curve_editor851.dart';
import 'blender_mesh842.dart';
import 'jizura_live835.dart';
import 'jizura_preview829.dart';
import 'platform/project_storage.dart';
import 'responsive_file_picker590.dart';
import 'comfy_upstream_service479.dart';
import 'placement_paint.dart';
import 'timeline_media430.dart';
import 'material_context_menu.dart';
import 'environment_media.dart';
import 'environment_setup.dart';
import 'media_mp4_export.dart';
import 'media_import.dart';
import 'video_interpolation468.dart';
import 'media_progress456.dart';
import 'dart:convert';
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'photocraft_chrome.dart';
import 'photocraft_smart_contents.dart';
import 'photocraft_effect.dart';
import 'photocraft_tone.dart';
import 'photocraft_document_crop.dart';
import 'photo_layer_transform.dart';
import 'daw_tempo.dart';
import 'daw_chord_track.dart';
import 'workspace_profile.dart';
import 'expressive_theme.dart';
import 'workspace_contract.dart';
import 'dock_catalog819.dart';
import 'avs_language822.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'dock_tree.dart';
import 'music_docks.dart' show MusicTransportToolbar,MusicMixerToolbar584;
import 'wide_dock_toolbar.dart';
import 'midi_docks.dart' show PianoRollDock,PianoRollChrome;
import 'midi_clip585.dart';
import 'vocal_queue586.dart';
import 'dock_identity.dart';
import 'floating_docks.dart';
import 'hierarchy_drag.dart';
import 'hierarchy_dock.dart';
import 'folder_asset_catalog.dart';
import 'pool_actions.dart';
import 'pool_import454.dart';
import 'media_cancel455.dart';
import 'media_source_dock.dart';
import 'live_capture.dart';
import 'platform/web_capture_adapter.dart';
import 'live_output.dart';
import 'live_recording.dart';
import 'platform/live_encoder.dart';
import 'live_timeline_output.dart';
import 'platform/capture_adapter.dart';
import 'youtube_setup.dart';
import 'project_transport.dart';
import 'audio_preview.dart';
import 'daw_live_plugin.dart';
import 'daw_bus_stages.dart';
import 'daw_timeline_instrument.dart';
import 'audio_jobs.dart';
import 'vector_editor.dart';
import 'material_creation_dock.dart';
import 'mesh_editor.dart';
import 'mesh_obj.dart';
import 'mesh_gltf.dart';
import 'gltf_action_bank867.dart';
import 'gltf_nla868.dart';
import 'image_canvas.dart';
import 'raster_bindings.dart';
import 'puppet_bindings.dart';
import 'niji_live607.dart';
import 'modeling_docks.dart';
import 'modeling_chrome.dart';
import 'modeling_scene.dart';
import 'raster_docks.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'workspace_shortcuts.dart';
import 'package:flutter/rendering.dart' show RenderBox;
import 'package:file_selector/file_selector.dart';
import 'platform/native_library.dart' show applicationDataRoot, mediaFfmpegCandidates, mediaAppleDirectSupported, mediaNativeVideoTransport, mediaMp4Transport, photoPrivateExport538, captureWindowPicker538, captureMonitorAudio538, captureSystemPicker538, captureSelfOnly538, captureNativeAppAudio538, captureMobileWebAudio538;
import 'core.dart';
import 'project_session.dart';
import 'project_edits.dart';
import 'project_transfer.dart';
import 'dock_host.dart';
import 'production_jobs.dart';
import 'speech_production.dart';
import 'ai_production.dart';
import 'reference_media.dart';
import 'generation_analysis.dart';
import 'music_generation463.dart';
import 'dock_transfer.dart';
import 'dock_services.dart';
import 'external_relay_dock.dart';
import 'play_view_dock.dart';
import 'gpu_frame.dart';
import 'export_progress.dart';
import 'digest_export_range917.dart';
import 'digest_export_controls917.dart';
import 'digest_isolation918.dart';
import 'digest_sidecar919.dart';
import 'digest_sidecar_controls919.dart';
import 'timeline_gesture.dart';
import 'timeline_folder_rows.dart';
import 'timeline_keys.dart';
import 'timeline_key_editor.dart';
import 'timeline_dock_controls.dart';


void main() { WidgetsFlutterBinding.ensureInitialized(); runApp(const AvsApp()); unawaited(comfyUpstream479.start()); }
typedef AvsSettings822=Future<void> Function(BuildContext,ProductionJobs);
typedef AvsProjectDirectoryResolver822=Future<ResolvedProjectDirectory> Function({bool create});
class AvsApp extends StatefulWidget {
  const AvsApp({super.key,this.appearanceFile,this.homeBuilder,this.defaultProjectDirectory,this.pickProjectDirectory});
  final Future<File> Function()? appearanceFile;
  final Widget Function(AvsSettings822)? homeBuilder;
  final Future<Directory> Function()? defaultProjectDirectory;
  final Future<String?> Function(String? initialDirectory)? pickProjectDirectory;
  @override State<AvsApp> createState()=>_AvsAppState();
}
class _AvsAppState extends State<AvsApp>{
  int seed=2;
  ThemeMode mode=ThemeMode.system;
  AvsLanguage822 language=AvsLanguage822.system;
  String? projectDirectory;
  bool changed=false;
  late final Future<void> appearanceLoaded;
  Future<void> writes=Future.value();
  Future<File> preference()async=>widget.appearanceFile==null?File('${(await applicationDataRoot()).path}/appearance.json'):widget.appearanceFile!();
  Future<ResolvedProjectDirectory> _resolveWorkspaceProjectDir({bool create=false})async{
    final custom=projectDirectory;
    if(custom==null&&widget.defaultProjectDirectory!=null){
      final dir=await widget.defaultProjectDirectory!();
      if(create)await dir.create(recursive:true);
      return (directory:dir,usedFallback:false);
    }
    if(create)return ensureProjectDirectory(custom);
    return (directory:await resolveProjectDirectory(custom),usedFallback:false);
  }
  @override void initState(){super.initState();appearanceLoaded=restore();}
  Future<void> restore()async{
    try{
      final f=await preference();if(!await f.exists())return;
      final data=jsonDecode(await f.readAsString());
      if(mounted&&!changed&&data is Map){
        final n=data['seed'],m=data['mode'];
        final savedDir=normalizeProjectDirectory(data['projectDirectory']);
        setState((){
          if(n is int&&n>=0&&n<avsThemeSeeds.length)seed=n;
          if(m is int&&m>=0&&m<ThemeMode.values.length)mode=ThemeMode.values[m];
          language=AvsLanguage822.parse(data['language']);
          projectDirectory=savedDir!=null&&isAbsoluteProjectDirectory(savedDir)?savedDir:null;
        });
      }
    }catch(e){debugPrint('Appearance restore: $e');}
  }
  void apply({int? newSeed,ThemeMode? newMode,AvsLanguage822? newLanguage,String? newProjectDirectory,bool clearProjectDirectory=false}){
    changed=true;
    setState((){
      seed=newSeed??seed;
      mode=newMode??mode;
      language=newLanguage??language;
      if(clearProjectDirectory){projectDirectory=null;}
      else if(newProjectDirectory!=null){
        final normalized=normalizeProjectDirectory(newProjectDirectory);
        if(normalized!=null&&isAbsoluteProjectDirectory(normalized))projectDirectory=normalized;
      }
    });
    final snapshot=<String,dynamic>{
      'seed':seed,
      'mode':mode.index,
      'language':language.id,
      if(projectDirectory!=null)'projectDirectory':projectDirectory,
    };
    writes=writes.then((_)async{
      final f=await preference();await f.parent.create(recursive:true);
      await f.writeAsString(jsonEncode(snapshot),flush:true);
    }).catchError((Object e){debugPrint('Appearance save: $e');});
  }
  Future<String?> _askProjectDirectoryPath(BuildContext ctx,String initial,{String? note})=>showDialog<String>(
    context:ctx,
    builder:(_)=>_ProjectDirectoryPathDialog(initial:initial,note:note),
  );
  Future<void> settings(BuildContext context,ProductionJobs jobs)async{
    await appearanceLoaded;if(!context.mounted)return;
    String shownDirPath=projectDirectory??'Documents/AVS';
    bool dirFallback=false;
    String? dirError;
    bool dirBusy=false;
    bool dirResolvedOnce=projectDirectory!=null;
    bool dirEdited=false;
    Future<void> commitDir(BuildContext ctx,StateSetter update,String raw)async{
      final normalized=normalizeProjectDirectory(raw);
      if(normalized==null||!isAbsoluteProjectDirectory(normalized)){
        if(ctx.mounted)update(()=>dirError=avsMessage822(ctx,'settings.projectDir.invalidPath'));
        return;
      }
      if(ctx.mounted)update((){dirBusy=true;dirError=null;});
      try{
        await Directory(normalized).create(recursive:true);
        if(!mounted)return;
        dirEdited=true;
        apply(newProjectDirectory:normalized);
        if(ctx.mounted)update((){shownDirPath=normalized;dirFallback=false;dirError=null;dirBusy=false;});
      }catch(e){
        if(ctx.mounted)update((){dirError=avsFormat822(ctx,'settings.projectDir.saveFailed',{'detail':'$e'});dirBusy=false;});
      }
    }
    Future<void> enterManualPath(BuildContext ctx,StateSetter update,{String? note})async{
      final entered=await _askProjectDirectoryPath(ctx,shownDirPath,note:note);
      if(entered==null||!ctx.mounted)return;
      await commitDir(ctx,update,entered);
    }
    Future<void> chooseDir(BuildContext ctx,StateSetter update)async{
      if(dirBusy)return;
      String? picked;
      var needsManual=false;
      String? notice;
      try{
        final picker=widget.pickProjectDirectory;
        final initial=isAbsoluteProjectDirectory(shownDirPath)?shownDirPath:null;
        picked=picker!=null?await picker(initial):await getDirectoryPath(initialDirectory:initial);
      }on UnsupportedError{needsManual=true;}
      catch(e){
        if(ctx.mounted)update(()=>dirError=avsFormat822(ctx,'settings.projectDir.saveFailed',{'detail':'$e'}));
        return;
      }
      if(!ctx.mounted)return;
      if(needsManual){await enterManualPath(ctx,update);return;}
      if(picked==null)return;
      if(isContentProjectUri(picked)){
        notice=avsMessage822(ctx,'settings.projectDir.contentUriUnsupported');
        update(()=>dirError=notice);
        await enterManualPath(ctx,update,note:notice);
        return;
      }
      await commitDir(ctx,update,picked);
    }
    Future<void> resetDir(BuildContext ctx,StateSetter update)async{
      if(dirBusy||projectDirectory==null)return;
      dirEdited=true;
      update((){dirBusy=true;dirError=null;});
      apply(clearProjectDirectory:true);
      try{
        final resolved=await _resolveWorkspaceProjectDir(create:false);
        if(ctx.mounted)update((){shownDirPath=resolved.directory.path;dirFallback=resolved.usedFallback;dirBusy=false;});
      }catch(_){
        if(ctx.mounted)update((){shownDirPath='Documents/AVS';dirFallback=false;dirBusy=false;});
      }
    }
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,update){
      if(!dirResolvedOnce){
        dirResolvedOnce=true;
        unawaited(_resolveWorkspaceProjectDir(create:false).then((resolved){
          if(!dirEdited&&ctx.mounted)update((){shownDirPath=resolved.directory.path;dirFallback=resolved.usedFallback;});
        }).catchError((Object _){/* Keep placeholder label until the user picks or saves a path. */}));
      }
      final t=AvsUi822.of(ctx).text;
      final scheme=Theme.of(ctx).colorScheme;
      return AlertDialog(title:Text(t('設定')),content:SizedBox(width:540,child:SingleChildScrollView(child:Column(
        crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
        Text(t('表示言語'),style:Theme.of(ctx).textTheme.titleMedium),
        DropdownButton<AvsLanguage822>(key:const ValueKey('avs-display-language'),value:language,isExpanded:true,items:[
          DropdownMenuItem(value:AvsLanguage822.system,child:Text(t('端末設定に合わせる'))),
           for(final choice in AvsLanguage822.values.skip(1))
             DropdownMenuItem(value:choice,child:Text(choice.displayName)),
        ],onChanged:(v){if(v!=null)update(()=>apply(newLanguage:v));}),
        const Divider(height:28),
        Text(avsMessage822(ctx,'settings.projectDir.title'),style:Theme.of(ctx).textTheme.titleMedium),
        const SizedBox(height:4),
        Text(avsMessage822(ctx,projectDirectory==null?'settings.projectDir.defaultNote':'settings.projectDir.customNote'),style:Theme.of(ctx).textTheme.bodySmall?.copyWith(color:scheme.onSurfaceVariant)),
        const SizedBox(height:8),
        Container(width:double.infinity,padding:const EdgeInsets.symmetric(horizontal:12,vertical:10),decoration:BoxDecoration(color:scheme.surfaceContainerHigh,borderRadius:BorderRadius.circular(10)),child:SelectableText(shownDirPath,key:const ValueKey('avs-project-dir-value'),style:Theme.of(ctx).textTheme.bodyMedium)),
        if(dirFallback)...[const SizedBox(height:6),Text(avsMessage822(ctx,'settings.projectDir.androidFallback'),style:Theme.of(ctx).textTheme.bodySmall?.copyWith(color:scheme.onSurfaceVariant))],
        if(dirError!=null)...[const SizedBox(height:6),Text(dirError!,style:Theme.of(ctx).textTheme.bodySmall?.copyWith(color:scheme.error))],
        const SizedBox(height:8),
        Wrap(spacing:8,runSpacing:8,children:[
          OutlinedButton.icon(key:const ValueKey('avs-project-dir-pick'),onPressed:dirBusy?null:()=>chooseDir(ctx,update),icon:const Icon(Icons.folder_open_outlined,size:18),label:Text(avsMessage822(ctx,'gui.2a88d3f9e76723ec'))),
          TextButton.icon(key:const ValueKey('avs-project-dir-manual'),onPressed:dirBusy?null:()=>enterManualPath(ctx,update),icon:const Icon(Icons.edit_outlined,size:18),label:Text(avsMessage822(ctx,'settings.projectDir.enterPath'))),
          TextButton.icon(key:const ValueKey('avs-project-dir-reset'),onPressed:dirBusy||projectDirectory==null?null:()=>resetDir(ctx,update),icon:const Icon(Icons.restart_alt,size:18),label:Text(avsMessage822(ctx,'gui.1ed472e5d8886ff4'))),
        ]),
        const Divider(height:28),
        ListTile(leading:const Icon(Icons.system_update_alt),title:Text(t('環境の導入・検証')),subtitle:Text(t('全機能共通の自動セットアップ')),trailing:const Icon(Icons.chevron_right),onTap:()=>showEnvironmentSetup(ctx,jobs:jobs)),
        const Divider(height:28),ListTile(leading:const Icon(Icons.smart_toy_outlined),title:const Text('AI'),onTap:()=>showAiEditSettings941(ctx)),
        const Divider(height:28),Text(t('テーマカラー')),const SizedBox(height:12),
        Wrap(spacing:12,runSpacing:8,children:[for(var i=0;i<avsThemeSeeds.length;i++)Semantics(button:true,selected:i==seed,label:t('テーマカラー')+' '+(i+1).toString(),
          child:InkWell(borderRadius:BorderRadius.circular(30),onTap:()=>update(()=>apply(newSeed:i)),child:AnimatedContainer(duration:const Duration(milliseconds:220),width:48,height:48,decoration:BoxDecoration(color:avsThemeSeeds[i],shape:BoxShape.circle),child:i==seed?const Icon(Icons.check,color:Colors.white):null)))]),
        const Divider(height:28),Text(t('外観モード'),style:Theme.of(ctx).textTheme.titleMedium),const SizedBox(height:12),
        Wrap(spacing:8,runSpacing:8,children:[for(final item in [(ThemeMode.system,'デバイス設定',Icons.monitor_outlined),(ThemeMode.light,'ライト',Icons.light_mode_outlined),(ThemeMode.dark,'ダーク',Icons.dark_mode_outlined)])
          InkWell(borderRadius:BorderRadius.circular(16),onTap:()=>update(()=>apply(newMode:item.$1)),child:AnimatedContainer(duration:const Duration(milliseconds:220),width:150,padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:Theme.of(ctx).colorScheme.surfaceContainerHigh,borderRadius:BorderRadius.circular(16),border:Border.all(color:mode==item.$1?avsThemeSeeds[seed]:Colors.transparent,width:3)),child:Column(children:[_AppearancePreview(mode:item.$1,seed:avsThemeSeeds[seed]),const SizedBox(height:8),Text(t(item.$2)),Icon(item.$3)])))]),
        ]))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('閉じる')))]);
    }));
  }
  @override Widget build(BuildContext context)=>MaterialApp(title:'AVS Next',debugShowCheckedModeBanner:false,
   locale:language.locale,supportedLocales:avsLocales822,localeListResolutionCallback:resolveAvsLocale822,
   localizationsDelegates:const [AvsUi822.delegate,GlobalMaterialLocalizations.delegate,GlobalWidgetsLocalizations.delegate,GlobalCupertinoLocalizations.delegate],
   theme:avsExpressiveTheme(Brightness.light,seed:avsThemeSeeds[seed]),darkTheme:avsExpressiveTheme(Brightness.dark,seed:avsThemeSeeds[seed]),themeMode:mode,
   home:widget.homeBuilder?.call(settings)??Workspace(onSettings:settings,projectDirectory:_resolveWorkspaceProjectDir));
}
class _ProjectDirectoryPathDialog extends StatefulWidget {
  const _ProjectDirectoryPathDialog({required this.initial,this.note});
  final String initial;
  final String? note;
  @override State<_ProjectDirectoryPathDialog> createState()=>_ProjectDirectoryPathDialogState();
}
class _ProjectDirectoryPathDialogState extends State<_ProjectDirectoryPathDialog>{
  late final TextEditingController _controller=TextEditingController(text:widget.initial);
  @override void dispose(){_controller.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>AlertDialog(
    title:Text(avsMessage822(context,'settings.projectDir.dialogTitle')),
    content:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
      if(widget.note!=null)...[Text(widget.note!,style:Theme.of(context).textTheme.bodySmall),const SizedBox(height:8)],
      TextField(controller:_controller,autofocus:true,onSubmitted:(v)=>Navigator.pop(context,v)),
    ]),
    actions:[
      TextButton(onPressed:()=>Navigator.pop(context),child:Text(avsMessage822(context,'gui.3672b0b92134a106'))),
      FilledButton(onPressed:()=>Navigator.pop(context,_controller.text),child:Text(avsMessage822(context,'gui.26f3161d96c7ddfc'))),
    ],
  );
}
class _AppearancePreview extends StatelessWidget{
 const _AppearancePreview({required this.mode,required this.seed});final ThemeMode mode;final Color seed;
 @override Widget build(BuildContext context)=>ClipRRect(borderRadius:BorderRadius.circular(8),child:SizedBox(height:50,child:Row(children:[for(final dark in mode==ThemeMode.system?[true,false]:[mode==ThemeMode.dark])Expanded(child:ColoredBox(color:dark?const Color(0xff252631):const Color(0xfff6f5f9),child:Padding(padding:const EdgeInsets.all(5),child:Column(children:[Container(height:7,decoration:BoxDecoration(color:dark?Colors.white24:Colors.black12,borderRadius:BorderRadius.circular(3))),const SizedBox(height:4),Expanded(child:Row(children:[Expanded(child:Container(color:dark?Colors.white12:Colors.black12)),const SizedBox(width:4),Expanded(flex:2,child:Container(color:dark?Colors.white24:Colors.black12))])),const SizedBox(height:3),Container(height:4,decoration:BoxDecoration(color:seed,borderRadius:BorderRadius.circular(2)))]))))])));
}
class _TimelineDropRegion {
  final Rect rect; final String folder; final Json lane;
  const _TimelineDropRegion(this.rect,this.folder,this.lane);
}
class Workspace extends StatefulWidget { const Workspace({super.key,this.onSettings,this.projectDirectory}); final Future<void> Function(BuildContext,ProductionJobs)? onSettings; final AvsProjectDirectoryResolver822? projectDirectory; @override State<Workspace> createState()=>_WorkspaceState(); }
class _WorkspaceState extends State<Workspace> with WidgetsBindingObserver {
  ProjectSession? session; Json get state=>session?.state??{}; final productionJobs=ProductionJobs(); final speech=SpeechProduction(); final ai=AiProduction(); final caption900=CaptionDraft900(); String error=''; String preset='編集'; final Map<(String,String),String> timelineFolderScopes={}; String? get hierarchyFolder=>session?.focus.folder('hierarchy'); set hierarchyFolder(String? id){session?.focus.setFolder('hierarchy',id);} String? get imageFolder=>session?.focus.folder('image'); set imageFolder(String? id){session?.focus.setFolder('image',id);} String? get sceneFolder=>session?.focus.folder('scene'); set sceneFolder(String? id){session?.focus.setFolder('scene',id);} final Set<String> collapsedFolders={}; final Map<(String,String),Set<String>> timelineExpandedFolders={}; final Map<(String,String),String> timelineChannelPanels={}; String? get assetId=>session?.selectedAssetId; set assetId(String? id)=>session?.selectAsset(id); bool busy=false; PoolImport454? poolImport454; String? pendingMediaImport; String pendingImportPhase454=''; double? pendingImportProgress456; TimelineGesture? gesture; String? gesturePlacement;
  final youtubeSetup=YouTubeSetupSession();
  final Map<(String,String),GlobalKey> timelineStackKeys={};
  final Map<(String,String),GlobalKey> timelineViewportKeys={};
  final Map<(String,String),List<_TimelineDropRegion>> timelineDropRegions={};
  final jizuraDraft829=JizuraDraft829()..mv.enabled=true;
  late final ProjectTransport transport=ProjectTransport(readState:()=>state,canPlay:()=>!busy&&session!=null,seekCore:(t){if(!mounted||session==null)throw StateError('Project session unavailable');session!.seekPreview(t);setState((){});},changed:(){if(mounted)setState((){});},reportError:(message){unawaited(logPcmFailure601(message));if(mounted)setState(()=>error=message);},createMonitorAudio:()=>AudioPreviewSession(),createAudio:()=>AudioPreviewSession(onWarning601:(message){if(mounted)setState((){if(message.isNotEmpty)transport.vocalRepairEpoch603++;if(message.isNotEmpty||error.startsWith('音声再生:')||error.startsWith('一部の音声をスキップ'))error=message;});},vocalLive599:transport.vocalLive599,readVocalLive605:()=>transport.vocalLive599,insert:transport.mainPreviewInsert,laneInserts:transport.lanePreviewInserts,busInserts:transport.busPreviewInserts,instruments:transport.timelineInstruments)); int get columns=>columnSettings[preset]??3; set columns(int v)=>columnSettings[preset]=v; double get dockHeight=>heightSettings[preset]??420; set dockHeight(double v)=>heightSettings[preset]=v; final Map<String,Map<String,double>> dockSizes={}; final Map<String,Map<String,double>> dockWidths={}; final Map<String,DockNode?> splitLayouts=freshDefaultTrees(); final Set<String> inactiveSplits={};
  final Map<String,List<FloatingDock>> floatingLayouts={};
  final dockContentKeys=DockPlacementCache<GlobalKey>();
  GlobalKey<FloatingDockLayerState> dockLayerKey=GlobalKey<FloatingDockLayerState>();
  String? revealedDock;
  Map<String,String> get externalDockTitles=>{for(final e in externalManifests.entries)e.key:e.value['title'] as String};
  String dockTitle(String id)=>dockDisplayTitle822(context,id,externalDockTitles);
  List<FloatingDock> get floating=>floatingLayouts.putIfAbsent(preset,()=>[]);
  List<String> get docked=>layouts[preset]!.where((n)=>!floating.any((f)=>f.name==n)).toList();
  List<String> dockedFor(String workspace)=>layouts[workspace]!.where((n)=>!(floatingLayouts[workspace]??const <FloatingDock>[]).any((f)=>f.name==n)).toList();
  bool get repeatPreview=>transport.repeat; String? imageLayerId; final rasterControls=RasterControls(); final puppetControls=PuppetControls();
  List<String> get presets=>layouts.keys.toList();
  List<String> get dockNames=>registeredDockNames(externalManifests.keys);
  final Map<String,Json> externalManifests={};
  bool showTimelineMarkers843=false, showSceneKeys846=true;
  String? selectedTimelineMarker843;
  final Map<(String,String),TimelineViewSettings> timelineDockViews={};
  TimelineViewSettings timelineSettings(String placement)=>timelineDockViews[(preset,placement)]??const TimelineViewSettings();
  void updateTimelineSettings(String placement,TimelineViewSettings value)=>layoutChange((){if(gesturePlacement==placement){gesture=null;gesturePlacement=null;}timelineDockViews[(preset,placement)]=value;});
  void resetTimelineSettings(String placement)=>layoutChange((){if(gesturePlacement==placement){gesture=null;gesturePlacement=null;}timelineDockViews.remove((preset,placement));});
  final Map<String,PoolViewSettings> poolViews={};
  PoolViewSettings get poolView=>poolViews[preset]??const PoolViewSettings();
  void changePoolView(PoolViewSettings value)=>layoutChange(()=>poolViews[preset]=value);
  final Map<String,Map<String,PreviewViewSettings>> previewViews={};
  PreviewViewSettings previewView(String name)=>previewViews[preset]?[name]??const PreviewViewSettings();
  void changePreviewView(String name,PreviewViewSettings value)=>layoutChange(()=>previewViews.putIfAbsent(preset,()=>{})[name]=value);
  Widget previewOptions(String name)=>PopupMenuButton<String>(tooltip:avsMessage822(context,'gui.e1ff2947fca28f05'),icon:const Icon(Icons.tune),onSelected:(v){final current=previewView(name);changePreviewView(name,v=='gpu'?current.copyWith(preferGpu:!current.preferGpu):v=='hints'?current.copyWith(showHints:!current.showHints):const PreviewViewSettings());},itemBuilder:(_)=>[CheckedPopupMenuItem(value:'gpu',checked:previewView(name).preferGpu,child: Text(avsMessage822(context,'gui.b310f441b7fc4f9a'))),CheckedPopupMenuItem(value:'hints',checked:previewView(name).showHints,child: Text(avsMessage822(context,'gui.581736342d880cf2'))), PopupMenuItem(value:'reset',child:Text(avsMessage822(context,'gui.886cb6ee76542cc4')))]);
  TimelineViewSettings get timelineView=>timelineSettings('タイムライン');
  final Map<String,int> columnSettings={}; final Map<String,double> heightSettings={};
  bool profileReady=false; Timer? layoutTimer; String? pendingLayout; Future<void> layoutWrite=Future.value();
  Future<WorkspaceProfileStore>? _profileStore;
  Future<WorkspaceProfileStore> profileStore()=>_profileStore??=applicationDataRoot().then((root)=>WorkspaceProfileStore(Directory('${root.path}/workspace')));
  final Map<String,List<String>> layouts=freshWorkspaces();
  final _transportFocus941=FocusNode(debugLabel:'AVS workspace');
  KeyEventResult _workspaceTransport941(KeyEvent e){
    if(!mounted||!_transportFocus941.hasFocus||ModalRoute.of(context)?.isCurrent!=true||session==null)return KeyEventResult.ignored;
    return handleWorkspaceTransport941(e,()=>unawaited(togglePlayback()));
  }
  @override void initState(){super.initState();FocusManager.instance.addEarlyKeyEventHandler(_workspaceTransport941);WidgetsBinding.instance.addObserver(this);try{session=ProjectSession.native();session!.dispatch({'op':'state'});unawaited(restoreProfile());}catch(e){session?.close();session=null;error=e.toString();}}
  late final capture=LiveCaptureController((){if(mounted){transport.captureChanged();setState((){});}});
  @override void dispose(){FocusManager.instance.removeEarlyKeyEventHandler(_workspaceTransport941);_transportFocus941.dispose();_expireDigestIntro913();poolImport454?.cancelled=true;capture.dispose();WidgetsBinding.instance.removeObserver(this);flushLayout();flushProjectSave597();youtubeSetup.dispose();jizuraDraft829.dispose();transport.close();productionJobs.close();speech.dispose();ai.dispose();caption900.dispose();rasterControls.dispose();puppetControls.dispose();for(final chrome in _rollChrome.values){chrome.dispose();}_rollChrome.clear();for(final chrome in _previewChrome590.values){chrome.dispose();}_previewChrome590.clear();this.session?.close();super.dispose();}
  Json layoutData()=>{'schema':4,if(!showSceneKeys846)'hideSceneKeys846':true,if(showTimelineMarkers843)markerVisibilityKey843:true,'photoCraftLayoutRevision':386,'preset':preset,'columns':columns,'height':dockHeight,'layouts':layouts,'dockSizes':dockSizes,'dockWidths':dockWidths,'inactiveSplits':inactiveSplits.toList(),'floatingLayouts':{for(final e in floatingLayouts.entries)e.key:e.value.map((f)=>f.toJson()).toList()},'splitLayouts':{for(final e in splitLayouts.entries)e.key:DockNode.sync(e.value,dockedFor(e.key))?.toJson()},'timelineViews':{for(final e in timelineDockViews.entries)if(e.key.$2=='タイムライン')e.key.$1:e.value.toJson()},'poolViews':{for(final e in poolViews.entries)e.key:e.value.toJson()},'previewViews':{for(final e in previewViews.entries)e.key:{for(final d in e.value.entries)d.key:d.value.toJson()}},'columnSettings':columnSettings,'heightSettings':heightSettings,'externalDocks':externalManifests.values.toList()};
  void layoutChange(VoidCallback action){setState((){final oldPreset=preset;action();marqueeOwner584=null;marqueeStart584=null;marqueeEnd584=null;marqueeRevision584=null;marqueeBase584={};timelineFolderScopes.removeWhere((key,_)=>!(layouts[key.$1]?.contains(key.$2)??false));if(oldPreset!=preset){dockLayerKey=GlobalKey<FloatingDockLayerState>();revealedDock=null;}if(oldPreset!=preset||(gesturePlacement!=null&&!(layouts[preset]?.contains(gesturePlacement)??false))){gesture=null;gesturePlacement=null;}timelineExpandedFolders.removeWhere((key,_)=>!(layouts[key.$1]?.contains(key.$2)??false));timelineStackKeys.removeWhere((key,_)=>!(layouts[key.$1]?.contains(key.$2)??false));timelineViewportKeys.removeWhere((key,_)=>!(layouts[key.$1]?.contains(key.$2)??false));timelineDropRegions.removeWhere((key,_)=>!(layouts[key.$1]?.contains(key.$2)??false));marqueeHits584.removeWhere((key,_)=>!(layouts[key.$1]?.contains(key.$2)??false));timelineChannelPanels.removeWhere((key,_)=>!(layouts[key.$1]?.contains(key.$2)??false));dockContentKeys.retainPlacements(layouts);});scheduleLayout();flushProjectSave597();}
  void scheduleLayout(){if(!profileReady)return;pendingLayout=jsonEncode(layoutData());layoutTimer?.cancel();layoutTimer=Timer(const Duration(milliseconds:300),flushLayout);}
  void flushLayout(){layoutTimer?.cancel();layoutTimer=null;final contents=pendingLayout;pendingLayout=null;if(contents==null)return;
    layoutWrite=layoutWrite.then((_)async{await (await profileStore()).write(contents);}).catchError((Object e){if(mounted)setState(()=>error='ユーザー配置の保存に失敗: $e');});
  }
  @override void didChangeAppLifecycleState(AppLifecycleState state){if(state==AppLifecycleState.inactive||state==AppLifecycleState.paused||state==AppLifecycleState.detached){flushLayout();flushProjectSave597();}if(state==AppLifecycleState.paused)capture.stopMobileWeb();if(state==AppLifecycleState.detached){if(transport.monitoring)transport.stop(notify:false);capture.stopAll(notify:false);}}
  void saveLayout()=>guarded(()async{scheduleLayout();flushLayout();await layoutWrite;});
  Future<void> restoreProfile()async{try{final store=await profileStore();final files=await store.list();if(files.isNotEmpty){final used=await recoverWorkspaceProfile(store,files,(raw){if(!mounted)throw StateError('disposed');applyLayout(raw);});if(mounted){final raw=await store.read(used);if(raw is Map&&raw['photoCraftLayoutRevision']!=386){final backup=File('${store.directory.path}/pre-photocraft386-${DateTime.now().microsecondsSinceEpoch}.json');await used.copy(backup.path);}}if(mounted&&used.path!=files.first.path)setState(()=>error='最新の配置が破損したため、以前の有効な配置を復元しました');}}catch(e){if(mounted)setState(()=>error='ユーザー配置の復元に失敗（初期配置を使用）: $e');}finally{if(mounted){setState(()=>profileReady=true);scheduleLayout();}}}
  void loadLayout()=>guarded(()async{flushLayout();await layoutWrite;final store=await profileStore();final files=await store.list();if(files.isEmpty)throw StateError('保存済み配置がありません');final used=await recoverWorkspaceProfile(store,files,(raw){if(!mounted)throw StateError('disposed');applyLayout(raw);});if(mounted&&used.path!=files.first.path)setState(()=>error='最新の配置が破損したため、以前の有効な配置を復元しました');});
  void applyLayout(dynamic raw,{Map<(String,String),String>? retainedFolderScopes}){
    if(raw is! Map)throw const FormatException('配置データ形式不正');
    final data=Map<String,dynamic>.from(raw);
    if(data['schema']==1){
      final old=data['layouts'];if(old is! Map)throw const FormatException('配置データ形式不正');
      final migrated=freshWorkspaces();
      for(final e in old.entries){final name=workspaceName(e.key.toString());if(name!=null){if(e.value is! List||e.value.any((v)=>v is! String))throw const FormatException('旧ドック配置不正');migrated[name]=List<String>.from(e.value);}}
      data['layouts']=migrated;data['preset']=workspaceName(data['preset'].toString())??'編集';
      for(final key in ['dockSizes','dockWidths','splitLayouts']){final v=data[key];if(v!=null){if(v is! Map)throw const FormatException('旧ドック設定不正');data[key]={for(final e in v.entries)if(workspaceName(e.key.toString())!=null)workspaceName(e.key.toString())!:e.value};}}
      final inactive=data['inactiveSplits'];if(inactive is List)data['inactiveSplits']=[for(final v in inactive)if(workspaceName(v.toString())!=null)workspaceName(v.toString())!];
      data['schema']=2;
    }
    if(![2,3,4].contains(data['schema'])||data['preset'] is! String||data['columns'] is! int||data['columns']<1||data['columns']>4||data['height'] is! num||!data['height'].isFinite||data['height']<360||data['height']>720||data['layouts'] is! Map)throw FormatException('配置データ形式不正');
    final rawLayouts=data['layouts'] as Map;
    if(rawLayouts.isEmpty||rawLayouts.length>maxWorkspaceCount)throw const FormatException('ワークスペース数不正');
    final imported=<String,Json>{};
    if(data['schema']==4){final manifests=data['externalDocks'];if(manifests is! List||manifests.length>63)throw const FormatException('外部ドック一覧不正');for(final raw in manifests){final m=validateRelayManifest(raw);if(imported.containsKey(m['id']))throw const FormatException('ドックID重複');imported[m['id'] as String]=m;}}
    final allowed=savedDockIds(registeredDockNames(imported.keys));
    final next=<String,List<String>>{};
    for(final e in rawLayouts.entries){final name=checkedWorkspaceName(e.key);next[name]=checkedDockList(e.value,allowed);}
    if(!next.containsKey(data['preset']))throw const FormatException('選択中のワークスペースが存在しません');
    final sizes=<String,Map<String,double>>{};
    final rawSizes=data['dockSizes'];if(rawSizes!=null){if(rawSizes is! Map)throw FormatException('ドックサイズ形式不正');for(final e in rawSizes.entries){if(e.key is! String||!next.containsKey(e.key)||e.value is! Map)throw FormatException('ワークスペースID不正');final inner=<String,double>{};for(final item in (e.value as Map).entries){if(item.key is! String||!allowed.contains(item.key)||item.value is! num||!item.value.isFinite||item.value<(dockKind(item.key as String)=='タイムライン'?116:360)||item.value>1200)throw FormatException('ドックサイズ不正');inner[item.key as String]=(item.value as num).toDouble();}sizes[e.key as String]=inner;}}
    final widths=<String,Map<String,double>>{};
    final rawWidths=data['dockWidths'];if(rawWidths!=null){if(rawWidths is! Map)throw FormatException('ドック幅形式不正');for(final e in rawWidths.entries){if(e.key is! String||!next.containsKey(e.key)||e.value is! Map)throw FormatException('ワークスペースID不正');final inner=<String,double>{};for(final item in (e.value as Map).entries){if(item.key is! String||!allowed.contains(item.key)||item.value is! num||!item.value.isFinite||item.value<.25||item.value>4)throw FormatException('ドック幅不正');inner[item.key as String]=(item.value as num).toDouble();}widths[e.key as String]=inner;}}
    final floats=<String,List<FloatingDock>>{};
    if(data['schema']>=3){final rawFloats=data['floatingLayouts'];if(rawFloats is! Map)throw const FormatException('フローティング配置形式不正');
      for(final e in rawFloats.entries){if(e.key is! String||!next.containsKey(e.key))throw const FormatException('ワークスペースID不正');floats[e.key as String]=FloatingDock.parse(e.value,next[e.key]!);}}
    final splits=<String,DockNode?>{};final rawSplits=data['splitLayouts'];if(rawSplits!=null){if(rawSplits is! Map)throw const FormatException('分割ツリー形式不正');for(final e in rawSplits.entries){if(e.key is! String||!next.containsKey(e.key))throw const FormatException('ワークスペースID不正');splits[e.key as String]=DockNode.parse(e.value,next[e.key]!.where((n)=>!(floats[e.key]??const <FloatingDock>[]).any((f)=>f.name==n)).toList());}}
    final rawInactive=data['inactiveSplits']??[];if(rawInactive is! List||rawInactive.any((v)=>v is! String||!splits.containsKey(v))||rawInactive.toSet().length!=rawInactive.length)throw const FormatException('分割モード形式不正');
    for(final e in floats.entries){if(e.value.isNotEmpty&&(!splits.containsKey(e.key)||rawInactive.contains(e.key)))throw const FormatException('フローティングと分割モード不一致');}
    final prefs=<String,TimelineViewSettings>{},cols=<String,int>{},heights=<String,double>{};
    if(data['schema']==4){
      for(final key in ['timelineViews','columnSettings','heightSettings']){final v=data[key];if(v is! Map||v.keys.any((k)=>!next.containsKey(k)))throw const FormatException('配置設定不正');}
      for(final e in (data['timelineViews'] as Map).entries){prefs[e.key as String]=TimelineViewSettings.parse(e.value);}
      for(final e in (data['columnSettings'] as Map).entries){if(e.value is! int||e.value<1||e.value>4)throw const FormatException('列数不正');cols[e.key as String]=e.value as int;}
      for(final e in (data['heightSettings'] as Map).entries){if(e.value is! num||!e.value.isFinite||e.value<360||e.value>720)throw const FormatException('高さ不正');heights[e.key as String]=(e.value as num).toDouble();}
    }else{for(final name in next.keys){cols[name]=data['columns'] as int;heights[name]=(data['height'] as num).toDouble();}}
    if(data.containsKey('secondaryTimelineViews')){final raw=data['secondaryTimelineViews'];if(raw is! Map||raw.keys.any((k)=>!next.containsKey(k)))throw const FormatException('タイムライン設定不正');for(final e in raw.entries){TimelineViewSettings.parse(e.value);}}
    final poolPrefs=<String,PoolViewSettings>{};
    if(data.containsKey('poolViews')){final raw=data['poolViews'];if(raw is! Map||raw.keys.any((k)=>!next.containsKey(k)))throw const FormatException('素材プール設定不正');for(final e in raw.entries){poolPrefs[e.key as String]=PoolViewSettings.parse(e.value);}}
    final previewPrefs=<String,Map<String,PreviewViewSettings>>{};
    if(data.containsKey('previewViews')){final raw=data['previewViews'];if(raw is! Map||raw.keys.any((k)=>!next.containsKey(k)))throw const FormatException('プレビュー設定不正');for(final e in raw.entries){previewPrefs[e.key as String]=PreviewViewSettings.parseDocks(e.value);}}
    // Registration is session-global; validate all entries before applying layout.
    replaceRelayRegistry(imported);
    for(final name in freshDefaultTrees().keys){
      final current=next[name];
      if(current!=null&&isUntouchedWorkspaceDefault(name,current)&&!splits.containsKey(name)&&(floats[name]?.isEmpty??true)&&(sizes[name]?.isEmpty??true)&&(widths[name]?.isEmpty??true)&&!cols.containsKey(name)&&!heights.containsKey(name)){
        next[name]=List.of(workspaceDefaults[name]!);splits[name]=defaultWorkspaceTree(name);
      }
    }
    const rasterName='画像編集';
    // One-time intentional reset of this workspace only; legacy profile remains in the recovery history.
    if(data['photoCraftLayoutRevision']!=386&&next.containsKey(rasterName)){
      next[rasterName]=List.of(workspaceDefaults[rasterName]!);splits[rasterName]=defaultWorkspaceTree(rasterName);
      floats.remove(rasterName);sizes.remove(rasterName);widths.remove(rasterName);cols.remove(rasterName);heights.remove(rasterName);rawInactive.remove(rasterName);
    }
    const puppetName='2Dモデリング';
    if((isPriorPuppetDefault606(next[puppetName],splits[puppetName])||isStockPuppetGrid608(next[puppetName],splits[puppetName]))&&!rawInactive.contains(puppetName)&&(floats[puppetName]?.isEmpty??true)&&(sizes[puppetName]?.isEmpty??true)&&(widths[puppetName]?.isEmpty??true)&&!cols.containsKey(puppetName)&&!heights.containsKey(puppetName)){
      next[puppetName]=List.of(workspaceDefaults[puppetName]!);splits[puppetName]=defaultWorkspaceTree(puppetName);
    }
    const modelingName='3Dモデリング';
    if(isPriorModelingDefault(next[modelingName],splits[modelingName])&&!rawInactive.contains(modelingName)&&(floats[modelingName]?.isEmpty??true)&&(sizes[modelingName]?.isEmpty??true)&&(widths[modelingName]?.isEmpty??true)&&!cols.containsKey(modelingName)&&!heights.containsKey(modelingName)){
      next[modelingName]=List.of(workspaceDefaults[modelingName]!);splits[modelingName]=defaultWorkspaceTree(modelingName);
    }
    for(final name in next.keys){next[name]!.removeWhere(retiredDocks.contains);floats[name]?.removeWhere((f)=>retiredDocks.contains(f.name));for(final dock in retiredDocks){sizes[name]?.remove(dock);widths[name]?.remove(dock);previewPrefs[name]?.remove(dock);if(splits.containsKey(name))splits[name]=DockNode.remove(splits[name],dock);}}
    if(mounted)setState((){showTimelineMarkers843=readMarkerVisibility843(data);showSceneKeys846=data['hideSceneKeys846']!=true;timelineFolderScopes.clear();timelineFolderScopes.addAll(retainedFolderScopes??const <(String,String),String>{});gesture=null;gesturePlacement=null;floatingLayouts.clear();floatingLayouts.addAll(floats);inactiveSplits.clear();inactiveSplits.addAll(rawInactive.cast<String>());splitLayouts.clear();splitLayouts.addAll(splits);dockWidths.clear();dockWidths.addAll(widths);layouts.clear();layouts.addAll(next);dockSizes.clear();dockSizes.addAll(sizes);timelineDockViews.clear();timelineDockViews.addAll({for(final e in prefs.entries)(e.key,'タイムライン'):e.value});previewViews.clear();previewViews.addAll(previewPrefs);poolViews.clear();poolViews.addAll(poolPrefs);columnSettings.clear();columnSettings.addAll(cols);heightSettings.clear();heightSettings.addAll(heights);dockContentKeys.clear();dockLayerKey=GlobalKey<FloatingDockLayerState>();gesture=null;preset=data['preset'] as String;});
  }
  Future<void> addWorkspace()async{if(layouts.length>=maxWorkspaceCount){setState(()=>error='ワークスペースは最大40件です');return;}final name=await ask('ワークスペース名',avsText822(context,'新規ワークスペース'));if(name==null||!mounted)return;try{final n=checkedWorkspaceName(name.trim());if(layouts.containsKey(n))throw const FormatException('同名のワークスペースがあります');layoutChange((){layouts[n]=[];preset=n;gesture=null;});}catch(e){setState(()=>error=e.toString());}}
  Future<void> resetWorkspaceProfile()async{final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.3b91bf752fb35ae3')),content: Text(avsMessage822(context,'gui.16f3b1686f880429')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.1a7caec234151169')))]));if(ok!=true||!mounted)return;layoutChange((){layouts.clear();layouts.addAll(freshWorkspaces());floatingLayouts.clear();showTimelineMarkers843=false;splitLayouts.clear();splitLayouts.addAll(freshDefaultTrees());inactiveSplits.clear();dockSizes.clear();dockWidths.clear();timelineDockViews.clear();previewViews.clear();poolViews.clear();columnSettings.clear();heightSettings.clear();dockContentKeys.clear();timelineFolderScopes.clear();preset='編集';gesture=null;gesturePlacement=null;});}
  Future<void> resetCurrentWorkspace()async{
    final name=preset,defaults=workspaceDefaults[name];if(defaults==null)return;
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(avsFormat822(ctx,'workspace.reset.confirmTitle',{'name':name})),content: Text(avsMessage822(context,'gui.b678d87b00c2574f')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.1a7caec234151169')))]));
    if(ok!=true||!mounted||preset!=name)return;
    layoutChange((){layouts[name]=List.of(defaults);floatingLayouts.remove(name);splitLayouts.remove(name);final tree=defaultWorkspaceTree(name);if(tree!=null)splitLayouts[name]=tree;inactiveSplits.remove(name);dockSizes.remove(name);dockWidths.remove(name);columnSettings.remove(name);heightSettings.remove(name);dockLayerKey=GlobalKey<FloatingDockLayerState>();});
  }
  Future<void> importWorkspace()=>guarded(()async{final f=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'AVS workspace JSON',extensions:['json'],uniformTypeIdentifiers:['public.json'])]);if(f==null||!mounted)return;if(await f.length()>maxProfileBytes)throw const FormatException('ファイル上限');final b=WorkspaceBundle.parse(jsonDecode(await f.readAsString()),dockNames);if(layouts.length>=maxWorkspaceCount||layouts.containsKey(b.name))throw const FormatException('同名またはワークスペース数上限');if(!mounted)return;checkRelayBatch(b.manifests);replaceRelayRegistry({...externalManifests,for(final m in b.manifests)(m['id'] as String):m});layoutChange((){layouts[b.name]=List.of(b.docks);floatingLayouts[b.name]=List.of(b.floating);splitLayouts[b.name]=b.tree;timelineDockViews[(b.name,'タイムライン')]=b.timeline;previewViews[b.name]=Map.of(b.previews);poolViews[b.name]=b.pool;columnSettings[b.name]=b.columns;heightSettings[b.name]=b.height;dockSizes[b.name]=Map.of(b.sizes);dockWidths[b.name]=Map.of(b.widths);if(!b.split)inactiveSplits.add(b.name);preset=b.name;gesture=null;});});
  Future<void> exportWorkspace()=>guarded(()async{final names=layouts[preset]!;final b=WorkspaceBundle(preset,List.of(names),DockNode.sync(splitLayouts[preset]??DockNode.initial(docked,columns),docked),List.of(floating),timelineView,previews:previewViews[preset]??const {},pool:poolView,manifests:[for(final id in names)if(externalManifests.containsKey(id))externalManifests[id]!],columns:columns,height:dockHeight,sizes:{for(final e in (dockSizes[preset]??<String,double>{}).entries)if(names.contains(e.key))e.key:e.value},widths:{for(final e in (dockWidths[preset]??<String,double>{}).entries)if(names.contains(e.key))e.key:e.value},split:splitLayouts.containsKey(preset)&&!inactiveSplits.contains(preset));final root=Directory('${(await applicationDataRoot()).path}/exports');await root.create(recursive:true);final f=File('${root.path}/workspace-${DateTime.now().microsecondsSinceEpoch}.json');await f.writeAsString(jsonEncode(b.toJson()),flush:true);if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:SelectableText(avsFormat822(context,'format.9d40e03f45bdb5b9',{'v1': (f.path).toString()}))));});
  void checkRelayBatch(Iterable<Json> values){final additions=<String>{};for(final m in values){final id=m['id'] as String;final existing=externalManifests[id];if(existing!=null&&jsonEncode(existing)!=jsonEncode(m))throw const FormatException('外部ドックIDが競合');if(existing==null)additions.add(id);}if(externalManifests.length+additions.length>63)throw const FormatException('外部ドック数上限');}
  void replaceRelayRegistry(Map<String,Json> manifests){
    edits.execute({'op':'replace_external_docks','manifests':manifests.values.toList()});
    externalManifests.clear();externalManifests.addAll(manifests);
  }
  void installRelay(Json m){checkRelayBatch([m]);final id=m['id'] as String;if(externalManifests.containsKey(id)){if(jsonEncode(externalManifests[id])!=jsonEncode(m))throw const FormatException('外部ドックIDが競合');return;}edits.execute({'op':'register_dock','manifest':m});externalManifests[id]=m;}
  Future<void> manageWorkspace(String action)=>guarded(()async{
    final source=preset;
    String? name;
    if(action=='delete'){
      final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.a0dbbbb48cb8a344')),content:Text(avsFormat822(ctx,'workspace.remove.confirmBody',{'name':source})),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.8deafb711f09a3a2')))]));
      if(ok!=true||!mounted)return;
    }else{
      name=await ask(action=='duplicate'?'複製先の名前':'新しいワークスペース名',action=='duplicate'?avsFormat822(context,'name.copy',{'name':source}):source);
      if(name==null||!mounted)return;name=name.trim();if(action=='rename'&&name==source)return;
    }
    final candidate=editWorkspaceProfile(layoutData(),source,action,name:name,builtins:workspaceDefaults.keys.toSet());
    final scopes=editDockFolderScopes(timelineFolderScopes,source,action,name:name,hasFolder:(id)=>isFolderNode(node(id)),hasDock:(workspace,dock)=>(candidate['layouts'] as Map)[workspace]?.contains(dock)==true);
    applyLayout(candidate,retainedFolderScopes:scopes);scheduleLayout();
  });
  void moveActiveWorkspace(int delta){
    final ordered=moveWorkspaceTab(layouts,preset,delta);
    layoutChange((){layouts.clear();layouts.addAll(ordered);});
  }
  void reorderWorkspace(String source,String target){
    if(source==target||!layouts.containsKey(source)||!layouts.containsKey(target))return;
    final ordered=dropWorkspaceTab(layouts,source,target);
    layoutChange((){layouts.clear();layouts.addAll(ordered);});
  }
  Widget workspaceMenu()=>PopupMenuButton<String>(tooltip:avsMessage822(context,'gui.3cdc37ec03ed1183'),icon:const Icon(Icons.add),onSelected:(v){switch(v){case 'add':addWorkspace();break;case 'moveLeft':moveActiveWorkspace(-1);break;case 'moveRight':moveActiveWorkspace(1);break;case 'duplicate':manageWorkspace('duplicate');break;case 'rename':manageWorkspace('rename');break;case 'delete':manageWorkspace('delete');break;case 'import':importWorkspace();break;case 'export':exportWorkspace();break;case 'resetCurrent':resetCurrentWorkspace();break;case 'reset':resetWorkspaceProfile();break;case 'columns1':case 'columns2':case 'columns3':case 'columns4':layoutChange(()=>columns=int.parse(v.substring(7)));break;case 'sizes':layoutChange((){dockSizes.remove(preset);dockWidths.remove(preset);});break;}},itemBuilder:(_)=>[ PopupMenuItem(value:'add',child:Text(avsMessage822(context,'gui.b1e7d975d89fc072'))),PopupMenuItem(value:'duplicate',enabled:layouts.length<maxWorkspaceCount,child: Text(avsMessage822(context,'gui.1a77cd295366f892'))),PopupMenuItem(value:'rename',enabled:!workspaceDefaults.containsKey(preset),child: Text(avsMessage822(context,'gui.ee79f73475ccf6ed'))),PopupMenuItem(value:'delete',enabled:!workspaceDefaults.containsKey(preset),child: Text(avsMessage822(context,'gui.5f482c6a53c4cb1c'))),PopupMenuItem(value:'moveLeft',enabled:presets.indexOf(preset)>0,child: ListTile(dense:true,leading:Icon(Icons.arrow_back),title:Text(avsMessage822(context,'gui.1d3f520a64a4b5e1')))),PopupMenuItem(value:'moveRight',enabled:presets.indexOf(preset)<presets.length-1,child: ListTile(dense:true,leading:Icon(Icons.arrow_forward),title:Text(avsMessage822(context,'gui.a4fe048cca97da51')))),const PopupMenuDivider(),PopupMenuItem(value:'import',child:Text(avsMessage822(context,'gui.164d9dd072f129f5'))),PopupMenuItem(value:'export',child:Text(avsMessage822(context,'gui.a3176f1d0db8825a'))),for(final n in [1,2,3,4])CheckedPopupMenuItem(value:'columns$n',checked:columns==n,child:Text(avsFormat822(context,'format.9a4a4455d9253efa',{'v1': (n).toString()}))),PopupMenuItem(value:'sizes',child:Text(avsMessage822(context,'gui.f92ab6d2b94c3c36'))),PopupMenuItem(value:'resetCurrent',enabled:workspaceDefaults.containsKey(preset),child:Text(avsMessage822(context,'gui.f039653a5f02f1db'))),PopupMenuItem(value:'reset',child:Text(avsMessage822(context,'gui.e92b174ce4aa3bfe')))]);
  bool get running=>transport.running;
  int get timelineEnd=>transport.timelineEnd;
  void stop()=>transport.stop();
  Future<void> togglePlayback()=>transport.toggle();
  void seek(int t){try{transport.seek(t);}catch(e){if(mounted)setState(()=>error=e.toString());}}
  bool get hasExternalFx=>transport.mainPreviewInsert!=null||transport.lanePreviewInserts.isNotEmpty||transport.busPreviewInserts.isNotEmpty||((project['daw_saved_fx'] as List?)?.isNotEmpty??false);
  Future<bool> confirmDryFxExport()async{
    if(!hasExternalFx)return true;
    if(!mounted)return false;
    return await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.690e59135f31c7a7')),content: Text(avsMessage822(context,'gui.9d90bd7f429e2132')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.b4b30d71e79e5de3')))]))??false;
  }
  Future<bool> confirmWetFxExport(String format,DawLiveInsert? main,List<DawLanePreviewInsert> inserts,List<DawTimelineInstrument> instruments,List<DawBusPreviewInsert> buses)async{
    if(!mounted)return false;
    return await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(avsFormat822(ctx,'export.externalFx.title',{'format':format})),content:Text(avsFormat822(context,'format.d71dde5f49b4d33f',{'v1': (inserts.length + buses.length + (main == null ? 0 : 1)).toString(), 'v2': (instruments.length).toString()})),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.179bc4c65654b3d6')))]))??false;
  }
  List<DawLanePreviewInsert> snapshotLaneFx()=>[for(final fx in transport.lanePreviewInserts)DawLanePreviewInsert(fx.lane,fx.config.exportSnapshot())];
  void exportWave()=>guarded(()async{
    stop();final snapshot=project,start=tick,main=transport.mainPreviewInsert?.exportSnapshot(),inserts=snapshotLaneFx(),buses=[for(final fx in transport.busPreviewInserts)fx.exportSnapshot()];
    requireSavedDawInstruments(snapshot,transport.timelineInstruments);requireSavedDawBusFx(snapshot,buses);
    final instruments=[for(final i in transport.timelineInstruments)i.exportSnapshot(snapshot)];
    final length=timelineEnd-start;if(length<=0)throw StateError('再生位置以降に素材がありません');final wet=main!=null||inserts.isNotEmpty||instruments.isNotEmpty||buses.isNotEmpty;
    final duration=length;
    if(wet){if(!await confirmWetFxExport('WAV',main,inserts,instruments,buses))return;}
    else if(!await confirmDryFxExport())return;
    final dir=Directory('${(await applicationDataRoot()).path}/exports');await dir.create(recursive:true);final path='${dir.path}/mix-${DateTime.now().microsecondsSinceEpoch}.wav';
    if(!mounted)return;
    if(wet){await productionJobs.run('export.audio.fx',(r)=>renderDawFxWave(snapshot,start,duration,path,main:main,inserts:inserts,instruments:instruments,busInserts:buses,progress:r.report));if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(avsFormat822(context,'format.85c95304291fe001',{'v1': (path).toString()}))));}
    else{final result=await productionJobs.run<Json>('export.audio',(_)=>runAudioJob({'op':'render_wave','path':path,'start':start,'duration':duration},project:snapshot));if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(result['message'] as String)));}
  });
  void group() async {final ids=List.of(selection);final name=await ask('フォルダー名',avsText822(context,'新規フォルダー'));if(name!=null&&mounted)command({'op':'group','ids':ids,'name':name});}

  Json get project => session?.project??{};
  List<Json> list(String key)=>session?.list(key)??[];
  List<Json> get nodes=>list('nodes'); List<Json> get lanes=>list('lanes'); List<Json> get assets=>list('assets');
  List<String> get selection=>session?.selection??[];
  bool get writable=>session?.writable==true&&!busy;
  int get rate=>(project['tick_rate'] as int?)??1000; int get tick=>(state['tick'] as int?)??0;
  Json? node(String? id)=>session?.node(id);
  late final ProjectEdits edits=ProjectEdits(session!,transport);
  late final ProjectTransfer projectTransfer=ProjectTransfer(session!);
  Json execute(Json cmd){if(!mounted||session==null)throw StateError('Project session unavailable');final before=session!.revision;final replacing=['new','load','import_legacy'].contains(cmd['op']);if(replacing){_expireDigestIntro913();flushProjectSave597();}return edits.execute(cmd,onCommitted:(){setState((){error='';if(gesture!=null&&gesture!.revision!=state['revision']){gesture=null;gesturePlacement=null;}if(['new','load','import_legacy'].contains(cmd['op'])){if(poolImport454!=null){poolImport454!.cancelled=true;pendingImportPhase454='旧プロジェクトの結果を破棄（処理終了待ち）';pendingImportProgress456=null;}capture.stopAll(notify:false);projectPath=null;recoveryName597=null;selectedTimelineMarker843=null;youtubeSetup.reset();transport.resetRepeat();timelineFolderScopes.clear();timelineExpandedFolders.clear();timelineDropRegions.clear();timelineChannelPanels.clear();collapsedFolders.clear();assetId=null;imageLayerId=null;rasterControls.resetProject();puppetControls.clear();speech.resetDraft();ai.resetProject();caption900.reset();jizuraDraft829.mv.suppressSync835=true;restoreMv835(jizuraDraft829,nodes.where((n)=>n['parent']==null&&n['legacy']?['jizura835'] is Map).lastOrNull);jizuraDraft829.mv.suppressSync835=false;}if(cmd['op']=='undo'||cmd['op']=='redo'){final draft=jizuraDraft829,id=draft.mv.folder835;
 if(id!=null||cmd['op']=='redo'){
 final mv=id==null?nodes.where((n)=>n['parent']==null&&n['legacy']?['jizura835'] is Map).lastOrNull:node(id);
 draft.mv.suppressSync835=true;restoreMv835(draft,mv);draft.mv.suppressSync835=false;
 }}timelineFolderScopes.removeWhere((_,id)=>!isFolderNode(node(id)));collapsedFolders.removeWhere((id)=>node(id)==null);timelineChannelPanels.removeWhere((_,id)=>node(id)==null||node(id)?['asset']==null);for(final ids in timelineExpandedFolders.values){ids.removeWhere((id)=>node(id)==null||node(id)?['asset']!=null);}
      capture.retainOnly({for(final a in assets)if(liveCapturePath(a['path'])&&nodes.any((n)=>n['asset']==a['id']))(a['path'] as String).substring(liveCapturePrefix.length)});
      if(cmd['op']=='select'&&selection.length==1&&isFolderNode(node(selection.single))&&!rasterControls.editing&&!rasterControls.hasDraft&&!rasterControls.compositeSaving){imageFolder=selection.single;imageLayerId=null;}
      if(imageFolder==null||imageLayerId==null||!folderImageLayers(imageFolder!).any((l)=>l['id']==imageLayerId))imageLayerId=null;
      if(!['seek','state','set_mix','set_lane_balance'].contains(cmd['op'])){final id=selection.length==1?selection.single:null;if(id!=null&&imageFolder!=null&&folderImageLayers(imageFolder!).any((l)=>l['id']==id))imageLayerId=id;else if(cmd['op']=='select'&&selection.length!=1)imageLayerId=null;}if(rasterControls.maskTarget!=null&&rasterControls.maskTarget!=imageLayerId)rasterControls.targetPixels();});if(!replacing&&session!.revision!=before&&project['read_only']!=true){scheduleProjectSave597();if(cmd['op']=='set_midi_plugin_render')flushProjectSave597();}},onRefreshError:(e){if(mounted)setState(()=>error='編集は確定済みですが表示更新に失敗: $e');});}
  void command(Json cmd){try{execute(cmd);}catch(e){if(mounted)setState(()=>error=e.toString());}}
  void select(String id,bool multi)=>command(edits.selectionCommand(id,multi));
  Future<void> guarded(Future<void> Function() f) async {if(busy)return;setState(()=>busy=true);try{await f();}catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>busy=false);}}
  Future<String?> ask(String title,String initial) async {final c=TextEditingController(text:initial);try{return await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title:Text(avsText822(ctx,title)),content:TextField(controller:c,autofocus:true,onSubmitted:(v)=>Navigator.pop(ctx,v)),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(ctx,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,c.text),child: Text(avsMessage822(ctx,'gui.27c55bf4ef6632d4')))]));}finally{c.dispose();}}
  void addFolder(bool child,{String? scope}) async {
    final parent=child?node(scope??(selection.isEmpty?null:selection.last)):null;
    if(!writable||lanes.isEmpty)return;
    if(parent!=null&&!hierarchyEditable(parent['id'] as String))return;
    if(child&&(parent==null||parent['asset']!=null)){setState(()=>error='フォルダーを指定してください');return;}
    final revision=state['revision'];final name=await ask('フォルダー名',avsText822(context,'新規フォルダー'));
    if(name==null||!mounted||!writable||lanes.isEmpty)return;if(revision!=state['revision']){setState(()=>error='フォルダー状態が変わりました');return;}
    command({'op':'add_folder','name':name,'parent':parent?['id'],'lane':parent?['lane']??lanes.first['id'],'start':parent?['start']??tick,'duration':parent?['duration']??rate*5});
  }
  void bindEditorFolder(String id,String kind){
    if(!isFolderNode(node(id))){setState(()=>error='フォルダーを指定してください');return;}
    setState((){if(kind=='image'){imageFolder=id;imageLayerId=selection.length==1&&folderImageLayers(id).any((l)=>l['id']==selection.single)?selection.single:null;}else if(kind=='puppet'){session!.focus.setFolder('puppet',id);}else{sceneFolder=id;}collapsedFolders.remove(id);});
  }
  String? timelineFolder(String placement){final id=timelineFolderScopes[(preset,placement)];final n=node(id);return n!=null&&n['asset']==null?id:null;}
  void setTimelineFolder(String placement,String? id){setState((){final key=(preset,placement);if(id==null){timelineFolderScopes.remove(key);}else{timelineFolderScopes[key]=id;}if(gesturePlacement==placement){gesture=null;gesturePlacement=null;}if(id!=null)collapsedFolders.remove(id);});}
  void focusHierarchy(String id){if(node(id)==null||node(id)?['asset']!=null)return;setState(()=>hierarchyFolder=id);}
  void openTimelineFolder(String id,{String placement='タイムライン'}){if(!isFolderNode(node(id)))return;showDock(placement);setTimelineFolder(placement,id);focusHierarchy(id);select(id,false);}
  // All editors select from the same folder list. Purpose selects the consumer, never filters the data.
  Future<void> chooseFolder(String kind) async {
    final candidates=nodes.where(isFolderNode).toList();final rev=state['revision'];
    final id=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.bf45c1e291800d34')),content:SizedBox(width:360,child:candidates.isEmpty? Text(avsMessage822(context,'gui.94702df57bdc8958')):ListView(shrinkWrap:true,children:[for(final n in candidates)ListTile(leading:const Icon(Icons.folder_outlined),title:Text(n['name']),subtitle:Text(n['id']),onTap:()=>Navigator.pop(ctx,n['id'] as String))])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e')))]));
    if(!mounted||id==null||state['revision']!=rev||!isFolderNode(node(id)))return;
    if(kind=='hierarchy'){focusHierarchy(id);}else{bindEditorFolder(id,kind);}
  }
  void addLane() async {final name=await ask('レーン名',avsFormat822(context,'name.layerNumber',{'n':lanes.length+1}));if(name!=null&&mounted)command({'op':'add_lane','name':name});}
  Future<String> draftDigestNarration914(List<String> cueIds) async{
    final owner=session;
    final selected=selection;
    if(owner==null||selected.length!=1||!writable||running||ai.busy||
       _digestIntroBusy913||!ai.batchLlamaAvailable903){
      throw StateError('対象素材を1つ選び、ローカルAIが使える状態にしてください。');
    }
    final id=selected.single, revision=owner.revision, startedTick=tick;
    final projectEpoch=owner.projectEpoch454, selectionEpoch=owner.selectionEpoch914;
    final aiEpoch=ai.generation;
    final ordered=List<String>.unmodifiable(cueIds);
    if(ordered.length<2||ordered.length>3||ordered.toSet().length!=ordered.length){
      throw const FormatException('見どころを重複なしで2〜3件選んでください。');
    }
    void check(){
      if(!mounted||!identical(session,owner)||owner.projectEpoch454!=projectEpoch||
         owner.selectionEpoch914!=selectionEpoch||owner.revision!=revision||
         tick!=startedTick||ai.generation!=aiEpoch||!writable||running||
         selection.length!=1||selection.single!=id||!hierarchyEditable(id)){
        throw StateError('素材や編集状態が変わったため、古い原稿案を反映しません。');
      }
    }
    List<HighlightCue909> read(){
      check();
      owner.transcriptHighlightBatchPreview911(id,ordered);
      final verified=owner.transcriptHighlightPlan909(id);
      final rows=parseHighlightCues909(verified['cues'],(owner.project['tick_rate'] as int?)??1000);
      final index={for(final v in rows)v.id:v};
      if(ordered.any((v)=>!index.containsKey(v))){
        throw const FormatException('選んだ発話が保存済み文字起こしに見つかりません。');
      }
      return List<HighlightCue909>.unmodifiable(ordered.map((v)=>index[v]!));
    }
    String receipt(List<HighlightCue909> values)=>jsonEncode([
      for(final v in values)[v.id,v.start,v.duration,v.text],
    ]);
    final verified=read();
    final original=receipt(verified);
    IntroNarrationDraft914? result;
    var replied=false;
    await ai.planIntro914(productionJobs,verified,(draft){
      result=draft;replied=true;
    });
    check();
    if(receipt(read())!=original){
      throw StateError('選んだ発話が変わったため、古い原稿案を反映しません。');
    }
    if(!replied)throw StateError(ai.error.isEmpty?'ローカルAIから原稿案を取得できませんでした。':ai.error);
    final accepted=result;
    if(accepted==null)throw StateError('原稿案に使える短い発話を選べませんでした。原稿を直接入力できます。');
    return literalDigestIntro913(accepted.text);
  }
  void checkMultiDigest920(){
    if(!mounted||!writable||running||ai.busy||_digestIntroBusy913||
       hasExternalFx||transport.busPreviewInserts.isNotEmpty||transport.timelineInstruments.isNotEmpty){
      throw StateError('停止した編集可能なプロジェクトで実行してください。外部FXやライブ楽器が有効な場合は複数素材のまとめに対応していません。');
    }
  }
  Json planMultiDigestCues920(List<String> ids){
    checkMultiDigest920();
    return session!.planMultiDigestCues920(ids);
  }
  Json previewMultiDigest920(List<Json> items){
    checkMultiDigest920();
    return session!.previewMultiDigest920(items);
  }
  Json applyMultiDigest920(List<Json> items,Json expected,int rev,int at){
    checkMultiDigest920();
    final current=session!;
    if(current.revision!=rev||tick!=at||!sameDigestReceipt912(expected,current.previewMultiDigest920(items))){
      throw StateError('素材または配置順が変わりました。もう一度確認してください。');
    }
    return execute({'op':'apply_multi_digest920','items':items,'expected_plan':expected,
      'expected_revision':rev,'expected_tick':at});
  }
  bool _applyingMultiCaptions921=false;
  Json previewMultiDigestCaptions921(List<Json> items,SubtitleStyle827 style){
    checkMultiDigest920();
    if(_applyingMultiCaptions921)throw StateError('テロップを作成中です。');
    return session!.previewMultiDigestCaptions921(items,style.name);
  }
  Future<void> applyMultiDigestCaptions921(List<Json> items,Json reviewed,int rev,int at,SubtitleStyle827 style)async{
    if(_applyingMultiCaptions921)throw StateError('複数素材のテロップを作成中です。');
    checkMultiDigest920();
    final owner=session!,epoch=session!.projectEpoch454,selected=session!.selectionEpoch914,generation=ai.generation;
    final ordered=List<Json>.unmodifiable(items.map((v)=>Map<String,dynamic>.unmodifiable(v)));
    void check(){
      checkMultiDigest920();
      if(!identical(owner,session)||owner.revision!=rev||tick!=at||owner.projectEpoch454!=epoch||
         owner.selectionEpoch914!=selected||ai.generation!=generation){
        throw StateError('複数素材の選択・配置・再生位置が変わりました。もう一度確認してください。');
      }
    }
    check();
    final current=owner.previewMultiDigestCaptions921(ordered,style.name);
    if(!sameDigestReceipt912(current,reviewed)){
      throw StateError('同期テロップまたは配置案が変わりました。もう一度確認してください。');
    }
    final texts=multiDigestCaptionTexts921(current,current['digest'] as Json,ordered,style.name);
    _applyingMultiCaptions921=true;
    try{
      final home=await applicationDataRoot();
      final root=Directory('${home.path}/assets');
      await publishDigestCaptionPaths912(root,texts,check:check,
        paint:(text,path)=>renderSubtitle437(text,path,style827:style),commit:(paths){
          check();
          execute({'op':'apply_multi_digest_captions921','items':ordered,'expected_plan':current,'paths':paths,
            'expected_revision':rev,'expected_tick':at});
        });
    }finally{_applyingMultiCaptions921=false;}
  }
  Json previewMultiDigestChapters922(List<Json> items,List<Json> titles,SubtitleStyle827? style){
    checkMultiDigest920();
    if(_applyingMultiCaptions921)throw StateError('ダイジェストを作成中です。');
    return session!.previewMultiDigestChapters922(items,titles,style?.name);
  }
  Future<void> applyMultiDigestChapters922(List<Json> items,List<Json> titles,Json reviewed,int rev,int at,SubtitleStyle827? style)async{
    if(_applyingMultiCaptions921)throw StateError('ダイジェストを作成中です。');
    checkMultiDigest920();
    final owner=session!,epoch=session!.projectEpoch454,selected=session!.selectionEpoch914,generation=ai.generation;
    final ordered=List<Json>.unmodifiable(items.map((v)=>Map<String,dynamic>.unmodifiable(v)));
    final names=List<Json>.unmodifiable(titles.map((v)=>Map<String,dynamic>.unmodifiable(v)));
    void check(){
      checkMultiDigest920();
      if(!identical(owner,session)||owner.revision!=rev||tick!=at||owner.projectEpoch454!=epoch||
          owner.selectionEpoch914!=selected||ai.generation!=generation){
        throw StateError('素材の選択・配置・再生位置が変わりました。もう一度確認してください。');
      }
    }
    check();
    final current=owner.previewMultiDigestChapters922(ordered,names,style?.name);
    if(!sameDigestReceipt912(current,reviewed)){
      throw StateError('章マーカーまたは配置案が変わりました。もう一度確認してください。');
    }
    void commit(List<String> paths){
      check();
      execute({'op':'apply_multi_digest_chapters922','items':ordered,'chapter_titles':names,
        'expected_plan':current,'paths':paths,'expected_revision':rev,'expected_tick':at});
    }
    if(style==null){commit(const []);return;}
    final texts=multiDigestCaptionTexts921(current['captions'] as Json,current['digest'] as Json,ordered,style.name);
    _applyingMultiCaptions921=true;
    try{
      final home=await applicationDataRoot();
      final root=Directory('${home.path}/assets');
      await publishDigestCaptionPaths912(root,texts,check:check,
        paint:(text,path)=>renderSubtitle437(text,path,style827:style),commit:commit);
    }finally{_applyingMultiCaptions921=false;}
  }
  PreparedDigestIntro913? _preparedDigestIntro913;
  var _digestIntroBusy913=false;
  int _digestIntroToken913=0;
  void _expireDigestIntro913(){
    final p=_preparedDigestIntro913;
    _preparedDigestIntro913=null;
    if(p!=null&&!_digestIntroBusy913)unawaited(p.file.discard().catchError((Object _){}));
  }
  Future<void> discardDigestNarration913(Json bundle) async{
    final p=_preparedDigestIntro913;
    if(p==null||bundle['key']!=p.key||_digestIntroBusy913)return;
    _preparedDigestIntro913=null;
    await p.file.discard();
  }
  Future<Json> prepareDigestNarration913(String id,List<String> cues,bool captions,SubtitleStyle827 style,
      String script,NarrationVoice901 voice,int revision,int expectedTick) async{
    if(_digestIntroBusy913)throw StateError('導入ナレーションを処理しています');
    final text=literalDigestIntro913(script),owner=session;
    final epoch=owner?.projectEpoch454,aiEpoch=ai.generation;
    final ordered=List<String>.unmodifiable(cues);
    final speaker=voice.voice;
    final endpoint=speech.endpoint(speaker.provider),speed=speech.speed,volume=speech.volume;
    void check(){
      if(!mounted||owner==null||!identical(session,owner)||owner.projectEpoch454!=epoch||
        ai.generation!=aiEpoch||ai.busy||!writable||running||owner.revision!=revision||tick!=expectedTick||
        selection.length!=1||selection.single!=id||!hierarchyEditable(id)||!voice.matches(speech.cast)||
        speech.endpoint(speaker.provider)!=endpoint||speech.speed!=speed||speech.volume!=volume){
        throw StateError('対象・再生位置・話者またはプロジェクトが変わりました');
      }
    }
    check();
    final base=owner!;
    if(captions){
      base.transcriptHighlightCaptionBatchPreview912(id,ordered,style.name);
    }else{
      base.transcriptHighlightBatchPreview911(id,ordered);
    }
    final old=_preparedDigestIntro913;_preparedDigestIntro913=null;
    _digestIntroBusy913=true;
    DigestIntroFile913? audio;
    var prepared=false;
    try{
      if(old!=null)await old.file.discard();
      check();
      final wav=await speech.withDeckSpeech567(productionJobs,(client,report)async{
        final uri=speechEndpoint(endpoint);
        check();report.report(10);
        final voices=await client.voices(speaker.provider,uri);
        if(!voices.any((v)=>v.id==speaker.id))throw StateError('選んだ話者を確認できませんでした');
        check();
        final result=await client.synthesize(uri,speaker,text,speed,volume);
        check();report.report(95);
        return result;
      },(_){});
      final data=await applicationDataRoot();
      audio=await stageDigestIntro913(Directory('${data.path}/assets'),wav,check);
      check();
      final narration=Map<String,dynamic>.unmodifiable({'path':audio.path,'text':text,'provider':speaker.provider,'style_id':speaker.id});
      final preview=base.transcriptHighlightIntroPreview913(id,ordered,narration,captions?style.name:null);
      check();
      final bundle=PreparedDigestIntro913('digest-intro-${++_digestIntroToken913}',id,ordered,revision,expectedTick,
        narration,preview,audio,check);
      _preparedDigestIntro913=bundle;prepared=true;
      return bundle.bundle;
    }finally{
      _digestIntroBusy913=false;
      if(!prepared&&audio!=null)await audio.discard();
    }
  }
  void checkDigestChapters915(List<Json> titles,Json digest){
    snapshotDigestChapters915(titles,digest,project);
  }
  Future<void> applyDigestNarrationChapters915(Json bundle,List<Json> titles)=>applyDigestNarration913(bundle,titles);
  Future<void> applyHighlightCaptionBatchChapters915(String id,List<String> cues,Json plan,int rev,int time,
      SubtitleStyle827 style,List<Json> titles)=>applyHighlightCaptionBatch912(id,cues,plan,rev,time,style,titles);
  void checkDigestHeadings916(List<Json> titles,Json digest,bool markers){
    snapshotDigestChapters915(titles,digest,project,markers:markers);
  }
  Future<void> applyDigestNarrationHeadings916(Json bundle,SubtitleStyle827 style,List<Json> titles,bool markers)=>
      applyDigestNarration913(bundle,null,DigestHeadingRequest916(style,titles,markers));
  Future<void> applyHighlightHeadings916(String id,List<String> cues,Json digest,Json? captions,int rev,int at,
      SubtitleStyle827 style,List<Json> titles,bool markers)async{
    final heading=DigestHeadingRequest916(style,titles,markers);
    if(captions!=null){
      if(!sameDigestReceipt912(captions['digest'],digest))throw StateError('確認した映像と字幕の配置が一致しません。');
      final captionStyle=SubtitleStyle827.values.firstWhere((v)=>v.name==captions['style']);
      return applyHighlightCaptionBatch912(id,cues,captions,rev,at,captionStyle,null,heading);
    }
    final owner=session,epoch=session?.projectEpoch454,selEpoch=session?.selectionEpoch914,aiEpoch=ai.generation;
    final ordered=List<String>.unmodifiable(cues);
    void check(){
      if(!mounted||owner==null||!identical(owner,session)||owner.projectEpoch454!=epoch||
         owner.selectionEpoch914!=selEpoch||owner.revision!=rev||tick!=at||ai.generation!=aiEpoch||
         ai.busy||!writable||running||selection.length!=1||selection.single!=id||!hierarchyEditable(id)){
        throw StateError('素材または編集状態が変わりました。配置をもう一度確認してください。');
      }
    }
    check();
    final fresh=owner!.transcriptHighlightBatchPreview911(id,ordered);
    if(!sameDigestReceipt912(fresh,digest))throw StateError('見どころの配置が変わりました。');
    final verified=snapshotDigestChapters915(heading.titles,fresh,project,markers:markers);
    final root=Directory('${(await applicationDataRoot()).path}/assets');
    await publishDigestHeadings916(root,verified,heading.style,check:check,commit:(overlays){
      check();
      execute({'op':'apply_transcript_highlight_batch911','id':id,'cue_ids':ordered,
          'expected_revision':rev,'expected_tick':at,'expected_plan':fresh,'chapter_overlays':overlays,
          if(markers)'chapter_titles':verified});
    });
  }
  Future<void> applyDigestNarration913(Json bundle,[List<Json>? chapterTitles,DigestHeadingRequest916? heading]) async{
    final p=_preparedDigestIntro913;
    if(p==null||bundle['key']!=p.key||_digestIntroBusy913){
      throw StateError('準備したナレーションがありません。もう一度確認してください');
    }
    _digestIntroBusy913=true;
    var committed=false;
    void check(){
      if(!identical(_preparedDigestIntro913,p))throw StateError('確認したナレーションは破棄されました');
      p.check();
    }
    try{
      check();
      if(!sameDigestReceipt912(bundle['preview'],p.preview)){
        throw StateError('ナレーションの確認案が変わりました');
      }
      final rawDigest=p.preview['digest'];
      if(rawDigest is! Map<String,dynamic>)throw const FormatException('ダイジェストの確認案を読み込めません。');
      final verifiedHeadings=heading==null?null:snapshotDigestChapters915(heading.titles,rawDigest,project,markers:heading.markers);
      final titles=heading?.markers==true?verifiedHeadings:
        chapterTitles==null?null:snapshotDigestChapters915(chapterTitles,rawDigest,project);
      void submit(List<String> paths,[List<Json>? overlays]){
        check();
        execute({'op':'apply_transcript_highlight_intro913','id':p.id,'cue_ids':p.cues,'narration':p.narration,
          'expected_revision':p.revision,'expected_tick':p.tick,'expected_plan':p.preview,'paths':paths,
          if(titles!=null)'chapter_titles':titles,if(overlays!=null)'chapter_overlays':overlays});
        committed=true;
      }
      final captions=p.preview['captions'];
      final root=Directory('${(await applicationDataRoot()).path}/assets');
      Future<void> output(List<String> paths) async{
        if(heading==null||verifiedHeadings==null){submit(paths);return;}
        await publishDigestHeadings916(root,verifiedHeadings,heading.style,check:check,commit:(overlays)=>submit(paths,overlays));
      }
      if(captions==null){await output(const <String>[]);return;}
      if(captions is! Map||captions['captions'] is! List)throw const FormatException('導入付きテロップの確認案が不正です');
      final style=SubtitleStyle827.values.firstWhere((v)=>v.name==captions['style']);
      final rows=captions['captions'] as List,texts=<String>[];
      if(rows.length!=p.cues.length)throw const FormatException('導入付きテロップの本数が変更されました');
      for(var i=0;i<rows.length;i++){
        final row=rows[i];
        if(row is! Map||row['cue_id']!=p.cues[i]||row['text'] is! String)throw const FormatException('テロップの順番または原文が不正です');
        texts.add(row['text'] as String);
      }
      await publishDigestCaptionPaths912(root,texts,check:check,
        paint:(text,path)=>renderSubtitle437(text,path,style827:style),commit:output);
    }finally{
      if(identical(_preparedDigestIntro913,p))_preparedDigestIntro913=null;
      _digestIntroBusy913=false;
      if(!committed)await p.file.discard();
    }
  }
  Future<void> applyHighlightCaptionBatch912(String id,List<String> cues,Json expectedPlan,int revision,int expectedTick,SubtitleStyle827 style,
      [List<Json>? chapterTitles,DigestHeadingRequest916? heading]) async{
    final owner=session;
    final epoch=owner?.projectEpoch454,generation=ai.generation;
    final ordered=List<String>.unmodifiable(cues);
    void check(){
      if(!mounted||owner==null||!identical(session,owner)||owner.projectEpoch454!=epoch||
        ai.generation!=generation||ai.busy||!writable||running||owner.revision!=revision||tick!=expectedTick||
        selection.length!=1||selection.single!=id||!hierarchyEditable(id)){
        throw StateError('切り出し確認時の対象・再生位置・プロジェクトが変わりました');
      }
    }
    check();
    final current=owner!.transcriptHighlightCaptionBatchPreview912(id,ordered,style.name);
    if(!sameDigestReceipt912(current,expectedPlan))throw StateError('テロップの配置案が変わりました。もう一度確認してください');
    final digest=current['digest'];
    if(digest is! Map<String,dynamic>)throw const FormatException('ダイジェストの確認案を読み込めません。');
    final verifiedHeadings=heading==null?null:snapshotDigestChapters915(heading.titles,digest,project,markers:heading.markers);
    final titles=heading?.markers==true?verifiedHeadings:
      chapterTitles==null?null:snapshotDigestChapters915(chapterTitles,digest,project);
    final rows=current['captions'] as List;
    final texts=<String>[];
    for(var i=0;i<rows.length;i++){
      final row=rows[i];
      if(row is! Map||row['cue_id']!=ordered[i]||row['text'] is! String){
        throw const FormatException('テロップ候補の順番または原文が不正です');
      }
      texts.add(row['text'] as String);
    }
    final appData=await applicationDataRoot();
    await publishDigestCaptionPaths912(Directory('${appData.path}/assets'),texts,
      check:check,paint:(text,path)=>renderSubtitle437(text,path,style827:style),
      commit:(paths)async{
        void submit([List<Json>? overlays]){
          check();
          execute({'op':'apply_transcript_highlight_caption_batch912','id':id,'cue_ids':ordered,
            'expected_revision':revision,'expected_tick':expectedTick,'expected_plan':current,'paths':paths,
            if(titles!=null)'chapter_titles':titles,if(overlays!=null)'chapter_overlays':overlays});
        }
        if(heading==null||verifiedHeadings==null){submit();return;}
        await publishDigestHeadings916(Directory('${appData.path}/assets'),verifiedHeadings,heading.style,
          check:check,commit:(overlays)=>submit(overlays));
      });
  }
  Future<void> applyEditBatch902(EditBatch902 draft,NarrationVoice901? approved)async{
    final owner=session,v=draft.video;
    void check(){
      if(!mounted||owner==null||owner!=session||!writable||transport.running||
        rasterControls.projectEpoch!=draft.epoch||state['revision']!=v.revision||tick!=v.tick||
        selection.length!=1||selection.single!=v.id||!hierarchyEditable(v.id)||
        (draft.speech!=null&&(timelineFolder('タイムライン')!=draft.folder||
           (draft.folder!=null&&!hierarchyEditable(draft.folder!))||approved==null||!approved.matches(speech.cast)))){
        throw StateError('確認時の動画・配置位置・話者・プロジェクトが変わりました');
      }
    }
    check();
    if(draft.speech!=null)narrationStart901(v.tick,node(draft.folder));
    projectTransfer.previewVideoAgent437(v.command);
    Directory? stage;
    Json? caption;
    var committed=false;
    void apply([Json? clip]){
      check();
      if(draft.speech!=null&&clip==null)throw StateError('合成済み読み上げがありません');
      execute({'op':'apply_edit_batch902','expected_revision':v.revision,'expected_tick':v.tick,'steps':v.command['steps'],
        if(caption!=null)'caption':caption,if(clip!=null)'speech':{'clip':clip,'parent':draft.folder}});
      committed=true;
    }
    try{
      if(draft.caption!=null){
        final root=Directory((await applicationDataRoot()).path+'/assets');await root.create(recursive:true);
        stage=await root.createTemp('edit-batch902-');
        final path=stage.path+'/caption.png';
        await renderSubtitle437(draft.caption!,path,style827:draft.style);
        caption={'text':draft.caption,'path':path,'style':draft.style.name,'duration':draft.captionDuration};
        check();
      }
      final text=draft.speech;
      if(text==null){apply();}else{
        final voice=approved!;
        await speech.generateSingle901(productionJobs,applicationDataRoot,(clips,_){
          if(clips.length!=1)throw StateError('読み上げの件数が不正です');
          apply(clips.single);
        },text,voice.slot,voice.voice);
      }
    }finally{if(!committed&&stage!=null&&await stage.exists())await stage.delete(recursive:true);}
  }
  Future<void> applyNarration901(NarrationDraft901 draft,NarrationVoice901 approved)async{
    final owner=session;
    void check(){
      if(!mounted||owner==null||owner!=session||!writable||transport.running||
         rasterControls.projectEpoch!=draft.projectEpoch||state['revision']!=draft.revision||
         tick!=draft.tick||timelineFolder('タイムライン')!=draft.folder||
         (draft.folder!=null&&!hierarchyEditable(draft.folder!))||!approved.matches(speech.cast)){
        throw StateError('配置位置・話者・プロジェクトが変わりました');
      }
    }
    check();
    final start=narrationStart901(draft.tick,node(draft.folder));
    await speech.generateSingle901(productionJobs,applicationDataRoot,(clips,gap){
      check();
      execute({'op':'publish_speech','clips':clips,'parent':draft.folder,'start':start,
        'gap_ms':gap,'expected_revision':draft.revision,'expected_tick':draft.tick});
    },draft.text,approved.slot,approved.voice);
  }
  void generateSpeech()=>guarded(()async{
    if(session==null||project['read_only']==true)throw StateError('編集可能なプロジェクトが必要です');
    stop();final revision=state['revision'] as int,at=tick;
    final scope=timelineFolder('タイムライン'),parent=node(scope);
    if(parent!=null&&!hierarchyEditable(scope!))throw StateError('配置先フォルダーがロックされています');
    final end=parent==null?null:(parent['start'] as int)+(parent['duration'] as int);
    final low=parent==null?0:math.max(0,parent['start'] as int);
    if(end!=null&&end<=low)throw StateError('フォルダーに配置可能な時間範囲がありません');
    final start=end==null?at:at.clamp(low,end-1).toInt();
    await speech.generate(productionJobs,applicationDataRoot,(clips,gap){
      if(!mounted||timelineFolder('タイムライン')!=scope)throw StateError('配置先が変わりました');
      execute({'op':'publish_speech','clips':clips,'parent':scope,'start':start,'gap_ms':gap,'expected_revision':revision,'expected_tick':at});
    });
  });
  void importCompactAudio()=>guarded(()async{
    final file=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'WAV',extensions:['wav'],uniformTypeIdentifiers:['com.microsoft.waveform-audio'])]);
    if(file==null||!mounted)return;
    if(await file.length()==0)throw StateError('空のWAVです');
    stop();final rev=state['revision'];final parent=Directory('${(await applicationDataRoot()).path}/assets');await parent.create(recursive:true);
    final target=await parent.createTemp('opus-');final staged=File('${target.path}/source.wav');final dest=File('${target.path}/audio.opus');
    var registered=false;
    try{
      await file.saveTo(staged.path);
      await productionJobs.run<Json>('audio.import',(_)=>runAudioJob({'op':'convert_opus','source':staged.path,'path':dest.path}));
      if(!mounted)return;if(state['revision']!=rev)throw StateError('プロジェクトが変更されました');
      final name=file.name.replaceFirst(RegExp(r'\.wav$',caseSensitive:false),'')+'.opus';
      execute({'op':'add_playable_media','name':name,'kind':'audio','path':dest.path,'original_path':dest.path,'expected_revision':rev});
      registered=assets.any((a)=>a['path']==dest.path);
    }finally{if(registered){if(await staged.exists())await staged.delete();}else{await target.delete(recursive:true);}}
  });
  void exportOpus()=>guarded(()async{
    stop();final snapshot=project,start=tick,main=transport.mainPreviewInsert?.exportSnapshot(),inserts=snapshotLaneFx(),buses=[for(final fx in transport.busPreviewInserts)fx.exportSnapshot()];
    requireSavedDawInstruments(snapshot,transport.timelineInstruments);requireSavedDawBusFx(snapshot,buses);
    final instruments=[for(final i in transport.timelineInstruments)i.exportSnapshot(snapshot)];
    final wet=main!=null||inserts.isNotEmpty||instruments.isNotEmpty||buses.isNotEmpty;
    final end=timelineEnd;
    if(end<=start)throw StateError('再生位置以降に素材がありません');
    final duration=end-start;
    if(wet){if(!await confirmWetFxExport('Opus',main,inserts,instruments,buses))return;}else if(!await confirmDryFxExport())return;
    final dir=Directory('${(await applicationDataRoot()).path}/exports');await dir.create(recursive:true);
    final path='${dir.path}/mix-${DateTime.now().microsecondsSinceEpoch}.opus';
    if(!mounted)return;
    final result=await productionJobs.run<Json>('export.audio',(r)async{
      if(!wet)return runAudioJob({'op':'render_opus','path':path,'start':start,'duration':duration},project:snapshot);
      final stage=await dir.createTemp('.fx-opus-');
      try{
        final source='${stage.path}/fx-mix.wav',output='${stage.path}/mix.opus';
        await renderDawFxWave(snapshot,start,duration,source,main:main,inserts:inserts,instruments:instruments,busInserts:buses,progress:(v)=>r.report(v*80~/100));
        await runAudioJob({'op':'render_fx_opus','source':source,'path':output,'start':start,'duration':duration},project:snapshot);
        final encoded=File(output);if(await encoded.length()==0||await File(path).exists())throw StateError('FX Opus publication check');
        await encoded.rename(path);return {'message':'外部FX付きOpus: $path'};
      }finally{await stage.delete(recursive:true);}
    });
    if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(result['message'] as String)));
  });
  void exportSequence()=>guarded(()async{
    stop();final snapshot=project,normalStart=tick,tickRate=rate,main=transport.mainPreviewInsert?.exportSnapshot(),inserts=snapshotLaneFx(),buses=[for(final fx in transport.busPreviewInserts)fx.exportSnapshot()];
    final owner=session,epoch=session?.projectEpoch454,selectionEpoch=session?.selectionEpoch914;
    final revision=session?.revision,reviewTick=tick;
    Json? approvedDigest;
    String? digestError;
    try{approvedDigest=owner?.planDigestExport917();}catch(e){digestError='選択したダイジェストの範囲を使えません。$e';}
    final digest=approvedDigest==null?null:DigestExportRange917.parse(approvedDigest);
    void recheckDigest(){
      if(!mounted||owner==null||!identical(session,owner)||owner.projectEpoch454!=epoch||
         owner.selectionEpoch914!=selectionEpoch||owner.revision!=revision||tick!=reviewTick||running||
         !sameDigestReceipt912(approvedDigest,owner.planDigestExport917())){
        throw StateError('選択や編集が変わりました。書き出し範囲を確認し直してください。');
      }
    }
    final approvedInstruments=List.of(transport.timelineInstruments);
    final activeFx=main!=null||inserts.isNotEmpty||approvedInstruments.isNotEmpty||buses.isNotEmpty;
    bool liveIsolationBlocked()=>hasExternalFx||transport.busPreviewInserts.isNotEmpty||transport.timelineInstruments.isNotEmpty;
    DigestIsolation918? approvedIsolation;
    String? isolationError;
    if(digest!=null){
      try{
        if(liveIsolationBlocked())throw StateError('外部FXやライブ楽器が有効です。通常合成の範囲出力を使ってください。');
        approvedIsolation=owner!.prepareDigestExport918(approvedDigest!);
      }catch(e){isolationError=e.toString();}
    }
    var selectIsolated=false,includeSrt919=false,includeChapters919=false;
    DigestSidecarPlan919? sidecars919;
    Json? exactSidecars919;
    String? sidecarError919;
    if(approvedIsolation!=null){
      try{
        exactSidecars919=owner!.prepareDigestSidecars919(approvedDigest!);
        sidecars919=parseDigestSidecars919(exactSidecars919,approvedDigest);
      }catch(e){sidecarError919=e.toString();}
    }
    bool publishSidecars919()=>selectIsolated&&(includeSrt919||includeChapters919);
    void resetSidecars919(){includeSrt919=false;includeChapters919=false;}
    void recheckSidecars919(){
      if(!publishSidecars919())return;
      if(sidecars919==null||exactSidecars919==null||
         !sameDigestReceipt912(exactSidecars919,owner!.prepareDigestSidecars919(approvedDigest!))){
        throw StateError('字幕またはチャプターが変わりました。書き出し前に確認し直してください。');
      }
    }
    void recheckIsolation(){
      if(!selectIsolated)return;
      recheckDigest();
      if(liveIsolationBlocked()||approvedIsolation==null){
        throw StateError('外部FXやライブ楽器の設定が変わったため、ダイジェストだけの書き出しを中止しました。');
      }
      final latest=owner!.prepareDigestExport918(approvedDigest!);
      recheckSidecars919();
      if(!sameDigestReceipt912(latest.project,approvedIsolation.project)){
        throw StateError('書き出すダイジェストが変更されました。もう一度確認してください。');
      }
    }
    final normalEnd=timelineEnd;
    if(normalEnd<=normalStart&&digest==null)throw StateError('再生位置以降に素材がありません');
    var fps=30,width=960;var format='avi',captionMode943='burn';bool movie()=>format!='png';
    var selectDigest=normalEnd<=normalStart&&digest!=null;
    int rangeStart()=>selectDigest?digest!.start:normalStart;
    int rangeEnd()=>selectDigest?digest!.end:normalEnd;
    bool eightK()=>format=='png'||format=='hevc'&&(mediaMp4Transport=='ffmpeg'||mediaMp4Transport=='ffi_ffmpeg');
    int outputDuration()=>rangeEnd()-rangeStart();
    final accepted=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,update){
      final duration=outputDuration();
      return AlertDialog(title: Text(avsMessage822(context,'gui.20900d8a5eae28f9')),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
        Wrap(spacing:6,children:[for(final item in [('h264','MP4 / H.264 + AAC'),('hevc','MP4 / HEVC + AAC'),('avi','AVI（MJPEG＋PCM）'),('png','PNG連番')])ChoiceChip(label:Text(avsText822(ctx,item.$2)),selected:format==item.$1,onSelected:!mediaMp4Supported&&(item.$1=='h264'||item.$1=='hevc')?null:(_)=>update((){format=item.$1;if(!eightK()&&width>3840)width=3840;}))]),
        Text(movie()?avsMessage822(context,'gui.03e977c4199b4bc5'):avsMessage822(context,'gui.a102b8f81c69bc5c')),
        if(movie()&&activeFx&&!selectIsolated) Text(avsMessage822(context,'gui.d368fab90476ed7c')),
        Wrap(spacing:6,children:[for(final f in [24,25,30,48,50,60,120])ChoiceChip(label:Text('$f fps'),selected:fps==f,onSelected:(_)=>update(()=>fps=f))]),
        Wrap(spacing:6,children:[for(final w in [640,960,1280,1920,2560,3840,if(eightK())7680])ChoiceChip(label:Text('$w × ${w*9~/16}'),selected:width==w,onSelected:(_)=>update(()=>width=w))]),
        DigestExportRangeControl917(digest:digest,enabled:selectDigest,rate:tickRate,
          onChanged:(v)=>update((){selectDigest=v;if(!v){selectIsolated=false;resetSidecars919();}}),
          isolated:selectIsolated,isolationError:isolationError,
          onIsolatedChanged:approvedIsolation==null?null:(v)=>update((){selectIsolated=v;if(!v)resetSidecars919();})),
        if(!selectDigest&&movie())DropdownButtonFormField<String>(initialValue:captionMode943,
          decoration: InputDecoration(labelText:avsMessage822(context,'gui.8c180537b5aaf6f1')),
          items:[for(final (id,label) in [('burn','映像に焼き込む（既定）'),('both-srt','焼き込み ＋ 別SRT'),('srt','別SRTのみ'),('both-vtt','焼き込み ＋ 別WebVTT'),('vtt','別WebVTTのみ')])
            DropdownMenuItem(value:id,child:Text(avsText822(ctx,label)))],onChanged:(v)=>update(()=>captionMode943=v??'burn')),
        if(selectIsolated)DigestSidecarControl919(plan:sidecars919,rate:tickRate,
          subtitles:includeSrt919,chapters:includeChapters919,error:sidecarError919,
          onSubtitles:(v)=>update(()=>includeSrt919=v),onChapters:(v)=>update(()=>includeChapters919=v)),
        if(digestError!=null)Text(digestError),
        Text(avsFormat822(context,'format.b15ae6213aeeb713',{'v1': ((rangeStart() / tickRate).toStringAsFixed(3)).toString(), 'v2': ((rangeEnd() / tickRate).toStringAsFixed(3)).toString(), 'v3': ((duration.clamp(0, 3600000000) / tickRate).toStringAsFixed(3)).toString(), 'v4': (((duration.clamp(0, 3600000000) * fps + tickRate - 1) ~/ tickRate)).toString()})),
      ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),FilledButton(onPressed:outputDuration()<=0?null:()=>Navigator.pop(ctx,true),child:Text(selectDigest?avsMessage822(context,'gui.acef6112625a5441'):avsMessage822(context,'gui.179bc4c65654b3d6')))]);
    }));
    if(accepted!=true||!mounted)return;
    final start=rangeStart(),duration=outputDuration();
    if(duration<=0)return;
    Directory? digestParent;
    final standardSidecar943=!selectDigest&&movie()&&captionMode943!='burn';
    final sidecarVtt943=captionMode943.endsWith('vtt');
    final captionRows943=standardSidecar943?captionSidecar943(snapshot,start,start+duration,tickRate):null;
    if(captionRows943?.isEmpty==true)throw StateError('書き出し範囲に、表示中の最上位字幕がありません');
    final suppressCaptionPixels943=standardSidecar943&&(captionMode943=='srt'||captionMode943=='vtt');
    final renderProject=selectIsolated?approvedIsolation!.project:suppressCaptionPixels943?withoutRootCaptionClips943(snapshot):snapshot;
    if(selectDigest){
      recheckDigest();
      if(Platform.isAndroid||Platform.isIOS){
        digestParent=Directory('${(await applicationDataRoot()).path}/exports');
      }else{
        final chosen=await getDirectoryPath(confirmButtonText:avsText822(context,'このフォルダーを使用'));
        if(chosen==null||!mounted)return;
        digestParent=Directory(chosen);
      }
      recheckDigest();
      final detail=avsFormat822(context,'export.digestRangeDetail',{'start':(start/tickRate).toStringAsFixed(3),'end':(rangeEnd()/tickRate).toStringAsFixed(3),'duration':(duration/tickRate).toStringAsFixed(3)});
      recheckIsolation();
      final modeNote=avsText822(context,selectIsolated
        ?'見どころ・冒頭ナレーション・同期テロップ・章見出しだけを書き出します。重なった他の映像・音声は入りません。'
        :'範囲内の他の素材も、通常の合成どおり含まれます。');
      final sidecarNote=publishSidecars919()
        ?avsFormat822(context,'export.digestSidecarNote',{'items':[if(includeSrt919)avsText822(context,'SRT字幕'),if(includeChapters919)avsText822(context,'チャプター時刻テキスト')].join(' / ')})
        :'';
      final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
        title: Text(avsMessage822(context,'gui.eae9a269bcf9b473')),
        content:Text(avsFormat822(context,'format.139055b1e9c557dc',{'v1': (detail).toString(), 'v2': (digestParent!.path).toString(), 'v3': (modeNote).toString(), 'v4': (sidecarNote).toString()})),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),
          FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.0e72903d705f4dac')))]));
      if(confirmed!=true||!mounted)return;
      recheckDigest();
    }
    if((format=='h264'||format=='hevc')&&mediaMp4Transport=='ffmpeg'){
      try{await findMediaFfmpeg();}on MediaEnvironmentMissing{if(!mounted||!await setupMediaTools(context))return;}
      if(!mounted)return;
      if(!identical(snapshot,project)&&jsonEncode(snapshot)!=jsonEncode(project))throw StateError('環境導入中にプロジェクトが変更されました');
    }
    if(movie()&&!selectIsolated){requireSavedDawInstruments(snapshot,approvedInstruments);requireSavedDawBusFx(snapshot,buses);}
    final instruments=movie()&&!selectIsolated?[for(final i in approvedInstruments)i.exportSnapshot(snapshot)]:<DawTimelineInstrument>[];
    final wet=movie()&&activeFx&&!selectIsolated;
    if(wet){if(!await confirmWetFxExport(format=='avi'?'AVI':'MP4',main,inserts,instruments,buses))return;}else if(movie()&&!selectIsolated&&!await confirmDryFxExport())return;
    final dir=digestParent??Directory('${(await applicationDataRoot()).path}/exports');
    if(digestParent==null||Platform.isAndroid||Platform.isIOS){await dir.create(recursive:true);}
    if(selectDigest){recheckDigest();recheckIsolation();}
    final compressed=format=='h264'||format=='hevc';
    if(!mounted)return;
    final target=selectDigest?await DigestExportTarget917.create(dir,format):null;
    final path=target?.path??'${dir.path}/${movie()?'movie':'sequence'}-${DateTime.now().microsecondsSinceEpoch}${compressed?'.mp4':''}';
    late final Directory job;
    try{
      if(selectDigest){recheckDigest();recheckIsolation();}
      job=await (target?.root??dir).createTemp('.export-job-');
      if(!mounted){await job.delete(recursive:true);await target?.discard();return;}
      if(selectDigest){
        try{recheckDigest();recheckIsolation();}catch(_){await job.delete(recursive:true);rethrow;}
      }
    }catch(_){await target?.discard();rethrow;}
    ProductionReporter? reporter;
    final cancelFile=File('${job.path}/cancel');
    void checkCancel(){if(cancelFile.existsSync())throw const ProductionCancelled();}
    final result=productionJobs.run<Json>('export.video',(r)async{reporter=r;try{
      String? fxWave;
      if(wet){fxWave='${job.path}/fx-mix.wav';await renderDawFxWave(snapshot,start,duration,fxWave,main:main,inserts:inserts,instruments:instruments,busInserts:buses,progress:(v)=>r.report(v*50~/100),check:checkCancel);}
      checkCancel();
      Future<Json> render(String destination)async=>compressed
        ?await exportMp4(renderProject,destination,job,start,duration,tickRate,fps,width,width*9~/16,hevc:format=='hevc',fxWave:fxWave,report:r.report)
        :await exportGpuSequence(renderProject,{'op':movie()?'render_movie':'render_sequence','path':destination,'start':start,'duration':duration,'fps':fps,'width':width,'height':width*9~/16,'control':job.path,if(fxWave!=null)'fx_wave':fxWave});
      final output=publishSidecars919()
        ?await publishDigestSidecarBundle919(target!.root,job,format,sidecars919!,tickRate,
          subtitles:includeSrt919,chapters:includeChapters919,check:checkCancel,render:render)
        :await render(path);
      File? exportedSidecar946;
      if(captionRows943!=null){
         checkCancel();
         final ext=sidecarVtt943?'vtt':'srt';
         final dest=File('$path.$ext'),temp=File('${job.path}/captions.$ext');
         if(await dest.exists())throw StateError('同名の字幕ファイルが存在します');
         await temp.writeAsString(subtitleFile942(captionRows943,vtt:sidecarVtt943),flush:true);
         checkCancel();exportedSidecar946=await temp.rename(dest.path);
       }
      target?.markPublished();
       final delivery=await publishedExportFiles946(path,movie:movie(),mp4:compressed,
         sidecar:exportedSidecar946,digestRoot:publishSidecars919()?target?.root:null);
       return {...output,'export_files946':delivery};
    }catch(e){if(e.toString().contains('export cancelled'))throw const ProductionCancelled();rethrow;}},onCancel:()=>cancelFile.writeAsStringSync('',flush:true));
    // Attach an error listener immediately, including while the dialog is mounting.
    unawaited(result.then<void>((_) {},onError:(Object e,StackTrace st){}));
    try{await showDialog<void>(context:context,barrierDismissible:false,builder:(_)=>ExportProgress(job:job,result:result,onProgress:(v)=>reporter?.report(compressed?(wet?50+v*30~/100:v*70~/100):(wet?50+v~/2:v)),onCancel:(){if(!productionJobs.cancel('export.video'))throw StateError('書き出しは実行中ではありません');}));}
    finally{try{await result;}catch(_){}try{await job.delete(recursive:true);}catch(e){debugPrint('export control cleanup: $e');}
      try{await target?.discard();}catch(e){debugPrint('digest export cleanup: $e');}}
  });
  Future<void> registerGeneratedMusic463(GeneratedMusic463 music,int revision,int generation,{String? lane,String? scope,int? start,bool split465=false})async{
    bool valid()=>mounted&&writable&&!running&&!ai.busy&&ai.generatedMusic463.contains(music)&&state['revision']==revision&&ai.generation==generation;
    if(!valid())throw StateError('生成MIDI登録対象が変更されました');final root=Directory('${(await applicationDataRoot()).path}/assets');await root.create(recursive:true);final dir=await root.createTemp('generated-midi-');var committed=false;
    try{final file=File('${dir.path}/score.mid');if(!valid())throw StateError('生成MIDI登録対象が変更されました');execute({'op':'add_generated_music463','name':'AI作曲','path':file.path,'prompt_id':music.promptId,'prompt':music.prompt,'bpm':music.bpm,'bars':music.bars,'program':music.program,'notes':music.notes,if(music.parts464.isNotEmpty)'parts464':[for(final p in music.parts464)p.notes],if(split465)'split465':true,'expected_revision':revision,if(lane!=null)...{'lane':lane,'parent':scope,'start':start}});committed=true;ai.removeGeneratedMusic463(music);if(mounted)setState(()=>assetId=assets.firstWhere((a)=>a['path']==file.path)['id'] as String);}finally{if(!committed&&await dir.exists())await dir.delete(recursive:true);}
  }
  Future<void> registerGeneratedAudio470(GeneratedAudio470 audio,int revision,int generation,{String? lane,String? scope,int? start})async{
    bool valid()=>mounted&&writable&&(lane==null||!running)&&!ai.busy&&ai.generatedAudio470.contains(audio)&&state['revision']==revision&&ai.generation==generation;
    if(!valid())throw StateError('生成音声登録対象が変更されました');final root=Directory('${(await applicationDataRoot()).path}/assets');await root.create(recursive:true);final dir=await root.createTemp('generated-audio-');var committed=false;
    try{final file=File('${dir.path}/audio.wav');await file.writeAsBytes(audio.bytes,flush:true);if(!valid())throw StateError('生成音声登録対象が変更されました');execute({'op':'add_generated_audio470','name':audio.label,'path':file.path,'prompt_id':audio.promptId,'prompt':audio.label,'expected_revision':revision,if(lane!=null)...{'lane':lane,'parent':scope,'start':start}});committed=true;ai.removeGeneratedAudio470(audio);if(mounted)setState(()=>assetId=assets.firstWhere((a)=>a['path']==file.path)['id'] as String);}finally{if(!committed&&await dir.exists())await dir.delete(recursive:true);}
  }
  Future<void> registerGeneratedVideo443(GeneratedVideo443 video,int revision,int generation,{String? lane,String? scope,int? start})async{
    bool valid()=>mounted&&writable&&(lane==null||!running)&&!ai.busy&&ai.generatedVideos443.contains(video)&&state['revision']==revision&&ai.generation==generation;
    if(!valid())throw StateError('生成動画登録対象が変更されました');final root=Directory('${(await applicationDataRoot()).path}/assets');await root.create(recursive:true);final dir=await root.createTemp('generated-video-');var committed=false;
    try{final file=File('${dir.path}/video.avi');await file.writeAsBytes(video.bytes,flush:true);if(!valid())throw StateError('生成動画登録対象が変更されました');execute({'op':'add_generated_video443','name':video.label559,'path':file.path,'prompt_id':video.promptId,'prompt':video.prompt,'expected_revision':revision,if(lane!=null)...{'lane':lane,'parent':scope,'start':start}});committed=true;ai.removeGeneratedVideo443(video);if(mounted)setState(()=>assetId=assets.firstWhere((a)=>a['path']==file.path)['id'] as String);}finally{if(!committed&&await dir.exists())await dir.delete(recursive:true);}
  }
  Future<void> registerGenerated(GeneratedImage image,int revision,int generation)=>registerGenerated435(image,revision,generation);
  Future<void> registerGenerated435(GeneratedImage image,int revision,int generation,{String? lane,String? scope,int? start})async{
    bool valid()=>mounted&&writable&&(lane==null||!running)&&!ai.busy&&ai.generatedImages.contains(image)&&state['revision']==revision&&ai.generation==generation;
    if(!valid())throw StateError('生成画像登録対象が変更されました');final root=Directory('${(await applicationDataRoot()).path}/assets');await root.create(recursive:true);final dir=await root.createTemp('generated-');var committed=false;
    try{final file=File('${dir.path}/image.png');await file.writeAsBytes(image.image.png,flush:true);if(!valid())throw StateError('生成画像登録対象が変更されました');execute({'op':'add_generated_image','name':image.image.candidate.title,'path':file.path,'prompt_id':image.promptId,'prompt':image.prompt,'expected_revision':revision,if(lane!=null)...{'lane':lane,'parent':scope,'start':start}});committed=true;ai.removeGenerated(image);if(mounted)setState(()=>assetId=assets.firstWhere((a)=>a['path']==file.path)['id'] as String);}finally{if(!committed&&await dir.exists())await dir.delete(recursive:true);}
  }
  Future<void> acceptMedia(MediaAnalysisProposal p,int generation)async{
    bool valid()=>mounted&&writable&&!ai.busy&&identical(ai.mediaProposal,p)&&state['revision']==p.revision&&ai.generation==generation&&assetId==p.id;
    if(!valid())throw StateError('解析対象が変更されました');final stat=await File(p.path).stat();if(!valid()||stat.size!=p.size||stat.modified.millisecondsSinceEpoch!=p.modified)throw StateError('解析対象が変更されました');execute(p.command);ai.clearMedia();
  }
  Future<void> registerReference(ReferencePreview preview,int revision,int generation)async{
    if(!writable||ai.busy||!identical(ai.referencePreview,preview)||state['revision']!=revision||ai.generation!=generation)throw StateError('資料登録対象が変更されました');
    final root=await applicationDataRoot(),parent=Directory('${root.path}/assets');await parent.create(recursive:true);final dir=await parent.createTemp('reference-');var committed=false;
    try{final file=File('${dir.path}/reference.png');await file.writeAsBytes(preview.png,flush:true);
      if(!mounted||!writable||ai.busy||!identical(ai.referencePreview,preview)||state['revision']!=revision||ai.generation!=generation)throw StateError('資料登録対象が変更されました');
      execute({'op':'add_reference_image','name':preview.candidate.title,'path':file.path,'provenance':preview.candidate.provenance,'expected_revision':revision});committed=true;
      final registered=assets.where((a)=>a['path']==file.path);if(registered.length==1&&mounted)setState(()=>assetId=registered.single['id'] as String);
    }finally{if(!committed&&await dir.exists())await dir.delete(recursive:true);}
  }
  Future<void> acceptVision(VisionProposal proposal,int generation)async{
    if(!writable||ai.busy||!identical(ai.visionProposal,proposal)||state['revision']!=proposal.revision||ai.generation!=generation||assetId!=proposal.id)throw StateError('解析対象が変更されました');
    final stat=await File(proposal.path).stat();
    if(proposal.sourceStamp458!=null&&await ClipStripCache.sourceStamp(proposal.path)!=proposal.sourceStamp458)throw StateError('動画素材が変更されました');
    if(!mounted||!writable||ai.busy||!identical(ai.visionProposal,proposal)||state['revision']!=proposal.revision||ai.generation!=generation||assetId!=proposal.id||stat.size!=proposal.size||stat.modified.millisecondsSinceEpoch!=proposal.modified)throw StateError('解析対象が変更されました');
    execute(proposal.command);ai.clearVision();
  }
  Future<File> prepareMediaWithSetup(File original,Directory target,String kind,{PoolImport454? batch})async{
    try{return await preparePlayableMedia(original,target,kind,cancel:batch?.mediaCancel);}on MediaEnvironmentMissing{
      if(batch!=null){await waitPoolImport454(batch,phase:'環境導入待ち');}
      if(!mounted||!await setupMediaTools(context))rethrow;
      if(!mounted||batch!=null&&!batch.valid(session))throw StateError('編集先が閉じられました');
      if(batch!=null)setState((){pendingImportPhase454='再生検査・索引生成中（編集可能）';pendingImportProgress456=null;});
      return await preparePlayableMedia(original,target,kind,cancel:batch?.mediaCancel);
    }
  }
  void cancelPoolImport454(){final batch=poolImport454;if(batch==null||batch.cancelled)return;setState((){batch.cancelled=true;pendingImportPhase454='取消済み・処理終了待ち';pendingImportProgress456=null;});}
  void checkPoolImport454(PoolImport454 batch){if(!mounted||!identical(poolImport454,batch)||!batch.valid(session))throw StateError('素材取り込みを取り消しました');}
  // Keep playback and edits available during copying/indexing. Publishing is
  // synchronous, only when no transport/gesture/draft or foreground job is active.
  bool get poolImportIdle454=>!busy&&!running&&!transport.monitoring&&gesture==null&&!rasterControls.editing&&!rasterControls.hasDraft&&!rasterControls.hasCompositeDraft&&!rasterControls.compositeSaving&&!productionJobs.hasActive&&!ai.busy&&!speech.generating;
  Future<void> waitPoolImport454(PoolImport454 batch,{required String phase})async{
    checkPoolImport454(batch);
    if(pendingImportPhase454!=phase)setState((){pendingImportPhase454=phase;pendingImportProgress456=null;});
    while(!poolImportIdle454){
      await Future<void>.delayed(const Duration(milliseconds:200));checkPoolImport454(batch);
    }
    checkPoolImport454(batch);
  }
  void addAsset()async{
    final owner=session;if(owner==null||!writable||poolImport454!=null)return;
    final batch=PoolImport454(owner),failures=<String>[];
    setState((){poolImport454=batch;pendingMediaImport='ファイル選択';pendingImportPhase454='ファイル選択待ち';});
    try{
      final files=await pickFiles590(registerCancel:(cancel){batch.cancelPicker590=cancel;if(batch.cancelled)cancel();});batch.cancelPicker590=null;checkPoolImport454(batch);
      for(final file in files){
        if(!mounted||!batch.valid(session))break;
        final media=mediaKind(file.name.split('.').last.toLowerCase());
        try{
          setState((){pendingMediaImport=file.name;pendingImportPhase454='準備中';pendingImportProgress456=null;});
          if(media!=null){await importPoolFile(file,batch:batch);}
          else{
            // Preserve the existing foreground contract for non-media importers.
            do{await waitPoolImport454(batch,phase:'登録待ち');checkPoolImport454(batch);}while(!poolImportIdle454);
            setState(()=>busy=true);try{await importPoolFile(file);}finally{if(mounted)setState(()=>busy=false);}
          }
        }catch(e){if(!batch.valid(session)||!mounted)break;failures.add('${file.name}: $e');}
      }
    }catch(e){if(mounted&&batch.valid(session))failures.add(e.toString());}
    finally{if(mounted&&identical(poolImport454,batch))setState((){poolImport454=null;pendingMediaImport=null;pendingImportPhase454='';pendingImportProgress456=null;if(batch.valid(session)&&failures.isNotEmpty)error=failures.join('\n');});}
  }
  // Bind the callback to the current document, including its load epoch.
  Future<void> Function(String,int) bindGeneratedOutput510(){
    final owner=session,epoch=owner?.projectEpoch454;
    return (path,size)async{
      if(owner==null||!identical(session,owner)||owner.projectEpoch454!=epoch||!mounted||!writable||poolImport454!=null)throw StateError('素材取り込み先が変更されたか処理中です');
      final batch=PoolImport454(owner),file=File(path);
      final ext=file.path.split('.').last.toLowerCase();
      if(mediaKind(ext)==null&&!(const {'png','jpg','jpeg','webp','bmp','gif'}).contains(ext))throw StateError('未対応の生成素材形式');
      setState((){poolImport454=batch;pendingMediaImport=file.uri.pathSegments.last;pendingImportPhase454='ComfyUI生成素材を取り込み中';pendingImportProgress456=null;});
      try{
        if(await FileSystemEntity.type(path,followLinks:false)!=FileSystemEntityType.file||await file.resolveSymbolicLinks()!=path||await file.length()!=size||size<=0)throw StateError('生成素材が変更されました');
        checkPoolImport454(batch);
        await importPoolFile(XFile(path),batch:batch);
      }finally{if(mounted&&identical(poolImport454,batch))setState((){poolImport454=null;pendingMediaImport=null;pendingImportPhase454='';pendingImportProgress456=null;});}
    };
  }
  Future<void> interpolateVideo468(Json asset,int fps)async{
    final owner=session;if(owner==null||!writable||poolImport454!=null||asset['kind']!='video')return;
    final live=assets.where((a)=>a['id']==asset['id']&&a['path']==asset['path']).firstOrNull;if(live==null)return;
    final meta=live['legacy'],original=meta is Map?meta['media_original_path']:null;
    final path=original is String?original:live['path'];if(path is! String||path.startsWith('avs-live://'))return;
    final batch=PoolImport454(owner);Directory? temp;
    setState((){poolImport454=batch;pendingMediaImport='${asset['name']}';pendingImportPhase454='中間フレーム生成中（FFmpeg CPU）';pendingImportProgress456=null;});
    try{
      temp=await Directory.systemTemp.createTemp('avs-interpolate468-');checkPoolImport454(batch);
      batch.mediaCancel=MediaCancel455('${temp.path}/cancel');
      final output=File('${temp.path}/補間-${fps}fps.mkv');
      await interpolateMedia468(File(path),output,fps,batch.mediaCancel!);checkPoolImport454(batch);
      // Standard managed-media import; source placement and timing stay intact.
      await importPoolFile(XFile(output.path),batch:batch);
    }catch(e){if(mounted&&batch.valid(session))setState(()=>error='$e');}
    finally{try{if(temp!=null&&await temp.exists())await temp.delete(recursive:true);}catch(e){if(mounted&&batch.valid(session))setState(()=>error='一時ファイルの削除: $e');}if(mounted&&identical(poolImport454,batch))setState((){poolImport454=null;pendingMediaImport=null;pendingImportPhase454='';pendingImportProgress456=null;});}
  }
  Future<void> importPoolFile(XFile file,{PoolImport454? batch})async{
    final ext=file.name.split('.').last.toLowerCase();if(ext=='obj'){await importObjFile(file);return;}if(ext=='glb'||ext=='gltf'){await importGltfFile(file);return;}
    final media=mediaKind(ext),kind=media??const {'png':'image','jpg':'image','jpeg':'image','webp':'image','bmp':'image','gif':'image','mid':'midi','midi':'midi','svg':'vector','avsv':'vector','avsm':'model3d','txt':'text','inp':'puppet','inx':'puppet'}[ext];
    if(kind==null)throw StateError('未対応形式: $ext');
    if(ext=='avsm'){if(await file.length()>MeshDocument.maxBytes)throw StateError('AVSM は${MeshDocument.maxBytes~/1024} KiB以下');MeshDocument.parse(jsonDecode(await file.readAsString()));}
    if(ext=='avsv'){if(await file.length()>128*1024)throw StateError('AVSV は128 KiB以下');VectorDocument.parse(jsonDecode(await file.readAsString()));}
    if(!mounted)return;final rev=state['revision'];final parent=Directory('${(await applicationDataRoot()).path}/assets');await parent.create(recursive:true);final target=await parent.createTemp('import-');final name=file.name.split(RegExp(r'[/\\]')).last;final dest=File('${target.path}/original-$name');var registered=false;
    try{
      if(batch!=null){checkPoolImport454(batch);batch.mediaCancel=MediaCancel455('${target.path}/.cancel455');setState((){pendingImportPhase454='元素材をコピー中';pendingImportProgress456=0;});}
      final expectedBytes=await file.length();
      if(batch!=null){await copyMedia455(file.openRead(),dest,batch.mediaCancel!,onProgress:(bytes){if(mounted&&batch.valid(session)){final percent=expectedBytes>0?(100*bytes/expectedBytes).clamp(0,100).floor():0;setState((){pendingImportPhase454='元素材をコピー中 $percent%';pendingImportProgress456=expectedBytes>0?percent/100:null;});}});}else{await file.saveTo(dest.path);}if(await dest.length()!=expectedBytes||await file.length()!=expectedBytes)throw StateError('素材コピーが不完全です');
      Timer? progressTimer;
      if(batch!=null){checkPoolImport454(batch);setState((){pendingImportPhase454='再生検査・索引生成中（編集可能）';pendingImportProgress456=null;});
        final token=batch.mediaCancel!;String lastLabel=pendingImportPhase454;
        progressTimer=Timer.periodic(const Duration(milliseconds:500),(_){
          if(!mounted||!batch.valid(session)||!identical(poolImport454,batch)||!identical(batch.mediaCancel,token))return;
          if(pendingImportPhase454=='再生検査・索引生成中（編集可能）')lastLabel=pendingImportPhase454;
          if(pendingImportPhase454!=lastLabel)return;
          final p=MediaProgress456.read(token);if(p==null||p.label==lastLabel)return;
          lastLabel=p.label;setState((){pendingImportPhase454=p.label;pendingImportProgress456=p.fraction;});
        });
      }
      final File playable;try{playable=media==null?dest:await prepareMediaWithSetup(dest,target,media,batch:batch);}finally{progressTimer?.cancel();final token=batch?.mediaCancel;if(token!=null){try{final mailbox=File(MediaProgress456.path(token));if(mailbox.existsSync())mailbox.deleteSync();}catch(_){/* optional progress */}}}
      if(batch!=null){do{await waitPoolImport454(batch,phase:'検査完了・登録待ち');checkPoolImport454(batch);}while(!poolImportIdle454);}
      else if(!mounted||state['revision']!=rev)throw StateError('プロジェクトが変更されました');
      final commitRevision=batch==null?rev:batch.revisionForCommit(session);
      execute({'op':media==null?'add_asset':'add_playable_media','name':file.name,'kind':kind,'path':playable.path,if(media!=null)'original_path':dest.path,if(media!=null)'expected_revision':commitRevision});registered=true;
    }finally{if(batch!=null)batch.mediaCancel=null;if(!registered&&await target.exists())await target.delete(recursive:true);}
  }
  void repairMedia(Json asset)=>guarded(()=>repairMediaFile(asset));
  void repairAllMedia()=>guarded(()async{
    final failures=<String>[];final targets=List<Json>.of(assets.where((a)=>['video','audio'].contains(a['kind'])));
    for(final a in targets){if(!mounted)return;try{await repairMediaFile(a,skipValidated:true);}catch(e){failures.add('${a['name']}: $e');}}
    if(mounted&&failures.isNotEmpty)setState(()=>error=failures.join('\n'));
  });
  Future<void> repairMediaFile(Json asset,{bool skipValidated=false})async{
    final old=asset['path'] as String,kind=asset['kind'] as String,rev=state['revision'];final meta=asset['legacy'];final originalPath=meta is Map?meta['media_original_path']:null;final original=File(originalPath is String&&await File(originalPath).exists()?originalPath:old);
    if(!await original.exists())throw StateError('元の素材ファイルが見つかりません');
    if(skipValidated&&meta is Map&&(original.path==old||(meta['media_import_revision']==250||meta['media_import_revision']==246||meta['media_import_revision']==245||meta['media_import_revision']==244||meta['media_import_revision']==242&&mediaFfmpegCandidates().isEmpty&&!mediaAppleDirectSupported&&mediaNativeVideoTransport!='channel'||kind=='audio'&&meta['media_import_revision']==237))&&(kind=='video'&&meta['avi_profile']==true||kind=='audio'&&meta['audio_seconds'] is num)){try{final result=await runAudioJob({'op':'inspect_playable_media','path':old});if(result['kind']==kind)return;}catch(_){/* try compatibility conversion */}}
    final parent=Directory('${(await applicationDataRoot()).path}/assets');await parent.create(recursive:true);final target=await parent.createTemp('media-repair-');var registered=false;
    try{final playable=await prepareMediaWithSetup(original,target,kind);if(!mounted||state['revision']!=rev)throw StateError('プロジェクトが変更されました');
      execute({'op':'repair_playable_media','id':asset['id'],'old_path':old,'path':playable.path,'expected_revision':rev});registered=playable.path!=old;
    }finally{if(!registered&&await target.exists())await target.delete(recursive:true);}
  }
  List<Json> folderImageLayers(String folderId)=>rasterFolderLayers(nodes,assets,lanes,folderId);
  void newPhotoDocument()=>guarded(()async{
    if(session?.writable!=true)return;
    final doc=await showPhotoNewDocument(context);
    if(doc==null||!mounted)return;
    final rev=state['revision'] as int,at=tick;
    await createPhotoDocument(doc.name,await ImageCanvasEditor.transparentPng(width:doc.width,height:doc.height,white:doc.white),rev,at);
  });
  void openPhotoDocument()=>guarded(()async{
    if(session?.writable!=true)return;
    final file=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'画像',extensions:['png','jpg','jpeg','webp','bmp'],uniformTypeIdentifiers:['public.image']),const XTypeGroup(label:'Photoshop PSD (RGB8)',extensions:['psd'],uniformTypeIdentifiers:['com.adobe.photoshop-image'])]);
    if(file==null||!mounted)return;
    final rev=state['revision'] as int,at=tick;
    if(file.name.toLowerCase().endsWith('.psd')){await importPhotoPsd(file,rev,at);return;}
    if(await file.length()>64*1024*1024)throw StateError('画像ファイルは64 MiB以下');
    final raw=await file.readAsBytes();
    if(file.name.toLowerCase().endsWith('.png')){await createPhotoDocument(file.name,raw,rev,at);return;}
    final buffer=await ui.ImmutableBuffer.fromUint8List(raw);
    try{final descriptor=await ui.ImageDescriptor.encoded(buffer);try{
      if(descriptor.width>8192||descriptor.height>8192||descriptor.width*descriptor.height>32*1024*1024)throw StateError('画像サイズは8192px・32メガピクセル以下');
      final codec=await descriptor.instantiateCodec();try{final frame=await codec.getNextFrame();try{
        final png=await frame.image.toByteData(format:ui.ImageByteFormat.png);if(png==null)throw StateError('画像を変換できません');
        await createPhotoDocument(file.name,png.buffer.asUint8List(png.offsetInBytes,png.lengthInBytes),rev,at);
      }finally{frame.image.dispose();}}finally{codec.dispose();}
    }finally{descriptor.dispose();}}finally{buffer.dispose();}
  });
  Future<void> importPhotoPsd(XFile file,int revision,int at)async{
    if(await file.length()>128*1024*1024)throw StateError('PSDは128 MiB以下です');
    if(!mounted)return;
    final accepted=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.3f070bf0d6206f55')),content: Text(avsMessage822(context,'gui.95a0a6ad7ca0322b')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.3b3a39d56026e917')))]));
    if(accepted!=true||!mounted)return;
    bool valid()=>mounted&&session?.writable==true&&state['revision']==revision&&tick==at&&!running&&!rasterControls.editing&&!rasterControls.hasDraft&&!rasterControls.hasCompositeDraft;
    if(!valid())throw StateError('プロジェクトが変更されました');
    final root=Directory('${(await applicationDataRoot()).path}/assets');await root.create(recursive:true);
    final dir=await root.createTemp('photo-psd-'),source=File('${dir.path}/source.psd');var registered=false;
    try{
      // Stream through a bounded staging file; file_selector paths may be temporary.
      final sink=source.openWrite();var length=0;
      try{await for(final chunk in file.openRead()){length+=chunk.length;if(length>128*1024*1024)throw StateError('PSDは128 MiB以下です');sink.add(chunk);}}finally{await sink.close();}
      if(!valid())throw StateError('プロジェクトが変更されました');
      execute({'op':'import_photo_psd','name':file.name,'source':source.path,'output':dir.path,'start':at,'duration':math.min(rate*5,3600000000-at),'expected_revision':revision});registered=true;
      if(selection.length==1){final id=selection.single,folder=node(id)?['parent'] as String?;if(folder!=null){rasterControls.targetPixels();bindEditorFolder(folder,'image');setState(()=>assetId=node(id)?['asset'] as String?);showDock('画像キャンバス');}}
    }finally{if(!registered&&await dir.exists())await dir.delete(recursive:true);}
  }
  void exportPhotoPsd()=>guarded(()async{
    final folder=imageFolder,revision=state['revision'] as int;
    if(folder==null||session?.writable!=true||running||rasterControls.editing||rasterControls.hasDraft||rasterControls.hasCompositeDraft)return;
    String? path;
    if(photoPrivateExport538){final root=Directory('${(await applicationDataRoot()).path}/exports');await root.create(recursive:true);final dir=await root.createTemp('photo-psd-');path='${dir.path}/document.psd';}
    else{final location=await getSaveLocation(suggestedName:'document.psd',acceptedTypeGroups:[const XTypeGroup(label:'Photoshop PSD',extensions:['psd'],uniformTypeIdentifiers:['com.adobe.photoshop-image'])]);path=location?.path;}
    if(path==null||!mounted)return;
    if(state['revision']!=revision||imageFolder!=folder||running||rasterControls.hasDraft||rasterControls.hasCompositeDraft)throw StateError('書き出し対象が変更されました');
    if(!path.toLowerCase().endsWith('.psd'))path='$path.psd';
    final result=session!.exportPhotoPsd(folder,path,revision);
    if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:SelectableText(avsFormat822(context,'format.dfc86768c66a0c38',{'v1': (result['layers']).toString(), 'v2': (path).toString()}))));
  });
  void exportPhotoFlat929()=>guarded(()async{
    final folder=imageFolder,revision=state['revision'] as int,epoch=rasterControls.projectEpoch;
    bool valid()=>mounted&&session?.writable==true&&!running&&imageFolder==folder&&state['revision']==revision&&rasterControls.projectEpoch==epoch&&!rasterControls.editing&&!rasterControls.hasDraft&&!rasterControls.hasCompositeDraft;
    if(folder==null||!valid())return;
    final options=await showDialog<(String,int)>(context:context,builder:(ctx){
      var format='png',quality=90.0;
      return StatefulBuilder(builder:(ctx,change)=>AlertDialog(title: Text(avsMessage822(context,'gui.8e998fb3a3a9ac03')),
        content:SizedBox(width:340,child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
          DropdownButton<String>(value:format,items: [DropdownMenuItem(value:'png',child:Text(avsMessage822(context,'gui.d3dbcad1abc307e8'))),DropdownMenuItem(value:'jpeg',child:Text(avsMessage822(context,'gui.f550813f841aff5e')))],
            onChanged:(v){if(v!=null)change(()=>format=v);}),
          if(format=='jpeg')...[Text(avsFormat822(context,'format.e3bb24c7cd0d3057',{'v1': (quality.round()).toString()})),Slider(min:1,max:100,divisions:99,value:quality,onChanged:(v)=>change(()=>quality=v))],
           Text(avsMessage822(context,'gui.776fb940feeb9424')),
        ])),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),
          FilledButton(onPressed:()=>Navigator.pop(ctx,(format,quality.round())),child: Text(avsMessage822(context,'gui.01cc88827ff6fcfe')))],
      ));
    });
    if(options==null||!valid())return;
    final (format,quality)=options;
    final ext=format=='png'?'png':'jpg';
    final String? path;
    if(photoPrivateExport538){
      final root=Directory('${(await applicationDataRoot()).path}/exports');await root.create(recursive:true);
      final dir=await root.createTemp('photo-export-');path='${dir.path}/document.$ext';
    }else{
      final loc=await getSaveLocation(suggestedName:'document.$ext',acceptedTypeGroups:[
        format=='png'?const XTypeGroup(label:'PNG',extensions:['png'],uniformTypeIdentifiers:['public.png']):
          const XTypeGroup(label:'JPEG',extensions:['jpg','jpeg'],uniformTypeIdentifiers:['public.jpeg']),
      ]);
      path=loc?.path;
    }
    if(path==null||!valid())return;
    final target=path.toLowerCase().endsWith('.$ext')||(ext=='jpg'&&path.toLowerCase().endsWith('.jpeg'))?path:'$path.$ext';
    final result=session!.exportPhotoFlat929(folder,target,format,quality,revision);
    if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:SelectableText('${result['width']} × ${result['height']} px: $target')));
  });
  void editPhotoGraphicLayer930(String kind){
    if(busy)return;
    final folderId=imageFolder,revision=state['revision'] as int,epoch=rasterControls.projectEpoch;
    if(folderId==null)return;
    final f=node(folderId),doc=(f?['legacy'] as Map?)?['photo_document_v1'];
    if(f==null||doc is! Map||doc['width'] is! int||doc['height'] is! int)throw StateError('画像ドキュメントを開いてください');
    final width=doc['width'] as int,height=doc['height'] as int;
    bool valid()=>mounted&&session?.writable==true&&!running&&imageFolder==folderId&&state['revision']==revision&&rasterControls.projectEpoch==epoch&&hierarchyEditable(folderId)&&!rasterControls.editing&&!rasterControls.hasDraft&&!rasterControls.hasCompositeDraft;
    if(!valid())return;
    final target=kind=='edit'?imageLayerId:null;
    PhotoGraphic930? existing;
    if(target!=null){
     final n=node(target);if(n?['parent']!=folderId||!hierarchyEditable(target))return;
     for(final a in assets){
      if(a['id']==n?['asset']){
        final m=a['legacy'];if(m is Map&&m[photoGraphicKey930] is Map)existing=PhotoGraphic930.fromMap(m[photoGraphicKey930] as Map);
        break;
      }
     }
    }
    if(kind=='edit'&&existing==null)return;
    final color=rasterControls.color.toARGB32();
    final initial=existing??PhotoGraphic930(kind:kind,color:color,fill:kind!='path',
      anchor:kind=='text'?[photoAnchor930(const Offset(.12,.20))]:const []);
    Future<void> commit(PhotoGraphic930 recipe)async{
    if(!valid()||(target!=null&&(imageLayerId!=target||!hierarchyEditable(target))))return;
    final png=await renderPhotoGraphic930(recipe,width,height);
    if(!valid())throw StateError('編集対象が変更されました');
    final root=Directory('${(await applicationDataRoot()).path}/assets');await root.create(recursive:true);
    final dir=await root.createTemp('photo-graphic-'),file=File('${dir.path}/layer.png');var registered=false;
    try{
      await file.writeAsBytes(png,flush:true);
      if(!valid()||(target!=null&&(imageLayerId!=target||!hierarchyEditable(target))))throw StateError('編集中にレイヤーが変更されました');
      if(target==null){
        final title=photoGraphicLabels930[recipe.kind]!;
        execute({'op':'add_image_layer','name':title,'path':file.path,'parent':folderId,'lane':f['lane'],
          'start':f['start'],'duration':f['duration'],'graphic930':recipe.toMap(),'expected_revision':revision});
      }else{
        execute({'op':'replace_image_layer','id':target,'path':file.path,'graphic930':recipe.toMap(),'expected_revision':revision});
      }
      registered=true;rasterControls.setSelection(null);rasterControls.targetPixels();
      final current=selection;
      if(mounted&&target==null&&current.length==1)setState(()=>imageLayerId=current.single);
      if(mounted)showDock('画像キャンバス');
    }finally{if(!registered&&await dir.exists())await dir.delete(recursive:true);}
    }
    final edit=PhotoGraphicCanvas936(initial,folderId,target,revision,epoch,
      ()=>valid()&&(target==null||imageLayerId==target&&hierarchyEditable(target)),
      commit,rasterControls.clearGraphic936);
    rasterControls.setGraphic936(edit);
    if(mounted)showDock('画像キャンバス');
  }
  void selectPhotoSubject930()=>guarded(()async{
    final folder=imageFolder,id=imageLayerId,revision=state['revision'] as int,epoch=rasterControls.projectEpoch;
    if(folder==null||id==null||running||rasterControls.editing||rasterControls.hasDraft||rasterControls.hasCompositeDraft)return;
    final layer=folderImageLayers(folder).where((n)=>n['id']==id).firstOrNull;
    if(layer==null||layer['kind']!='image'||layer['photo_smart']!=null||liveCapturePath(layer['path']))return;
    final source=await readPhoto935(layer['path'] as String);
    final result=await processPhoto935(source,{'op':'subject'});
    if(!mounted||imageFolder!=folder||imageLayerId!=id||rasterControls.projectEpoch!=epoch||state['revision']!=revision||running||rasterControls.editing||rasterControls.hasDraft||rasterControls.hasCompositeDraft)return;
    if(!result.changed){ScaffoldMessenger.of(context).showSnackBar( SnackBar(content:Text(avsMessage822(context,'gui.cd32b9662ad24dee'))));return;}
    rasterControls.setSelection(PhotoCanvasSelection(id,'mask935',const [],mask935:PhotoMask935(source.w,source.h,result.data)));
    showDock('画像キャンバス');
  });
  void photoSmartAction(String id,String action,int revision)=>guarded(()async{
    final folder=imageFolder,epoch=rasterControls.projectEpoch;
    final target=node(id);final sourceId=target?['asset'];
    Json? asset;for(final a in assets){if(a['id']==sourceId)asset=a;}
    final original=asset;if(folder==null||original==null||original['kind']!='image'||target?['parent']!=folder)throw StateError('画像ドキュメントのレイヤーを選択してください');
    final path=original['path'] as String,smart=original['legacy'] is Map&&(original['legacy'] as Map)['photo_smart_v1']!=null;
    bool valid()=>mounted&&session?.writable==true&&!running&&state['revision']==revision&&imageFolder==folder&&rasterControls.projectEpoch==epoch&&!rasterControls.editing&&!rasterControls.hasDraft&&!rasterControls.hasCompositeDraft&&hierarchyEditable(id)&&node(id)?['asset']==sourceId&&assets.any((a)=>a['id']==sourceId&&a['path']==path);
    if(!valid())throw StateError('スマートオブジェクト編集対象が変更されました');
    if(action=='export'){
      if(!smart)throw StateError('スマートオブジェクトを選択してください');
      String? out;
      if(photoPrivateExport538){final root=Directory('${(await applicationDataRoot()).path}/exports');await root.create(recursive:true);final dir=await root.createTemp('photo-smart-');out='${dir.path}/contents.png';}
      else{final location=await getSaveLocation(suggestedName:'contents.png',acceptedTypeGroups:[const XTypeGroup(label:'PNG',extensions:['png'],uniformTypeIdentifiers:['public.png'])]);out=location?.path;}
      if(out==null)return;if(!valid())throw StateError('書き出し対象が変更されました');
      if(!out.toLowerCase().endsWith('.png'))out='$out.png';session!.exportPhotoSmart(id,out,revision);
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:SelectableText(avsFormat822(context,'format.7593d14b6be94066',{'v1': (out).toString()}))));return;
    }
    if(action=='edit'){
      if(!smart)throw StateError('スマートオブジェクトを選択してください');
      final record=(original['legacy'] as Map)['photo_smart_v1'] as Map;
      final temp=await Directory.systemTemp.createTemp('avs-smart-contents-');
      try{
        final source='${temp.path}/source.png';
        if(!valid())throw StateError('編集対象が変更されました');
        // Core validates the exact embedded bytes before exporting the private copy.
        session!.exportPhotoSmart(id,source,revision);
        if(!mounted)return;
        final result=await editPhotoSmartContents(context,directory:temp,source:source,name:target?['name'] as String? ?? 'スマートオブジェクト',size:Size((record['width'] as num).toDouble(),(record['height'] as num).toDouble()));
        if(result==null)return;
        if(!valid())throw StateError('親の編集対象が変更されたため反映できません');
        final root=Directory('${(await applicationDataRoot()).path}/assets');await root.create(recursive:true);
        final dir=await root.createTemp('photo-smart-');var registered=false;
        try{
          final output=await File(result).copy('${dir.path}/contents.png');
          if(!valid())throw StateError('親の編集対象が変更されたため反映できません');
          execute({'op':'photo_smart_edit','id':id,'action':'replace','path':output.path,'expected_revision':revision});registered=true;rasterControls.targetPixels();
        }finally{if(!registered&&await dir.exists())await dir.delete(recursive:true);}
      }finally{if(await temp.exists())await temp.delete(recursive:true);}
      return;
    }
    if(action=='copy'||action=='to_layers'||action=='reset'){
      execute({'op':'photo_smart_edit','id':id,'action':action,'expected_revision':revision});rasterControls.targetPixels();return;
    }
    if(action!='convert'&&action!='replace')throw StateError('未対応の操作');
    if(action=='convert'&&(smart||!path.toLowerCase().endsWith('.png')))throw StateError('効果のないPNG画像を選択してください');
    if(action=='replace'&&!smart)throw StateError('スマートオブジェクトを選択してください');
    final XFile? input=action=='convert'?XFile(path):await openFile(acceptedTypeGroups:[const XTypeGroup(label:'PNG',extensions:['png'],uniformTypeIdentifiers:['public.png'])]);
    if(input==null)return;if(!valid())throw StateError('編集対象が変更されました');
    if(await input.length()>64*1024*1024)throw StateError('PNGは64 MiB以下です');
    final root=Directory('${(await applicationDataRoot()).path}/assets');await root.create(recursive:true);final dir=await root.createTemp('photo-smart-');final file=File('${dir.path}/contents.png');var registered=false;
    try{
      final sink=file.openWrite();var length=0;
      try{await for(final chunk in input.openRead()){length+=chunk.length;if(length>64*1024*1024)throw StateError('PNGは64 MiB以下です');sink.add(chunk);}}finally{await sink.close();}
      if(!valid())throw StateError('編集対象が変更されました');
      execute({'op':'photo_smart_edit','id':id,'action':action,'path':file.path,'expected_revision':revision});registered=true;rasterControls.targetPixels();
    }finally{if(!registered&&await dir.exists())await dir.delete(recursive:true);}
  });
  Future<void> createPhotoDocument(String name,Uint8List png,int revision,int at)async{
    if(!mounted||session?.writable!=true||state['revision']!=revision||tick!=at)throw StateError('プロジェクトが変更されました');
    if(rasterControls.editing||rasterControls.hasDraft||rasterControls.hasCompositeDraft)throw StateError('未確定の描画を反映してください');
    final root=Directory('${(await applicationDataRoot()).path}/assets');await root.create(recursive:true);
    final dir=await root.createTemp('photo-document-'),file=File('${dir.path}/layer.png');var registered=false;
    try{await file.writeAsBytes(png,flush:true);if(!mounted||state['revision']!=revision||tick!=at)throw StateError('プロジェクトが変更されました');
      execute({'op':'create_photo_document','name':name,'path':file.path,'start':at,'duration':math.min(rate*5,3600000000-at),'expected_revision':revision});registered=true;
      if(selection.length==1){final id=selection.single,folder=node(id)?['parent'] as String?;if(folder!=null){bindEditorFolder(folder,'image');setState(()=>assetId=node(id)?['asset'] as String?);showDock('画像キャンバス');}}
    }finally{if(!registered&&await dir.exists())await dir.delete(recursive:true);}
  }

  void mergePhotoLayers(bool visibleOnly){
    final folder=imageFolder,rev=state['revision'] as int,ids=List<String>.of(selection);
    if(folder==null||!writable||running||rasterControls.editing||rasterControls.hasDraft||rasterControls.hasCompositeDraft)return;
    final epoch=rasterControls.projectEpoch;
    unawaited(guarded(()async{
      final root=Directory('${(await applicationDataRoot()).path}/assets');await root.create(recursive:true);
      final dir=await root.createTemp('photo-merge-'),file=File('${dir.path}/layer.png');var registered=false;
      try{
        if(!mounted||session?.writable!=true||state['revision']!=rev||imageFolder!=folder||epoch!=rasterControls.projectEpoch)throw StateError('結合対象が変更されました');
        execute({'op':'merge_photo_layers','folder':folder,'ids':ids,'visible_only':visibleOnly,'path':file.path,'expected_revision':rev});registered=true;
        rasterControls.setSelection(null);rasterControls.clearRetouch();
      }finally{if(!registered&&await dir.exists())await dir.delete(recursive:true);}
    }));
  }
  Future<void> cropPhotoDocument(String folderId,List<int> crop,int revision)async{
    final epoch=rasterControls.projectEpoch;
    bool valid()=>mounted&&writable&&!running&&imageFolder==folderId&&state['revision']==revision&&rasterControls.projectEpoch==epoch&&hierarchyEditable(folderId);
    if(!valid())throw StateError('切り抜き対象が変更されました');
    final folder=node(folderId),meta=folder?['legacy'];final doc=meta is Map?meta['photo_document_v1']:null;
    if(folder?['folder_kind']!='image'||doc is! Map||doc['width'] is! int||doc['height'] is! int)throw StateError('画像ドキュメントが必要です');
    final w=doc['width'] as int,h=doc['height'] as int;
    if(crop.length!=4||crop[0]<0||crop[1]<0||crop[2]<1||crop[3]<1||crop[0]+crop[2]>w||crop[1]+crop[3]>h)throw StateError('切り抜き範囲が無効です');
    final children=nodes.where((n)=>n['parent']==folderId).toList();
    final layers=folderImageLayers(folderId);
    if(children.isEmpty||children.length>32||layers.length!=children.length||children.any((n)=>!hierarchyEditable(n['id'] as String)||(n['transform_keys'] as List?)?.isNotEmpty==true)||layers.any((l)=>l['kind']!='image'||l['photo_effect']!=null||l['photo_smart']!=null||liveCapturePath(l['path'])))throw StateError('ロック・入れ子・動画・調整効果のない静止画像文書のみ切り抜けます');
    final root=Directory('${(await applicationDataRoot()).path}/assets');await root.create(recursive:true);
    final dir=await root.createTemp('photo-crop-');var registered=false;
    try{
      final outputs=<Json>[];
      for(final layer in layers){
        if(!valid())throw StateError('切り抜き対象が変更されました');
        final source=File(layer['path'] as String);if(await source.length()>64*1024*1024)throw StateError('切り抜き元のファイルが大きすぎます');final bytes=await source.readAsBytes();final codec=await ui.instantiateImageCodec(bytes);
        try{final image=(await codec.getNextFrame()).image;try{
          final png=await renderPhotoCrop(image,PhotoLayerTransform.fromMap(layer['transform'] as Map),w,h,crop);
          final file=File('${dir.path}/layer-${outputs.length}.png');await file.writeAsBytes(png,flush:true);outputs.add({'id':layer['id'],'path':file.path});
        }finally{image.dispose();}}finally{codec.dispose();}
      }
      if(!valid())throw StateError('切り抜き対象が変更されました');
      execute({'op':'crop_photo_document','folder':folderId,'rect':crop,'edits':outputs,'expected_revision':revision});registered=true;
      rasterControls.setSelection(null);rasterControls.clearRetouch();rasterControls.view(1);rasterControls.tool('move');
    }finally{if(!registered&&await dir.exists())await dir.delete(recursive:true);}
  }
  Future<void> pastePhotoLayer(Uint8List png,String folderId,int revision)async{
    final epoch=rasterControls.projectEpoch;
    bool valid()=>mounted&&writable&&!running&&imageFolder==folderId&&state['revision']==revision&&rasterControls.projectEpoch==epoch&&hierarchyEditable(folderId);
    if(!valid())throw StateError('貼り付け先が変更されました');
    final folder=node(folderId);if(folder==null||folder['asset']!=null)throw StateError('画像ドキュメントを開いてください');
    final start=math.max(0,folder['start'] as int),end=(folder['start'] as int)+(folder['duration'] as int);
    if(end<=start)throw StateError('配置可能な時間範囲がありません');
    final parent=Directory('${(await applicationDataRoot()).path}/assets');await parent.create(recursive:true);
    final dir=await parent.createTemp('photo-paste-'),file=File('${dir.path}/layer.png');var registered=false;
    try{await file.writeAsBytes(png,flush:true);if(!valid())throw StateError('貼り付け先が変更されました');
      final next=execute({'op':'add_image_layer','name':'レイヤー ${folderImageLayers(folderId).where((l)=>l['kind']=='image').length+1}','path':file.path,'parent':folderId,'lane':folder['lane'],'start':start,'duration':end-start});registered=true;
      final selected=((next['selection'] as List?)??[]).cast<String>();if(mounted)setState((){error='';imageLayerId=selected.isEmpty?null:selected.first;assetId=assets.firstWhere((a)=>a['path']==file.path)['id'] as String;});
    }finally{if(!registered&&await dir.exists())await dir.delete(recursive:true);}
  }
  Future<void> addPhotoGradientLayer()=>guarded(()async{
    final folder=node(imageFolder);if(folder==null||folder['asset']!=null)throw StateError('画像ドキュメントを開いてください');
    final id=folder['id'] as String,revision=state['revision'] as int,epoch=rasterControls.projectEpoch;
    bool valid()=>mounted&&session?.writable==true&&!running&&imageFolder==id&&state['revision']==revision&&rasterControls.projectEpoch==epoch&&hierarchyEditable(id)&&!rasterControls.editing&&!rasterControls.hasDraft&&!rasterControls.hasCompositeDraft;
    if(!valid())throw StateError('編集対象が変更されました');
    final start=math.max(0,folder['start'] as int),end=(folder['start'] as int)+(folder['duration'] as int);if(end<=start)throw StateError('配置可能な時間範囲がありません');
    final meta=folder['legacy'],doc=meta is Map?meta['photo_document_v1']:null;
    if(doc is! Map||doc['width'] is! int||doc['height'] is! int)throw StateError('画像ドキュメントの寸法がありません');
    final w=doc['width'] as int,h=doc['height'] as int;
    final root=Directory('${(await applicationDataRoot()).path}/assets');await root.create(recursive:true);
    final dir=await root.createTemp('photo-gradient-'),original=File('${dir.path}/original.png'),rendered=File('${dir.path}/rendered.png');var registered=false;
    try{
      await original.writeAsBytes(await ImageCanvasEditor.transparentPng(width:w,height:h),flush:true);
      final recipe=const PhotoEffectRecipe(mode:'gradientFill',styleAngle:90);
      final result=await photoTonePng(original.path,List.generate(3,(_)=>List.generate(256,(v)=>v)),effect:recipe.toJson());
      await rendered.writeAsBytes(result.png,flush:true);if(!valid())throw StateError('編集対象が変更されました');
      final next=execute({'op':'add_image_layer','name':'グラデーション塗りつぶし','path':original.path,'rendered_path':rendered.path,'gradient':recipe.toJson(),'parent':id,'lane':folder['lane'],'start':start,'duration':end-start,'expected_revision':revision});registered=true;
      final selected=((next['selection'] as List?)??[]).cast<String>();
      if(mounted){setState((){error='';imageLayerId=selected.isEmpty?null:selected.first;assetId=assets.firstWhere((a)=>a['path']==rendered.path)['id'] as String;});rasterControls.targetPixels();rasterControls.requestPhotoFilter('gradientFill');rasterControls.tool('gradient');}
    }finally{if(!registered&&await dir.exists())await dir.delete(recursive:true);}
  });
  void addImageCanvasLayer()=>guarded(()async{
    final folder=node(imageFolder);if(folder==null||folder['asset']!=null)throw StateError('画像ドキュメントを開いてください');
    final folderId=folder['id'] as String;if(!hierarchyEditable(folderId))throw StateError('フォルダーがロックされています');final start=math.max(0,folder['start'] as int);final end=(folder['start'] as int)+(folder['duration'] as int);if(end<=start)throw StateError('配置可能な時間範囲がありません');final revision=state['revision'] as int;final meta=folder['legacy'];final doc=meta is Map?meta['photo_document_v1']:null;final w=doc is Map&&doc['width'] is int?doc['width'] as int:960,h=doc is Map&&doc['height'] is int?doc['height'] as int:540;final bytes=await ImageCanvasEditor.transparentPng(width:w,height:h);if(!mounted)return;
    if(state['revision']!=revision)throw StateError('フォルダー状態が変わりました');
    final root=await applicationDataRoot();final dir=Directory('${root.path}/assets/image-canvas-${DateTime.now().microsecondsSinceEpoch}');await dir.create(recursive:true);
    final file=File('${dir.path}/layer.png');var registered=false;
    try{
      await file.writeAsBytes(bytes,flush:true);if(!mounted)return;if(state['revision']!=revision||imageFolder!=folderId)throw StateError('フォルダー状態が変わりました');stop();
      final name='レイヤー ${folderImageLayers(folderId).where((l)=>l['kind']=='image').length+1}';
      final next=execute({'op':'add_image_layer','name':name,'path':file.path,'parent':folderId,'lane':folder['lane'],'start':start,'duration':end-start});
      registered=true;final selected=((next['selection'] as List?)??[]).cast<String>();
      setState((){error='';imageLayerId=selected.isEmpty?null:selected.first;assetId=assets.firstWhere((a)=>a['path']==file.path)['id'] as String;});
    }finally{if(!registered&&await dir.exists())await dir.delete(recursive:true);}
  });
  bool modelingStartupScheduled=false;
  void scheduleModelingStartup(){
    if(modelingStartupScheduled||preset!='3Dモデリング'||busy||running||!writable||sceneFolder!=null)return;
    final candidates=nodes.where((n)=>isFolderNode(n)&&n['folder_kind']=='scene').toList();
    if(candidates.length!=1)return;
    modelingStartupScheduled=true;
    WidgetsBinding.instance.addPostFrameCallback((_){
      modelingStartupScheduled=false;
      if(!mounted||preset!='3Dモデリング'||busy||running||!writable||sceneFolder!=null)return;
      final roots=nodes.where((n)=>isFolderNode(n)&&n['folder_kind']=='scene').toList();
      if(roots.length==1)bindEditorFolder(roots.single['id'] as String,'scene');
    });
  }
  void createModelingPrimitive(String primitive)=>guarded(()async{
    if(session?.writable!=true)return;stop();final revision=state['revision'] as int,at=tick,folder=sceneFolder,root=node(folder);
    if(folder!=null&&(root==null||!hierarchyEditable(folder)))throw StateError('対象フォルダーが変更またはロックされています');
    final start=root==null?at:math.max(0,root['start'] as int),end=root==null?math.min(3600000000,start+rate*5):(root['start'] as int)+(root['duration'] as int);
    if(end<=start)throw StateError('配置可能な時間範囲がありません');
    final name=blenderShapes842[primitive]?.$1??(primitive=='pyramid'?'Pyramid':throw StateError('Unsupported mesh primitive'));
    final doc=MeshDocument.createPrimitive842(primitive).edit(rgb:[168,168,168]);
    final parent=Directory('${(await applicationDataRoot()).path}/assets');await parent.create(recursive:true);final dir=await parent.createTemp('mesh-placement-');var registered=false;
    try{final file=File('${dir.path}/mesh.avsm');await file.writeAsString(jsonEncode(doc.toJson()),flush:true);
      if(!mounted||state['revision']!=revision||tick!=at||sceneFolder!=folder)throw StateError('配置先が変わりました');
      execute({'op':'create_mesh_placement','name':name,'path':file.path,'parent':folder,'start':start,'duration':end-start,'expected_revision':revision,'expected_tick':at});registered=true;
      if(selection.length==1){final n=node(selection.single);final id=n?['parent'] as String?;if(id!=null)bindEditorFolder(id,'scene');}
    }finally{if(!registered&&await dir.exists())await dir.delete(recursive:true);}
  });
  Future<void> saveModelingPlacement(MeshDocument doc,String id,String folder,int revision,String path,{bool guardCursor=false})async{
    final beganAt=tick, beganSelection=List<String>.of(selection), beganSession=session;
    bool valid()=>mounted&&writable&&!running&&state['revision']==revision&&sceneFolder==folder&&insideFolder(nodes,id,folder)&&hierarchyEditable(id)&&meshForPlacement(id)?['path']==path&&
      (!guardCursor||(identical(session,beganSession)&&tick==beganAt&&selection.length==beganSelection.length&&
        List<int>.generate(beganSelection.length,(i)=>i).every((i)=>selection[i]==beganSelection[i])));
    if(!valid())throw StateError('3D編集対象が変更されました');
    final parent=Directory('${(await applicationDataRoot()).path}/assets');await parent.create(recursive:true);final dir=await parent.createTemp('modeling-edit-');var registered=false;
    try{final f=File('${dir.path}/mesh.avsm');await f.writeAsString(await meshUpdateText867(doc,path),flush:true);if(!valid())throw StateError('3D編集対象が変更されました');execute({'op':'replace_mesh_placement','id':id,'path':f.path,'expected_revision':revision});registered=true;}finally{if(!registered&&await dir.exists())await dir.delete(recursive:true);}
  }
  Future<void> importPuppetPsd617(XFile file,String folder,int revision)async{
    final at=tick;
    bool valid()=>mounted&&writable&&!running&&state['revision']==revision&&tick==at&&resolvePuppetFolder608(nodes,assets,selection,session!.focus.folder('puppet'))==folder&&isFolderNode(node(folder))&&hierarchyEditable(folder);
    if(!valid())throw StateError('2D作成対象が変更されました');final root=node(folder)!,start=math.max(0,root['start'] as int),end=(root['start'] as int)+(root['duration'] as int);if(end<=start)throw StateError('配置可能な時間範囲がありません');
    if(await file.length()>128*1024*1024)throw StateError('PSDは128 MiB以下です');
    final parent=Directory('${(await applicationDataRoot()).path}/assets');await parent.create(recursive:true);final dir=await parent.createTemp('puppet-psd-');var registered=false;
    try{final source=File('${dir.path}/source.psd'),model=File('${dir.path}/model.inx');final sink=source.openWrite();var length=0;
      try{await for(final chunk in file.openRead()){length+=chunk.length;if(length>128*1024*1024)throw StateError('PSDは128 MiB以下です');sink.add(chunk);}}finally{await sink.close();}
      if(!valid())throw StateError('2D作成対象が変更されました');
      execute({'op':'import_puppet_psd617','name':file.name,'source':source.path,'path':model.path,'parent':folder,'start':start,'duration':end-start,'expected_revision':revision,'expected_tick':at});registered=true;
      try{await source.delete();}catch(_){/* source is staging only */}
    }finally{if(!registered&&await dir.exists())await dir.delete(recursive:true);}
  }
  Future<void> createPuppetPlacement606(Uint8List bytes,String name,String folder,int revision)async{
    bool valid()=>mounted&&writable&&!running&&state['revision']==revision&&resolvePuppetFolder608(nodes,assets,selection,session!.focus.folder('puppet'))==folder&&isFolderNode(node(folder))&&hierarchyEditable(folder);
    if(!valid())throw StateError('2D作成対象が変更されました');final root=node(folder)!,at=tick,start=math.max(0,root['start'] as int),end=(root['start'] as int)+(root['duration'] as int);if(end<=start)throw StateError('配置可能な時間範囲がありません');
    final parent=Directory('${(await applicationDataRoot()).path}/assets');await parent.create(recursive:true);final dir=await parent.createTemp('puppet-create-');var registered=false;
    try{final f=File('${dir.path}/model.inx');await f.writeAsBytes(bytes,flush:true);if(!valid()||tick!=at)throw StateError('2D作成対象が変更されました');execute({'op':'create_puppet_placement606','name':name,'path':f.path,'parent':folder,'start':start,'duration':end-start,'expected_revision':revision,'expected_tick':at});registered=true;}finally{if(!registered&&await dir.exists())await dir.delete(recursive:true);}
  }
  Future<void> savePuppetPlacement(Uint8List bytes,String id,String folder,int revision,String path,{bool appendTexture=false})async{
    bool valid(){final n=node(id);return mounted&&writable&&!running&&state['revision']==revision&&resolvePuppetFolder608(nodes,assets,selection,session!.focus.folder('puppet'))==folder&&insideFolder(nodes,id,folder)&&hierarchyEditable(id)&&assets.any((a)=>a['id']==n?['asset']&&a['kind']=='puppet'&&a['path']==path);}
    if(!valid())throw StateError('2D編集対象が変更されました');final root=await applicationDataRoot();final parent=Directory('${root.path}/assets');await parent.create(recursive:true);final dir=await parent.createTemp('puppet-edit-');var registered=false;
    try{final lower=path.toLowerCase(),extension=lower.endsWith('.inx')?'inx':lower.endsWith('.inp2')?'inp2':'inp';final f=File('${dir.path}/model.$extension');await f.writeAsBytes(bytes,flush:true);if(!valid())throw StateError('2D編集対象が変更されました');execute({'op':'replace_puppet_placement','id':id,'path':f.path,'expected_revision':revision,if(appendTexture)'append_texture':true});registered=true;}finally{if(!registered&&await dir.exists())await dir.delete(recursive:true);}
  }
  Future<void> saveCompositePaint(List<CanvasStroke> strokes,int revision,int at,int duration) async {
    final epoch=rasterControls.projectEpoch;
    bool valid()=>mounted&&writable&&!running&&state['revision']==revision&&tick==at&&rasterControls.projectEpoch==epoch;
    if(!valid())throw StateError('プレイビュー描画の対象時刻・プロジェクトが変わりました');
    final plan=(((state['composite_preview']??state['preview']) as List?)??[]).cast<Json>();
    final parent=Directory('${(await applicationDataRoot()).path}/assets');await parent.create(recursive:true);
    final dir=await parent.createTemp('placement-paint-');var registered=false;
    try{final edits=await preparePlacementPaint(plan,strokes,dir,hierarchyEditable);
      if(!valid())throw StateError('描画中にプロジェクトが変更されました');
      execute({'op':'paint_placements','edits':edits,'expected_revision':revision,'expected_tick':at,'duration':duration});registered=true;
    }finally{if(!registered&&await dir.exists())await dir.delete(recursive:true);}
  }
  Future<void> saveImageCanvasLayer(Uint8List png,String layerId,String folderId,int revision,String sourcePath,{Json? photoEffect}) async {
    final epoch=rasterControls.projectEpoch;
    if(!writable||running||!hierarchyEditable(layerId))throw StateError('画像レイヤーを編集できません');final layer=node(layerId);if(layer==null||layer['asset']==null||imageLayerId!=layerId||imageFolder!=folderId||state['revision']!=revision)throw StateError('編集対象レイヤーが変更されました');
    final id=layer['asset'] as String;
    if(!assets.any((a)=>a['id']==id&&a['path']==sourcePath))throw StateError('画像の参照先が変更されました');
    final root=await applicationDataRoot();final dir=Directory('${root.path}/assets/image-canvas-edit-${DateTime.now().microsecondsSinceEpoch}');await dir.create(recursive:true);
    final file=File('${dir.path}/layer.png');var registered=false;
    try{
      await file.writeAsBytes(png,flush:true);if(!mounted)throw StateError('画面が閉じられました');
      if(!writable||running||!hierarchyEditable(layerId)||state['revision']!=revision||imageLayerId!=layerId||imageFolder!=folderId||rasterControls.projectEpoch!=epoch)throw StateError('編集中にプロジェクトが変更されました');stop();
      execute({'op':photoEffect==null?'replace_image_layer':'set_photo_effect','id':layerId,'path':file.path,'expected_revision':revision,if(photoEffect!=null)...{'source_path':sourcePath,'recipe':photoEffect}});registered=true;
      if(mounted)setState((){error='';assetId=node(layerId)?['asset'] as String?;});
    }finally{if(!registered&&await dir.exists())await dir.delete(recursive:true);}
  }

  void importObj()=>guarded(()async{
    final file=await openFile();if(file==null||!mounted)return;
    if(!file.name.toLowerCase().endsWith('.obj'))throw StateError('OBJファイルを選択してください');
    await importObjFile(file);
  });
  void importGltf()=>guarded(()async{
    final file=await openFile();if(file==null||!mounted)return;
    if(!['glb','gltf'].contains(file.name.split('.').last.toLowerCase()))throw StateError('GLB / glTFファイルを選択してください');
    await importGltfFile(file);
  });
  Future<void> importObjFile(XFile source)=>importGeometry(source, gltf:false);
  Future<void> importGltfFile(XFile source)=>importGeometry(source, gltf:true);
  Future<void> importGeometry(XFile source,{required bool gltf}) async {
    if(project['read_only']==true)throw StateError('読み取り専用プロジェクトです');
    final revision=state['revision'],limit=gltf?MeshGltf.maxBytes:MeshObj.maxBytes;
    final format=gltf?'GLB / glTF':'OBJ';
    if(await source.length()>limit)throw StateError('$format は${limit~/1024} KiB以下');
    final buffer=BytesBuilder(copy:false);
    await for(final chunk in source.openRead()){if(buffer.length+chunk.length>limit)throw StateError('$format は${limit~/1024} KiB以下');buffer.add(chunk);}
    final bytes=buffer.takeBytes();
    String? actionLabel866;
    List<String>? names867;
    var chosen867=0;
    var selectedMask868=<String,int>{};
    final binary=source.name.toLowerCase().endsWith('.glb');
    final MeshDocument doc;
    try{
      doc=gltf?await MeshGltf.decode(bytes,binary:binary,onBoneChannels868:(m)=>selectedMask868=m,selectAction866:(names)async{
        if(!mounted)throw const _CancelActionImport866();
        final chosen=await showDialog<int>(context:context,builder:(ctx)=>SimpleDialog(
          title: Text(avsMessage822(context,'gui.157d075e59d66607')),
          children:[for(var i=0;i<names.length;i++)SimpleDialogOption(
            onPressed:()=>Navigator.pop(ctx,i),child:Text('${i+1}. ${names[i]}')),
            SimpleDialogOption(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e')))],
        ));
        if(chosen==null)throw const _CancelActionImport866();
        actionLabel866=names[chosen];names867=names;chosen867=chosen;
        return chosen;
      }):MeshObj.decode(bytes);
    }on _CancelActionImport866{return;}
    if(!mounted)return;
    final choices867=names867;
    Map<String,dynamic>? bank867;
    if(choices867!=null&&choices867.length<=16&&bytes.length*choices867.length<=64*1024*1024){
      // Keep the existing individual-import contract even if another Action is unsupported.
      try{
        final entries=<Map<String,dynamic>>[];
        final identity=jsonEncode(GltfActionBank867.signature(doc));
        for(var i=0;i<choices867.length;i++){
          var mask=i==chosen867?selectedMask868:<String,int>{};
          final alternate=i==chosen867?doc:await MeshGltf.decode(bytes,binary:binary,actionIndex866:i,onBoneChannels868:(m)=>mask=m);
          if(jsonEncode(GltfActionBank867.signature(alternate))!=identity)throw const FormatException('アクションの対象が一致しません');
          entries.add({...GltfActionBank867.snapshot(alternate,choices867[i]),'bone_channels868':mask});
        }
        bank867=GltfActionBank867.create(doc,chosen867,entries);
        if(utf8.encode(jsonEncode({...doc.toJson(),actionBankKey867:bank867})).length>MeshDocument.maxBytes)bank867=null;
      }on FormatException{bank867=null;}
    }
    if(!mounted)return;
    final actionInfo=choices867==null?'':bank867==null?' このファイルはアクションを個別に取り込みます。':' すべての対応アクションを保存します。配置後のクリップを右クリック／長押しで切り替えられます。';
    final importedSkin=gltf&&doc.skin!=null;
    final details=doc.shapeKeys852.isNotEmpty?'Basisとシェイプキーを保持し、値のアニメーションを編集可能なキーに変換します。${importedSkin?'骨格とウェイトも保持します。':''} 既存のタイムラインで一緒に再生できます。':importedSkin?'骨格の親子とウェイトを保持します。アニメーション付きの場合は、AVSのボーンキーへ変換されます。読み込み後は素材プールから既存のタイムラインに置いて再生できます。別のアクションは同じファイルをもう一度読み込み、共通タイムラインに独立して配置できます。':gltf?'静的シーンの親子TRSと複数プリミティブを単一メッシュに統合します。UV・面別材質・ベースカラー／法線／ORM画像を保持します。AO強度はORMに焼き込みます。画像は最大1024px、データ画像は不透明のみ、色画像のアルファは白合成、近傍・クランプ描画です。頂点法線・接線・階層・材質名は非保持（光沢・発光は近似）。外部ファイル、行列、透過材質、発光画像、アニメーションは未対応。':'グループを単一メッシュに統合します。UVは全角に設定されている場合のみ保持します。法線・MTL・テクスチャは保持しません。';
    final accepted=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(avsFormat822(context,'format.3259e6288e346890',{'v1': (format).toString()})),content:Text(avsFormat822(context,'format.4398f0d717ffcee2',{'v1': (source.name).toString(), 'v2': (doc.vertices.length).toString(), 'v3': (doc.faces.length).toString(), 'v4': (details).toString(), 'v5': (actionInfo).toString()})),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.f726bcd217c48577')))]));
    if(accepted!=true||!mounted)return;
    if(state['revision']!=revision)throw StateError('編集中にプロジェクトが変更されました');
    final parent=Directory('${(await applicationDataRoot()).path}/assets');await parent.create(recursive:true);final dir=await parent.createTemp('mesh-import-');final file=File('${dir.path}/mesh.avsm');var registered=false;
    try{
      await file.writeAsString(jsonEncode({...doc.toJson(),if(bank867!=null)actionBankKey867:bank867}),flush:true);if(!mounted)return;
      if(state['revision']!=revision)throw StateError('編集中にプロジェクトが変更されました');stop();
      execute({'op':'add_asset','name':actionLabel866==null?source.name:'${source.name} / $actionLabel866','kind':'model3d','path':file.path});registered=true;
      setState((){error='';assetId=assets.last['id'] as String;gesture=null;});
    }finally{if(!registered)await dir.delete(recursive:true);}
  }
  void exportMeshGlb({bool binary=true,String? placement,bool library871=false})=>guarded(()async{
    final a=placement==null?selectedMesh:meshForPlacement(placement);if(a==null)return;
    final raw=await readMeshRaw867(a['path'] as String);
    final library=library871?MeshActionLibrary871.fromAvsm(raw):null;
    final doc=library?.geometry??MeshDocument.parse(raw);
    if(library!=null){
      if(!mounted)return;
      final go=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
        title:Text(binary?avsMessage822(context,'gui.c05b32b65bdb1af6'):avsMessage822(context,'gui.8a60592ec1d25e88')),
        content:SingleChildScrollView(child:Text(avsFormat822(context,'format.04e66d10e21ba3bc',{'v1': (library.names.join('\n')).toString()}))),
        actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),
          FilledButton(onPressed:()=>Navigator.pop(c,true),child: Text(avsMessage822(context,'gui.0e72903d705f4dac')))]));
      if(go!=true||!mounted)return;
    }
    final nla=library!=null||raw[overlayKey868]==null?null:MeshNlaBake870(doc,raw[overlayKey868]);
    final clip=placement==null?null:node(placement);
    int us(int ticks)=>(ticks*1000000+rate~/2)~/rate;
    final inTick=(clip?['source_in'] as int?)??0;
    final start=us(inTick);
    final end=clip==null?math.max(MeshMotionGltf863.documentEnd(doc),nla?.endUs??0):us(inTick+(clip['duration'] as int));

    MeshMotionGltf863? motion;
    if(library==null&&(MeshMotionGltf863.available(doc)||nla?.available==true)){
      if(!mounted)return;
      motion=await showDialog<MeshMotionGltf863>(context:context,builder:(_)=>_MeshMotionExportDialog863(doc,binary,start,end,nla!=null));
      if(!mounted||motion==null)return;
    }
    final bytes=MeshGltf.encode(doc,binary:binary,motion:motion,nla870:nla,library871:library);
    final format=binary?'GLB':'glTF';
    final root=Directory('${(await applicationDataRoot()).path}/exports');await root.create(recursive:true);final dir=await root.createTemp('mesh-');final file=File('${dir.path}/mesh.${binary?'glb':'gltf'}');
    try{await file.writeAsBytes(bytes,flush:true);}catch(_){await dir.delete(recursive:true);rethrow;}
    if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$format${motion==null?'':avsMessage822(context,'gui.32e00b31cd9819fa')}: ${file.path}')));
  });
  void exportMeshObj({String? placement})=>guarded(()async{
    final a=placement==null?selectedMesh:meshForPlacement(placement);if(a==null)return;final doc=await readMesh(a);
    if(doc.hasTextures)throw StateError('テクスチャ付きOBJ出力は未対応です。AVSMで保存してください。');
    if(doc.environment!=null)throw StateError('HDR環境付きOBJ出力は未対応です。AVSMで保存してください。');
    final root=Directory('${(await applicationDataRoot()).path}/exports');await root.create(recursive:true);final dir=await root.createTemp('mesh-');final file=File('${dir.path}/mesh.obj');
    try{await file.writeAsString(MeshObj.encode(doc),flush:true);}catch(_){await dir.delete(recursive:true);rethrow;}
    if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('OBJ（${doc.uv==null?avsMessage822(context,'gui.4e4199097d0748c4'):avsMessage822(context,'gui.446aa8b550fb90f8')}）: ${file.path}')));
  });
  Json? meshForPlacement(String id){final aId=node(id)?['asset'];for(final a in assets){if(a['id']==aId&&a['kind']=='model3d'&&a['legacy'] is Map&&a['legacy']['mesh_profile']==true)return a;}return null;}
  Json? get selectedMesh {if(project['read_only']==true)return null;for(final a in assets){if(a['id']==assetId&&a['kind']=='model3d'&&a['legacy'] is Map&&a['legacy']['mesh_profile']==true)return a;}return null;}
  Future<Map> readMeshRaw867(String path) async {
    final f=File(path);
    if(await f.length()>MeshDocument.maxBytes)throw const FormatException('AVSM サイズ超過');
    return jsonDecode(await f.readAsString()) as Map;
  }
  Future<MeshDocument> readMesh(Json a) async => MeshDocument.parse(await readMeshRaw867(a['path'] as String));
  Future<String> meshUpdateText867(MeshDocument doc,String? oldPath)async{
    final old=oldPath==null?null:await readMeshRaw867(oldPath);
    final bank=old?[actionBankKey867],overlay=old?[overlayKey868];
    final text=jsonEncode({...doc.toJson(),if(bank!=null)actionBankKey867:bank,if(overlay!=null)overlayKey868:overlay});
    if(utf8.encode(text).length>MeshDocument.maxBytes)throw const FormatException('AVSM サイズ超過');
    return text;
  }
  void editMesh({required bool create,String? placement})=>guarded(()async{
    if(project['read_only']==true)return;final old=create?null:placement==null?selectedMesh:meshForPlacement(placement);if(!create&&old==null)return;
    final revision=state['revision'];final initial=old==null?MeshDocument.initial():await readMesh(old);
    if(!mounted)return;final doc=await showDialog<MeshDocument>(context:context,builder:(_)=>MeshEditor(initial:initial,pathSources:[for(final a in assets.where((a)=>a['kind']=='model3d'&&a['legacy'] is Map&&a['legacy']['mesh_profile']==true))(name:a['name'] as String,load:()=>readMesh(a))]));if(doc==null||!mounted)return;
    final name=old==null?await ask('3D素材名',avsText822(context,'新規3D素材')):old['name'] as String;if(name==null||!mounted||name.trim().isEmpty)return;
    if(state['revision']!=revision)throw StateError('編集状態が変わりました');
    final parent=Directory('${(await applicationDataRoot()).path}/assets');await parent.create(recursive:true);final dir=await parent.createTemp('mesh-');final file=File('${dir.path}/mesh.avsm');var registered=false;
    try{await file.writeAsString(await meshUpdateText867(doc,old?['path'] as String?),flush:true);if(!mounted)return;if(state['revision']!=revision)throw StateError('編集状態が変わりました');stop();
      execute(old==null?{'op':'add_asset','name':name,'kind':'model3d','path':file.path}:{'op':placement==null?'replace_mesh':'replace_mesh_placement','id':placement??old['id'],'path':file.path,'expected_revision':revision});registered=true;
      setState((){error='';assetId=placement!=null?(node(placement)?['asset'] as String?):old==null?assets.last['id'] as String:old['id'] as String;gesture=null;});
    }finally{if(!registered)await dir.delete(recursive:true);}
  });

  Json? get selectedVector {if(project['read_only']==true)return null;for(final a in assets){if(a['id']==assetId&&a['kind']=='vector'&&a['legacy'] is Map&&a['legacy']['vector_profile']==true)return a;}return null;}
  Future<VectorDocument> readVector(Json a) async {final f=File(a['path'] as String);if(await f.length()>128*1024)throw StateError('AVSV は128 KiB以下');return VectorDocument.parse(jsonDecode(await f.readAsString()));}
  void editVector({required bool create})=>guarded(()async{
    if(project['read_only']==true)return;final old=create?null:selectedVector;if(!create&&old==null)return;
    final revision=state['revision'];final initial=old==null?VectorDocument([]):await readVector(old);
    if(!mounted)return;final doc=await showDialog<VectorDocument>(context:context,builder:(_)=>VectorEditor(initial:initial));if(doc==null||!mounted)return;
    final name=old==null?await ask('ベクター素材名',avsText822(context,'新規ベクター')):old['name'] as String;if(name==null||!mounted||name.trim().isEmpty)return;
    if(state['revision']!=revision)throw StateError('編集状態が変わりました');
    final parent=Directory('${(await applicationDataRoot()).path}/assets');await parent.create(recursive:true);final dir=await parent.createTemp('vector-');final file=File('${dir.path}/shape.avsv');var registered=false;
    try{await file.writeAsString(jsonEncode(doc.toJson()),flush:true);if(!mounted)return;if(state['revision']!=revision)throw StateError('編集状態が変わりました');stop();
      execute(old==null?{'op':'add_asset','name':name,'kind':'vector','path':file.path}:{'op':'replace_vector','id':old['id'],'path':file.path,'expected_revision':revision});registered=true;
      setState((){error='';assetId=old==null?assets.last['id'] as String:old['id'] as String;gesture=null;});
    }finally{if(!registered)await dir.delete(recursive:true);}
  });
  void exportVectorSvg()=>guarded(()async{final a=selectedVector;if(a==null)return;final doc=await readVector(a);final root=Directory('${(await applicationDataRoot()).path}/exports');await root.create(recursive:true);final dir=await root.createTemp('vector-');final file=File('${dir.path}/shape.svg');try{await file.writeAsString(doc.toSvg(),flush:true);}catch(_){await dir.delete(recursive:true);rethrow;}if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('SVG: ${file.path}')));});
  void createVectorPlacement(String kind)=>guarded(()async{
    stop();final revision=state['revision'] as int,at=tick;
    final scope=timelineFolder('タイムライン'),parent=node(scope);
    if(parent!=null&&!hierarchyEditable(scope!))throw StateError('配置先フォルダーがロックされています');
    final end=parent==null?null:(parent['start'] as int)+(parent['duration'] as int);
    final low=parent==null?0:math.max(0,parent['start'] as int);
    if(end!=null&&end<=low)throw StateError('フォルダーに配置可能な時間範囲がありません');
    final start=end==null?at:at.clamp(low,end-1).toInt();
    final duration=end==null?rate*5:math.min(rate*5,end-start);
    final name=switch(kind){'rectangle'=>'四角形','ellipse'=>'円・楕円','scene'=>'空のシーン',_=>throw StateError('未対応の図形')};
    final request=<String,dynamic>{'op':'create_vector_placement','name':name,'parent':scope,'start':start,'duration':duration,'expected_revision':revision,'expected_tick':at};

    // An empty scene is the same mixed-material folder used by all docks.
    if(kind=='scene'){execute({...request,'path':null});return;}
    final doc=VectorDocument([kind=='rectangle'?const VectorShape('rectangle',210/640,115/360,220/640,130/360,[39,125,161,255]):const VectorShape('ellipse',220/640,95/360,200/640,170/360,[196,170,89,255])]);
    final root=Directory('${(await applicationDataRoot()).path}/assets');await root.create(recursive:true);
    final dir=await root.createTemp('vector-'),file=File('${dir.path}/shape.avsv');var registered=false;
    try{await file.writeAsString(jsonEncode(doc.toJson()),flush:true);if(!mounted)return;
      if(state['revision']!=revision||tick!=at||timelineFolder('タイムライン')!=scope)throw StateError('配置先が変わりました');
      execute({...request,'path':file.path});registered=true;
    }finally{if(!registered)await dir.delete(recursive:true);}
  });
  Widget vectorDock()=>MaterialCreationDock(createVector:createVectorPlacement,editVector:()=>editVector(create:false),exportVector:exportVectorSvg);
  List<String> get poolPlacementTargets=>timelinePlacementTargets(layouts[preset]??const <String>[],externalManifests.keys);
  String poolPlacementLabel(String placement){final folder=node(timelineFolder(placement));return '$placement — ${folder?['name']??'全体'}${layouts[preset]?.contains(placement)==true?'':'（非表示）'}';}


  void placeInto(String? folder){final a=assetId;if(a==null||!writable)return;final request=projectTransfer.autoPlaceCommand(PoolAssetDrag(a,state['revision'] as int),folder,tick);if(request!=null)command(request);}
  void createInstrumentMidi(InstrumentDrag instrument,{String? lane,String? scope,int? start,bool newLaneBottom589=false})=>guarded(()async{final rev=state['revision'],at=tick,parent=start==null?timelineFolder('タイムライン'):scope;final position=start??math.max(0,at);final tempo=TempoMap.fromProject(project);final bpm=tempo.at(tempo.tickAt(position/rate)).bpm;final root=Directory('${(await applicationDataRoot()).path}/assets');await root.create(recursive:true);final dir=await root.createTemp('midi-');var registered=false;try{if(!mounted||state['revision']!=rev||tick!=at)throw StateError('配置先が変わりました');execute({'op':'create_midi_placement','name':instrument.name,'path':'${dir.path}/score.mid','parent':parent,'start':position,'lane':lane,'new_lane_bottom':newLaneBottom589,'bpm':bpm,if(instrument.drum)'program':[9,0] else if(instrument.program!=null)'program':[0,instrument.program],if(instrument.voice!=null)'voice':instrument.voice,'expected_revision':rev,'expected_tick':at});registered=true;showDock('ピアノロール・歌唱');}finally{if(!registered&&await dir.exists())await dir.delete(recursive:true);}});
  String? projectPath;
  String get projectName=>project['name'] as String? ?? '新規プロジェクト';
  Future<ResolvedProjectDirectory> _projectDir({bool create=false})async{
    final resolver=widget.projectDirectory;
    if(resolver!=null)return resolver(create:create);
    if(create)return ensureProjectDirectory(null);
    return (directory:await resolveProjectDirectory(null),usedFallback:false);
  }
  Future<String?> _fallbackProjectPath(Directory dir,String name,String Function(String) safe)async{
    if(!mounted)return null;
    final value=await ask('端末内のプロジェクト名（保存先選択未対応）',name);
    if(value==null||value.trim().isEmpty)return null;
    return joinProjectPath(dir.path,'${safe(value.trim())}-${DateTime.now().microsecondsSinceEpoch}.avsnext.json');
  }
  Future<String?> chooseProjectPath(String name)async{
    String safe(String v)=>v.replaceAll(RegExp(r'[<>:"/\\|?*]'),'_');
    final target=await _projectDir(create:true);
    try{
      final location=await getSaveLocation(initialDirectory:target.directory.path,suggestedName:'${safe(name)}.avsnext.json',acceptedTypeGroups:[const XTypeGroup(label:'AVS Next プロジェクト',extensions:['json'],uniformTypeIdentifiers:['public.json'])]);
      return location?.path;
    }on UnsupportedError{return _fallbackProjectPath(target.directory,name,safe);}
  }
  // Capture the immutable project snapshot and its destination before another edit or document switch.
  Timer? projectSaveTimer597;
  ({Json data,String? path,String recovery,int epoch})? pendingProjectSave597;
  String? recoveryName597;
  Future<void> projectWriteTail597=Future.value();
  void scheduleProjectSave597(){
    if(session==null||project['read_only']==true)return;
    final recovery=recoveryName597??='自動保存-${DateTime.now().microsecondsSinceEpoch}.avsnext.json';
    pendingProjectSave597=(data:project,path:projectPath,recovery:recovery,epoch:session!.projectEpoch454);
    projectSaveTimer597?.cancel();projectSaveTimer597=Timer(const Duration(milliseconds:350),flushProjectSave597);
  }
  void flushProjectSave597(){
    projectSaveTimer597?.cancel();projectSaveTimer597=null;final pending=pendingProjectSave597;pendingProjectSave597=null;if(pending==null)return;
    // Same serialized writer as explicit save/new; stale async writes cannot overwrite newer edits.
    final task=projectWriteTail597.then((_)async{
      var path=pending.path;
      if(path==null){final target=await _projectDir(create:true);path=joinProjectPath(target.directory.path,pending.recovery);}
      await _writeProject597(path,pending.data);
    });
    projectWriteTail597=task.catchError((Object e){if(mounted&&session?.projectEpoch454==pending.epoch)setState(()=>error='プロジェクトの自動保存に失敗: $e');});
  }
  Future<void> writeProject(String path,Json data){flushProjectSave597();final task=projectWriteTail597.then((_)=>_writeProject597(path,data));projectWriteTail597=task.catchError((Object _){/* caller reports failure */});return task;}
  Future<void> _writeProject597(String path,Json data)async{final file=File(path),tmp=File('$path.${DateTime.now().microsecondsSinceEpoch}.tmp');final backup=File('${tmp.path}.backup');var committed=false;try{await file.parent.create(recursive:true);await tmp.writeAsString(const JsonEncoder.withIndent('  ').convert(data),flush:true);if(await file.exists())await file.copy(backup.path);try{await tmp.rename(file.path);committed=true;}catch(_){if(await backup.exists()&&!await file.exists())await backup.copy(file.path);rethrow;}}finally{if(await tmp.exists())await tmp.delete();if(committed&&await backup.exists())await backup.delete();}}
  void newProject()=>guarded(()async{final path=await chooseProjectPath(avsText822(context,'新規プロジェクト'));if(path==null||!mounted)return;final name=path.split(RegExp(r'[/\\]')).last.replaceFirst(RegExp(r'(\.avsnext)?\.json$',caseSensitive:false),'');final draft=Core();Json fresh;try{fresh=Map<String,dynamic>.from(draft.call({'op':'new'})['project'] as Map);fresh['name']=name;draft.call({'op':'load','project':fresh});}finally{draft.close();}await writeProject(path,fresh);if(!mounted)return;execute({'op':'load','project':fresh});setState((){projectPath=path;});});
  void renameProject()=>guarded(()async{final name=await ask('プロジェクト名',projectName);if(name==null||name.trim().isEmpty||!mounted)return;execute({'op':'rename_project','name':name.trim(),'expected_revision':state['revision']});});
  void save()=>guarded(()async{final path=projectPath??await chooseProjectPath(projectName);if(path==null||!mounted)return;await writeProject(path,project);if(mounted){setState(()=>projectPath=path);ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(avsFormat822(context,'format.16ad0fb6e0a174e9',{'v1': (path).toString()}))));}});
  void load()=>guarded(()async{String? initialDir;try{final target=await _projectDir(create:false);if(await target.directory.exists())initialDir=target.directory.path;}catch(_){/* Fall back to OS default picker directory. */}final files=await pickFiles590(project:true,initialDirectory:initialDir);if(files.isEmpty||!mounted)return;final f=files.single;flushProjectSave597();await projectWriteTail597;if(!mounted)return;if(await f.length()>32*1024*1024)throw StateError('32 MiB limit');final data=jsonDecode(await f.readAsString());if(!mounted)return;stop();execute({'op':'load','project':data});setState(()=>projectPath=f.path);});
  void importLegacy()=>guarded(()async{final f=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'Foundation bundle',extensions:['json'],uniformTypeIdentifiers:['public.json'])]);if(f==null||!mounted)return;if(await f.length()>32*1024*1024)throw StateError('32 MiB limit');command({'op':'import_legacy','bundle':jsonDecode(await f.readAsString())});});
  void loadDock()=>guarded(()async{final f=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'Dock manifest',extensions:['json'],uniformTypeIdentifiers:['public.json'])]);if(f==null||!mounted)return;if(await f.length()>65536)throw StateError('64 KiB limit');final m=validateRelayManifest(jsonDecode(await f.readAsString()));if(!mounted)return;installRelay(m);showDock(m['id'] as String);});
  Widget icon(IconData i,String label,VoidCallback? cb)=>IconButton(tooltip:avsText822(context,label),icon:Icon(i,size:20),onPressed:cb);
  void placeDockAt(String name,Offset point,DockNode? tree){
    final rect=dockLayerKey.currentState?.placementAt(name,point);
    if(rect==null)return;
    if(floating.any((f)=>f.name==name)){updateDockRect(name,rect);raiseDock(name);}
    else{detachDock(name,placement:rect,sourceTree:tree);}
  }
  void detachDock(String name,{Rect? placement,DockNode? sourceTree}){
    if(!docked.contains(name))return;
    layoutChange((){
      final tree=DockNode.sync(sourceTree??splitLayouts[preset]??DockNode.initial(docked,columns),docked);
      final offset=28.0+floating.length*24;
      floating.add(FloatingDock(name,placement??Rect.fromLTWH(offset,offset,480,420)));
      splitLayouts[preset]=DockNode.remove(tree,name);inactiveSplits.remove(preset);
    });
  }
  void raiseDock(String name){final i=floating.indexWhere((f)=>f.name==name);if(i<0||i==floating.length-1)return;layoutChange(()=>floating.add(floating.removeAt(i)));}
  void updateDockRect(String name,Rect rect){final i=floating.indexWhere((f)=>f.name==name);if(i>=0)layoutChange(()=>floating[i]=FloatingDock(name,rect));}
  void redock(String name,String? target,String side){
    if(!floating.any((f)=>f.name==name)||target!=null&&!docked.contains(target))return;
    final tree=DockNode.sync(splitLayouts[preset],docked);
    final dest=target??(tree?.names.isNotEmpty==true?tree!.names.last:null);
    final next=dest==null?DockNode.leaf(name):tree!.insert(name,dest,side);
    if(!next.names.contains(name))return; // keep card if destination invalid
    layoutChange((){revealedDock=name;floating.removeWhere((f)=>f.name==name);splitLayouts[preset]=next;inactiveSplits.remove(preset);});
  }
  void toggleFolderTimeLock(String id){final n=node(id);if(!writable||n==null||n['asset']!=null||!hierarchyEditable(id))return;command({'op':'set_folder_time_lock','id':id,'locked':n['time_locked']!=true,'expected_revision':state['revision']});}
  Widget folderActions(Json n)=>PopupMenuButton<String>(tooltip:avsMessage822(context,'gui.621ada93dd786528'),onSelected:(action){final id=n['id'] as String;
    if(action.startsWith('timeline:')||action.startsWith('duplicate:')){final placement=action.substring(action.indexOf(':')+1);if(!poolPlacementTargets.contains(placement)||node(id)==null||node(id)?['asset']!=null)return;if(action.startsWith('timeline:')){openTimelineFolder(id,placement:placement);}else if(writable&&hierarchyEditable(id)){final parent=timelineFolder(placement);if(parent==id||(parent!=null&&insideFolder(nodes,parent,id)))return;command({'op':'duplicate_folder','id':id,'parent':parent,'tick':tick,'expected_revision':state['revision']});}return;}
    switch(action){case 'hierarchy':focusHierarchy(id);showDock('階層・フォルダー');break;case 'image':bindEditorFolder(id,'image');showDock('画像キャンバス');break;case 'puppet':bindEditorFolder(id,'puppet');showDock('2Dモデリング');break;case 'scene':bindEditorFolder(id,'scene');showDock('3Dプリミティブ');break;
      case 'time_lock':toggleFolderTimeLock(id);break;
      case 'capture_asset':captureFolderAsset(id);break;
      case 'visibility':command({'op':'set_node_visibility','id':id,'visible':n['visible']==false,'expected_revision':state['revision']});break;
    }},itemBuilder:(_)=>[ PopupMenuItem(value:'hierarchy',child:Text(avsMessage822(context,'gui.2f1bbb5bb17a875f'))),for(final placement in poolPlacementTargets)PopupMenuItem(value:'timeline:$placement',child:Text(avsFormat822(context,'format.6429cf2067fe48d2',{'v1': (placement).toString()}))), PopupMenuItem(value:'image',child:Text(avsMessage822(context,'gui.732e735782aa7329'))), PopupMenuItem(value:'scene',child:Text(avsMessage822(context,'gui.828a8f0d56cd54f4'))),
      if(writable)...[PopupMenuItem(value:'time_lock',enabled:hierarchyEditable(n['id'] as String),child:Text(n['time_locked']==true?avsMessage822(context,'gui.d48db4a8a3869ffc'):avsMessage822(context,'gui.dc7b1dde431f06a7'))),PopupMenuItem(value:'capture_asset',enabled:hierarchyEditable(n['id'] as String),child: Text(avsMessage822(context,'gui.55861697e2997d81'))),for(final placement in poolPlacementTargets)PopupMenuItem(value:'duplicate:$placement',enabled:hierarchyEditable(n['id'] as String)&&timelineFolder(placement)!=n['id']&&(timelineFolder(placement)==null||!insideFolder(nodes,timelineFolder(placement)!,n['id'] as String)),child:Text(avsFormat822(context,'format.a9f2e506e4117116',{'v1': (poolPlacementLabel(placement)).toString()}))),PopupMenuItem(value:'visibility',child:Text(n['visible']==false?avsMessage822(context,'gui.92b0b1833a5bb8af'):avsMessage822(context,'gui.66a5fb46490f3ab1')))]]);
  bool hierarchyEditable(String id)=>projectTransfer.editable(id);
  bool canDropHierarchy(HierarchyDrag drag,String? parent,{bool expand=false})=>writable&&projectTransfer.canReparent(drag,parent,expand:expand);
  void dropHierarchy(HierarchyDrag drag,String? parent){
    if(!writable)return;final request=projectTransfer.reparentCommand(drag,parent);if(request==null)return;
    command(request);
    if(parent!=null&&mounted&&node(drag.id)?['parent']==parent)setState(()=>collapsedFolders.remove(parent));
  }
  Widget hierarchyDrop(String? parent,Widget child)=>HierarchyDropTarget(child:child,accepts:(d)=>canDropHierarchy(d,parent),onMove:(d)=>dropHierarchy(d,parent));
  List<Widget> hierarchyRows(String? root,{bool scene=false}){
    final rows=<Widget>[];final byAsset={for(final a in assets)a['id']:a};
    final children=hierarchyChildren(nodes,assets,'original');
    rows.add(hierarchyDrop(root,Padding(padding:const EdgeInsets.symmetric(horizontal:8,vertical:5),child:Row(children:[const Icon(Icons.account_tree_outlined,size:18),const SizedBox(width:6),Expanded(child:Text(root==null?avsMessage822(context,'gui.4c427363807501aa'):node(root)?['name']??avsMessage822(context,'gui.541308c0ed0efca8'),overflow:TextOverflow.ellipsis,style:Theme.of(context).textTheme.labelMedium))]))));
    void visit(String? parent,int depth){for(final n in children[parent]??const <Json>[]){
      final id=n['id'] as String;final folder=n['asset']==null;
      final kind=byAsset[n['asset']]?['kind'];final editable=writable&&hierarchyEditable(id);
      final glyph=folder?Icons.folder_outlined:kind=='image'?Icons.image_outlined:kind=='model3d'?Icons.view_in_ar:kind=='audio'?Icons.audio_file_outlined:kind=='video'?Icons.movie_outlined:Icons.insert_drive_file_outlined;
      final sceneParent=scene?sceneParentId(n):null;
      final label=Row(children:[Icon(glyph,size:18),const SizedBox(width:5),Expanded(child:Text(sceneParent==null?n['name']:'${n['name']} ↳ ${node(sceneParent)?['name']??sceneParent}',overflow:TextOverflow.ellipsis)),if(n['locked']==true||n['time_locked']==true)const Icon(Icons.lock_outline,size:14)]);
      final tile=LayoutBuilder(builder:(context,c)=>ListTile(dense:true,visualDensity:VisualDensity.compact,minLeadingWidth:0, horizontalTitleGap:4,contentPadding:const EdgeInsets.symmetric(horizontal:2),selected:selection.contains(id),selectedTileColor:Theme.of(context).colorScheme.secondaryContainer,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(10)),
        leading:folder?icon(collapsedFolders.contains(id)?Icons.chevron_right:Icons.expand_more,'展開／折りたたみ',()=>setState((){if(!collapsedFolders.add(id))collapsedFolders.remove(id);})):null,
        title:label,onTap:()=>select(id,HardwareKeyboard.instance.isShiftPressed||HardwareKeyboard.instance.isControlPressed||HardwareKeyboard.instance.isMetaPressed),
        trailing:Row(mainAxisSize:MainAxisSize.min,children:[
          if(!folder||c.maxWidth>=200)icon(n['visible']==false?Icons.visibility_off_outlined:Icons.visibility_outlined,n['visible']==false?'表示':'非表示',editable?()=>command({'op':'set_node_visibility','id':id,'visible':n['visible']==false,'expected_revision':state['revision']}):null),if(folder)folderActions(n)])));
      final Widget draggable=editable?Draggable<HierarchyDrag>(data:HierarchyDrag(id,state['revision'] as int),maxSimultaneousDrags:1,feedback:Material(child:Chip(label:Text(n['name'] as String))),child:tile):tile;
      rows.add(LayoutBuilder(builder:(context,c)=>Padding(padding:EdgeInsets.only(left:math.min(depth*10.0,math.max(0.0,c.maxWidth-280.0))),child:placementContextTarget(context,id,folder?hierarchyDrop(id,draggable):draggable))));
      if(folder&&!collapsedFolders.contains(id))visit(id,depth+1);
    }}visit(root,0);return rows;
  }
  Future<void> moveHierarchy(String id,String? scope) async {
    final rev=state['revision'];final n=node(id);if(n==null)return;
    final choices=nodes.where((f)=>f['asset']==null&&f['id']!=id&&!insideFolder(nodes,f['id'] as String,id)&&(scope==null||f['id']==scope||insideFolder(nodes,f['id'] as String,scope))).toList();
    final dest=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.a329716d72fad7e7')),content:SizedBox(width:360,child:ListView(shrinkWrap:true,children:[if(scope==null)ListTile(title: Text(avsMessage822(context,'gui.4c427363807501aa')),onTap:()=>Navigator.pop(ctx,'')),for(final f in choices)ListTile(title:Text(f['name']),subtitle:Text(f['id']),onTap:()=>Navigator.pop(ctx,f['id'] as String))])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e')))]));
    if(mounted&&dest!=null&&state['revision']==rev)command({'op':'reparent','id':id,'parent':dest.isEmpty?null:dest,'expected_revision':rev});
  }
  Widget focusedHierarchy()=>HierarchyDock(onFocusTimeline:(id)=>openTimelineFolder(id),onChooseFolder:()=>chooseFolder('hierarchy'),onCreate:(id)=>addFolder(true,scope:id),onCapture:captureFolderAsset);
  Widget tree({required String? scope,required String kind,bool compact=false,List<Widget> auxiliary=const []}){
    final inScope=scope!=null&&selection.isNotEmpty&&selection.every((id)=>id==scope||insideFolder(nodes,id,scope));
    if(compact)return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      modelingPanelTitle(context,'シーンコレクション',Icons.account_tree_outlined),
      SizedBox(height:30,child:Row(children:[const SizedBox(width:6),const Icon(Icons.folder_outlined,size:15),const SizedBox(width:5),Expanded(child:Text(node(scope)?['name']??avsMessage822(context,'gui.083dc248f9be9f2d'),overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:12))),modelingIcon('対象フォルダーを指定',Icons.folder_open_outlined,()=>chooseFolder(kind)),modelingIcon('子フォルダー作成',Icons.create_new_folder_outlined,writable&&scope!=null&&hierarchyEditable(scope)?()=>addFolder(true,scope:scope):null)])),
      Expanded(child:ListView(padding:EdgeInsets.zero,children:scope==null? [Padding(padding:EdgeInsets.all(8),child:Text(avsMessage822(context,'gui.2767799f98bb8aa0'),style:TextStyle(fontSize:11)))]:[...auxiliary,...hierarchyRows(scope,scene:true)])),
      if(scope!=null)SizedBox(height:30,child:SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:[
        modelingIcon('選択素材を配置',Icons.add_to_photos_outlined,writable&&assetId!=null&&hierarchyEditable(scope)?()=>placeInto(scope):null),
        modelingIcon('名前変更',Icons.edit_outlined,writable&&inScope&&selection.length==1?()async{final id=selection.single,rev=state['revision'];final n=await ask('名前',node(id)!['name']);if(n!=null&&mounted&&rev==state['revision'])command({'op':'rename','id':id,'name':n});}:null),
        modelingIcon('親フォルダー変更',Icons.drive_file_move_outline,writable&&inScope&&selection.length==1&&selection.single!=scope?()=>moveHierarchy(selection.single,scope):null),
        modelingIcon('選択をフォルダー化',Icons.folder_outlined,writable&&inScope?group:null),
        modelingIcon('フォルダー解除',Icons.folder_open,writable&&inScope&&selection.length==1&&node(selection.single)?['asset']==null?()=>command({'op':'ungroup','id':selection.single}):null),
        modelingIcon('選択削除',Icons.delete_outline,writable&&inScope?()=>command({'op':'delete','ids':selection}):null),
      ])))
    ]);
    return Column(children:[Row(children:[Expanded(child:Text(node(scope)?['name']??avsMessage822(context,'gui.083dc248f9be9f2d'),overflow:TextOverflow.ellipsis)),if(scope!=null)icon(node(scope)?['time_locked']==true?Icons.lock:Icons.lock_open,'フォルダー時間固定／解除',writable&&hierarchyEditable(scope)?()=>toggleFolderTimeLock(scope):null),icon(Icons.folder_open_outlined,'対象フォルダーを指定',()=>chooseFolder(kind))]),
      Wrap(children:[
      icon(Icons.account_tree_outlined,'子フォルダー作成',writable&&scope!=null&&hierarchyEditable(scope)?()=>addFolder(true,scope:scope):null),icon(Icons.add_to_photos_outlined,'選択素材をこのフォルダーに配置',scope!=null&&writable&&assetId!=null&&hierarchyEditable(scope)?()=>placeInto(scope):null),
      icon(Icons.edit_outlined,'名前変更',writable&&inScope&&selection.length==1?()async{final id=selection.single;final rev=state['revision'];final n=await ask('名前',node(id)!['name']);if(n!=null&&mounted&&rev==state['revision'])command({'op':'rename','id':id,'name':n});}:null),
      icon(Icons.drive_file_move_outline,'親フォルダーを変更',writable&&inScope&&selection.length==1&&selection.single!=scope?()=>moveHierarchy(selection.single,scope):null),icon(Icons.delete_outline,'選択削除',writable&&inScope?()=>command({'op':'delete','ids':selection}):null),icon(Icons.create_new_folder_outlined,'選択をフォルダー化',writable&&inScope?group:null),
      icon(Icons.folder_open_outlined,'フォルダー解除',writable&&inScope&&selection.length==1&&node(selection.single)?['asset']==null?()=>command({'op':'ungroup','id':selection.single}):null),
      if(kind=='scene')icon(Icons.edit,'選択配置の3D形状を編集',writable&&inScope&&selection.length==1&&meshForPlacement(selection.single)!=null?()=>editMesh(create:false,placement:selection.single):null),
      ]),
      if(kind=='scene'&&scope!=null)SceneParentControls(folder:scope),
      Expanded(child:ListView(children:scope==null? [Padding(padding:EdgeInsets.all(12),child:Text(avsMessage822(context,'gui.f89364f563fdd094')))]:hierarchyRows(scope,scene:kind=='scene')))]);
  }
  Future<void> captureFolderAsset(String id) async {
    final source=node(id);if(!writable||source==null||source['asset']!=null)return;
    final revision=state['revision'];final name=await ask('フォルダー素材名',source['name'] as String);
    if(name==null||!mounted||!writable)return;
    command({'op':'capture_folder_asset','id':id,'name':name,'expected_revision':revision});
  }
  Future<void> exportFolderAsset(Json asset)=>guarded(()async{
    final dir=Directory('${(await applicationDataRoot()).path}/folder-assets');await dir.create(recursive:true);
    final path='${dir.path}/folder-${DateTime.now().microsecondsSinceEpoch}.avs-folder.json';
    final temp=File('$path.tmp');try{await temp.writeAsString(jsonEncode({'format':'avs-folder-asset','version':1,'asset':asset}),flush:true);await temp.rename(path);}finally{if(await temp.exists())await temp.delete();}
    if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:SelectableText(avsFormat822(context,'format.cb77f88720cd6545',{'v1': (path).toString()}))));
  });
  Future<void> importFolderAsset() async {
    if(!writable)return;final revision=state['revision'];
    await guarded(()async{final file=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'AVSフォルダー素材',extensions:['json'],uniformTypeIdentifiers:['public.json'])]);
      if(file==null||!mounted)return;if(await file.length()>4*1024*1024+1024)throw StateError('4 MiB metadata limit');
      final envelope=jsonDecode(await file.readAsString());if(envelope is! Map||envelope['format']!='avs-folder-asset'||envelope['version']!=1||envelope['asset'] is! Map)throw const FormatException('AVSフォルダー素材形式ではありません');
      command({'op':'import_folder_asset','asset':envelope['asset'],'expected_revision':revision});
    });
  }
  Future<void> renameFolderAsset(Json asset,int revision) async {
    if(!writable)return;
    final name=await ask('登録フォルダー素材の名前',asset['name'] as String);
    if(name==null||!mounted||!writable)return;
    command({'op':'rename_folder_asset','id':asset['id'],'name':name,'expected_revision':revision});
  }
  int previewFitGeneration=0;
  KeyEventResult handleWorkspaceKey(FocusNode focus,KeyEvent event){
    if(ModalRoute.of(context)?.isCurrent==false||shortcutEventReservedForInput(event))return KeyEventResult.ignored;

    if(busy)return KeyEventResult.ignored;
    if(preset=='3Dモデリング'&&event.logicalKey==LogicalKeyboardKey.f12&&!HardwareKeyboard.instance.isControlPressed&&!HardwareKeyboard.instance.isShiftPressed&&!HardwareKeyboard.instance.isAltPressed&&!HardwareKeyboard.instance.isMetaPressed){if(event is KeyDownEvent&&!running)renderSceneCamera(context,state,sceneFolder);return KeyEventResult.handled;}
    if(docked.contains('画像キャンバス')||docked.contains('画像ツール')||floating.any((d)=>d.name=='画像キャンバス'||d.name=='画像ツール')){
      final c=rasterControls,k=HardwareKeyboard.instance,key=event.logicalKey;
      final tree=splitLayouts[preset];final canvasFront=tree==null||photoCanvasIsFront(tree);
      final inCanvas=imageFolder!=null&&canvasFront;
      final canEdit=writable&&!running&&!c.editing&&!c.hasDraft&&!c.hasCompositeDraft;
      final ctrl=k.isControlPressed||k.isMetaPressed;
      if(inCanvas&&ctrl&&k.isShiftPressed&&!k.isAltPressed&&key==LogicalKeyboardKey.keyS){if(event is KeyDownEvent&&canEdit)exportPhotoPsd();return KeyEventResult.handled;}
      if(inCanvas){
        if(key==LogicalKeyboardKey.escape&&c.can('cancel_mask')){if(event is KeyDownEvent)c.run('cancel_mask');return KeyEventResult.handled;}
        if(c.currentTool=='crop'&&[LogicalKeyboardKey.escape,LogicalKeyboardKey.enter,LogicalKeyboardKey.numpadEnter].contains(key)){if(event is KeyDownEvent){final action=key==LogicalKeyboardKey.escape?'cancel_crop':'apply_crop';if(c.can(action))c.run(action);else if(key==LogicalKeyboardKey.escape&&canEdit)c.tool('move');}return KeyEventResult.handled;}
        if(c.can('cancel_transform')){if(![LogicalKeyboardKey.escape,LogicalKeyboardKey.enter,LogicalKeyboardKey.numpadEnter].contains(key))return KeyEventResult.ignored;if(event is KeyDownEvent){if(key==LogicalKeyboardKey.escape)c.run('cancel_transform');else c.run('apply_transform');}return KeyEventResult.handled;}
        if(ctrl&&k.isAltPressed&&!k.isShiftPressed&&key==LogicalKeyboardKey.keyG){if(event is KeyDownEvent&&canEdit&&imageLayerId!=null){final n=node(imageLayerId!);if(n!=null&&n['parent']==imageFolder)command({'op':'set_photo_clipping','id':imageLayerId,'enabled':photoClipBase(n)==null,'expected_revision':state['revision']});}return KeyEventResult.handled;}
        if(ctrl&&!k.isAltPressed&&key==LogicalKeyboardKey.keyE){if(event is KeyDownEvent&&canEdit)mergePhotoLayers(k.isShiftPressed);return KeyEventResult.handled;}
        if(ctrl&&!k.isAltPressed&&!k.isShiftPressed&&key==LogicalKeyboardKey.keyT){if(event is KeyDownEvent&&canEdit&&c.can('begin_transform'))c.run('begin_transform');return KeyEventResult.handled;}

        if(c.currentTool=='gradient'&&c.can('gradient_delete')&&!ctrl&&!k.isAltPressed&&!k.isShiftPressed&&[LogicalKeyboardKey.delete,LogicalKeyboardKey.backspace].contains(key)){if(event is KeyDownEvent&&canEdit)c.run('gradient_delete');return KeyEventResult.handled;}
        if(c.selectionFor(imageLayerId)!=null&&key==LogicalKeyboardKey.delete&&!ctrl&&!k.isAltPressed&&!k.isShiftPressed){if(event is KeyDownEvent&&canEdit&&c.can('clear_pixels'))c.run('clear_pixels');return KeyEventResult.handled;}
        // Canvas shortcuts never fall through to the timeline clipboard.
        if(ctrl&&!k.isAltPressed&&!k.isShiftPressed&&[LogicalKeyboardKey.keyC,LogicalKeyboardKey.keyX,LogicalKeyboardKey.keyV].contains(key)){final action=key==LogicalKeyboardKey.keyC?'copy_pixels':key==LogicalKeyboardKey.keyX?'cut_pixels':'paste_pixels';if(event is KeyDownEvent&&canEdit&&c.can(action))c.run(action);return KeyEventResult.handled;}

        final shiftM=key==LogicalKeyboardKey.keyM&&k.isShiftPressed&&!ctrl&&!k.isAltPressed;
        final shiftG=key==LogicalKeyboardKey.keyG&&k.isShiftPressed&&!ctrl&&!k.isAltPressed;
        if(!ctrl&&!k.isAltPressed&&!k.isShiftPressed&&(key==LogicalKeyboardKey.keyD||key==LogicalKeyboardKey.keyX)){if(event is KeyDownEvent&&canEdit)c.change((){if(key==LogicalKeyboardKey.keyD){c.color=const Color(0xff000000);c.backgroundColor=const Color(0xffffffff);}else{final v=c.color;c.color=c.backgroundColor;c.backgroundColor=v;}});return KeyEventResult.handled;}
        final tool=photoCraftToolShortcut(event);
        if(['text930','path930','rectangle930','subject930','edit930'].contains(tool)){if(event is KeyDownEvent&&canEdit){if(tool=='subject930'){selectPhotoSubject930();}else{editPhotoGraphicLayer930(tool!.replaceAll('930',''));}}return KeyEventResult.handled;}
        if(tool!=null||shiftM||shiftG){if(event is KeyDownEvent&&canEdit)c.tool(shiftM?(c.marqueeTool=='rect'?'ellipse':'rect'):shiftG?(c.gradientTool=='gradient'?'bucket':'gradient'):tool=='gradient_group'?c.gradientTool:tool=='marquee'?c.marqueeTool:tool!);return KeyEventResult.handled;}
        if((ctrl&&!k.isAltPressed&&[LogicalKeyboardKey.keyA,LogicalKeyboardKey.keyD,LogicalKeyboardKey.digit0,LogicalKeyboardKey.keyZ].contains(key))||(ctrl&&k.isShiftPressed&&key==LogicalKeyboardKey.keyI)||key==LogicalKeyboardKey.escape){
          if(event is KeyDownEvent){
            if(ctrl&&key==LogicalKeyboardKey.keyZ){final action=k.isShiftPressed?'redo':'undo';if(c.can(action))c.run(action);else if(canEdit)command({'op':action});}
            else if(canEdit){final layer=imageLayerId;
              if(key==LogicalKeyboardKey.digit0)c.view(1);
              else if(key==LogicalKeyboardKey.keyD||key==LogicalKeyboardKey.escape)c.setSelection(null);
              else if(layer!=null&&key==LogicalKeyboardKey.keyA)c.selectAll(layer);
              else if(layer!=null&&key==LogicalKeyboardKey.keyI)c.invertSelection(layer);
            }
          }return KeyEventResult.handled;
        }
      }else{final tool=photoCraftToolShortcut(event);if(tool=='pen'||tool=='erase'||tool=='pick'){if(event is KeyDownEvent&&canEdit)c.tool(tool!);return KeyEventResult.handled;}}
    }

    final action=shortcutFromEvent(event);if(action==null)return KeyEventResult.ignored;
    if(event is KeyRepeatEvent)return KeyEventResult.handled;
    if(event is! KeyDownEvent)return KeyEventResult.ignored;
    final step=math.max(1,rate~/30),rev=state['revision'];
    switch(action){
      case 'start':seek(0);break;
      case 'end':seek(transport.timelineEnd);break;
      case 'left':seek(math.max(0,tick-step));break;
      case 'right':seek(math.min(3600000000,tick+step));break;
      case 'previewFit':setState(()=>previewFitGeneration++);break;
      case 'open':load();break;
      case 'save':save();break;
      case 'new':newProject();break;
      case 'cancel':setState((){gesture=null;gesturePlacement=null;});break;
      default:
        if(!writable)return KeyEventResult.ignored;
        if(action=='undo'||action=='redo'){command({'op':action});}
        else if(action=='copy'||action=='cut'){if(selection.isNotEmpty)command({'op':action=='copy'?'copy_selection':'cut_selection'});}
        else if(action=='paste'){command({'op':'paste_selection','parent':timelineFolder('タイムライン'),'tick':tick,'expected_revision':rev});}
        else if(action=='duplicate'){if(selection.isNotEmpty&&selection.every((id)=>hierarchyEditable(id)&&node(id)?['asset']!=null))command({'op':'duplicate_clips','ids':List<String>.of(selection),'tick':tick,'expected_revision':rev});}
        else if(action=='delete'){if(selection.isNotEmpty&&selection.every(hierarchyEditable))command({'op':'delete','ids':List<String>.of(selection),'expected_revision':rev});}
        else if(action=='rename'){if(selection.length==1&&hierarchyEditable(selection.single)){final id=selection.single;ask('名前変更',node(id)!['name'] as String).then((name){if(mounted&&writable&&name!=null&&name.trim().isNotEmpty&&state['revision']==rev)command({'op':'rename','id':id,'name':name.trim(),'expected_revision':rev});});}}
        else if(action=='moveLeft'||action=='moveRight'){if(selection.isNotEmpty)command({'op':'move','ids':selection,'delta':action=='moveLeft'?-step:step,'expected_revision':rev});}
    }return KeyEventResult.handled;
  }
  Widget preview([String placement='プレイビュー'])=>PlayViewDock(key:previewChrome590(placement).key,chrome:previewChrome590(placement),fitGeneration:previewFitGeneration,settings:previewView(placement),onSettings:(v)=>changePreviewView(placement,v),options:previewOptions(placement),jizuraShared829:placement=='プレイビュー');
  Widget exportDock()=>ListView(children:[ListTile(title: Text(avsMessage822(context,'gui.9fc49a66650a656d')),subtitle:Text(avsFormat822(context,'format.37727aee1d81f993',{'v1': ((tick / rate).toStringAsFixed(3)).toString()}))),FilledButton.tonalIcon(onPressed:writable?exportSequence:null,icon:const Icon(Icons.movie_creation_outlined),label: Text(avsMessage822(context,'gui.fd588a0296b46d2e'))),TextButton.icon(onPressed:writable?exportWave:null,icon:const Icon(Icons.save_alt),label: Text(avsMessage822(context,'gui.67d3906a0935c870'))),TextButton.icon(onPressed:writable?exportOpus:null,icon:const Icon(Icons.compress),label: Text(avsMessage822(context,'gui.3772488e975bb941')))]);
  void dragStart(Json n,double width,int maxTick,bool trim,{bool leftTrim=false,bool? captureLane,required String placement,List<TimelineFolderRow>? rows,Map<Object,int> afterRowUnits=const {}}){
    if(!writable||width<=0||gesture!=null)return;
    final id=n['id'] as String;
    if(!selection.contains(id))select(id,false);
    if(!selection.contains(id))return;
    // A selected folder's descendants move in time, but retain their internal lanes.
    final selected=selection.toSet();
    if(trim?n['time_locked']==true||(n['asset']==null&&nodes.any((v)=>(v['id']==id||insideFolder(nodes,v['id'] as String,id))&&(v['time_locked']==true||!hierarchyEditable(v['id'] as String)))):nodes.any((v)=>v['time_locked']==true&&(selected.contains(v['id'])||hasSelectedAncestor(v,selected))))return;
    final roots=nodes.where((v)=>selected.contains(v['id'])&&!hasSelectedAncestor(v,selected)).toList();
    final indices=roots.map((v)=>lanes.indexWhere((l)=>l['id']==v['lane'])).toList()..sort();
    if(indices.isEmpty||indices.first<0)return;
    final capture=captureLane??timelineSettings(placement).captureLane;
    final targets=rows==null?null:capture?timelineLaneTargets(rows,lanes,n,roots,afterRowUnits:afterRowUnits):const <int,int>{0:0};
    final affected=nodes.where((v)=>selected.contains(v['id'])||hasSelectedAncestor(v,selected)).toList();
    // Root clips cannot have a negative project time. A group saturates as one
    // unit at the earliest selected root; descendants keep their signed offsets.
    var minDelta=-3600000000,maxDelta=3600000000,minDuration=1;
    for(final v in affected){final a=v['start'] as int,b=a+(v['duration'] as int);minDelta=math.max(minDelta,(v['parent']==null?0:-3600000000)-a);maxDelta=math.min(maxDelta,3600000000-b);}
    for(final v in roots){final a=v['start'] as int;minDelta=math.max(minDelta,math.min(0,a)-a);}
    if(trim&&n['asset']==null){final duration=n['duration'] as int;for(final v in nodes){if(v['id']==id||insideFolder(nodes,v['id'] as String,id)){final d=v['duration'] as int;minDuration=math.max(minDuration,(duration+d-1)~/d);}}}
    int? trimLimit;
    if(trim&&n['asset']!=null){final a=timelineAsset(n),m=a?['legacy'],media=clipMedia(n);
      if(a?['kind']=='midi')trimLimit=leftTrim?math.min((n['duration'] as int)+(n['source_in'] as int),(n['duration'] as int)+math.max(0,n['start'] as int)):math.min(3600000000-math.max(0,n['start'] as int),3600000000-(n['source_in'] as int));final s=(media['speed_start'] as num?)?.toDouble()??1.0,e=(media['speed_end'] as num?)?.toDouble()??1.0;
      if(a!=null&&['audio','video'].contains(a['kind'])&&m is Map&&s>0&&e>0){final seconds=m['duration_us'] is num?(m['duration_us'] as num)/1000000:m['audio_seconds'] is num?(m['audio_seconds'] as num).toDouble():m['duration_ms'] is num?(m['duration_ms'] as num)/1000:null;
        if(seconds!=null&&seconds.isFinite&&seconds>0){final source=n['source_in'] as int,d=n['duration'] as int,at=n['start'] as int,limit=(seconds*rate).ceil();trimLimit=rampTrimLimit(duration:d,start:math.max(0,at),source:source,extent:limit,s:s,e:e,left:leftTrim);}
      }
    }
    gesturePlacement=placement;clipDragPointer=null;
    setState(()=>gesture=TimelineGesture(id:id,ids:List.of(selection),revision:state['revision'] as int,start:n['start'] as int,duration:n['duration'] as int,ticksPerPixel:maxTick/width,trim:trim,leftTrim:leftTrim,allowExtend:n['asset']==null||timelineAsset(n)?['kind']=='midi',minLaneDelta:capture?-indices.first:0,maxLaneDelta:capture?lanes.length-1-indices.last:0,visibleLaneTargets:targets,rowHeight:timelineRowHeight(placement),minMoveDelta:minDelta,maxMoveDelta:maxDelta,minTrimDuration:minDuration,maxTrimDuration:trim&&n['asset']==null&&leftTrim?math.min(3600000000,(n['duration'] as int)+math.max(0,n['start'] as int)):trimLimit));
  }
  bool hasSelectedAncestor(Json n,Set<String> selected){var parent=n['parent'];while(parent!=null){if(selected.contains(parent))return true;parent=node(parent as String)?['parent'];}return false;}
  String ghostLane(Json n,TimelineGesture g){if(g.trim||hasSelectedAncestor(n,g.ids.toSet()))return n['lane'] as String;final from=lanes.indexWhere((l)=>l['id']==n['lane']);return lanes[from+g.laneDelta]['id'] as String;}
  void expandTimelineOnHover(String placement,String id){
    if(!isFolderNode(node(id))||expandedTimelineFolders(placement).contains(id))return;
    setState(()=>timelineExpandedFolders.putIfAbsent((preset,placement),()=> <String>{}).add(id));
  }
  _TimelineDropRegion? timelineDragTarget(String placement,TimelineGesture g,Offset global){
    if(g.trim||g.ids.length!=1)return null;
    final key=(preset,placement),view=timelineViewportKeys[key]?.currentContext?.findRenderObject(),stack=timelineStackKeys[key]?.currentContext?.findRenderObject();
    if(view is! RenderBox||stack is! RenderBox||!view.hasSize||!stack.hasSize)return null;
    if(!(Offset.zero&view.size).contains(view.globalToLocal(global)))return null;
    final local=stack.globalToLocal(global),source=node(g.id);
    if(source==null)return null;
    for(final region in (timelineDropRegions[key]??const <_TimelineDropRegion>[]).reversed){
      if(!region.rect.contains(local))continue;
      // A moving folder's own preview is transparent to target discovery.
      if(region.folder==g.id||insideFolder(nodes,region.folder,g.id))continue;
      if(region.folder==source['parent'])return null;
      return canDropPoolFolder(HierarchyDrag(g.id,g.revision),region.lane,region.folder)?region:null;
    }
    return null;
  }
  bool timelineBelowRows(String placement,TimelineGesture g,Offset pointer){
    if(g.trim||g.ids.length!=1||node(g.id)?['parent']!=null||!timelineSettings(placement).captureLane)return false;
    final key=(preset,placement),view=timelineViewportKeys[key]?.currentContext?.findRenderObject(),stack=timelineStackKeys[key]?.currentContext?.findRenderObject();
    if(view is! RenderBox||stack is! RenderBox||!view.hasSize||!stack.hasSize)return false;
    final p=view.globalToLocal(pointer),q=stack.globalToLocal(pointer);
    final channel=timelineChannelPanels[key];
    final height=timelineRowHeight(placement)*(lanes.length+(channel!=null?transformChannels.length+1:0));
    return p.dx>=timelineHeaderWidth&&p.dx<view.size.width&&p.dy>=0&&p.dy<=view.size.height+18&&q.dy>=height+2;
  }
  bool overMaterialPool(Offset pointer){
    final box=dockContentKeys.obtain(preset,'素材プール',()=>GlobalKey()).currentContext?.findRenderObject();
    return box is RenderBox&&box.hasSize&&(Offset.zero&box.size).contains(box.globalToLocal(pointer));
  }
  Offset? clipDragPointer;
  void dragUpdate(String placement,String id,double dx,[double dy=0,Offset? pointer]){
    final g=gesture;if(gesturePlacement!=placement||g==null||g.id!=id)return;
    final target=pointer==null?null:timelineDragTarget(placement,g,pointer);
    if(pointer!=null)clipDragPointer=pointer;
    setState((){g.pixels+=dx;g.verticalPixels+=dy;g.dropFolder=target?.folder;g.dropLane=target?.lane['id'] as String?;g.newLane=target==null&&pointer!=null&&timelineBelowRows(placement,g,pointer);
      if(target!=null)timelineExpandedFolders.putIfAbsent((preset,placement),()=> <String>{}).add(target.folder);
    });
  }
  void dragCancel(String placement,String id){if(gesturePlacement==placement&&gesture?.id==id)setState((){gesture=null;gesturePlacement=null;});}
  int? timelineDropStart(TimelineGesture g,Json target){
    final low=math.max(0,target['start'] as int),end=(target['start'] as int)+(target['duration'] as int);
    final high=target['time_locked']==true?end-g.duration:end-1;
    return high<low?null:(g.start+g.delta).clamp(low,high).toInt();
  }
  void dragEnd(String placement,String id){
    final g=gesture;if(gesturePlacement!=placement||g==null||g.id!=id)return;
    setState((){gesture=null;gesturePlacement=null;});
    if(!writable)return;
    final pointer=clipDragPointer;clipDragPointer=null;
    if(!g.trim&&pointer!=null&&g.ids.length==1){
      final inbox=dockContentKeys.obtain(preset,'JIZURA',()=>GlobalKey()).currentContext?.findRenderObject();
      final source=node(g.id), asset=source==null?null:timelineAsset(source);
      if(inbox is RenderBox&&inbox.hasSize&&(Offset.zero&inbox.size).contains(inbox.globalToLocal(pointer))&&
          const ['audio','video','midi'].contains(asset?['kind'])){
        jizuraDraft829.mv.acceptDrag?.call(HierarchyDrag(g.id,g.revision));
        return;
      }
    }
    if(!g.trim&&pointer!=null&&overMaterialPool(pointer)){
      // A live root folder is already in the pool. Do not manufacture a duplicate clip.
      if(g.ids.length==1&&isFolderNode(node(g.id))&&node(g.id)?['parent']!=null){final request=projectTransfer.reparentCommand(HierarchyDrag(g.id,g.revision),null);if(request!=null)command(request);}return;
    }
    if(g.newLane){command({'op':'move','ids':g.ids,'delta':g.delta,'new_lane':true,'expected_revision':g.revision,'overwrite':false});return;}
    final target=node(g.dropFolder);final laneId=g.dropLane;
    if(!g.trim&&target!=null&&laneId!=null){
      final at=timelineDropStart(g,target);
      if(at==null){setState(()=>error='移動先フォルダーの長さが不足しています');return;}
      final request=projectTransfer.dropCommand(HierarchyDrag(id,g.revision),laneId,g.dropFolder,at);
      if(request!=null)command({...request,'overwrite':false});
      return;
    }
    if(g.changed){final request=g.command;if(g.trim&&node(id)?['asset']==null){command({'op':'scale_folder','id':id,'start':g.trimmedStart,'duration':g.trimmedDuration,'expected_revision':g.revision});}else{command({...request,if(!g.trim)'overwrite':true});}}
  }
  // During a folder gesture use the same time projection for its descendants
  // and its anchored overlay. Nothing is committed until dragEnd.
  List<Json> timelinePreviewNodes({required bool includeRoots}){
    final g=gesture;if(g==null)return nodes;
    final root=node(g.id);if(root==null)return nodes;
    final selected=g.ids.toSet();
    final destination=node(g.dropFolder),dropAt=destination==null?null:timelineDropStart(g,destination);
    final delta=dropAt==null?g.delta:dropAt-g.start;
    return [for(final n in nodes) (){
      final id=n['id'] as String;
      if(g.trim){
        if(root['asset']!=null||!(id==g.id||insideFolder(nodes,id,g.id))||!includeRoots&&id==g.id)return n;
        final a=timelineScaleTick(n['start'] as int,g.start,g.duration,g.trimmedDuration,newStart:g.trimmedStart),b=timelineScaleTick((n['start'] as int)+(n['duration'] as int),g.start,g.duration,g.trimmedDuration,newStart:g.trimmedStart);
        return <String,dynamic>{...n,'start':a,'duration':math.max(1,b-a)};
      }
      final descendant=hasSelectedAncestor(n,selected);
      if(!descendant&&(!includeRoots||!selected.contains(id)))return n;
      return <String,dynamic>{...n,'start':(n['start'] as int)+delta,if(!descendant)'lane':dropAt!=null&&g.dropLane!=null?g.dropLane:ghostLane(n,g),if(!descendant&&dropAt!=null)'parent':g.dropFolder};
    }()];
  }
  bool get canSplit=>writable&&selection.isNotEmpty&&selection.every((id){final n=node(id);return n!=null&&n['asset']!=null&&(n['start'] as int)<tick&&tick<(n['start'] as int)+(n['duration'] as int);});
  void splitAtHead(){if(canSplit)command({'op':'split','ids':selection,'tick':tick,'expected_revision':state['revision']});}
  Set<String> expandedTimelineFolders(String placement)=>timelineExpandedFolders[(preset,placement)]??const <String>{};
  void toggleTimelineFolder(String placement,String id){
    if(gesture!=null||node(id)==null||node(id)?['asset']!=null)return;
    setState((){final ids=timelineExpandedFolders.putIfAbsent((preset,placement),()=> <String>{});if(!ids.add(id))ids.remove(id);if(hierarchyFolder==null||!insideFolder(nodes,id,hierarchyFolder!))hierarchyFolder=id;});
  }
  List<PopupMenuEntry<String>> timelineFolderMenu(String id)=>[
     PopupMenuItem(value:'focus',child:Text(avsMessage822(context,'gui.2f1bbb5bb17a875f'))),
     PopupMenuItem(value:'image',child:Text(avsMessage822(context,'gui.9a1d09d87bb4f9e3'))),
     PopupMenuItem(value:'puppet',child:Text(avsMessage822(context,'gui.387d7283881ddd99'))),
     PopupMenuItem(value:'scene',child:Text(avsMessage822(context,'gui.828a8f0d56cd54f4'))),
     PopupMenuItem(value:'expand',child:Text(avsMessage822(context,'gui.81c8323b289ddb3b'))),
     PopupMenuItem(value:'expand_all',child:Text(avsMessage822(context,'gui.5b9239c866006d7f'))),
     PopupMenuItem(value:'collapse_all',child:Text(avsMessage822(context,'gui.12cbb8b39bf253fd'))),
     PopupMenuItem(value:'only',child:Text(avsMessage822(context,'gui.e0881f325a60e078'))),
     PopupMenuItem(value:'all',child:Text(avsMessage822(context,'gui.a0d2bbf7769f7f26'))),
    PopupMenuItem(value:'child',enabled:writable&&hierarchyEditable(id),child: Text(avsMessage822(context,'gui.79440fea7fb99ec3'))),
    PopupMenuItem(value:'capture',enabled:writable&&hierarchyEditable(id),child: Text(avsMessage822(context,'gui.12ba7098db319224'))),
  ];
  Json? timelineAsset(Json n){for(final a in assets){if(a['id']==n['asset'])return a;}return null;}
  bool timelineIsMedia(Json n)=>['audio','video'].contains(timelineAsset(n)?['kind']);
  List<PopupMenuEntry<String>> timelineClipMenu(Json n){
    if(n['asset']==null)return timelineFolderMenu(n['id'] as String);
    final asset=timelineAsset(n);
    final action=asset?['legacy'] is Map?asset!['legacy']['gltf_action867']:null;
    if(action is String)return [PopupMenuItem(value:'action867',enabled:writable&&!running&&hierarchyEditable(n['id'] as String),
      child:Text(avsFormat822(context,'format.32ce337ae0e8aae5',{'v1': (action).toString()}),overflow:TextOverflow.ellipsis)),
      PopupMenuItem(value:'nla868',enabled:writable&&!running&&hierarchyEditable(n['id'] as String),child:Text(avsFormat822(context,'format.74c6bdcc54067332',{'v1': (asset!['legacy']['gltf_nla_count869'] is int ? ' (${asset['legacy']['gltf_nla_count869']})' : '').toString()}),overflow:TextOverflow.ellipsis)),
      PopupMenuItem(value:'library_glb871',enabled:!running,child: Text(avsMessage822(context,'gui.39c4e4a795d25c28'))),
      PopupMenuItem(value:'library_gltf871',enabled:!running,child: Text(avsMessage822(context,'gui.b9a912a85c867351'))),
      if(asset['legacy']['gltf_nla868']!=null)...[
        PopupMenuItem(value:'bake_glb870',enabled:!running,child: Text(avsMessage822(context,'gui.7471de635bd430f2'))),
        PopupMenuItem(value:'bake_gltf870',enabled:!running,child: Text(avsMessage822(context,'gui.cf8aa623a24feb4d'))),
      ]];
    if(asset==null||!timelineIsMedia(n))return const [];
    final enabled=writable&&!running&&hierarchyEditable(n['id'] as String),p=clipMedia(n),video=asset['kind']=='video';
    return [if(video)PopupMenuItem(value:'separate_audio',enabled:enabled&&p['audio_disabled']!=true,child: Text(avsMessage822(context,'gui.d09dbee589c4376b'))),
      PopupMenuItem(value:'speed',enabled:enabled,child: Text(avsMessage822(context,'gui.a954cb20ed6ef5bf'))),
      if(video)...[const PopupMenuDivider(),for(final item in [('split','画像＋波形'),('frames','時間に応じた画像のみ'),('wave','音声波形のみ')])CheckedPopupMenuItem(value:'display_${item.$1}',checked:(p['display']??'split')==item.$1,enabled:enabled,child:Text(avsText822(context,item.$2)))],
      PopupMenuItem(value:'reset_fades',enabled:enabled,child: Text(avsMessage822(context,'gui.94af56e72c41b3be')))];
  }
  void chooseClipAction867(String id,{bool nla868=false})=>guarded(()async{
    final asset=meshForPlacement(id);
    if(asset==null||session?.writable!=true||running||!hierarchyEditable(id))return;
    final rev=state['revision'],path=asset['path'] as String,session867=session;
    bool valid()=>mounted&&identical(session,session867)&&session?.writable==true&&!running&&state['revision']==rev&&hierarchyEditable(id)&&meshForPlacement(id)?['path']==path;
    final raw=await readMeshRaw867(path);
    final bank=raw[actionBankKey867];
    if(bank is! Map||!valid())return;
    late final Map document;
    if(nla868){
      final overlay=await showDialog<List<Map<String,dynamic>>>(context:context,builder:(_)=>ImportedNlaStackDialog869(raw));
      if(overlay==null||!valid())return;
      document={...raw}..remove(overlayKey868);
      if(overlay.isNotEmpty)document[overlayKey868]=overlay;
    }else{
    final active=bank['active'] as int,list=bank['actions'] as List;
    final selected=await showDialog<int>(context:context,builder:(ctx)=>SimpleDialog(
      title: Text(avsMessage822(context,'gui.96d295f5ff176c15')),
      children:[for(var i=0;i<list.length;i++)SimpleDialogOption(
        onPressed:()=>Navigator.pop(ctx,i),child:Text('${i==active?'✓ ':''}${list[i]['name']}')),
        SimpleDialogOption(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e')))],
    ));
    if(selected==null||selected==active||!valid())return;
    final (doc,nextBank)=GltfActionBank867.change(raw,selected);
    document={...doc.toJson(),actionBankKey867:nextBank,if(raw[overlayKey868]!=null)overlayKey868:raw[overlayKey868]};
    }
    final text=jsonEncode(document);
    if(utf8.encode(text).length>MeshDocument.maxBytes)throw const FormatException('AVSM サイズ超過');
    final parent=Directory('${(await applicationDataRoot()).path}/assets');await parent.create(recursive:true);
    final dir=await parent.createTemp('action-switch-');var committed=false;
    try{
      final file=File('${dir.path}/mesh.avsm');await file.writeAsString(text,flush:true);
      if(!valid())return;
      execute({'op':'replace_mesh_placement','id':id,'path':file.path,'expected_revision':rev});
      committed=meshForPlacement(id)?['path']==file.path;
    }finally{if(!committed&&await dir.exists())await dir.delete(recursive:true);}
  });
  Future<void> clipSpeed(String id)async{
    final n=node(id);if(n==null||!writable||running)return;final p=clipMedia(n),rev=state['revision'];
    var a=(p['speed_start'] as num? ?? 1).toDouble(),b=(p['speed_end'] as num? ?? 1).toDouble();bool ramp=a!=b,preserve=p['preserve_pitch']==true;
    final answer=await showDialog<(double,double,bool)>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,change)=>AlertDialog(title: Text(avsMessage822(context,'gui.1379507fd9496e16')),content:SizedBox(width:320,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[SwitchListTile(title: Text(avsMessage822(context,'gui.343633ee5aeb0d15')),value:ramp,onChanged:(v)=>change(()=>ramp=v)),Text('${ramp?avsMessage822(context,'gui.f5c3bdbb2a5e3c5a'):avsMessage822(context,'gui.e3ceed7de9d4efc7')} ${a.toStringAsFixed(3)}×'),Slider(min:.125,max:8,value:a,onChanged:(v)=>change(()=>a=v)),if(ramp)...[Text(avsFormat822(context,'format.f3933a0c51fef195',{'v1': (b.toStringAsFixed(3)).toString()})),Slider(min:.125,max:8,value:b,onChanged:(v)=>change(()=>b=v))],TextButton(onPressed:()=>change((){a=1;b=1;ramp=false;}),child: Text(avsMessage822(context,'gui.15bc9bcd4a183004'))),SwitchListTile(title: Text(avsMessage822(context,'gui.27ca262992c5e3cb')),subtitle: Text(avsMessage822(context,'gui.7b81df60bf8a09f1')),value:preserve,onChanged:(v)=>change(()=>preserve=v)), Text(avsMessage822(context,'gui.c6665b832354d446'))]))) ,actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,(a,ramp?b:a,preserve)),child: Text(avsMessage822(context,'gui.26f3161d96c7ddfc')))])));
    if(answer!=null&&mounted&&state['revision']==rev)command({'op':'set_clip_media','id':id,'speed_start':answer.$1,'speed_end':answer.$2,'preserve_pitch':answer.$3,'expected_revision':rev});
  }
  void timelineClipAction(String placement,String id,String action){
    final n=node(id);if(n==null)return;if(n['asset']==null){timelineFolderAction(placement,id,action);return;}
    final revision=state['revision'];if(!writable||running||!hierarchyEditable(id))return;
    if(action=='library_glb871'||action=='library_gltf871'){exportMeshGlb(binary:action=='library_glb871',placement:id,library871:true);return;}
    if(action=='bake_glb870'||action=='bake_gltf870'){exportMeshGlb(binary:action=='bake_glb870',placement:id);return;}
    if(action=='action867'||action=='nla868'){chooseClipAction867(id,nla868:action=='nla868');return;}
    if(action=='speed'){clipSpeed(id);return;}
    if(action=='separate_audio'){command({'op':'separate_video_audio','id':id,'expected_revision':revision});return;}
    if(action=='reset_fades'){command({'op':'set_clip_media','id':id,'fade_in':0,'fade_out':0,'expected_revision':revision});return;}
    if(action.startsWith('display_'))command({'op':'set_clip_media','id':id,'display':action.substring(8),'expected_revision':revision});
  }
  Widget timelineClipContent(Json n,double scale,double rowHeight,Color color,Set<String> expanded){
    final asset=timelineAsset(n),media=timelineIsMedia(n),w=(n['duration'] as int)*scale;
    final label=n['asset']==null?'${expanded.contains(n['id'])?'▾':'▸'} ${n['time_locked']==true?'🔒 ':''}${n['name']}':n['name'] as String;
    if(asset?['kind']=='midi'&&rowHeight>=26&&w>=12)return Stack(children:[Positioned.fill(top:2,bottom:12,left:2,right:2,child:IgnorePointer(child:CustomPaint(painter:MidiClipPainter585(asset:asset!,node:n,rate:rate,color:color)))),Positioned(bottom:0,left:2,right:2,height:12,child:Text(label,maxLines:1,overflow:TextOverflow.clip,style:TextStyle(color:color,fontSize:10,height:1.1)))]);
    if(!media||rowHeight<32||w<30||asset==null)return Center(child:Text(label,maxLines:1,overflow:TextOverflow.clip,style:TextStyle(color:color,fontSize:11)));
    return Stack(children:[Positioned.fill(bottom:12,child:TimelineMediaStrip(key:ValueKey(('strip',n['id'])),node:n,asset:asset,rate:rate,playing:running,width:w)),Positioned(bottom:0,left:2,right:2,height:12,child:Text(label,maxLines:1,overflow:TextOverflow.clip,style:TextStyle(color:color,fontSize:10,height:1.1)))]);
  }
  void timelineFolderAction(String placement,String id,String action){
    if(!isFolderNode(node(id)))return;
    switch(action){
      case 'focus':focusHierarchy(id);showDock('階層・フォルダー');break;
      case 'image':bindEditorFolder(id,'image');showDock('画像キャンバス');break;case 'puppet':bindEditorFolder(id,'puppet');showDock('2Dモデリング');break;
      case 'scene':bindEditorFolder(id,'scene');showDock('3Dプリミティブ');break;
      case 'expand':toggleTimelineFolder(placement,id);break;
      case 'expand_all':case 'collapse_all':
        setState((){final expanded=timelineExpandedFolders.putIfAbsent((preset,placement),()=> <String>{});final branch=nodes.where((n)=>isFolderNode(n)&&(n['id']==id||insideFolder(nodes,n['id'] as String,id))).map((n)=>n['id'] as String);if(action=='expand_all'){expanded.addAll(branch);}else{expanded.removeAll(branch);}});break;
      case 'only':openTimelineFolder(id,placement:placement);break;
      case 'all':setTimelineFolder(placement,null);break;
      case 'child':addFolder(true,scope:id);break;
      case 'capture':captureFolderAsset(id);break;
    }
  }
  bool canEditTransformKey([String? target]){
    if(!writable||running||(target==null&&selection.length!=1))return false;
    final id=target??selection.single;
    final n=node(id);if(n==null||n['asset']==null||!hierarchyEditable(id))return false;
    final start=n['start'] as int;final end=start+(n['duration'] as int);
    if(tick<timelineEffectiveStart(nodes,n)||tick>=end-timelineClippedTail(nodes,n))return false;
    final plan=((state['preview'] as List?)??[]).cast<Json>();
    return plan.any((v)=>v['id']==id&&(v['kind']=='image'||v['source_size']!=null));
  }
  void addTransformKey(){
    if(!canEditTransformKey())return;
    final id=selection.single;
    final raw=(state['selection_properties'] as Map? )?[id];
    if(raw is! Map)return;
    final value=Map<String,dynamic>.from(raw);
    command({'op':'set_transform_key','id':id,'tick':tick,'transform':value,'expected_revision':state['revision']});
  }
  Future<void> editTransformChannel((String,String,double,double) field,String id)async{
    if(!canEditTransformKey(id))return;
    if(selection.length!=1||selection.single!=id)select(id,false);
    final at=tick;final revision=state['revision'];
    final value=Map<String,dynamic>.from((state['selection_properties'] as Map)[id] as Map);
    var v=((value[field.$1]??value['scale']) as num).toDouble().clamp(field.$3,field.$4).toDouble();
    final result=await showDialog<double>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setLocal)=>AlertDialog(title:Text(avsFormat822(context,'format.58f911e96d72799f',{'v1': (field.$2).toString()})),content:Column(mainAxisSize:MainAxisSize.min,children:[Text(v.toStringAsFixed(3)),Slider(min:field.$3,max:field.$4,value:v,onChanged:(n)=>setLocal(()=>v=n))]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,v),child: Text(avsMessage822(context,'gui.80b89d5ebaad6bbf')))])));
    if(!mounted||result==null||state['revision']!=revision)return;
    command({'op':'set_transform_channel','id':id,'tick':at,'channel':field.$1,'value':result,'expected_revision':revision});
  }
  Widget transformChannelRow(String id,(String,String,double,double) field,List<int> ticks,int origin,int span,{double rowHeight=TimelineGesture.laneHeight}){
    final canEdit=canEditTransformKey(id);final n=node(id)!;final revision=state['revision'] as int;final editable=writable&&!running&&hierarchyEditable(id);final modes={for(final at in ticks)at:channelEaseAt(n,field.$1,at)};final before=adjacentTransformKey(ticks,tick,false),after=adjacentTransformKey(ticks,tick,true);
    return SizedBox(height:rowHeight,child:Row(children:[SizedBox(width:timelineHeaderWidth,child:Row(children:[const SizedBox(width:8),Expanded(child:Text(field.$2,overflow:TextOverflow.ellipsis)),PopupMenuButton<String>(tooltip:avsFormat822(context,'format.b252ce843a7ecf9c',{'v1': (field.$2).toString()}),onSelected:(v){if(v=='add'){editTransformChannel(field,id);}else if(v=='delete'&&canEditTransformKey(id)){command({'op':'delete_transform_channel','id':id,'tick':tick,'channel':field.$1,'expected_revision':state['revision']});}else if(v=='prev'&&before!=null){seek(before);}else if(v=='next'&&after!=null){seek(after);}},itemBuilder:(_)=>[PopupMenuItem(value:'add',enabled:canEdit,child: Text(avsMessage822(context,'gui.ca955dcb32d57414'))),PopupMenuItem(value:'delete',enabled:canEdit&&ticks.contains(tick),child: Text(avsMessage822(context,'gui.812001a0aae026da'))),PopupMenuItem(value:'prev',enabled:before!=null,child: Text(avsMessage822(context,'gui.8581ba67fa943fa5'))),PopupMenuItem(value:'next',enabled:after!=null,child: Text(avsMessage822(context,'gui.e7f75bf18a5e7844')))],icon:const Icon(Icons.more_vert,size:18))])),Expanded(child:LayoutBuilder(builder:(ctx,c){final width=c.maxWidth;return SizedBox(height:rowHeight,child:Stack(children:[Positioned.fill(child:DecoratedBox(decoration:BoxDecoration(color:Theme.of(context).colorScheme.surfaceContainerLow,borderRadius:BorderRadius.circular(5)))),if(width>0&&span>0)Positioned.fill(child:IgnorePointer(child:CustomPaint(painter:KeyCurvePainter(ticks,modes,origin,span,Theme.of(context).colorScheme.tertiary)))),if(width>0&&span>0)...[for(final at in visibleTransformKeyMarkers(ticks,origin,span,width))Positioned(left:((at-origin)*width/span-10).clamp(0.0,math.max(0.0,width-20)).toDouble(),top:0,width:20,height:rowHeight,child:TimelineChannelMarker(key:ValueKey((id,field.$1,at)),at:at,rate:rate,width:width,span:span,mode:modes[at]!,editable:editable,hasNext:ticks.last>at,onSeek:()=>seek(at),onMove:(to,copy)=>command({'op':'move_transform_channel','id':id,'channel':field.$1,'from':at,'to':to,'copy':copy,'expected_revision':revision}),onEase:(mode)=>command({'op':'set_transform_ease','id':id,'channel':field.$1,'tick':at,'mode':mode,'expected_revision':revision}))),if(tick>=origin&&tick<origin+span)Positioned(left:((tick-origin)*width/span).clamp(0.0,math.max(0.0,width-2)).toDouble(),top:0,bottom:0,width:2,child:const IgnorePointer(child:ColoredBox(color:Color(0xffffdf84))))]]));}))]));
  }
  SceneKeyTrack846? get selectedSceneTrack846=>sceneKeyTrack846(project,selection.length==1?selection.single:null);
  Json? sceneTrackCommand846(SceneKeyTrack846? row,bool remove)=>
    !writable||running||gesture!=null||row==null||!hierarchyEditable(row.node['id'] as String)?null:sceneKeyCommand846(state,row,scenePose(row.node),remove:remove);
  Future<void> openSceneCurves851()async{
    final row=selectedSceneTrack846;
    if(row==null||sceneRelativeKeys(row.node)||!writable||running||gesture!=null||!hierarchyEditable(row.node['id'] as String))return;
    final id=row.node['id'],rev=state['revision'],epoch=session!.projectEpoch454;
    final choice=await showDialog<Map<String,List<SceneCurveKey851>>>(context:context,builder:(_)=>SceneCurveGraphEditor851(
      node:row.node,base:scenePose(row.node),rate:rate,sourceStart:row.trim,duration:row.span,
      initial:row.sourceAt(tick)??row.trim,onSeek:(source){
        if(!mounted||session?.projectEpoch454!=epoch)return;
        final at=row.start+source-row.trim;if(row.contains(at)&&at<row.start+row.span)seek(at);
      }));
    if(!mounted||choice==null||!writable||running||state['revision']!=rev||session?.projectEpoch454!=epoch||selection.length!=1||selection.single!=id)return;
    command({'op':'set_scene_curves851','id':id,'curves':{for(final e in choice.entries)e.key:e.value.map((k)=>k.toJson()).toList()},'expected_revision':rev});
  }
  void editSceneTrack846(String action){
    final value=sceneTrackCommand846(selectedSceneTrack846,action=='remove');
    if(value!=null)command(value);
  }
  (String,String,int)? previewArm848;
  bool previewArmed848(String where)=>previewArm848==(preset,where,session!.projectEpoch454);
  void armPreview848(String where){
    if(!writable||running||gesture!=null)return;
    setState(()=>previewArm848=(preset,where,session!.projectEpoch454));
  }
  void cancelPreview848(){if(previewArm848!=null&&mounted)setState(()=>previewArm848=null);}
  void setPreviewRange848(PreviewRange848? range,int revision){
    if(!mounted||!writable||running||state['revision']!=revision)return;
    cancelPreview848();
    final old=readPreviewRange848(project);
    if(old?.start==range?.start&&old?.end==range?.end&&old?.enabled==range?.enabled)return;
    command({'op':'set_preview_range848','range':range?.toJson(),'expected_revision':revision});
  }
  void previewRangeMenu848(String d,String where){
    final current=readPreviewRange848(project),rev=state['revision'] as int;
    if(d=='arm'){armPreview848(where);return;}
    if(d=='clear'){setPreviewRange848(null,rev);return;}
    if(d=='toggle'&&current!=null){setPreviewRange848(PreviewRange848(current.start,current.end,!current.enabled),rev);return;}
    if(d=='start'){
      final end=current?.end??transport.timelineEnd;
      if(tick<end)setPreviewRange848(PreviewRange848(tick,end,true),rev);
    }else if(d=='end'){
      final start=current?.start??0;
      if(tick>start)setPreviewRange848(PreviewRange848(start,tick,true),rev);
    }
  }
  Widget timelineToolbar(String placement){
    final timelineView=timelineSettings(placement),scope=timelineFolder(placement),range848=readPreviewRange848(project);
    final selectedChannelNode=selection.length==1?node(selection.single):null;
    final keys=timelineTransformKeys(nodes);final selectedKeys=selectedTransformKeyTicks(keys,selection);final previousKey=adjacentTransformKey(selectedKeys,tick,false),nextKey=adjacentTransformKey(selectedKeys,tick,true);
    return WideDockToolbar(controls:[
        IconButton(tooltip:avsMessage822(context,'gui.35b3f804b59cc1c8'),isSelected:timelineView.compact,icon:const Icon(Icons.compress),onPressed:()=>updateTimelineSettings(placement,timelineView.copyWith(compact:!timelineView.compact))),
        icon(Icons.arrow_upward,'親フォルダーへ',scope==null?null:()=>setTimelineFolder(placement,node(scope)?['parent'] as String?)),
        SizedBox(width:92,child:Text(node(scope)?['name']??avsMessage822(context,'gui.2d504d48781f99db'),maxLines:1,overflow:TextOverflow.ellipsis)),
        DockZoomSlider(value:timelineView.zoom,min:0.25,max:8,label:'${(timelineView.zoom*100).round()}%',onChanged:(v)=>updateTimelineSettings(placement,timelineView.copyWith(zoom:v))),
        icon(Icons.create_new_folder_outlined,'フォルダー作成',writable?()=>addFolder(scope!=null,scope:scope):null),
        IconButton(tooltip:avsMessage822(context,'gui.969ca455d7de9798'),isSelected:timelineView.showTempo,onPressed:()=>updateTimelineSettings(placement,timelineView.copyWith(showTempo:!timelineView.showTempo)),icon:const Icon(Icons.music_note)),
        IconButton(tooltip:avsMessage822(context,'gui.5d2b84595ed43a73'),isSelected:timelineView.showChord,onPressed:()=>updateTimelineSettings(placement,timelineView.copyWith(showChord:!timelineView.showChord)),icon:const Icon(Icons.queue_music)),
        IconButton(tooltip:avsMessage822(context,'gui.b43ad8e1b47fe4cc'),key:const ValueKey('timeline-markers-toggle843'),isSelected:showTimelineMarkers843,
          onPressed:(){setState(()=>showTimelineMarkers843=!showTimelineMarkers843);scheduleLayout();},icon:const Icon(Icons.flag_outlined)),
        PopupMenuButton<String>(key:const ValueKey('preview-range-menu848'),tooltip:avsMessage822(context,'gui.a1fbc1b8d5d75e0b'),
          enabled:writable&&!running&&gesture==null,onSelected:(d)=>previewRangeMenu848(d,placement),
          icon:Icon(Icons.select_all,color:range848?.enabled==true?Theme.of(context).colorScheme.primary:null),
          itemBuilder:(_)=>[
             PopupMenuItem(value:'arm',child:Text(avsMessage822(context,'gui.51e93ce126d7cf94'))),
            PopupMenuItem(value:'start',enabled:tick<(range848?.end??transport.timelineEnd),child: Text(avsMessage822(context,'gui.900781735bfb762d'))),
            PopupMenuItem(value:'end',enabled:tick>(range848?.start??0),child: Text(avsMessage822(context,'gui.e8d1f4c1b0fe5158'))),
            CheckedPopupMenuItem(value:'toggle',enabled:range848!=null,checked:range848?.enabled==true,child: Text(avsMessage822(context,'gui.24429c697973cf1e'))),
            PopupMenuItem(value:'clear',enabled:range848!=null,child: Text(avsMessage822(context,'gui.7afe0b71b1f13956'))),
          ]),
        if(selectedSceneTrack846!=null)IconButton(tooltip:avsMessage822(context,'gui.d0aa71edc508cf70'),isSelected:showSceneKeys846,
          onPressed:(){setState(()=>showSceneKeys846=!showSceneKeys846);scheduleLayout();},icon:const Icon(Icons.diamond_outlined)),
        if(selectedSceneTrack846!=null&&!sceneRelativeKeys(selectedSceneTrack846!.node))icon(Icons.show_chart,'3Dグラフエディター（Fカーブ）',writable&&!running&&gesture==null?()=>unawaited(openSceneCurves851()):null),
        if(showTimelineMarkers843)icon(Icons.add_location_alt_outlined,'再生位置にマーカーを追加 (M)',writable&&!running?()=>unawaited(markerAction843('add',null)):null),
        IconButton(tooltip:avsMessage822(context,'gui.58a874ad2bc6f788'),isSelected:timelineView.captureLane,icon:const Icon(Icons.lock_outline),selectedIcon:const Icon(Icons.swap_vert),onPressed:()=>updateTimelineSettings(placement,timelineView.copyWith(captureLane:!timelineView.captureLane))),
        icon(Icons.restart_alt,'このタイムラインの表示設定を初期化',()=>resetTimelineSettings(placement)),
        icon(Icons.skip_previous,'選択素材・フォルダーの前のキー',previousKey==null?null:()=>seek(previousKey)),
        icon(Icons.skip_next,'選択素材・フォルダーの次のキー',nextKey==null?null:()=>seek(nextKey)),
        icon(Icons.account_tree_outlined,'選択素材の変形チャンネル展開／折りたたみ',gesture!=null||selectedChannelNode==null||selectedChannelNode['asset']==null?null:()=>setState((){final k=(preset,placement);final id=selectedChannelNode['id'] as String;if(timelineChannelPanels[k]==id){timelineChannelPanels.remove(k);}else{final parent=selectedChannelNode['parent'] as String?;if(parent==null){timelineFolderScopes.remove(k);}else{timelineFolderScopes[k]=parent;}timelineChannelPanels[k]=id;}})),
        icon(Icons.arrow_drop_down,'再生位置にキーフレームを追加',canEditTransformKey()&&!selectedKeys.contains(tick)?addTransformKey:null),
        icon(Icons.remove_circle_outline,'再生位置の変形キーを削除',canEditTransformKey()&&selectedKeys.contains(tick)?()=>command({'op':'delete_transform_key','id':selection.single,'tick':tick,'expected_revision':state['revision']}):null),
        icon(Icons.add,'レーン追加',writable?addLane:null),
        if(selection.length==1&&isFolderNode(node(selection.single)))PopupMenuButton<String>(tooltip:avsMessage822(context,'gui.265eb36b03309ada'),icon:const Icon(Icons.unfold_more),itemBuilder:(_)=>timelineFolderMenu(selection.single),onSelected:(action)=>timelineFolderAction(placement,selection.single,action)),
        icon(Icons.add_to_photos_outlined,'選択素材をこのタイムラインに配置',writable&&assetId!=null&&assets.any((a)=>a['id']==assetId)?()=>placeInto(timelineFolder(placement)):null),
        if(writable&&selection.isNotEmpty)PopupMenuButton<String>(tooltip:avsMessage822(context,'gui.8a291250c6765350'),icon:const Icon(Icons.swap_vert),onSelected:(lane)=>command({'op':'move_lane','ids':selection,'lane':lane,'expected_revision':state['revision']}),itemBuilder:(_)=>[for(final lane in lanes)PopupMenuItem(value:lane['id'] as String,child:Text(lane['name']))]),
        icon(Icons.keyboard_double_arrow_left,'選択を0.1秒左へ',writable&&selection.isNotEmpty?()=>command({'op':'move','ids':selection,'delta':-(rate/10).round()}):null),
        icon(Icons.keyboard_double_arrow_right,'選択を0.1秒右へ',writable&&selection.isNotEmpty?()=>command({'op':'move','ids':selection,'delta':(rate/10).round()}):null),
        icon(Icons.call_split,'再生ヘッドで選択クリップを分割',canSplit?splitAtHead:null),
        icon(Icons.copy_all,'選択フォルダー全体を再生ヘッドへ複製',writable&&selection.length==1&&node(selection.single)?['asset']==null?()=>command({'op':'duplicate_folder','id':selection.single,'parent':scope,'tick':tick,'expected_revision':state['revision']}):null),
        icon(Icons.copy,'選択クリップを再生ヘッドへ複製',writable&&selection.isNotEmpty&&selection.every((id)=>node(id)?['asset']!=null)?()=>command({'op':'duplicate_clips','ids':selection,'tick':tick,'expected_revision':state['revision']}):null),
    ]);
  }
  double timelineRowHeight(String placement)=>timelineSettings(placement).compact?TimelineGesture.compactLaneHeight:TimelineGesture.laneHeight;
  (String,String)? marqueeOwner584;
  Offset? marqueeStart584,marqueeEnd584;
  int? marqueeRevision584;
  Set<String> marqueeBase584={};
  final marqueeHits584=<(String,String),Map<String,Rect>>{};
  Rect? marqueeRect584((String,String) key)=>marqueeOwner584==key&&marqueeStart584!=null&&marqueeEnd584!=null?Rect.fromPoints(marqueeStart584!,marqueeEnd584!):null;
  Offset? marqueePoint584((String,String) key,Offset global){final box=timelineStackKeys[key]?.currentContext?.findRenderObject();if(box is! RenderBox||!box.hasSize)return null;final p=box.globalToLocal(global);return Offset(p.dx.clamp(timelineHeaderWidth,math.max(timelineHeaderWidth,box.size.width)).toDouble(),p.dy.clamp(0.0,box.size.height).toDouble());}
  void marqueeBegin584(String placement,Offset global){if(!writable||running||gesture!=null)return;final key=(preset,placement),p=marqueePoint584(key,global);if(p==null)return;final keyboard=HardwareKeyboard.instance;setState((){marqueeOwner584=key;marqueeStart584=p;marqueeEnd584=p;marqueeRevision584=state['revision'] as int;marqueeBase584=keyboard.isShiftPressed||keyboard.isControlPressed||keyboard.isMetaPressed?selection.toSet():<String>{};});}
  void marqueeMove584(String placement,Offset global){final key=(preset,placement);if(marqueeOwner584!=key)return;final p=marqueePoint584(key,global);if(p!=null)setState(()=>marqueeEnd584=p);}
  void marqueeFinish584(String placement,{bool cancel=false}){final key=(preset,placement),r=marqueeRect584(key);if(r==null)return;final ids=<String>{...marqueeBase584,for(final e in (marqueeHits584[key]??<String,Rect>{}).entries)if(!r.isEmpty&&e.value.overlaps(r))e.key};final valid=!cancel&&writable&&!running&&state['revision']==marqueeRevision584;setState((){marqueeOwner584=null;marqueeStart584=null;marqueeEnd584=null;marqueeRevision584=null;marqueeBase584={};});if(valid)command({'op':'select','ids':ids.toList()});}
  Widget timelineMarqueeBackground584(String placement,Widget child)=>GestureDetector(behavior:HitTestBehavior.opaque,supportedDevices:const {ui.PointerDeviceKind.mouse},dragStartBehavior:DragStartBehavior.down,onPanStart:(d)=>marqueeBegin584(placement,d.globalPosition),onPanUpdate:(d)=>marqueeMove584(placement,d.globalPosition),onPanEnd:(_)=>marqueeFinish584(placement),onPanCancel:()=>marqueeFinish584(placement,cancel:true),child:child);
  void selectMarker843(TimelineMarker843 marker){if(mounted)setState(()=>selectedTimelineMarker843=marker.id);}
  void editMarker843(Json edit,int revision){
    if(!mounted||!showTimelineMarkers843||!writable||running||state['revision']!=revision)return;
    final before=readTimelineMarkers843(project).map((m)=>m.id).toSet();
    try{
      execute({'op':'edit_timeline_marker843','edit':edit,'expected_revision':revision});
      final after=readTimelineMarkers843(project);
      final created=after.where((m)=>!before.contains(m.id)).firstOrNull;
      setState((){
        if(created!=null){selectedTimelineMarker843=created.id;}
        else if(!after.any((m)=>m.id==selectedTimelineMarker843)){selectedTimelineMarker843=null;}
      });
    }catch(e){if(mounted)setState(()=>error=e.toString());}
  }
  Future<void> markerAction843(String action,TimelineMarker843? marker)async{
    if(!showTimelineMarkers843||!writable||running||(action!='add'&&marker==null))return;
    final revision=state['revision'] as int,epoch=session!.projectEpoch454;
    final edit=<String,dynamic>{'action':action=='move_head'?'move':action,if(action!='add')'id':marker!.id};
    if(action=='add'||action=='duplicate'||action=='move_head'){edit['tick']=tick;}
    if(action=='move'){
      final value=await ask('マーカー時刻（秒）', (marker!.tick/rate).toString());
      if(value==null||!mounted||session?.projectEpoch454!=epoch)return;
      final seconds=double.tryParse(value.trim());
      if(seconds==null||!seconds.isFinite||seconds<0||seconds>3600000000/rate){
        setState(()=>error='有効なマーカー時刻（秒）を入力してください。');return;
      }
      edit['tick']=(seconds*rate).round();
    }
    if(action=='rename'){
      final name=await ask('マーカー名',marker!.name);
      if(name==null||!mounted||session?.projectEpoch454!=epoch)return;
      if(name.trim().isEmpty)return;
      edit['name']=name.trim();
    }
    editMarker843(edit,revision);
  }
  Widget timeline([String placement='タイムライン']){
    final timelineView=timelineSettings(placement);final scope=timelineFolder(placement);final rowHeight=timelineRowHeight(placement);
    final expanded=expandedTimelineFolders(placement);final rows=timelineScopeRows(nodes,lanes,scope);
    final channelOwner=timelineChannelPanels[(preset,placement)];
    final channelNode=node(channelOwner);
    final channelKeys=channelNode!=null&&channelNode['asset']!=null?timelineChannelKeys(nodes,channelNode):null;
    final channelRowUnits=<Object,int>{if(channelKeys!=null&&channelNode!=null)for(final row in rows)if(channelNode['parent']==row.scope&&channelNode['lane']==row.lane['id'])row.key:transformChannels.length+1};
    final keys=timelineTransformKeys(nodes);
    final markers843=readTimelineMarkers843(project);
    final markerEnd843=markers843.isEmpty?0:math.min(3600000000,markers843.last.tick+rate);
    final totalTick=nodes.fold<int>(math.max(rate*10,markerEnd843),(m,n){final end=(n['start'] as int)+(n['duration'] as int);return end>m?end:m;});
    final maxTick=math.max(1,(totalTick/timelineView.zoom).ceil());final origin=math.min((tick~/maxTick)*maxTick,math.max(0,totalTick-maxTick));
    final sceneKeyRow=showSceneKeys846?selectedSceneTrack846:null;
    final validRange848=readPreviewRange848(project);
    final armed848=previewArmed848(placement)&&writable&&!running&&gesture==null;
    return PreviewRangeKeys848(enabled:writable&&!running&&gesture==null,armed:armed848,onArm:()=>armPreview848(placement),
      onCancel:cancelPreview848,onClear:()=>setPreviewRange848(null,state['revision'] as int),child:TimelineSceneKeyFocus846(active:sceneKeyRow!=null,onAction:editSceneTrack846,child:TimelineMarkerKeyScope843(visible:showTimelineMarkers843,canChange:writable&&!running,onAdd:()=>unawaited(markerAction843('add',null)),child:LayoutBuilder(builder:(context,bounds)=>Column(children:[
      TimelineHeaderBands843(available:bounds.maxHeight,children:[
      PreviewRangeRuler848(range:validRange848,armed:armed848,origin:origin,span:maxTick,total:totalTick,
        revision:state['revision'] as int,onCancel:cancelPreview848,
        onSet:(a,b,rev)=>setPreviewRange848(PreviewRange848(a,b,true),rev),
        child:TimelineRuler(origin:origin,span:maxTick,total:totalTick,rate:rate,tick:tick,onSeek:seek,showTempo:timelineView.showTempo,showChord:timelineView.showChord,chords:timelineView.showChord?chordRegions(project,scope):const [],tempo:TempoMap.fromProject(project))),
      if(sceneKeyRow!=null)TimelineSceneKeys846(track:sceneKeyRow,shapeSource853:timelineShapeSource853(project,sceneKeyRow.node,rate),tick:tick,rate:rate,origin:origin,span:maxTick,total:totalTick,
        canAdd:sceneTrackCommand846(sceneKeyRow,false)!=null,canRemove:sceneTrackCommand846(sceneKeyRow,true)!=null,
        onSeek:seek,onAction:editSceneTrack846),
      if(showTimelineMarkers843)TimelineMarkerStrip843(key:ValueKey(('shared-markers843',session!.projectEpoch454)),markers:markers843,selected:selectedTimelineMarker843,
        origin:origin,span:maxTick,total:totalTick,tick:tick,rate:rate,revision:state['revision'] as int,writable:writable&&!running,
        onSelect:selectMarker843,onSeek:seek,onAction:(a,m)=>unawaited(markerAction843(a,m)),
        onMove:(m,at,rev)=>editMarker843({'action':'move','id':m.id,'tick':at},rev)),
      ]),
      Expanded(child:LayoutBuilder(builder:(ctx,constraints){
        final key=(preset,placement),stackKey=timelineStackKeys.putIfAbsent((preset,placement),()=>GlobalKey()),viewportKey=timelineViewportKeys.putIfAbsent((preset,placement),()=>GlobalKey());
        final width=math.max(0.0,constraints.maxWidth-timelineHeaderWidth),scale=width/maxTick;
        final rootTops=<Object,double>{};var rootHeight=0.0;
        for(final row in rows){rootTops[row.lane['id'] as Object]=rootHeight;rootHeight+=rowHeight*(1+(channelRowUnits[row.key]??0));}
        final projected=timelinePreviewNodes(includeRoots:true);
        final display=timelinePreviewNodes(includeRoots:false);
        final panels=timelineFolderOverlays(projected,lanes,scope,expanded,rootTops,origin,maxTick,rowHeight,rowNodes:nodes);
        final hits=<_TimelineDropRegion>[];
        void addHeaders(String? parent,Map<Object,double> tops,int low,int high){
          for(final n in projected.where((v)=>v['parent']==parent&&v['asset']==null)){
            final y=tops[n['lane']];if(y==null)continue;
            final a=(n['start'] as int).clamp(low,high).toInt(),b=((n['start'] as int)+(n['duration'] as int)).clamp(low,high).toInt();if(b<=a)continue;
            final lane=lanes.firstWhere((v)=>v['id']==n['lane']);
            hits.add(_TimelineDropRegion(Rect.fromLTWH(timelineHeaderWidth+(a-origin)*scale,y+5,(b-a)*scale,rowHeight-10),n['id'] as String,lane));
          }
        }
        addHeaders(scope,rootTops,origin,origin+maxTick);
        var occupiedHeight589=rootHeight;var canvasHeight=math.max(rootHeight,constraints.maxHeight);
        for(final panel in panels){
          final left=timelineHeaderWidth+(panel.start-origin)*scale,panelWidth=(panel.end-panel.start)*scale;
          for(var i=0;i<panel.rows.length;i++)hits.add(_TimelineDropRegion(Rect.fromLTWH(left,panel.top+i*rowHeight,panelWidth,rowHeight),panel.folder['id'] as String,panel.rows[i].lane));
          addHeaders(panel.folder['id'] as String,{for(var i=0;i<panel.rows.length;i++)(panel.rows[i].lane['id'] as Object):panel.top+i*rowHeight},panel.start,panel.end);
          canvasHeight=math.max(canvasHeight,panel.top+panel.rows.length*rowHeight);occupiedHeight589=math.max(occupiedHeight589,panel.top+panel.rows.length*rowHeight);
        }
        canvasHeight=math.max(canvasHeight,occupiedHeight589+rowHeight);
        final selectionRects=<String,Rect>{};
        void addSelectionRects(String? parent,Map<Object,double> tops,int low,int high){
          for(final n in display.where((v)=>v['parent']==parent)){
            final y=tops[n['lane']];if(y==null||scale<=0)continue;
            final a=math.max(low,n['start'] as int),b=math.min(high,(n['start'] as int)+(n['duration'] as int));if(b<=a)continue;
            selectionRects[n['id'] as String]=Rect.fromLTWH(timelineHeaderWidth+(a-origin)*scale,y+5,(b-a)*scale,rowHeight-10);
          }
        }
        addSelectionRects(scope,rootTops,origin,origin+maxTick);
        for(final panel in panels){addSelectionRects(panel.folder['id'] as String,{for(var i=0;i<panel.rows.length;i++)(panel.rows[i].lane['id'] as Object):panel.top+i*rowHeight},panel.start,panel.end);}
        marqueeHits584[key]=selectionRects;
        final marquee=marqueeRect584(key);
        timelineDropRegions[key]=hits;
        return SizedBox(key:viewportKey,width:constraints.maxWidth,height:constraints.maxHeight,child:SingleChildScrollView(key:PageStorageKey((preset,placement)),physics:(gesture!=null&&gesturePlacement==placement)||marqueeOwner584==key?const NeverScrollableScrollPhysics():null,child:SizedBox(width:constraints.maxWidth,height:canvasHeight,child:Stack(key:stackKey,clipBehavior:Clip.hardEdge,children:[
          Positioned(top:0,left:timelineHeaderWidth,right:0,bottom:0,child:timelineMarqueeBackground584(placement,const SizedBox.expand())),
          Positioned(top:0,left:0,right:0,child:Column(children:[for(final row in rows)...[
            SizedBox(height:rowHeight,child:DecoratedBox(decoration:BoxDecoration(border:Border(bottom:BorderSide(color:Theme.of(context).colorScheme.outlineVariant))),child:Row(key:ValueKey(row.key),children:[
              SizedBox(width:timelineHeaderWidth,child:TimelineLaneHeader(lane:row.lane,compact:timelineView.compact)),
              Expanded(child:LayoutBuilder(builder:(ctx,c)=>laneView(row.lane,c.maxWidth,maxTick,origin,timelineView.captureLane,placement,row.scope,rows,keys,channelRowUnits))),
            ]))),
            if(channelRowUnits.containsKey(row.key)&&channelKeys!=null&&channelNode!=null)...[
              SizedBox(height:rowHeight,child:Row(children:[Expanded(child:Padding(padding:const EdgeInsets.symmetric(horizontal:8),child:Text(avsFormat822(context,'format.ec1bec3d73d660e7',{'v1': (channelNode["name"]).toString()}),overflow:TextOverflow.ellipsis))),icon(Icons.expand_less,'チャンネルを折りたたむ',gesture!=null?null:()=>setState(()=>timelineChannelPanels.remove((preset,placement))))])),
              for(final field in transformChannels)transformChannelRow(channelNode['id'] as String,field,channelKeys[field.$1]!,origin,maxTick,rowHeight:rowHeight),
            ],
          ]])),
          // The body is a sibling of the root rows, NOT a child in their Column.
          // It follows absolute time and the preview geometry of the parent clip.
          if(scale>0)for(final panel in panels)Positioned(key:ValueKey(('folder-overlay',panel.folder['id'])),left:timelineHeaderWidth+(panel.start-origin)*scale,top:panel.top,width:(panel.end-panel.start)*scale,height:panel.rows.length*rowHeight,child:DecoratedBox(position:DecorationPosition.foreground,decoration:BoxDecoration(border:Border.all(color:gesture?.dropFolder==panel.folder['id']?Theme.of(context).colorScheme.tertiary:Theme.of(context).colorScheme.primary,width:1.5),borderRadius:const BorderRadius.vertical(bottom:Radius.circular(5))),child:ColoredBox(color:Theme.of(context).colorScheme.surfaceContainerHigh,child:Column(children:[for(final row in panel.rows)SizedBox(key:ValueKey(row.key),height:rowHeight,child:DecoratedBox(decoration:BoxDecoration(border:Border(bottom:BorderSide(color:Theme.of(context).colorScheme.outlineVariant))),child:laneView(row.lane,(panel.end-panel.start)*scale,panel.end-panel.start,panel.start,timelineView.captureLane,placement,row.scope,panel.rows,keys,const {},displayNodes:display,clipNodes:projected)))])))),
          Positioned(top:occupiedHeight589,left:timelineHeaderWidth,right:0,bottom:0,child:DragTarget<InstrumentDrag>(
            onWillAcceptWithDetails:(_)=>writable&&!running&&scale>0&&(scope==null||hierarchyEditable(scope)),
            onAcceptWithDetails:(d){final p=marqueePoint584(key,d.offset);if(p==null||!writable||running||scale<=0||(scope!=null&&!hierarchyEditable(scope)))return;final at=math.max(0,origin+((p.dx-timelineHeaderWidth)/scale).round().clamp(0,math.max(0,maxTick-1)).toInt());createInstrumentMidi(d.data,scope:scope,start:at,newLaneBottom589:true);},
            builder:(_,accepted,__)=>timelineMarqueeBackground584(placement,ColoredBox(color:accepted.isEmpty?Colors.transparent:Theme.of(context).colorScheme.tertiaryContainer,child:accepted.isEmpty?const SizedBox.expand(): Align(alignment:Alignment.topCenter,child:Padding(padding:EdgeInsets.all(8),child:Text(avsMessage822(context,'gui.d18d3962925c1b99')))))))),
          if(marquee!=null)Positioned.fromRect(rect:marquee,child:IgnorePointer(child:DecoratedBox(decoration:BoxDecoration(color:Theme.of(context).colorScheme.primary.withValues(alpha:.14),border:Border.all(color:Theme.of(context).colorScheme.primary,width:1.5))))),
        ]))));
      })),
    ])))));
  }
  bool canDropPoolFolder(Object data,Json lane,String? scope)=>writable&&(data is GeneratedAudioDrag470?!running&&!ai.busy&&data.revision==state['revision']&&data.generation==ai.generation&&ai.generatedAudio470.contains(data.audio)&&lane['locked']!=true&&(scope==null||hierarchyEditable(scope)):data is GeneratedMusicDrag463?!running&&!ai.busy&&data.revision==state['revision']&&data.generation==ai.generation&&ai.generatedMusic463.contains(data.music)&&lane['locked']!=true&&lane['loop_enabled']!=true&&(!data.split465||scope==null)&&(scope==null||hierarchyEditable(scope)):data is GeneratedVideoDrag443?!running&&!ai.busy&&data.revision==state['revision']&&data.generation==ai.generation&&ai.generatedVideos443.contains(data.video)&&lane['locked']!=true&&(scope==null||hierarchyEditable(scope)):data is GeneratedImageDrag435?!running&&!ai.busy&&data.revision==state['revision']&&data.generation==ai.generation&&ai.generatedImages.contains(data.image)&&lane['locked']!=true&&(scope==null||hierarchyEditable(scope)):data is InstrumentDrag?lane['locked']!=true&&(scope==null||hierarchyEditable(scope)):projectTransfer.canDrop(data,lane['id'] as String,scope));
  void dropPoolFolder(Object data,Json lane,String? scope,int at){
    if(!writable)return;if(data is GeneratedAudioDrag470){unawaited(registerGeneratedAudio470(data.audio,data.revision,data.generation,lane:lane['id'] as String,scope:scope,start:at).catchError((Object e){if(mounted)setState(()=>error=e.toString());}));return;}if(data is GeneratedMusicDrag463){unawaited(registerGeneratedMusic463(data.music,data.revision,data.generation,lane:lane['id'] as String,scope:scope,start:at,split465:data.split465).catchError((Object e){if(mounted)setState(()=>error=e.toString());}));return;}if(data is GeneratedVideoDrag443){unawaited(registerGeneratedVideo443(data.video,data.revision,data.generation,lane:lane['id'] as String,scope:scope,start:at).catchError((Object e){if(mounted)setState(()=>error=e.toString());}));return;}if(data is GeneratedImageDrag435){unawaited(registerGenerated435(data.image,data.revision,data.generation,lane:lane['id'] as String,scope:scope,start:at).catchError((Object e){if(mounted)setState(()=>error=e.toString());}));return;}if(data is InstrumentDrag){if(data.voice!=null&&!running){final target=nodes.where((n)=>n['lane']==lane['id']&&n['parent']==scope&&timelineAsset(n)?['kind']=='midi'&&(n['start'] as int)<=at&&at<(n['start'] as int)+(n['duration'] as int)).firstOrNull;if(target!=null&&timelineAsset(target)?['legacy']?['midi_voice_provider']==null){command({'op':'set_midi_voice585','id':target['id'],'voice':data.voice,'expected_revision':state['revision']});showDock('ピアノロール・歌唱');return;}
      // Preserve an already assigned singer. Use the same empty-score duration
      // as Core (16 beats, integer microseconds per quarter).
      final tempo=TempoMap.fromProject(project),bpm=tempo.at(tempo.tickAt(at/rate)).bpm;
      final duration=((60000000/bpm).round()*16*rate/1000000).ceil();
      final occupied=nodes.any((n)=>n['lane']==lane['id']&&n['parent']==scope&&(n['start'] as int)<at+duration&&at<(n['start'] as int)+(n['duration'] as int));
      if(occupied){createInstrumentMidi(data,scope:scope,start:at,newLaneBottom589:true);return;}}
    createInstrumentMidi(data,lane:lane['id'] as String,scope:scope,start:at);return;}final request=projectTransfer.dropCommand(data,lane['id'] as String,scope,at);if(request!=null)command(scope==null?request:{...request,'overwrite':false});
  }
  Widget folderClipDrop(Json n,Json lane,BuildContext laneContext,double scale,int origin,int maxTick,String placement,Widget child){
    if(n['asset']!=null)return child;
    final id=n['id'] as String;
    return DragTarget<Object>(onWillAcceptWithDetails:(d)=>canDropPoolFolder(d.data,lane,id),onMove:(d){if(canDropPoolFolder(d.data,lane,id))expandTimelineOnHover(placement,id);},onAcceptWithDetails:(d){
      if(!canDropPoolFolder(d.data,lane,id))return;
      final box=laneContext.findRenderObject();if(box is! RenderBox||scale<=0)return;
      final at=math.max(0,origin+(box.globalToLocal(d.offset).dx/scale).round().clamp(0,math.max(0,maxTick-1)).toInt());
      final low=math.max(0,n['start'] as int),high=(n['start'] as int)+(n['duration'] as int)-1;
      if(high>=low)dropPoolFolder(d.data,lane,id,at.clamp(low,high).toInt());
    },builder:(context,candidates,rejected)=>DecoratedBox(position:DecorationPosition.foreground,decoration:BoxDecoration(borderRadius:BorderRadius.circular(5),border:candidates.isEmpty?null:Border.all(color:Theme.of(context).colorScheme.tertiary,width:2)),child:child));
  }
  Widget laneView(Json lane,double width,int maxTick,int origin,bool captureLane,String placement,String? scope,List<TimelineFolderRow> rows,Map<String,List<int>> keys,Map<Object,int> afterRowUnits,{List<Json>? displayNodes,List<Json>? clipNodes}){
    final laneNodes=displayNodes??nodes;final clipping=clipNodes??laneNodes;final rowHeight=timelineRowHeight(placement);
    final colors=Theme.of(context).colorScheme;
    final scale=width/maxTick;
    final g=gesture;final end=timelineEnd;final expanded=expandedTimelineFolders(placement);
    final dropTarget=node(g?.dropFolder),dropSource=node(g?.id);
    final dropAt=g==null||dropTarget==null?null:timelineDropStart(g,dropTarget);
    return Builder(builder:(laneContext){return DragTarget<Object>(onWillAcceptWithDetails:(d)=>canDropPoolFolder(d.data,lane,scope),onAcceptWithDetails:(d){if(!canDropPoolFolder(d.data,lane,scope))return;final box=laneContext.findRenderObject();if(box is! RenderBox||scale<=0)return;final local=box.globalToLocal(d.offset);final at=math.max(0,origin+(local.dx/scale).round().clamp(0,math.max(0,maxTick-1)).toInt());dropPoolFolder(d.data,lane,scope,at);},builder:(context,accepted,rejected)=>ColoredBox(color:accepted.isEmpty?Colors.transparent:colors.tertiaryContainer.withValues(alpha:0.35),child:SizedBox(height:rowHeight,child:Stack(clipBehavior:Clip.hardEdge,children:[
      Positioned.fill(child:timelineMarqueeBackground584(placement,GestureDetector(behavior:HitTestBehavior.opaque,onTap:()=>command({'op':'select','ids':<String>[]}),child:displayNodes==null?const SizedBox.expand():Align(alignment:Alignment.centerLeft,child:Padding(padding:const EdgeInsets.only(left:5),child:Text(lane['name'] as String,maxLines:1,overflow:TextOverflow.clip,style:TextStyle(fontSize:10,color:colors.onSurfaceVariant.withValues(alpha:0.48)))))))),
      if(lane['loop_enabled']==true)
        for(final n in laneNodes.where((n)=>n['lane']==lane['id']&&n['parent']==scope&&n['asset']!=null))
          if(math.min(transport.audioPlacementEnd(n),end)>(n['start'] as int)+(n['duration'] as int))
            Positioned(left:((n['start'] as int)+(n['duration'] as int)-origin)*scale,top:5,bottom:5,
              width:(math.min(transport.audioPlacementEnd(n),end)-(n['start'] as int)-(n['duration'] as int))*scale,
              child:IgnorePointer(child:DecoratedBox(decoration:BoxDecoration(color:colors.tertiaryContainer.withValues(alpha:0.25),borderRadius:BorderRadius.circular(5)),child:Align(alignment:Alignment.centerLeft,child:Icon(Icons.repeat,size:14,color:colors.onTertiaryContainer))))),
      for(final n in laneNodes.where((n)=>n['lane']==lane['id']&&n['parent']==scope))
        Positioned(key:ValueKey(n['id']),left:((n['start'] as int)-origin)*scale,width:math.max(1.0,(n['duration'] as int)*scale),top:5,bottom:5,
          child:GestureDetector(onSecondaryTapUp:(d)=>placementContextMenu(laneContext,n['id'] as String,d.globalPosition,extra:timelineClipMenu(n),onExtra:(action)=>timelineClipAction(placement,n['id'] as String,action)),child:folderClipDrop(n,lane,laneContext,scale,origin,maxTick,placement,Stack(clipBehavior:Clip.none,children:[
            Positioned.fill(child:GestureDetector(behavior:HitTestBehavior.opaque,
              onSecondaryTapUp:(d)=>placementContextMenu(laneContext,n['id'] as String,d.globalPosition,extra:timelineClipMenu(n),onExtra:(action)=>timelineClipAction(placement,n['id'] as String,action)),
              onTap:(){select(n['id'],HardwareKeyboard.instance.isShiftPressed||HardwareKeyboard.instance.isControlPressed||HardwareKeyboard.instance.isMetaPressed);if(n['asset']==null&&(hierarchyFolder==null||!insideFolder(nodes,n['id'] as String,hierarchyFolder!)))focusHierarchy(n['id'] as String);},onDoubleTap:n['asset']==null?()=>toggleTimelineFolder(placement,n['id'] as String):null,onLongPressStart:(d)=>placementContextMenu(laneContext,n['id'] as String,d.globalPosition,extra:timelineClipMenu(n),onExtra:(action)=>timelineClipAction(placement,n['id'] as String,action)),
              onPanStart:writable?(_)=>dragStart(n,width,maxTick,false,captureLane:captureLane,placement:placement,rows:rows,afterRowUnits:afterRowUnits):null,
              onPanUpdate:writable?(d)=>dragUpdate(placement,n['id'],d.delta.dx,d.delta.dy,d.globalPosition):null,
              onPanEnd:writable?(_)=>dragEnd(placement,n['id']):null,onPanCancel:()=>dragCancel(placement,n['id']),
              child:Opacity(opacity:g!=null&&((!g.trim&&g.ids.contains(n['id'])&&!hasSelectedAncestor(n,g.ids.toSet()))||(g.trim&&g.id==n['id']))?0.25:1,
                child:DecoratedBox(decoration:BoxDecoration(color:selection.contains(n['id'])?colors.primary:colors.secondaryContainer,borderRadius:BorderRadius.circular(5)),child:timelineClipContent(n,scale,rowHeight,selection.contains(n['id'])?colors.onPrimary:colors.onSecondaryContainer,expanded))))),
            if(timelineClippedHead(clipping,n)>0)
              Positioned(left:0,top:0,bottom:0,width:timelineClippedHead(clipping,n)*scale,child:IgnorePointer(child:DecoratedBox(decoration:BoxDecoration(color:colors.surface.withValues(alpha:0.65),borderRadius:BorderRadius.circular(5)),child:Center(child:Text(avsMessage822(context,'gui.7bce2f0c2d279aca'),maxLines:1,overflow:TextOverflow.clip,style:TextStyle(fontSize:10,color:colors.onSurface)))))),
            if(timelineClippedTail(clipping,n)>0)
              Positioned(right:0,top:0,bottom:0,width:math.min(timelineClippedTail(clipping,n),(n['duration'] as int)-timelineClippedHead(clipping,n))*scale,child:IgnorePointer(child:DecoratedBox(decoration:BoxDecoration(color:colors.surface.withValues(alpha:0.65),borderRadius:BorderRadius.circular(5)),child:Center(child:Text(avsMessage822(context,'gui.7bce2f0c2d279aca'),maxLines:1,overflow:TextOverflow.clip,style:TextStyle(fontSize:10,color:colors.onSurface)))))),
            if(n['asset']==null&&((n['duration'] as int)*scale)>=56)
              Positioned(left:12,top:0,bottom:0,width:24,child:GestureDetector(behavior:HitTestBehavior.opaque,onTap:()=>toggleTimelineFolder(placement,n['id'] as String),child:Tooltip(message:avsMessage822(context,'gui.81c8323b289ddb3b'),child:Icon(expanded.contains(n['id'])?Icons.expand_more:Icons.chevron_right,size:20,color:selection.contains(n['id'])?colors.onPrimary:colors.onSecondaryContainer)))),
            if(writable&&n['time_locked']!=true&&((n['duration'] as int)*scale)>=16)
              Positioned(left:0,top:timelineIsMedia(n)&&rowHeight>=32?12:0,bottom:0,width:math.min(12.0,(n['duration'] as int)*scale/3),child:MouseRegion(cursor:SystemMouseCursors.resizeLeftRight,child:GestureDetector(behavior:HitTestBehavior.opaque,onHorizontalDragStart:(_)=>dragStart(n,width,maxTick,true,leftTrim:true,captureLane:captureLane,placement:placement),onHorizontalDragUpdate:(d)=>dragUpdate(placement,n['id'],d.delta.dx),onHorizontalDragEnd:(_)=>dragEnd(placement,n['id']),onHorizontalDragCancel:()=>dragCancel(placement,n['id']),child:Center(child:Container(width:3,height:math.min(20.0,rowHeight-10),color:selection.contains(n['id'])?colors.onPrimary:Colors.transparent))))),
            if(writable&&n['time_locked']!=true&&((n['duration'] as int)*scale)>=8)
              Positioned(right:0,top:timelineIsMedia(n)&&rowHeight>=32?12:0,bottom:0,width:math.min(12.0,(n['duration'] as int)*scale/3),child:MouseRegion(cursor:SystemMouseCursors.resizeLeftRight,child:GestureDetector(behavior:HitTestBehavior.opaque,onHorizontalDragStart:(_)=>dragStart(n,width,maxTick,true,captureLane:captureLane,placement:placement),onHorizontalDragUpdate:(d)=>dragUpdate(placement,n['id'],d.delta.dx),onHorizontalDragEnd:(_)=>dragEnd(placement,n['id']),onHorizontalDragCancel:()=>dragCancel(placement,n['id']),child:Center(child:Container(width:3,height:math.min(20.0,rowHeight-10),color:selection.contains(n['id'])?colors.onPrimary:Colors.transparent))))),
            if(timelineIsMedia(n)&&rowHeight>=32)Positioned.fill(child:TimelineFadeOverlay(key:ValueKey(('fade',n['id'])),duration:n['duration'] as int,fadeIn:(clipMedia(n)['fade_in'] as int?)??0,fadeOut:(clipMedia(n)['fade_out'] as int?)??0,scale:scale,enabled:writable&&!running&&hierarchyEditable(n['id'] as String)&&selection.contains(n['id']),onChange:(a,b)=>command({'op':'set_clip_media','id':n['id'],'fade_in':a,'fade_out':b,'expected_revision':state['revision']}))),
          ]))),
        ),
      // Markers share the existing time axis; folder markers summarize descendants.
      if(g==null&&scale>0)for(final n in laneNodes.where((n)=>n['lane']==lane['id']&&n['parent']==scope))
        for(final at in visibleTransformKeyMarkers(keys[n['id']]??const <int>[],origin,maxTick,width))
          Positioned(left:((at-origin)*scale-8).clamp(0.0,math.max(0.0,width-16)).toDouble(),top:0,width:16,height:12,child:GestureDetector(behavior:HitTestBehavior.opaque,onTap:(){select(n['id'],HardwareKeyboard.instance.isShiftPressed||HardwareKeyboard.instance.isControlPressed||HardwareKeyboard.instance.isMetaPressed);if(n['asset']==null&&(hierarchyFolder==null||!insideFolder(nodes,n['id'] as String,hierarchyFolder!)))focusHierarchy(n['id'] as String);seek(at);},child:Tooltip(message:avsFormat822(context,'format.e139cfde22568a1c',{'v1': (n['asset']==null?avsMessage822(context,'gui.b8ee4dd330008897'):avsMessage822(context,'gui.80bc74c45a13d912')).toString(), 'v2': ((at/rate).toStringAsFixed(3)).toString()}),child:Icon(Icons.arrow_drop_down,size:16,color:const Color(0xffffdf84))))),
      if(g!=null&&dropAt==null) for(final n in laneNodes.where((n)=>n['parent']==scope&&(g.trim?g.id==n['id']:g.ids.contains(n['id'])&&!hasSelectedAncestor(n,g.ids.toSet()))&&ghostLane(n,g)==lane['id']))
        Positioned(left:((g.trim?g.trimmedStart:(n['start'] as int)+g.delta)-origin)*scale,top:5,bottom:5,width:math.max(1.0,(g.trim?g.trimmedDuration:n['duration'] as int)*scale),child:IgnorePointer(child:DecoratedBox(decoration:BoxDecoration(color:colors.primary.withValues(alpha:0.75),borderRadius:BorderRadius.circular(5)),child:Center(child:Text(n['name'],overflow:TextOverflow.clip,maxLines:1,style:TextStyle(fontSize:11,color:colors.onPrimary)))))),
      if(g!=null&&dropAt!=null&&dropSource!=null&&g.dropFolder==scope&&g.dropLane==lane['id'])
        Positioned(left:(dropAt-origin)*scale,top:5,bottom:5,width:math.max(1.0,g.duration*scale),child:IgnorePointer(child:DecoratedBox(decoration:BoxDecoration(color:colors.tertiaryContainer,border:Border.all(color:colors.tertiary,width:2),borderRadius:BorderRadius.circular(5)),child:Center(child:Text(dropSource['name'] as String,maxLines:1,overflow:TextOverflow.clip,style:TextStyle(fontSize:11,color:colors.onTertiaryContainer)))))),
      if(tick>=origin&&tick<=origin+maxTick)Positioned(left:((tick-origin)*scale).clamp(0.0,math.max(0.0,width-2)).toDouble(),top:0,bottom:0,child:const IgnorePointer(child:ColoredBox(color:Color(0xffffc83d),child:SizedBox(width:2)))),
    ]))));});
  }
  dynamic lanePeak(String id){final raw=transport.meters['lanes'];return raw is Map?raw[id]:null;}
  void addMediaSource()=>guarded(()async{
    final revision=state['revision'];final start=tick;
    final file=await openFile();if(file==null||!mounted)return;
    final ext=file.name.split('.').last.toLowerCase();
    final kind=mediaKind(ext);if(kind==null&&ext!='png')throw StateError('動画・音声・PNG を選択してください');
    final length=await file.length();if(length<=0)throw StateError('空の素材です');
    final parent=Directory('${(await applicationDataRoot()).path}/assets');await parent.create(recursive:true);
    final target=await parent.createTemp('media-source-');final dest=File('${target.path}/source.$ext');var registered=false;
    try{await file.saveTo(dest.path);if(await dest.length()!=length)throw StateError('素材コピーが不完全です');
      final playable=kind==null?dest:await prepareMediaWithSetup(dest,target,kind);
      if(!mounted||state['revision']!=revision)throw StateError('プロジェクトが変更されました');
      execute({'op':'add_media_source','name':file.name,'path':playable.path,'original_path':dest.path,'start':start,'loop_enabled':true,'expected_revision':revision});registered=true;
    }finally{if(!registered&&await target.exists())await target.delete(recursive:true);}
  });
  Future<void> addPoolMediaSource() async {
    if(!writable||running)return;
    await guarded(()async{
      final revision=state['revision'];final start=tick;
      final id=await choosePoolMediaSource(context,assets,start:start,rate:rate);
      if(!mounted||id==null)return;
      execute({'op':'add_pool_media_source','asset':id,'start':start,'expected_revision':revision,'expected_tick':start});
    });
  }
  Future<void> startScreenCapture([String? existing])async{
    if(!writable||running||!screenCaptureAvailable)return;
    await guarded(()async{
      final revision=state['revision'];final start=tick;
      var includeAudio=false;
      // Enumerating local windows/devices does not open a capture session.
      final options=captureWindowPicker538?await discoverWindowsCaptureOptions():const WindowsCaptureOptions([],[],false);
      if(!mounted)return;
      final x11Options=x11WindowCapture?await discoverX11CaptureOptions():const X11CaptureOptions([]);
      if(!mounted)return;
      final localWindowPicker=captureWindowPicker538||x11WindowCapture;
      final windows=x11WindowCapture?x11Options.windows:options.windows;
      final linuxAudio=captureMonitorAudio538?await discoverLinuxCaptureAudio():const <CaptureAudioDevice>[];
      final linuxProcessAudio=x11Options.windows.isNotEmpty&&await linuxProcessCaptureAudioAvailable812();
      if(!mounted)return;
      final scopedCapture=nativeScopedCapture761;
      final systemDisplay=nativeSystemDisplay762;
      final systemDisplayAudio=nativeSystemDisplayAudio776;
      final waylandScope=waylandCapture?await discoverWaylandScope792():null;
      bool waylandCursor=false;
      if(!mounted)return;
      String portalMode=waylandCapture?'':scopedCapture?'application':systemDisplay?'':'monitor';
      int windowIndex=localWindowPicker?-2:-1,audioIndex=-1;
      final accepted=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,update)=>AlertDialog(
        title: Text(avsMessage822(context,'gui.be1f331ab22bc37e')),
        content:SizedBox(width:440,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
           Text(avsMessage822(context,'gui.0e0598b8feeef029')),
          if(localWindowPicker)...[
            const SizedBox(height:12), Text(avsMessage822(context,'gui.bd960d584eec162d')),
            RadioGroup<int>(groupValue:windowIndex,onChanged:(v)=>update((){windowIndex=v??-2;if(windowIndex<0&&audioIndex==-2)audioIndex=-1;}),
               child:Column(children:[ RadioListTile<int>(value:-1,title:Text(avsMessage822(context,'gui.3b3e45e4a7b19ece')),secondary:Icon(Icons.monitor),dense:true),
                SizedBox(height:155,child:ListView(children:[for(var i=0;i<windows.length;i++)
                 RadioListTile<int>(value:i,dense:true,secondary:const Icon(Icons.web_asset),
                   title:Text(windows[i].title,maxLines:1,overflow:TextOverflow.ellipsis))]))])) ,
            if(x11WindowCapture)...[
              Text(x11Options.unavailable??(windows.isEmpty?avsMessage822(context,'gui.b8d75d5fa1d1f894'):avsMessage822(context,'gui.9f0aa973b59def1a'))),
               Text(avsMessage822(context,'gui.1e827065ac1c2b31')),
            ],
          ],
          if(captureWindowPicker538)...[
            if(!options.wgc) Text(avsMessage822(context,'gui.3877783cef3875b4')),
            const SizedBox(height:12), Text(avsMessage822(context,'gui.56a98a6118bd9ae2')),
            DropdownButton<int>(isExpanded:true,value:audioIndex,items:[ DropdownMenuItem(value:-1,child:Text(avsMessage822(context,'gui.7fe903f8d7bf1475'))),if(windowIndex>=0&&windowsProcessAudioAvailable) DropdownMenuItem(value:-2,child:Text(avsMessage822(context,'gui.6582f82a1ec9190a'))),for(var i=0;i<options.audioDevices.length;i++)DropdownMenuItem(value:i,child:Text('${options.audioDevices[i].name} (${i+1})',overflow:TextOverflow.ellipsis))],onChanged:(v)=>update(()=>audioIndex=v??-1)),
            if(audioIndex==-2) Text(avsMessage822(context,'gui.a3295eefa0211ee5'))else  Text(avsMessage822(context,'gui.6a0b42cede33870a')),
          ],
          if(waylandCapture||scopedCapture||systemDisplay)...[
            const SizedBox(height:12), Text(avsMessage822(context,'gui.bd960d584eec162d')),
            DropdownButton<String>(isExpanded:true,value:portalMode,items:[if(waylandCapture||systemDisplay) DropdownMenuItem(value:'',child:Text(avsMessage822(context,'gui.7c17fd06c03497cb'))),if(systemDisplay) DropdownMenuItem(value:'system',child:Text(avsMessage822(context,'gui.eb6da170972220fb'))),if(scopedCapture) DropdownMenuItem(value:'application',child:Text(avsMessage822(context,'gui.21c1b08c628ae29f'))),if(!waylandCapture||waylandScope?.monitor==true) DropdownMenuItem(value:'monitor',child:Text(avsMessage822(context,'gui.27640c6bc052f1da'))),if(!systemDisplay&&(!waylandCapture||waylandScope?.window==true)) DropdownMenuItem(value:'window',child:Text(avsMessage822(context,'gui.2ba3467ed08791f2')))],onChanged:(v)=>update((){portalMode=v??(waylandCapture||systemDisplay?'':'monitor');if(systemDisplay&&portalMode!='monitor')includeAudio=false;})),
            if(waylandScope?.embeddedCursor==true)CheckboxListTile(value:waylandCursor,onChanged:(v)=>update(()=>waylandCursor=v==true),contentPadding:EdgeInsets.zero,title: Text(avsMessage822(context,'gui.83811642415b8f2c'))),
            if(waylandCapture&&waylandScope?.error!=null)Text(waylandScope!.error!),
            if(waylandCapture&&waylandScope?.monitor==true&&waylandScope?.window==false) Text(avsMessage822(context,'gui.e2fec90b548eb70b')),
             Text(avsMessage822(context,'gui.a656daa90ce7228e')),
          ],
          if(captureMonitorAudio538)...[
            const SizedBox(height:12), Text(avsMessage822(context,'gui.3b6c1cdc0a105555')),
            DropdownButton<int>(isExpanded:true,value:audioIndex,items:[ DropdownMenuItem(value:-1,child:Text(avsMessage822(context,'gui.7fe903f8d7bf1475'))),if(windowIndex>=0&&linuxProcessAudio) DropdownMenuItem(value:-2,child:Text(avsMessage822(context,'gui.f46c7eb1b333bdb7'))),for(var i=0;i<linuxAudio.length;i++)DropdownMenuItem(value:i,child:Text(linuxAudio[i].name,overflow:TextOverflow.ellipsis))],onChanged:(v)=>update(()=>audioIndex=v??-1)),
            if(audioIndex==-2) Text(avsMessage822(context,'gui.18e18c8430d5fcd9'))else  Text(avsMessage822(context,'gui.09f1e87b2ba9c5dc')),
          ],
          if(captureSystemPicker538&&!scopedCapture) Text(avsMessage822(context,'gui.1c5c4392d996488a')),
          if(systemDisplay) Text(avsMessage822(context,'gui.2d47f14cb30bb2d7')),
          if(captureSelfOnly538&&!systemDisplay) Text(avsMessage822(context,'gui.ac73428733433e03')),
          if(systemDisplayAudio&&portalMode=='monitor')CheckboxListTile(contentPadding:EdgeInsets.zero,value:includeAudio,onChanged:(v)=>update(()=>includeAudio=v==true),title: Text(avsMessage822(context,'gui.56794da44fef9393')),subtitle: Text(avsMessage822(context,'gui.75bcccf30ea1e338'))),
          if(nativeScreenCapture&&!captureSelfOnly538)CheckboxListTile(contentPadding:EdgeInsets.zero,value:includeAudio,onChanged:(v)=>update(()=>includeAudio=v==true),title:Text(captureNativeAppAudio538?avsMessage822(context,'gui.f51881d9532f3a2a'):avsMessage822(context,'gui.09d8866599fe702b')),subtitle:Text(captureNativeAppAudio538?avsMessage822(context,'gui.f05e4a239eb0f809'):avsMessage822(context,'gui.fac6f377ff8aa7a9'))),
        ]))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:windowIndex==-2||((waylandCapture||systemDisplay)&&portalMode.isEmpty)?null:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.f5c3bdbb2a5e3c5a')))])));
      if(accepted!=true||!mounted)return;
      if(state['revision']!=revision||tick!=start)throw StateError('キャプチャー配置先が変更されました');
      final id=existing??newCaptureId();
      final window=windowIndex<0?null:windows[windowIndex];final audioDevice=audioIndex==-2&&window!=null?processAudioDevice(window):audioIndex<0?null:captureMonitorAudio538?linuxAudio[audioIndex]:options.audioDevices[audioIndex];
      try{await capture.start(id,audio:includeAudio,window:window,audioDevice:audioDevice,portalMode:portalMode,waylandCursor:waylandCursor);if(!mounted||state['revision']!=revision||tick!=start)throw StateError('キャプチャー配置先が変更されました');
        if(existing==null)execute({'op':'add_capture_source','name':window==null?(captureSelfOnly538&&(!systemDisplay||portalMode=='system')?'自アプリ画面 (ReplayKit)':(waylandCapture||scopedCapture)&&(portalMode=='window'||portalMode=='application')?'アプリキャプチャー':'画面キャプチャー'):'アプリ: ${window.title}','source_id':id,'start':start,'expected_revision':revision});
      }catch(_){capture.stop(id);rethrow;}
    });
  }
  Future<void> startWebSource([String? existing])async{
    if(!writable||running||!webCapturePlatform)return;
    await guarded(()async{
      final revision=state['revision'],start=tick;String address='';bool transparent=true,webAudio=false;
      final accepted=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,update)=>AlertDialog(
        title: Text(avsMessage822(context,'gui.c3a5a8382108c1c9')),content:SizedBox(width:440,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
           Text(avsMessage822(context,'gui.1961e13493620c06')),
          TextField(autocorrect:false,enableSuggestions:false,keyboardType:TextInputType.url,decoration:const InputDecoration(labelText:'HTTP(S) URL'),onChanged:(v)=>update(()=>address=v)),
          CheckboxListTile(contentPadding:EdgeInsets.zero,value:transparent,onChanged:(v)=>update(()=>transparent=v==true),title:Text(mobileWebCapturePlatform?avsMessage822(context,'gui.fcba95063a93be67'):avsMessage822(context,'gui.ec68850cb76444c6'))),
          if(webAudioCapturePlatform)CheckboxListTile(contentPadding:EdgeInsets.zero,value:webAudio,onChanged:(v)=>update(()=>webAudio=v==true),title: Text(avsMessage822(context,'gui.b0e627b013f634e7')),subtitle: Text(avsMessage822(context,'gui.6ac1a77f570ad345'))),
          Text(mobileWebCapturePlatform?avsFormat822(context,'format.3c601279e6c7a7ad',{'v1': (captureMobileWebAudio538?avsMessage822(context,'gui.0557de13c7f5e8f3'):avsMessage822(context,'gui.90c2f44705665ffc')).toString()}):avsMessage822(context,'gui.15c93ef1482c1961')),
        ]))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:webSourceUri(address)==null?null:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.f5c3bdbb2a5e3c5a')))])));
      if(accepted!=true||!mounted)return;
      if(state['revision']!=revision||tick!=start)throw StateError('Webソース配置先が変更されました');
      final id=existing??newCaptureId();final url=webSourceUri(address)!;
      try{await capture.startWeb(id,url,transparent:transparent,audio:webAudio);if(!mounted||state['revision']!=revision||tick!=start)throw StateError('Webソース配置先が変更されました');
        if(existing==null)execute({'op':'add_web_source','name':'Webソース','source_id':id,'start':start,'expected_revision':revision});
      }catch(_){capture.stop(id);throw StateError('Webソースを開始できませんでした。ブラウザー・URL・接続を確認してください。');}
    });
  }
  Future<void> testLiveOutput()async{
    if(!writable||running)return;
    await guarded(()async{
      await transport.stopAndDrain();
      if(!mounted)return;
      final revision=state['revision'],at=tick,epoch=liveCaptureEpoch;
      final layers=(((state['composite_preview']??state['preview']) as List?)??[]).cast<Json>();
      final snapshot=transport.liveMonitorSnapshot();
      final result=await probeLiveOutput(layers,snapshot,rate,()=>mounted&&state['revision']==revision&&tick==at&&liveCaptureEpoch==epoch);
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(avsFormat822(context,'format.12be43dd4bf7aa93',{'v1': (result.videoFrames).toString(), 'v2': (result.droppedVideo).toString(), 'v3': (result.audioFrames).toString(), 'v4': (result.liveAudio?avsMessage822(context,'gui.87f3eb2b6f896cec'):avsMessage822(context,'gui.349e6a5d3078b3f1')).toString()}))));
    });
  }
  Future<void> recoverLiveRecording()async{
    if(!nativeAndroidRecording||!writable||running||_recordStop!=null)return;
    await guarded(()async{
      final dir=Directory('${(await applicationDataRoot()).path}/exports');
      final journals=await dir.exists()?await dir.list(followLinks:false).where((f)=>f is File&&f.path.endsWith('.mp4.avsrec')).cast<File>().toList():<File>[];
      journals.sort((a,b)=>b.path.compareTo(a.path));if(!mounted)return;
      final selected=await showDialog<File>(context:context,builder:(ctx)=>SimpleDialog(title: Text(avsMessage822(context,'gui.e6fcedee95eaad02')),children:[
        if(journals.isEmpty) Padding(padding:EdgeInsets.all(16),child:Text(avsMessage822(context,'gui.737452e9919bfc17'))),
        for(final file in journals)SimpleDialogOption(onPressed:()=>Navigator.pop(ctx,file),child:Text(file.uri.pathSegments.last)),
        SimpleDialogOption(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),
      ]));
      if(selected==null||!mounted)return;
      final action=await showDialog<String>(context:context,builder:(ctx)=>SimpleDialog(title: Text(avsMessage822(context,'gui.d22305ab8f88cd44')),children:[
        SimpleDialogOption(onPressed:()=>Navigator.pop(ctx,'mp4'),child: Text(avsMessage822(context,'gui.c27a0cbbd50b83b7'))),
        SimpleDialogOption(onPressed:()=>Navigator.pop(ctx,'flv'),child: Text(avsMessage822(context,'gui.c908760ee404ddaf'))),
        SimpleDialogOption(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),
      ]));
      if(action==null||!mounted)return;
      final base=selected.path.substring(0,selected.path.length-'.mp4.avsrec'.length);
      if(action=='flv'){
        final destination=File('$base-enhanced-${DateTime.now().microsecondsSinceEpoch}.flv');
        final result=await exportAndroidJournalFlv(selected,destination);
        if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(avsFormat822(context,'format.54b331400955bd0b',{'v1': (destination.path).toString(), 'v2': (result['video']).toString(), 'v3': (result['audio']).toString()}))));
        return;
      }
      final destination=File('$base-recovered-${DateTime.now().microsecondsSinceEpoch}.mp4');
      final result=await recoverAndroidRecording(selected,destination);
      if(!mounted)return;
      // Recovery retains original data, including the journal; never overwrite.
      await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.e60ba5da150303a4')),content:Text(avsFormat822(context,'format.e14042d4015b6a6a',{'v1': (destination.path).toString(), 'v2': (result['video']).toString(), 'v3': (result['audio']).toString(), 'v4': (result['incompleteTail']==true?avsMessage822(context,'gui.62cf70bf809e92e9'):'').toString()})),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.603bc62f3f34e958')))]));
    });
  }
  LiveOutputStop? _recordStop;
  void stopLiveHybrid(){final stop=_recordStop;if(stop!=null&&!stop.requested)setState(stop.request);}
  Future<void> recordLiveHybrid()async{
    if(!writable||running||!liveRecordingSupported)return;
    await guarded(()async{
      bool hevc=true,playTimeline=false,androidHybrid=true,iosDirectAudio=false,iosHybrid=false,desktopHybrid=true;
      var encoderMode=LiveEncoderMode.automatic;
      var widthText='768',heightText='432',bitrateText='4000';
      var fps=30;bool manualBitrate=false;
      LiveRecordSettings? settings()=>LiveRecordSettings.tryCreate(int.tryParse(widthText),int.tryParse(heightText),fps,int.tryParse(bitrateText),manual:manualBitrate);
      final accepted=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,update)=>AlertDialog(
        title:Text(avsFormat822(context,'format.2e533b427ee9fe57',{'v1': (liveRecordingFormat).toString()})),content:SizedBox(width:440,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(nativeIosRecording?avsMessage822(context,'gui.311b030386b75d88'):nativeAndroidRecording?avsMessage822(context,'gui.62858b47516b7c8b'):avsMessage822(context,'gui.f88270b3b0396e56')),
          Row(children:[Expanded(child:TextFormField(initialValue:widthText,keyboardType:TextInputType.number,decoration: InputDecoration(labelText:avsMessage822(context,'gui.88ac71a2ceeb3dd1')),onChanged:(v)=>update(()=>widthText=v))),const SizedBox(width:12),Expanded(child:TextFormField(initialValue:heightText,keyboardType:TextInputType.number,decoration: InputDecoration(labelText:avsMessage822(context,'gui.df8b4d525d93e3e2')),onChanged:(v)=>update(()=>heightText=v)))]),
          DropdownButton<int>(value:fps,items:[for(final n in LiveRecordSettings.frameRates)DropdownMenuItem(value:n,child:Text('$n FPS'))],onChanged:(v)=>update(()=>fps=v??30)),
          SwitchListTile(value:manualBitrate,onChanged:(v)=>update(()=>manualBitrate=v),title: Text(avsMessage822(context,'gui.8976068433ac5842')),subtitle: Text(avsMessage822(context,'gui.5c8e7a4b9d7d22d6'))),
          if(manualBitrate)TextFormField(initialValue:bitrateText,keyboardType:TextInputType.number,decoration: InputDecoration(labelText:avsMessage822(context,'gui.f55841a8c14d35e0')),onChanged:(v)=>update(()=>bitrateText=v)),
           Text(avsMessage822(context,'gui.62b67f5dbff20b35')),
          if(settings()==null) Text(avsMessage822(context,'gui.a239aed7c357af6c'),style:TextStyle(color:Colors.red)),
          CheckboxListTile(value:playTimeline,onChanged:tick<transport.timelineEnd?(v)=>update(()=>playTimeline=v==true):null,title: Text(avsMessage822(context,'gui.3e9753552e72417f')),subtitle: Text(avsMessage822(context,'gui.37028f01cb923419'))),
          if(!nativeIosRecording)DropdownButton<bool>(value:hevc,items:const [DropdownMenuItem(value:true,child:Text('HEVC / H.265')),DropdownMenuItem(value:false,child:Text('AV1'))],onChanged:(v)=>update(()=>hevc=v==true)),
          if(nativeIosRecording)DropdownButton<LiveEncoderMode>(value:encoderMode,items: [DropdownMenuItem(value:LiveEncoderMode.automatic,child:Text(avsMessage822(context,'gui.2e6e0c22e90bccf1'))),DropdownMenuItem(value:LiveEncoderMode.hardware,child:Text(avsMessage822(context,'gui.b69205c9214b07ed')))],onChanged:(v)=>update(()=>encoderMode=v??LiveEncoderMode.automatic)),
          if(nativeIosRecording&&encoderMode==LiveEncoderMode.hardware)SwitchListTile(value:iosDirectAudio,onChanged:(v)=>update(()=>iosDirectAudio=v),title: Text(avsMessage822(context,'gui.1904f234195ebf73')),subtitle: Text(avsMessage822(context,'gui.371d5e442b78c299'))),
          if(!nativeIosRecording)DropdownButton<LiveEncoderMode>(value:encoderMode,items: [DropdownMenuItem(value:LiveEncoderMode.automatic,child:Text(avsMessage822(context,'gui.0b6d6b7365367fba'))),DropdownMenuItem(value:LiveEncoderMode.hardware,child:Text(avsMessage822(context,'gui.bdf34a69527f0252'))),DropdownMenuItem(value:LiveEncoderMode.software,child:Text(avsMessage822(context,'gui.b38ddc181f8551ef')))],onChanged:(v)=>update(()=>encoderMode=v??LiveEncoderMode.automatic)),
          Text(nativeIosRecording?avsMessage822(context,'gui.07116863e9c2337d'):nativeAndroidRecording?avsMessage822(context,'gui.b91a2a357a72fc0c'):avsMessage822(context,'gui.9c7056a33eaf4527')),
           Text(avsMessage822(context,'gui.fde40ffe70bbbbe0')),
          if(nativeAndroidRecording)SwitchListTile(value:androidHybrid,onChanged:(v)=>update(()=>androidHybrid=v),title: Text(avsMessage822(context,'gui.0edf2b56ad59df21')),subtitle: Text(avsMessage822(context,'gui.34c055a42e847e29'))),
          if(!nativeIosRecording&&!nativeAndroidRecording)SwitchListTile(value:desktopHybrid,onChanged:(v)=>update(()=>desktopHybrid=v),title: Text(avsMessage822(context,'gui.0edf2b56ad59df21')),subtitle: Text(avsMessage822(context,'gui.ab41ff68c3302133'))),
          if(nativeIosRecording)SwitchListTile(value:iosHybrid,onChanged:(v)=>update(()=>iosHybrid=v),title: Text(avsMessage822(context,'gui.0edf2b56ad59df21')),subtitle: Text(avsMessage822(context,'gui.b95b19ff39e1d17e'))),
          Text(nativeIosRecording?(iosHybrid?avsMessage822(context,'gui.d5003a9bea854a93'):avsMessage822(context,'gui.95876bfb6ecfc0dc')):nativeAndroidRecording?(androidHybrid?avsMessage822(context,'gui.3779fe5f31d3030e'):avsMessage822(context,'gui.9e2211b631b7b353')):avsMessage822(context,'gui.e6488c2ebe0bdcce')),
        ]))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:settings()==null?null:()=>Navigator.pop(ctx,true),child:Text(nativeAndroidRecording||nativeIosRecording?avsMessage822(context,'gui.9460e7d84e31bdc8'):avsMessage822(context,'gui.d828bdad666d276a')))])));
      final recordingSettings=settings();
      if(accepted!=true||!mounted||recordingSettings==null)return;
      String? recordingPath;
      if(nativeAndroidRecording||nativeIosRecording){
        final dir=Directory('${(await applicationDataRoot()).path}/exports');await dir.create(recursive:true);
        recordingPath='${dir.path}/AVS-record-${DateTime.now().microsecondsSinceEpoch}.mp4';
      }else{
        final location=await getSaveLocation(suggestedName:'AVS-record-${DateTime.now().millisecondsSinceEpoch}.mp4',acceptedTypeGroups:[const XTypeGroup(label:'MP4',extensions:['mp4'],uniformTypeIdentifiers:['public.mpeg-4'])]);recordingPath=location?.path;
      }
      if(recordingPath==null||!mounted)return;
      await transport.stopAndDrain();if(!mounted)return;
      final revision=state['revision'],at=tick,epoch=liveCaptureEpoch;
      final layers=(((state['composite_preview']??state['preview']) as List?)??[]).cast<Json>();
      final timeline=playTimeline?LiveTimelineRange(project,at,transport.timelineEnd,rate):null;
      final stop=LiveOutputStop();setState(()=>_recordStop=stop);
      try{
        final result=await recordLiveOutput(layers,transport.liveMonitorSnapshot(),rate,()=>mounted&&state['revision']==revision&&tick==at&&liveCaptureEpoch==epoch,File(recordingPath),hevc:hevc,stop:stop,timeline:timeline,settings:recordingSettings,encoderMode:encoderMode,androidHybrid:androidHybrid,iosDirectAudio:iosDirectAudio,iosHybrid:iosHybrid,desktopHybrid:desktopHybrid,onEncoder:(name){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(avsFormat822(context,'format.97092727dab46d1a',{'v1': (name).toString()}))));});
        if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(avsFormat822(context,'format.bf6e100d00e69787',{'v1': (nativeIosRecording ? (iosHybrid ? "Hybrid MP4" : "MP4") : nativeAndroidRecording ? (androidHybrid ? "Hybrid MP4" : "MP4") : (desktopHybrid ? "Hybrid MP4" : "MP4")).toString(), 'v2': (recordingPath).toString(), 'v3': (result.audioFrames ~/ 48000).toString(), 'v4': (result.videoFrames).toString(), 'v5': (result.droppedVideo).toString()}))));
      }catch(e){if(nativeIosRecording&&iosHybrid)throw StateError('Hybrid MP4録画が中断しました。保存先候補: $recordingPath（保存・再生は未確認）。$e');rethrow;
      }finally{if(mounted)setState(()=>_recordStop=null);else _recordStop=null;}
    });
  }
  LiveOutputStop? _streamStop;
  void stopLiveStream(){final stop=_streamStop;if(stop!=null&&!stop.requested)setState(stop.request);}
  Future<void> startLiveStream()async{
    if(!writable||running||!liveStreamingSupported||!youtubeSetup.ready)return;
    await guarded(()async{
      final key=youtubeSetup.keyController.text,revisionKey=youtubeSetup.revision,height=youtubeSetup.height,bitrate=youtubeSetup.bitrate;
      bool hevc=true,playTimeline=false,recordTogether=nativeIosRecording,androidHybrid=true,iosHybrid=false,desktopHybrid=true;
      var encoderMode=nativeIosRecording?LiveEncoderMode.hardware:LiveEncoderMode.automatic;
      final accepted=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,update)=>AlertDialog(
        title: Text(avsMessage822(context,'gui.b9e1534c9070caa4')),content:SizedBox(width:440,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('${height}p / 30 FPS / $bitrate kbps / AAC 48kHz'),
          if(!nativeIosRecording)DropdownButton<bool>(value:hevc,items:const [DropdownMenuItem(value:true,child:Text('HEVC / H.265')),DropdownMenuItem(value:false,child:Text('AV1'))],onChanged:(v)=>update(()=>hevc=v==true)),
          if(!nativeIosRecording)DropdownButton<LiveEncoderMode>(value:encoderMode,items: [DropdownMenuItem(value:LiveEncoderMode.automatic,child:Text(avsMessage822(context,'gui.0b6d6b7365367fba'))),DropdownMenuItem(value:LiveEncoderMode.hardware,child:Text(avsMessage822(context,'gui.bdf34a69527f0252'))),DropdownMenuItem(value:LiveEncoderMode.software,child:Text(avsMessage822(context,'gui.b38ddc181f8551ef')))],onChanged:(v)=>update(()=>encoderMode=v??LiveEncoderMode.automatic)),
          Text(nativeIosRecording?avsMessage822(context,'gui.da840559fb70a788'):nativeAndroidRecording?avsMessage822(context,'gui.ec881ff9ecaba578'):avsMessage822(context,'gui.9c7056a33eaf4527')),
          CheckboxListTile(value:playTimeline,onChanged:tick<transport.timelineEnd?(v)=>update(()=>playTimeline=v==true):null,title: Text(avsMessage822(context,'gui.64ff58b6c739b091')),subtitle: Text(avsMessage822(context,'gui.8d55dd42bd85eb7d'))),
          CheckboxListTile(value:recordTogether,onChanged:(v)=>update(()=>recordTogether=v==true),title:Text(avsFormat822(context,'format.69d315e49f489aba',{'v1': (liveRecordingFormat).toString()})),subtitle:Text(nativeIosRecording||nativeAndroidRecording?(recordTogether?avsMessage822(context,'gui.b7deda7df6fb1739'):avsMessage822(context,'gui.90464aa6ee10b340')):avsMessage822(context,'gui.5e021e38e8321fbe'))),
          if(nativeAndroidRecording&&recordTogether)SwitchListTile(value:androidHybrid,onChanged:(v)=>update(()=>androidHybrid=v),title: Text(avsMessage822(context,'gui.0edf2b56ad59df21')),subtitle: Text(avsMessage822(context,'gui.45a0144596553d11'))),
          if(!nativeIosRecording&&!nativeAndroidRecording&&recordTogether)SwitchListTile(value:desktopHybrid,onChanged:(v)=>update(()=>desktopHybrid=v),title: Text(avsMessage822(context,'gui.0edf2b56ad59df21')),subtitle: Text(avsMessage822(context,'gui.ab41ff68c3302133'))),
          if(nativeIosRecording&&recordTogether)SwitchListTile(value:iosHybrid,onChanged:(v)=>update(()=>iosHybrid=v),title: Text(avsMessage822(context,'gui.0edf2b56ad59df21')),subtitle: Text(avsMessage822(context,'gui.f67db8d7ca13ca6c'))),
          Text(nativeIosRecording||nativeAndroidRecording?avsMessage822(context,'gui.19330d4634bcb210'):avsMessage822(context,'gui.29b8a9e46c435af8')),
          Text(nativeIosRecording?avsMessage822(context,'gui.81f6242d85c09a4b'):nativeAndroidRecording?avsMessage822(context,'gui.a6a6b010be01146c'):avsMessage822(context,'gui.5707da00c12289aa')),
        ]))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.2837a02ea004d257')))])));
      if(accepted!=true||!mounted||!youtubeSetup.ready||youtubeSetup.revision!=revisionKey||youtubeSetup.height!=height||youtubeSetup.bitrate!=bitrate)return;
      File? simultaneousRecording;
      if(recordTogether&&(nativeAndroidRecording||nativeIosRecording)){
        final dir=Directory('${(await applicationDataRoot()).path}/exports');await dir.create(recursive:true);
        simultaneousRecording=File('${dir.path}/AVS-live-${DateTime.now().microsecondsSinceEpoch}.mp4');
        if(!mounted||!youtubeSetup.ready||youtubeSetup.revision!=revisionKey||youtubeSetup.height!=height||youtubeSetup.bitrate!=bitrate)return;
      }else if(recordTogether){
        final location=await getSaveLocation(suggestedName:'AVS-live-${DateTime.now().millisecondsSinceEpoch}.mp4',acceptedTypeGroups:[const XTypeGroup(label:'MP4',extensions:['mp4'],uniformTypeIdentifiers:['public.mpeg-4'])]);
        if(location==null||!mounted||!youtubeSetup.ready||youtubeSetup.revision!=revisionKey||youtubeSetup.height!=height||youtubeSetup.bitrate!=bitrate)return;
        simultaneousRecording=File(location.path);
      }
      final target=LiveStreamTarget(key:key,height:height,bitrate:bitrate,hevc:hevc);
      await transport.stopAndDrain();if(!mounted)return;
      final revision=state['revision'],at=tick,epoch=liveCaptureEpoch;
      final layers=(((state['composite_preview']??state['preview']) as List?)??[]).cast<Json>();
      final timeline=playTimeline?LiveTimelineRange(project,at,transport.timelineEnd,rate):null;
      final stop=LiveOutputStop();setState((){_streamStop=stop;if(recordTogether)_recordStop=stop;});
      final health=LiveNetworkHealth(onEvent:(event){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(switch(event){LiveNetworkEvent.retrying=>avsMessage822(context,'gui.3997fea1b4f04250'),LiveNetworkEvent.recovered=>avsMessage822(context,'gui.6e606c766ca66861'),LiveNetworkEvent.overflow=>avsMessage822(context,'gui.548d2ac1e6e49235'),LiveNetworkEvent.detached=>recordTogether?avsMessage822(context,'gui.ea9363b84c1c69cf'):avsMessage822(context,'gui.f90efb280ab9cc01')})));});
      try{
        final result=await streamLiveOutput(layers,transport.liveMonitorSnapshot(),rate,()=>mounted&&state['revision']==revision&&tick==at&&liveCaptureEpoch==epoch,target,stop:stop,timeline:timeline,encoderMode:encoderMode,simultaneousRecording:simultaneousRecording,networkHealth:health,androidHybrid:androidHybrid,iosHybrid:iosHybrid,desktopHybrid:desktopHybrid,onEncoder:(name){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(avsFormat822(context,'format.97092727dab46d1a',{'v1': (name).toString()}))));});
        if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(avsFormat822(context,'format.ef5659b0982c9d90',{'v1': (result.audioFrames~/48000).toString(), 'v2': (recordTogether?avsFormat822(context,'format.f1f86a16b0eb5dec',{'v1': ((nativeIosRecording?iosHybrid:nativeAndroidRecording?androidHybrid:desktopHybrid)?'Hybrid MP4':'MP4').toString(), 'v2': (simultaneousRecording?.path).toString()}):'').toString(), 'v3': (health.detached?avsMessage822(context,'gui.93d49e6b703301f2'):health.disrupted?avsMessage822(context,'gui.e4c0ec9ac62e60ea'):'').toString(), 'v4': (result.droppedVideo).toString()}))));
      }finally{if(mounted)setState((){_streamStop=null;if(recordTogether)_recordStop=null;});else{_streamStop=null;if(recordTogether)_recordStop=null;}}
    });
  }
  final _nijiLive607=<String,NijiLive607>{};
  Future<void> startPuppetLive607([String? existing])async{
    if(!writable||running||busy)return;
    await guarded(()async{
      final rev=state['revision'],at=tick;
      final candidates=assets.where((a)=>a['kind']=='puppet'&&a['path'] is String).toList();
      final existingAssets=existing==null?<Json>[]:assets.where((a)=>a['path']=='$liveCapturePrefix$existing').toList();final previous=existingAssets.isEmpty?null:existingAssets.first;
      if(existing!=null&&(previous==null||!nodes.any((n)=>n['asset']==previous['id'])))throw StateError('実演ソース配置がありません');
      final reference=previous?['legacy'] is Map?previous!['legacy']['puppet_model_asset607']:null;
      final available=existing==null?candidates:candidates.where((a)=>a['id']==reference).toList();
      if(available.isEmpty)throw StateError('素材プールに元のINX / INPモデルがありません');
      final model=existing!=null?available.first:await showDialog<Json>(context:context,builder:(ctx)=>SimpleDialog(title: Text(avsMessage822(context,'gui.74ea1d8da2c32438')),children:[for(final a in available)SimpleDialogOption(onPressed:()=>Navigator.pop(ctx,a),child:Text('${a['name']}')),SimpleDialogOption(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e')))]));
      if(model==null||!mounted)return;
      if(state['revision']!=rev||tick!=at)throw StateError('実演配置先が変更されました');
      final id=existing??newCaptureId(),source=await NijiLive607.open(model['path'] as String);
      try{
        if(!mounted||state['revision']!=rev||tick!=at)throw StateError('実演配置先が変更されました');
        _nijiLive607[id]=source;
        await capture.startGenerated607(id,source.frame,(){if(identical(_nijiLive607[id],source))_nijiLive607.remove(id);source.close();});
        if(!mounted||state['revision']!=rev||tick!=at)throw StateError('実演配置先が変更されました');
        if(existing==null)execute({'op':'add_puppet_live_source607','name':'2D実演: ${model['name']}','source_id':id,'model_asset':model['id'],'start':at,'expected_revision':rev});
      }catch(_){capture.stop(id);_nijiLive607.remove(id);source.close();rethrow;}
    });
  }
  void controlPuppetLive607(String id){final source=_nijiLive607[id];if(source!=null&&!source.closed)unawaited(showNijiLiveControls607(context,source));}
  Widget liveDock()=>MediaSourceDock(nodes:nodes,lanes:lanes,assets:assets,selection:selection,
    writable:writable,revision:state['revision'] as int,rate:rate,onAdd:addMediaSource,onCommand:command,
    onSelect:(id)=>select(id,false),peakFor:lanePeak,onAddFromPool:addPoolMediaSource,capture:capture,onCaptureStart:startScreenCapture,onWebStart:startWebSource,onPuppetStart:startPuppetLive607,onPuppetControl:controlPuppetLive607,monitoring:transport.monitoring,onMonitor:transport.monitoring||transport.monitorAvailable?transport.toggleMonitor:null,youtubeSetup:youtubeSetup,onOutputProbe:testLiveOutput,onRecord:liveRecordingSupported?recordLiveHybrid:null,onRecoverRecording:nativeAndroidRecording?recoverLiveRecording:null,recording:_recordStop!=null,recordStopping:_recordStop?.requested==true,onRecordStop:stopLiveHybrid,onStream:liveStreamingSupported?startLiveStream:null,onStreamStop:stopLiveStream,streaming:_streamStop!=null,streamStopping:_streamStop?.requested==true,repeatPreview:repeatPreview,onRepeatChanged:writable&&!running?transport.setRepeat:null,playing:running,onPlayback:writable?togglePlayback:null);
  Widget inputDock()=>MediaSourceDock(nodes:nodes,lanes:lanes,assets:assets,selection:selection,
    writable:writable,revision:state['revision'] as int,rate:rate,onAdd:addMediaSource,onCommand:command,
    onSelect:(id)=>select(id,false),peakFor:lanePeak,onAddFromPool:addPoolMediaSource,capture:capture,onCaptureStart:startScreenCapture,onWebStart:startWebSource,onPuppetStart:startPuppetLive607,onPuppetControl:controlPuppetLive607,monitoring:transport.monitoring,onMonitor:transport.monitoring||transport.monitorAvailable?transport.toggleMonitor:null,
    repeatPreview:repeatPreview,onRepeatChanged:writable&&!running?transport.setRepeat:null,playing:running,onPlayback:writable?togglePlayback:null);
  final _rollChrome=<String,PianoRollChrome>{};
  final _previewChrome590=<String,PlayViewChrome590>{};
  PlayViewChrome590 previewChrome590(String name)=>_previewChrome590.putIfAbsent('${preset}:$name',()=>PlayViewChrome590());
  PianoRollChrome get rollChrome=>_rollChrome.putIfAbsent(preset,()=>PianoRollChrome());
  Widget? dockHeader(String name)=>name=='プレイビュー'?previewChrome590(name).header():name=='ミキサー'?const MusicMixerToolbar584():name=='ピアノロール・歌唱'?rollChrome.header():!isWideDock(name)?null:name=='音楽トランスポート'?const MusicTransportToolbar():timelineToolbar(name);
  Widget dockContent(String name)=>KeyedSubtree(key:dockContentKeys.obtain(preset,name,()=>GlobalKey()),child:name=='画像キャンバス'?Column(children:[PhotoCraftChrome(onSave:save),Expanded(child:_dockBody(name))]):_dockBody(name));
  late final DockHost dockHost=DockHost({
    DockRole.timeline:timeline,DockRole.hierarchy:(_)=>focusedHierarchy(),
    DockRole.preview:preview,
    DockRole.vector:(_)=>vectorDock(),
    DockRole.exportOutput:(_)=>exportDock(),DockRole.live:(_)=>liveDock(),DockRole.input:(_)=>inputDock(),
    DockRole.externalRelay:externalRelayDock,
  });
  Widget _dockBody(String name)=>name=='ピアノロール・歌唱'?PianoRollDock(key:rollChrome.key,chrome:rollChrome):dockHost.build(name,externalManifests.keys);
  Widget externalRelayDock(String id)=>ExternalRelayDock(id:id,manifest:externalManifests[id]!);
  List<Widget> projectActions(BuildContext context){
    if(_streamStop!=null)return [FilledButton.tonalIcon(onPressed:_streamStop!.requested?null:stopLiveStream,icon:const Icon(Icons.stop_circle),label:Text(_streamStop!.requested?avsMessage822(context,'gui.df7201e8c5b653bf'):(_recordStop!=null?avsMessage822(context,'gui.69bdc594fddcccd7'):avsMessage822(context,'gui.0be1eb4bf5ef0ec1'))))];
    if(_recordStop!=null)return [FilledButton.tonalIcon(onPressed:_recordStop!.requested?null:stopLiveHybrid,icon:const Icon(Icons.stop_circle),label:Text(_recordStop!.requested?avsMessage822(context,'gui.cb89f68676f8b936'):avsMessage822(context,'gui.c166a66de01876e9')))];
    if(MediaQuery.sizeOf(context).width<1300){return [if(MediaQuery.sizeOf(context).width>=500)SizedBox(width:100,child:TextButton(onPressed:busy||project['read_only']==true?null:renameProject,child:Text(projectName,maxLines:1,overflow:TextOverflow.ellipsis))),icon(Icons.folder_open_outlined,'プロジェクトを開く',busy?null:load),PopupMenuButton<String>(tooltip:avsText822(context,'プロジェクト操作'),onSelected:(v){switch(v){case 'new':newProject();break;case 'rename':renameProject();break;case 'undo':command({'op':'undo'});break;case 'redo':command({'op':'redo'});break;case 'save':save();break;case 'layout_save':saveLayout();break;case 'layout_load':loadLayout();break;case 'load':load();break;case 'legacy':importLegacy();break;}},itemBuilder:(_)=>[
      PopupMenuItem(value:'new',enabled:!busy,child:Text(avsText822(context,'新規'))),
      PopupMenuItem(value:'rename',enabled:!busy&&project['read_only']!=true,child:Text(projectName)),
      PopupMenuItem(value:'undo',enabled:state['can_undo']==true,child:const Text('Undo')),
      PopupMenuItem(value:'redo',enabled:state['can_redo']==true,child:const Text('Redo')),
      PopupMenuItem(value:'save',enabled:!busy,child:Text(avsText822(context,'Next保存'))),
      PopupMenuItem(value:'layout_save',enabled:!busy,child:Text(avsText822(context,'ドック配置保存'))),
      PopupMenuItem(value:'layout_load',enabled:!busy,child:Text(avsText822(context,'保存したドック配置を復元'))),
      PopupMenuItem(value:'load',enabled:!busy,child:Text(avsText822(context,'Nextプロジェクトを開く'))),
      PopupMenuItem(value:'legacy',enabled:!busy,child:Text(avsText822(context,'Foundation読取専用インポート'))),
    ])];}
    return [SizedBox(width:142,child:TextButton(onPressed:busy||project['read_only']==true?null:renameProject,child:Text(projectName,maxLines:1,overflow:TextOverflow.ellipsis))),icon(Icons.note_add_outlined,'新規',busy?null:newProject),icon(Icons.folder_open_outlined,'プロジェクトを開く',busy?null:load),icon(Icons.undo,'Undo',state['can_undo']==true?()=>command({'op':'undo'}):null),icon(Icons.redo,'Redo',state['can_redo']==true?()=>command({'op':'redo'}):null),icon(Icons.save_outlined,'Next保存',busy?null:save),icon(Icons.dashboard_customize_outlined,'ドック配置保存',busy?null:saveLayout),icon(Icons.restore,'保存したドック配置を復元',busy?null:loadLayout),PopupMenuButton<String>(onSelected:(s){if(s=='load'){load();}else{importLegacy();}},itemBuilder:(_)=>[PopupMenuItem(value:'load',child:Text(avsText822(context,'Nextプロジェクトを開く'))),PopupMenuItem(value:'legacy',child:Text(avsText822(context,'Foundation読取専用インポート')))])];
  }
  void showDock(String name){
    if(retiredDocks.contains(name)||dockRegistration(name,externalManifests.keys)==null)return;
    final workspace=preset;
    layoutChange((){
      revealedDock=name;
      if(!layouts[workspace]!.contains(name)){
        final list=layouts[workspace]!;
        if(name=='JIZURA'&&!list.contains('JIZURA 演出')){
          final at=list.indexOf('プレイビュー');
          if(at<0){list.addAll(['JIZURA','プレイビュー','JIZURA 演出']);}
          else{list.insert(at,'JIZURA');list.insert(at+2,'JIZURA 演出');}
        }else{list.add(name);}
      }
      final i=floating.indexWhere((f)=>f.name==name);
      if(i>=0){if(i!=floating.length-1)floating.add(floating.removeAt(i));}
      else if(splitLayouts.containsKey(workspace)){
        splitLayouts[workspace]=DockNode.sync(splitLayouts[workspace],docked)?.activate(name);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_)async{
      if(!mounted||preset!=workspace||!layouts[workspace]!.contains(name))return;
      if(floating.any((f)=>f.name==name)){dockLayerKey.currentState?.activateDock(name);return;}
      if(!mounted||preset!=workspace||!layouts[workspace]!.contains(name))return;
      if(mounted&&preset==workspace&&layouts[workspace]!.contains(name))dockLayerKey.currentState?.activateDock(name);
    });
  }
  void hideDock(String name){layoutChange((){layouts[preset]!.remove(name);floating.removeWhere((f)=>f.name==name);if(splitLayouts.containsKey(preset))splitLayouts[preset]=DockNode.sync(splitLayouts[preset],docked);});}
  Future<void> showDockCatalog() async {
    final workspace=preset;
    await showDockCatalog819(context,external:externalManifests.keys,dockTitle:dockTitle,
      isPlaced:(name)=>layouts[workspace]?.contains(name)==true,
      showDock:(name){if(preset==workspace)showDock(name);},
      hideDock:(name){if(preset==workspace)hideDock(name);},
      loadDock:busy?null:loadDock);
  }

  @override Widget build(BuildContext context){if(session==null)return Scaffold(appBar:AppBar(title: Text(avsMessage822(context,'gui.9a6f1e0ffe50c96c'))),body:Padding(padding:const EdgeInsets.all(16),child:SelectableText(avsDiagnostic822(context,error))));if(!profileReady)return const Scaffold(body:Center(child:CircularProgressIndicator()));scheduleModelingStartup();return DockServices(planMultiDigestCues920:planMultiDigestCues920,previewMultiDigest920:previewMultiDigest920,applyMultiDigest920:applyMultiDigest920,previewMultiDigestCaptions921:previewMultiDigestCaptions921,applyMultiDigestCaptions921:applyMultiDigestCaptions921,previewMultiDigestChapters922:previewMultiDigestChapters922,applyMultiDigestChapters922:applyMultiDigestChapters922,checkDigestHeadings916:checkDigestHeadings916,applyHighlightHeadings916:applyHighlightHeadings916,applyDigestNarrationHeadings916:applyDigestNarrationHeadings916,checkDigestChapters915:checkDigestChapters915,applyDigestNarrationChapters915:applyDigestNarrationChapters915,applyHighlightCaptionBatchChapters915:applyHighlightCaptionBatchChapters915,draftDigestNarration914:draftDigestNarration914,prepareDigestNarration913:prepareDigestNarration913,applyDigestNarration913:applyDigestNarration913,discardDigestNarration913:discardDigestNarration913,transcriptHighlightCaptionBatchPreview912:(id,cues,style)=>session!.transcriptHighlightCaptionBatchPreview912(id,cues,style.name),applyHighlightCaptionBatch912:applyHighlightCaptionBatch912,transcriptHighlightBatchPreview911:session!.transcriptHighlightBatchPreview911,transcriptHighlightExtractPreview910:session!.transcriptHighlightExtractPreview910,transcriptHighlightPlan909:session!.transcriptHighlightPlan909,planInnerSilence906:session!.planInnerSilence906,planEdgeSilence905:session!.planEdgeSilence905,applyEditBatch902:applyEditBatch902,narrationFolder901:timelineFolder('タイムライン'),applyNarration901:applyNarration901,caption900:caption900,deckPlan560:session!.deckPlan560,subtitlePlan827:session!.subtitlePlan827,jizuraDraft829:jizuraDraft829,jizuraPlaced830:layouts[preset]?.any((v)=>v=='JIZURA'||v=='JIZURA 演出')==true,createInstrument:(instrument)=>createInstrumentMidi(instrument),openDock:showDock,speech:speech,ai:ai,registerReference:registerReference,registerGenerated:registerGenerated,registerGeneratedVideo443:registerGeneratedVideo443,registerGeneratedAudio470:registerGeneratedAudio470,registerGeneratedMusic463:registerGeneratedMusic463,acceptMedia:acceptMedia,acceptVision:acceptVision,generateSpeech:generateSpeech,modeling:ModelingBindings(sceneTree:(auxiliary)=>tree(scope:sceneFolder,kind:'scene',compact:true,auxiliary:auxiliary),save:saveModelingPlacement,saveNomad:(doc,id,folder,rev,path)=>saveModelingPlacement(doc,id,folder,rev,path,guardCursor:true),createPrimitive:createModelingPrimitive,create:()=>editMesh(create:true),importObj:importObj,importGltf:importGltf,export:(id,format){if(format=='OBJ'){exportMeshObj(placement:id);}else{exportMeshGlb(binary:format=='GLB',placement:id);}}),puppet:PuppetBindings(puppetControls,(bytes,id,folder,revision,path)=>savePuppetPlacement(bytes,id,folder,revision,path),create:createPuppetPlacement606,importPsd617:importPuppetPsd617,append:(bytes,id,folder,revision,path)=>savePuppetPlacement(bytes,id,folder,revision,path,appendTexture:true)),raster:RasterDockBindings(controls:rasterControls,activeId:imageLayerId,chooseFolder:()=>chooseFolder('image'),newDocument:newPhotoDocument,openDocument:openPhotoDocument,exportPsd:exportPhotoPsd,exportFlat929:exportPhotoFlat929,graphic930:editPhotoGraphicLayer930,subject930:selectPhotoSubject930,smartAction:photoSmartAction,addLayer:addImageCanvasLayer,addGradientLayer:addPhotoGradientLayer,saveLayer:saveImageCanvasLayer,pasteLayer:pastePhotoLayer,cropDocument:cropPhotoDocument,mergeLayers:mergePhotoLayers,saveEffect:(png,id,folder,rev,path,recipe)=>saveImageCanvasLayer(png,id,folder,rev,path,photoEffect:recipe),saveComposite:saveCompositePaint),poolActions:PoolActions(importGeneratedOutput510:bindGeneratedOutput510(),importFiles:addAsset,interpolateVideo468:interpolateVideo468,pendingImport:pendingMediaImport,importActive:poolImport454!=null,importPhase:pendingImportPhase454,importProgress456:pendingImportProgress456,cancelImport:poolImport454!=null&&poolImport454!.cancelled==false&&pendingMediaImport!=null&&!busy?cancelPoolImport454:null,repairMedia:repairMedia,repairAllMedia:repairAllMedia,importCompactAudio:importCompactAudio,importFolder:importFolderAsset,view:poolView,changeView:changePoolView,renameFolder:renameFolderAsset,exportFolder:exportFolderAsset,place:(data){final request=projectTransfer.autoPlaceCommand(data,timelineFolder('タイムライン'),tick);if(request!=null&&writable)command(request);}),registerExternalDock:loadDock,jobs:productionJobs,transport:transport,transfers:projectTransfer,focus:session!.focus,changeFolderFocus:(consumer,id){var ok=false;setState((){ok=session!.focus.setFolder(consumer,id);if(ok&&consumer=='image'){imageLayerId=id!=null&&selection.length==1&&folderImageLayers(id).any((l)=>l['id']==selection.single)?selection.single:null;}});return ok;},snapshot:state,selectedAssetId:assetId,busy:busy,execute:execute,command:command,select:select,selectAsset:(id){execute({'op':'select','ids':<String>[]});setState(()=>assetId=id);},child:VocalQueue586(child:JizuraLive835(child:Scaffold(body:Focus(focusNode:_transportFocus941,autofocus:true,onKeyEvent:handleWorkspaceKey,child:SafeArea(child:Column(children:[ExpressiveWorkspaceTabs(names:presets,selected:preset,onReorder:reorderWorkspace,leading:projectActions(context),addAction:workspaceMenu(),onSelected:(p)=>layoutChange((){preset=p;gesture=null;}),actions:[if(capture.anyActive)IconButton(tooltip:avsText822(context,'画面キャプチャーをすべて停止'),color:Theme.of(context).colorScheme.error,icon:const Icon(Icons.stop_circle_outlined),onPressed:()=>capture.stopAll()),if(widget.onSettings!=null)IconButton(tooltip:avsText822(context,'設定'),icon:const Icon(Icons.settings_outlined),onPressed:()=>widget.onSettings!(context,productionJobs)),IconButton(tooltip:avsText822(context,'自由分割'),isSelected:splitLayouts.containsKey(preset)&&!inactiveSplits.contains(preset),icon:const Icon(Icons.space_dashboard_outlined),selectedIcon:const Icon(Icons.space_dashboard),onPressed:floating.isNotEmpty?null:()=>layoutChange((){final v=!(splitLayouts.containsKey(preset)&&!inactiveSplits.contains(preset));if(v){splitLayouts.putIfAbsent(preset,()=>DockNode.fromGrid(docked,columns,MediaQuery.sizeOf(context).width,dockHeight,dockSizes[preset]??const {},dockWidths[preset]??const {}));inactiveSplits.remove(preset);}else{inactiveSplits.add(preset);}})),IconButton(tooltip:avsText822(context,'ドック一覧'),icon:const Icon(Icons.widgets_outlined),onPressed:showDockCatalog)]),if(error.isNotEmpty)MaterialBanner(content:Text(avsDiagnostic822(context,error),maxLines:3,overflow:TextOverflow.ellipsis),actions:[TextButton(onPressed:()=>setState(()=>error=''),child: Text(avsMessage822(context,'gui.603bc62f3f34e958')))]),if(project['read_only']==true) Text(avsMessage822(context,'gui.b86c9a36b4a326aa')),Expanded(child:LayoutBuilder(builder:(ctx,c){final free=splitLayouts.containsKey(preset)&&!inactiveSplits.contains(preset);
      final original=free?DockNode.sync(splitLayouts[preset],docked):DockNode.fromGrid(docked,columns,c.maxWidth,dockHeight,dockSizes[preset]??const {},dockWidths[preset]??const {});
      final tree=original==null?null:fitDockTree(original,Size(c.maxWidth,c.maxHeight),preferred:revealedDock);
      final base=DockTreeView(root:tree,onChanged:(root)=>layoutChange((){revealedDock=null;splitLayouts[preset]=root;inactiveSplits.remove(preset);}),buildDock:dockContent,buildHeader:dockHeader,onHide:hideDock,onDetach:(name)=>detachDock(name,sourceTree:tree),onFreeDrop:(name,point)=>placeDockAt(name,point,tree),floatingNames:floating.map((f)=>f.name).toList(),onFloatingDock:redock);
      final workspace=FloatingDockLayer(key:dockLayerKey,titles:externalDockTitles,cards:List.of(floating),base:base,buildDock:dockContent,buildHeader:dockHeader,docked:docked,onRaise:raiseDock,onRect:updateDockRect,onDock:redock,onHide:hideDock);return workspace;}))])))))));}
}


class _MeshMotionExportDialog863 extends StatefulWidget{
  const _MeshMotionExportDialog863(this.doc,this.binary,this.start,this.end,this.nla);
  final MeshDocument doc;final bool binary,nla;final int start,end;
  @override State<_MeshMotionExportDialog863> createState()=>_MeshMotionExportDialogState863();
}
class _MeshMotionExportDialogState863 extends State<_MeshMotionExportDialog863>{
  late final a=TextEditingController(text:(widget.start/1000000).toStringAsFixed(6)),
    b=TextEditingController(text:(widget.end.clamp(1,86400000000)/1000000).toStringAsFixed(6)),
    name=TextEditingController(text:widget.nla?'AVS NLA':widget.doc.skin?.strip859?.name??'AVS Motion');
  int fps=30;
  String? error;
  @override void dispose(){a.dispose();b.dispose();name.dispose();super.dispose();}
  int? time(String s){
    final v=double.tryParse(s.trim());
    return v!=null&&v.isFinite&&v>=0&&v<=86400?(v*1000000).round():null;
  }
  @override Widget build(BuildContext context){
    final format=widget.binary?'GLB':'glTF';
    return AlertDialog(scrollable:true,title:Text(avsFormat822(context,'format.dd582fbeefc55562',{'v1': (format).toString()})),content:SizedBox(width:430,
      child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(widget.nla?avsMessage822(context,'gui.c05e3d0073c7b820'):avsMessage822(context,'gui.af0ebbbe0b18427d')),
        TextField(controller:name,maxLength:120,decoration: InputDecoration(labelText:avsMessage822(context,'gui.d7ab261c4a62f85c'))),
        for(final (c,label) in [(a,avsText822(context,'素材の開始秒')),(b,avsText822(context,'素材の終了秒'))])
          TextField(controller:c,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:InputDecoration(labelText:label)),
        DropdownButtonFormField<int>(initialValue:fps,decoration: InputDecoration(labelText:avsMessage822(context,'gui.44bda3c7ba31d380')),
          items:[for(final v in MeshMotionGltf863.rates)DropdownMenuItem(value:v,child:Text('$v fps'))],
          onChanged:(v){if(v!=null)setState(()=>fps=v);}),
        if(error!=null)Text(avsDiagnostic822(context,error!)),
      ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),
        FilledButton(onPressed:(){
          final start=time(a.text),end=time(b.text);
          if(start==null||end==null||end<=start||end-start>MeshMotionGltf863.maxSeconds*1000000||name.text.trim().isEmpty){
            setState(()=>error='0秒以上、開始より後で最大300秒の区間と名前を指定してください');return;}
          Navigator.pop(context,MeshMotionGltf863(start,end,fps,name:name.text.trim()));
        },child: Text(avsMessage822(context,'gui.0e72903d705f4dac')))]);
  }
}

class _CancelActionImport866 implements Exception { const _CancelActionImport866(); }
