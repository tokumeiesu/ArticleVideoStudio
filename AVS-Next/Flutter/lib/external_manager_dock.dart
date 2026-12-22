import 'package:flutter/material.dart';
import 'core.dart';
import 'dock_services.dart';
import 'dock_transfer.dart';

Widget buildExternalManagerDock(String placement)=>const ExternalManagerDock();

/// Existing manager view, compiled into the common registry. No shell state,
/// workspace name or native handle. The shell retains its file-picker action.
class ExternalManagerDock extends StatelessWidget {
  const ExternalManagerDock({super.key});
  @override Widget build(BuildContext context){
    final services=DockServices.of(context);
    final reg=(services.snapshot['docks'] as Json?)??{};
    final manifests=((reg['manifests'] as List?)??[]).cast<Json>();
    Json? selected;
    for(final asset in services.items('assets')){
      if(asset['id']==services.selectedAssetId){selected=asset;break;}
    }
    return Column(children:[
      TextButton.icon(onPressed:services.busy?null:services.registerExternalDock,icon:const Icon(Icons.extension),label:const Text('外部JSON登録')),
      Expanded(child:ListView(children:[for(final manifest in manifests)
        ListTile(dense:true,title:Text(manifest['title'] as String),
          subtitle:Text('${manifest['id']}\n受信: ${(reg['inbox']?[manifest['id']] as List?)?.length??0}'),
          trailing:manifest['id']=='avs.pool'?null:IconButton(tooltip:'選択素材を転送',icon:const Icon(Icons.send),
            onPressed:services.writable&&acceptsWholeAsset(manifest,selected)?()=>services.command({'op':'transfer','from':'avs.pool','to':manifest['id'],'asset':services.selectedAssetId}):null))]))
    ]);
  }
}
