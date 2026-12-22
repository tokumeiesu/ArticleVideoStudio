import 'package:flutter/widgets.dart';
import 'core.dart';
import 'workspace_profile.dart';
class PoolActions {
 const PoolActions({required this.importFiles,required this.importCompactAudio,required this.importFolder,required this.view,required this.changeView,required this.renameFolder,required this.exportFolder,required this.place,this.repairMedia,this.repairAllMedia,this.pendingImport,this.importActive=false,this.importPhase='',this.importProgress456,this.cancelImport,this.interpolateVideo468,this.importGeneratedOutput510});
 final Future<void> Function(String,int)? importGeneratedOutput510;
 final VoidCallback importFiles,importFolder,importCompactAudio;
 final PoolViewSettings view;
 final ValueChanged<PoolViewSettings> changeView;
 final void Function(Json,int) renameFolder;
 final ValueChanged<Json> exportFolder;
 final void Function(Object) place;
 final ValueChanged<Json>? repairMedia;
 final VoidCallback? repairAllMedia;
 final String? pendingImport;
 final bool importActive;
 final String importPhase;
 final double? importProgress456;
 final VoidCallback? cancelImport;
 final void Function(Json,int)? interpolateVideo468;
}
