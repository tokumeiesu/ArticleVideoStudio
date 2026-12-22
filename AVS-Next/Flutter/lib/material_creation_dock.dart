import 'package:flutter/material.dart';
import 'dock_services.dart';

/// Legacy creation pane, not a second material pool. Creation is committed by
/// the shared project gateway.
class MaterialCreationDock extends StatelessWidget {
  const MaterialCreationDock({super.key,required this.createVector,required this.editVector,required this.exportVector});
  final ValueChanged<String> createVector;
  final VoidCallback editVector,exportVector;
  @override Widget build(BuildContext context){
    final s=DockServices.of(context);
    final selected=s.items('assets').any((a)=>a['id']==s.selectedAssetId&&a['kind']=='vector'&&a['legacy'] is Map&&a['legacy']['vector_profile']==true);
    return ListView(padding:const EdgeInsets.all(8),children:[
      Text('新しい素材を作成する',style:Theme.of(context).textTheme.titleMedium),
      const Text('素材を共通タイムラインへ追加します。'),
      Card(child:Padding(padding:const EdgeInsets.all(10),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        const Row(children:[Icon(Icons.category_outlined),SizedBox(width:8),Text('ベクター')]),
        Wrap(spacing:4,runSpacing:4,children:[for(final item in const [('rectangle','四角形',Icons.crop_square),('ellipse','円・楕円',Icons.circle_outlined),('scene','空のシーン（フォルダー）',Icons.add_box_outlined)])
          TextButton.icon(onPressed:s.writable&&!s.playing?()=>createVector(item.$1):null,icon:Icon(item.$3),label:Text(item.$2))]),
      ]))),
      if(selected)Card(child:Wrap(children:[TextButton.icon(onPressed:s.writable?editVector:null,icon:const Icon(Icons.edit_outlined),label:const Text('選択ベクターを編集')),TextButton.icon(onPressed:s.busy?null:exportVector,icon:const Icon(Icons.save_alt),label:const Text('SVG出力'))])),
    ]);
  }
}
