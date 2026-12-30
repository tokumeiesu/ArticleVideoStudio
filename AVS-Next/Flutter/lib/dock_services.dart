import 'subtitles436.dart' show SubtitleStyle827;
import 'edit_batch902.dart';
import 'narration_plan901.dart';
import 'caption_flow900.dart';
import 'jizura_preview829.dart';
import 'package:flutter/widgets.dart';
import 'core.dart';
import 'speech_production.dart';
import 'ai_production.dart';
import 'reference_media.dart';
import 'generation_analysis.dart';
import 'music_generation463.dart';
import 'production_jobs.dart';
import 'project_transport.dart';
import 'project_transfer.dart';
import 'project_edits.dart';
import 'dock_transfer.dart';
import 'project_focus.dart';
import 'pool_actions.dart';
import 'raster_bindings.dart';
import 'puppet_bindings.dart';
import 'modeling_docks.dart' show ModelingBindings;

/// Stable action destinations for cross-dock navigation. Legacy registry keys
/// are mapped here only so existing saved workspaces retain their IDs.
enum DockDestination {
  captionPresets('caption_presets900'),
  playView('プレイビュー');
  const DockDestination(this.registryKey);
  final String registryKey;
}

/// The common project-facing port for independent migrated dock widgets.
/// No workspace name, dock layout, OS handle or private editing clock here.
class DockServices extends InheritedWidget {
  void openDestination(DockDestination destination)=>openDock?.call(destination.registryKey);
  DockServices({super.key,this.planMultiDigestCues920,this.previewMultiDigest920,this.applyMultiDigest920,this.previewMultiDigestCaptions921,this.applyMultiDigestCaptions921,this.previewMultiDigestChapters922,this.applyMultiDigestChapters922,this.checkDigestHeadings916,this.applyHighlightHeadings916,this.applyDigestNarrationHeadings916,this.checkDigestChapters915,this.applyDigestNarrationChapters915,this.applyHighlightCaptionBatchChapters915,this.draftDigestNarration914,this.prepareDigestNarration913,this.applyDigestNarration913,this.discardDigestNarration913,this.transcriptHighlightCaptionBatchPreview912,this.applyHighlightCaptionBatch912,this.transcriptHighlightBatchPreview911,this.transcriptHighlightExtractPreview910,this.transcriptHighlightPlan909,this.planInnerSilence906,this.planEdgeSilence905,this.applyEditBatch902,this.narrationFolder901,this.applyNarration901,this.caption900,this.deckPlan560,this.subtitlePlan827,this.jizuraDraft829,this.jizuraPlaced830=false,this.createInstrument,this.poolActions,this.openDock,this.speech,this.ai,this.registerReference,this.registerGenerated,this.registerGeneratedVideo443,this.registerGeneratedAudio470,this.registerGeneratedMusic463,this.acceptMedia,this.acceptVision,this.generateSpeech,this.raster,this.puppet,this.modeling,required this.registerExternalDock,required this.jobs,required this.transport,required this.transfers,required this.focus,required this.changeFolderFocus,required this.snapshot,required this.selectedAssetId,required this.busy,required this.selectAsset,required this.execute,required this.command,required this.select,required super.child}):focusGeneration=focus.generation,playing=transport.running,repeat=transport.repeat,meterSnapshot=transport.meters,mainInsertIdentity=transport.mainPreviewInsert,laneInsertIdentity=transport.lanePreviewInserts,busInsertIdentity=transport.busPreviewInserts,timelineInstrumentIdentity=transport.timelineInstruments;
  final Future<String> Function(List<String>)? draftDigestNarration914;
  final void Function(List<Json>,Json)? checkDigestChapters915;
  final Future<void> Function(Json,List<Json>)? applyDigestNarrationChapters915;
  final Future<void> Function(String,List<String>,Json,int,int,SubtitleStyle827,List<Json>)? applyHighlightCaptionBatchChapters915;
  final void Function(List<Json>,Json,bool)? checkDigestHeadings916;
  final Future<void> Function(String,List<String>,Json,Json?,int,int,SubtitleStyle827,List<Json>,bool)? applyHighlightHeadings916;
  final Future<void> Function(Json,SubtitleStyle827,List<Json>,bool)? applyDigestNarrationHeadings916;
  final Json Function(List<String>)? planMultiDigestCues920;
  final Json Function(List<Json>)? previewMultiDigest920;
  final Json Function(List<Json>,Json,int,int)? applyMultiDigest920;
  final Json Function(List<Json>,SubtitleStyle827)? previewMultiDigestCaptions921;
  final Future<void> Function(List<Json>,Json,int,int,SubtitleStyle827)? applyMultiDigestCaptions921;
  final Json Function(List<Json>,List<Json>,SubtitleStyle827?)? previewMultiDigestChapters922;
  final Future<void> Function(List<Json>,List<Json>,Json,int,int,SubtitleStyle827?)? applyMultiDigestChapters922;
  final CaptionDraft900? caption900;
  final String? narrationFolder901;
  final Json Function(String)? planEdgeSilence905;
  final Future<Json> Function(String,List<String>,bool,SubtitleStyle827,String,NarrationVoice901,int,int)? prepareDigestNarration913;
  final Future<void> Function(Json)? applyDigestNarration913;
  final Future<void> Function(Json)? discardDigestNarration913;
  final Json Function(String,List<String>,SubtitleStyle827)? transcriptHighlightCaptionBatchPreview912;
  final Future<void> Function(String,List<String>,Json,int,int,SubtitleStyle827)? applyHighlightCaptionBatch912;
  final Json Function(String,List<String>)? transcriptHighlightBatchPreview911;
  final Json Function(String,String)? transcriptHighlightExtractPreview910;
  final Json Function(String)? transcriptHighlightPlan909;
  final Json Function(String)? planInnerSilence906;
  final Future<void> Function(EditBatch902,NarrationVoice901?)? applyEditBatch902;
  final Future<void> Function(NarrationDraft901,NarrationVoice901)? applyNarration901;
  final List<Json> Function(int)? deckPlan560;
  final List<Json> Function(String)? subtitlePlan827;
  final JizuraDraft829? jizuraDraft829;
  final bool jizuraPlaced830;
  final Object? timelineInstrumentIdentity;
  final ValueChanged<InstrumentDrag>? createInstrument;
  final PoolActions? poolActions;
  final SpeechProduction? speech;
  final AiProduction? ai;
  final Future<void> Function(ReferencePreview,int,int)? registerReference;
  final Future<void> Function(GeneratedImage,int,int)? registerGenerated;
  final Future<void> Function(GeneratedAudio470,int,int)? registerGeneratedAudio470;
  final Future<void> Function(GeneratedVideo443,int,int)? registerGeneratedVideo443;
  final Future<void> Function(GeneratedMusic463,int,int,{required bool split465})? registerGeneratedMusic463;
  final Future<void> Function(MediaAnalysisProposal,int)? acceptMedia;
  final Future<void> Function(VisionProposal,int)? acceptVision;
  final VoidCallback? generateSpeech;
  final RasterDockBindings? raster;
  final PuppetBindings? puppet;
  final ModelingBindings? modeling;
  final ValueChanged<String>? openDock;
  final VoidCallback registerExternalDock;
  final ProjectFocus focus;
  final bool Function(String,String?) changeFolderFocus;
  final int focusGeneration;
  String? folderFocus(String consumer)=>focus.folder(consumer);
  final ProductionJobs jobs;
  final ProjectTransport transport;
  final ProjectTransfer transfers;
  bool get writable=>!busy&&project['read_only']!=true;
  void commitTransform(String id,int revision,Json transform,{bool worldSpace=false})=>command(ProjectEdits.transformCommand(id,revision,transform,worldSpace:worldSpace));
  void drop(Object data,String lane,String? scope,int tick){if(!writable)return;final request=transfers.dropCommand(data,lane,scope,tick);if(request!=null)command(request);}
  void captureFolder(HierarchyDrag drag){if(!writable)return;final request=transfers.captureCommand(drag);if(request!=null)command(request);}
  void reparent(HierarchyDrag drag,String? parent){if(!writable)return;final request=transfers.reparentCommand(drag,parent);if(request!=null)command(request);}
  final bool playing,repeat;
  final Json meterSnapshot;
  final Object? mainInsertIdentity,laneInsertIdentity,busInsertIdentity;
  final Json snapshot;
  final String? selectedAssetId;
  final bool busy;
  final void Function(String) selectAsset;
  Json get project=>(snapshot['project'] as Json?)??{};
  List<Json> items(String key)=>((project[key] as List?)??[]).cast<Json>();
  final Json Function(Json) execute;
  final void Function(Json) command;
  final void Function(String,bool) select;
  static DockServices of(BuildContext context)=>context.dependOnInheritedWidgetOfExactType<DockServices>()!;
  @override bool updateShouldNotify(DockServices oldWidget)=>jizuraPlaced830!=oldWidget.jizuraPlaced830||!identical(modeling,oldWidget.modeling)||!identical(raster,oldWidget.raster)||!identical(poolActions,oldWidget.poolActions)||focusGeneration!=oldWidget.focusGeneration||!identical(focus,oldWidget.focus)||!identical(snapshot,oldWidget.snapshot)||!identical(jobs,oldWidget.jobs)||selectedAssetId!=oldWidget.selectedAssetId||busy!=oldWidget.busy||!identical(transport,oldWidget.transport)||!identical(meterSnapshot,oldWidget.meterSnapshot)||!identical(mainInsertIdentity,oldWidget.mainInsertIdentity)||!identical(laneInsertIdentity,oldWidget.laneInsertIdentity)||!identical(busInsertIdentity,oldWidget.busInsertIdentity)||!identical(timelineInstrumentIdentity,oldWidget.timelineInstrumentIdentity)||playing!=oldWidget.playing||repeat!=oldWidget.repeat;
}
