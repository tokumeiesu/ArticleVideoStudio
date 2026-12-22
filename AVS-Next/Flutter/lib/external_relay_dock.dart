import 'package:flutter/material.dart';
import 'core.dart';
import 'dock_services.dart';
import 'dock_transfer.dart';

/// Existing external relay UI, now a dock widget using only shared services.
/// The manifest remains data-only; all transfers are validated by Rust Core.
class ExternalRelayDock extends StatelessWidget {
  const ExternalRelayDock({super.key,required this.id,required this.manifest});
  final String id;
  final Json manifest;
  @override Widget build(BuildContext context){
    final services=DockServices.of(context);
    final assets=services.items('assets');
    final inbox=(services.snapshot['docks']?['inbox']?[id] as List?)??[];
    Json? selected;
    for(final a in assets){if(a['id']==services.selectedAssetId){selected=a;break;}}
    final canSend=services.writable&&acceptsWholeAsset(manifest,selected);
    return Column(children:[
      ListTile(title:Text(manifest['title'] as String),subtitle:Text(manifest['description'] as String)),
      FilledButton.tonal(onPressed:canSend?()=>services.command({'op':'transfer','from':'avs.pool','to':id,'asset':services.selectedAssetId}):null,child:Text(manifest['actionLabel'] as String)),
      Expanded(child:ListView(children:[for(final a in assets.where((a)=>inbox.contains(a['id'])))ListTile(title:Text(a['name'] as String),onTap:()=>services.selectAsset(a['id'] as String))]))
    ]);
  }
}
