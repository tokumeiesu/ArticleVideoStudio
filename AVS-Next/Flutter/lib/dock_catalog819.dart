import 'avs_language822.dart';
import 'package:flutter/material.dart';
import 'workspace_contract.dart';
Future<void> showDockCatalog819(BuildContext context,{
 required Iterable<String> external,required String Function(String) dockTitle,
 required bool Function(String) isPlaced,required ValueChanged<String> showDock,
 required ValueChanged<String> hideDock,VoidCallback? loadDock,
})async{
 String query='';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh){
      final t=AvsUi822.of(ctx).text;
      Widget tile(String name)=>ListTile(title:Text(dockTitle(name)),subtitle:Text(t(isPlaced(name)?'配置済み':'このワークスペースに配置')),onTap:(){showDock(name);Navigator.pop(ctx);},trailing:isPlaced(name)?IconButton(tooltip:t('配置から外す'),icon:const Icon(Icons.close),onPressed:(){hideDock(name);refresh((){});}):const Icon(Icons.add));
      bool matches(String id)=>dockCatalogMatches(id,dockTitle(id),query);
      return AlertDialog(title:Text(t('ドック一覧')),content:SizedBox(width:440,height:440,child:Column(children:[
        TextField(onChanged:(v)=>refresh(()=>query=v),decoration:InputDecoration(prefixIcon:const Icon(Icons.search),hintText:t('ドック名・用途で検索'))),
        Expanded(child:ListView(children:[for(final name in primaryDockCatalog(external).where(matches))tile(name)]))])),
        actions:[TextButton.icon(onPressed:loadDock==null?null:(){Navigator.pop(ctx);loadDock();},icon:const Icon(Icons.extension),label:Text(t('外部ドック登録'))),TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('閉じる')))]);
    }));
}
