import 'generation_analysis.dart';
import 'music_generation463.dart';
import 'core.dart';

enum TransferReferenceKind { asset, folderAsset, placement }
/// A drag carries identity and the project revision, never a second project.
abstract class DockTransferReference {
  const DockTransferReference(this.id,this.revision,this.referenceKind);
  final String id;
  final int revision;
  final TransferReferenceKind referenceKind;
  bool validIn(Json state){
    if(id.trim().isEmpty||state['revision']!=revision)return false;
    final project=state['project'];if(project is! Map)return false;
    final key=switch(referenceKind){TransferReferenceKind.asset=>'assets',TransferReferenceKind.folderAsset=>'folder_assets',TransferReferenceKind.placement=>'nodes'};
    final items=project[key];return items is List&&items.any((v)=>v is Map&&v['id']==id);
  }
}
class PoolAssetDrag extends DockTransferReference {const PoolAssetDrag(String id,int revision):super(id,revision,TransferReferenceKind.asset);}
class FolderAssetDrag extends DockTransferReference {const FolderAssetDrag(String id,int revision):super(id,revision,TransferReferenceKind.folderAsset);}
class HierarchyDrag extends DockTransferReference {const HierarchyDrag(String id,int revision):super(id,revision,TransferReferenceKind.placement);}
class FolderTransferDrag extends HierarchyDrag {const FolderTransferDrag(super.id,super.revision);}

/// Legacy DockTransferRules: a whole-asset inbox must never silently drop
/// placement/range/node context. Core remains the final permission authority.
bool acceptsWholeAsset(Json manifest,Json? asset,{bool hasRange=false,bool hasClips=false,bool hasNode=false,bool hasPlacement=false}){
  if(asset==null||hasRange||hasClips||hasNode||hasPlacement)return false;
  final id=asset['id'],kind=asset['kind'],inputs=manifest['inputs'],permissions=manifest['permissions'];
  return id is String&&id.trim().isNotEmpty&&kind is String&&inputs is List&&permissions is List&&permissions.contains('asset.read')&&inputs.any((v)=>v is String&&v.toLowerCase()==kind.toLowerCase());
}

/// A palette item is a creation request, not an existing asset ID or dock drag.
class InstrumentDrag {
  const InstrumentDrag(this.name,{this.program,this.voice,this.drum=false});
  final String name;final int? program;final String? voice;final bool drum;
}

class GeneratedImageDrag435 {const GeneratedImageDrag435(this.image,this.revision,this.generation);final GeneratedImage image;final int revision,generation;}

class GeneratedAudioDrag470 {const GeneratedAudioDrag470(this.audio,this.revision,this.generation);final GeneratedAudio470 audio;final int revision,generation;}

class GeneratedVideoDrag443 {const GeneratedVideoDrag443(this.video,this.revision,this.generation);final GeneratedVideo443 video;final int revision,generation;}

class GeneratedMusicDrag463 {const GeneratedMusicDrag463(this.music,this.revision,this.generation,{this.split465=false});final GeneratedMusic463 music;final int revision,generation;final bool split465;}
