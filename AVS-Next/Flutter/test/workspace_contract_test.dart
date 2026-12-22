import 'package:avs_next/dock_catalog819.dart';
import 'package:flutter/material.dart';
import 'package:avs_next/dock_tree.dart';
import 'package:avs_next/dock_identity.dart' show retiredDocks;
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/workspace_contract.dart';
import 'package:avs_next/core.dart';
void main(){
 test('global registered catalog does not depend on layout and searches aliases',(){
   final catalog=registeredDockNames(['external.test']);
   final layouts=freshWorkspaces();layouts['任意']=[];
   for(final workspace in layouts.keys){
     for(final name in catalog){if(!layouts[workspace]!.contains(name))layouts[workspace]!.add(name);}
     expect(layouts[workspace]!.toSet(),catalog.toSet());
   }
   expect(dockCatalogMatches('階層・フォルダー','階層・フォルダー','階層管理 FOLDER'),true);
   expect(dockCatalogMatches('階層・フォルダー','階層・フォルダー','音声'),false);
   expect(dockCatalogMatches('external.test','外部ツール','外部'),true);
 });
 test('normal catalogue and placement paths reject all retired IDs, including external candidates',(){
   final external=['external.test','タイムライン 2','2Dメッシュ'];
   final primary=primaryDockCatalog(external);
   expect(primary,registeredDockNames(external));
   for(final old in retiredDocks){
     expect(savedDockIds(primary),contains(old));
     expect(primary,isNot(contains(old)));
     expect(dockRegistration(old,external),isNull);
   }
   for(final active in ['3Dプリミティブ','2Dモデリング','ComfyUI互換','プレイビュー','タイムライン','映像・音声入力','external.test']){
     expect(primary,contains(active));expect(dockRegistration(active,external),isNotNull);
   }
   expect(dockCatalogMatches('映像・音声入力','映像・音声入力','ソース追加'),isTrue);
   expect(dockRegistration('unknown',external),isNull);
   expect(dockDisplayName('階層・フォルダー'),'階層管理');
   expect(dockDisplayName('external.test',{'external.test':'外部ツール'}),'外部ツール');
   for(final names in freshWorkspaces().values){expect(names.every(primary.contains),isTrue);}
 });
 testWidgets('dock list search excludes retired slots and places the active ComfyUI dock',(tester)async{
   String? placed;
   await tester.pumpWidget(MaterialApp(home:Builder(builder:(context)=>Scaffold(body:TextButton(
     onPressed:()=>showDockCatalog819(context,external:const ['2Dメッシュ'],dockTitle:(n)=>dockDisplayName(n),
      isPlaced:(_)=>false,showDock:(n)=>placed=n,hideDock:(_){ }),
     child:const Text('開く'))))));
   await tester.tap(find.text('開く'));await tester.pumpAndSettle();
   expect(find.text('ドック一覧'),findsOneWidget);
   expect(find.text('旧配置との互換ドック'),findsNothing);
   final query=find.byType(TextField);
   await tester.enterText(query,'2Dメッシュ');await tester.pumpAndSettle();
   expect(find.widgetWithText(ListTile,'2Dメッシュ'),findsNothing);
   await tester.enterText(query,'ComfyUI');await tester.pumpAndSettle();
   await tester.tap(find.widgetWithText(ListTile,'ComfyUI互換'));await tester.pumpAndSettle();
   expect(placed,'ComfyUI互換');
 });
 test('hidden timeline does not disable project placement',(){
   expect(timelinePlacementTargets([],[]),['タイムライン']);
   expect(timelinePlacementTargets(['画像キャンバス'],[]),['タイムライン']);
   expect(timelinePlacementTargets(['タイムライン 2','プレイビュー','タイムライン'],[]),['タイムライン']);
 });
 test('eight workspace presets share a single dock catalog',(){
   expect(workspaceDefaults.keys,['素材','編集','書き出し','画像編集','2Dモデリング','3Dモデリング','アニメーション','DAW']);
   for(final d in workspaceDefaults.values){expect(d.every(sharedDockNames.contains),true);expect(d.toSet().length,d.length);}
   final a=freshWorkspaces();a['編集']!.clear();expect(freshWorkspaces()['編集'],isNotEmpty);
   expect(workspaceName('3D制作'),'3Dモデリング');expect(workspaceName('AI'),isNull);
 });
 test('four reference defaults have complete unique layout trees and compact rails',(){
   const area=Size(1660,820);
   for(final e in freshDefaultTrees().entries){
     final tree=e.value!;expect(tree.names.toSet(),workspaceDefaults[e.key]!.toSet());expect(tree.names.length,tree.names.toSet().length);
     expect(DockNode.parse(tree.toJson(),workspaceDefaults[e.key]!)!.toJson(),tree.toJson());
     final rects=dockLeafRects(tree,Size(area.width,dockTreeMinHeight(tree,area.width)>area.height?dockTreeMinHeight(tree,area.width):area.height));
     final tabs=switch(e.key){
       '画像編集'=>{'画像キャンバス','プレイビュー'},
       '3Dモデリング'=>{blenderModelingDock893,nomadSculptDock893},
       _=><String>{},
     };
     if(tabs.isNotEmpty)expect(rects[tabs.first],rects[tabs.last]);
     for(final a in rects.entries){for(final b in rects.entries){
       if(a.key!=b.key&&!(tabs.contains(a.key)&&tabs.contains(b.key)))expect(a.value.overlaps(b.value),isFalse);
     }}
   }
   final daw=dockLeafRects(defaultWorkspaceTree('DAW')!,area);
   expect(daw['タイムライン']!.width,greaterThan(1200));expect(daw['音楽トランスポート']!.width,area.width);
   expect(daw['ピアノロール・歌唱']!.top,greaterThan(daw['タイムライン']!.top));
   final raster=dockLeafRects(defaultWorkspaceTree('画像編集')!,area);
   expect(raster['画像ツール']!.width,lessThan(100));expect(raster['画像キャンバス'],raster['プレイビュー']);expect(raster['画像キャンバス']!.width,greaterThan(850));
   expect(isUntouchedWorkspaceDefault('DAW',previousWorkspaceDefaults['DAW']!),isTrue);
   expect(isUntouchedWorkspaceDefault('DAW',['タイムライン']),isFalse);
 });
 test('folder scopes are independent and nested',(){
   final nodes=<Json>[{'id':'image','asset':null,'folder_kind':'image'},{'id':'sub','parent':'image','asset':null},{'id':'a','parent':'sub','asset':'same'},{'id':'scene','asset':null,'folder_kind':'scene'},{'id':'b','parent':'scene','asset':'same'}];
   expect(insideFolder(nodes,'a','image'),true);expect(insideFolder(nodes,'b','image'),false);expect(isFolderNode(nodes[0]),true);expect(isFolderNode(nodes[3]),true);expect(isFolderNode(nodes[2]),false);expect(isFolderNode(nodes[1]),true);expect(isFolderNode(null),false);
   final plan=<Json>[{'id':'a','parents':['sub','image']},{'id':'b','parents':['scene']}];
   expect(scopedVisuals(plan,null),plan);expect(scopedVisuals(plan,'image').single['id'],'a');expect(scopedVisuals(plan,'scene').single['id'],'b');
 });
}
