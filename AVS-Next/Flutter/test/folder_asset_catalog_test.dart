import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/folder_asset_catalog.dart';
void main(){
 test('unified search matches placement and asset names with kind and ancestors',(){
   final nodes=<Map<String,dynamic>>[
     {'id':'root','name':'Root','parent':null,'asset':null},
     {'id':'folder','name':'Nested','parent':'root','asset':null},
     {'id':'p','name':'Intro','parent':'folder','asset':'a'},
     {'id':'q','name':'Intro','parent':'root','asset':'b'},
     {'id':'empty','name':'Empty','parent':null,'asset':null}];
   final assets=<Map<String,dynamic>>[{'id':'a','kind':'audio','name':'Song'},{'id':'b','kind':'image','name':'Photo'}];
   expect(matchingHierarchyIds(nodes,assets,'audio',query:' INTRO song '),{'root','folder','p'});
   expect(matchingHierarchyIds(nodes,assets,'image',query:'song'),isEmpty);
   expect(matchingHierarchyIds(nodes,assets,'all',query:'empty'),{'empty'});
   expect(matchingHierarchyIds(nodes,assets,'all',query:'  '),isNull);
   expect(nodes[2]['parent'],'folder');
 });
 test('pool names match whitespace-separated terms without exposing paths',(){
   expect(poolNameMatches('  SONG intro ',['Intro','Song']),isTrue);
   expect(poolNameMatches('missing',['Intro','Song']),isFalse);
   expect(poolNameMatches(' ',[null]),isTrue);
 });

 test('pool sibling sorting preserves hierarchy and source order',(){
   final nodes=<Map<String,dynamic>>[
     {'id':'r','name':'Root','parent':null,'asset':null},
     {'id':'z','name':'Z','parent':'r','asset':'a'},
     {'id':'f','name':'Folder','parent':'r','asset':null},
     {'id':'x','name':'A','parent':'r','asset':'b'},
     {'id':'nested','name':'N','parent':'f','asset':'a'}];
   final assets=<Map<String,dynamic>>[{'id':'a','kind':'audio'},{'id':'b','kind':'image'}];
   List<Object?> ids(String sort,String? parent)=>hierarchyChildren(nodes,assets,sort)[parent]!.map((n)=>n['id']).toList();
   expect(ids('original','r'),['z','f','x']);
   expect(ids('name','r'),['x','f','z']);
   expect(ids('kind','r'),['f','z','x']);
   expect(ids('kind','f'),['nested']);
   expect(nodes.map((n)=>n['id']).toList(),['r','z','f','x','nested']);
 });
 test('registered folders respect original order or name order',(){
   final a=<String,dynamic>{'id':'1','name':'Z'};
   final b=<String,dynamic>{'id':'2','name':'A'};
   expect(filterFolderAssetsByKind([a,b],'','all',sort:'original'),[a,b]);
   expect(filterFolderAssetsByKind([a,b],'','all',sort:'name'),[b,a]);
 });
 test('kind filter retains nested ancestors and does not mutate input',(){
   final nodes=<Map<String,dynamic>>[
     {'id':'root','parent':null,'asset':null}, {'id':'nested','parent':'root','asset':null},
     {'id':'image','parent':'nested','asset':'a'}, {'id':'audio','parent':'root','asset':'b'},
     {'id':'empty','parent':null,'asset':null}];
   final assets=<Map<String,dynamic>>[{'id':'a','kind':'image'},{'id':'b','kind':'audio'}];
   expect(matchingHierarchyIds(nodes,assets,'image'),{'root','nested','image'});
   expect(matchingHierarchyIds(nodes,assets,'audio'),{'root','audio'});
   expect(matchingHierarchyIds(nodes,assets,'video'),isEmpty);
   expect(matchingHierarchyIds(nodes,assets,'all'),isNull);
   expect(nodes.length,5);expect(nodes[2]['parent'],'nested');
 });
 test('registered mixed folder remains intact and search combines with kind',(){
   final mixed=<String,dynamic>{'id':'1','name':'Mixed','assets':[{'name':'Photo','kind':'image'},{'name':'Song','kind':'audio'}]};
   final other=<String,dynamic>{'id':'2','name':'Other','assets':[{'name':'Photo','kind':'image'}]};
   expect(filterFolderAssetsByKind([mixed,other],'photo','audio'),[mixed]);
   expect(filterFolderAssetsByKind([mixed,other],'other','audio'),isEmpty);
   expect((mixed['assets'] as List).length,2);
 });
  test('name and member search, deterministic order, no source mutation',(){
    final source=<Map<String,dynamic>>[
      {'id':'2','name':'Scene B','nodes':[{'name':'背景'}]},
      {'id':'1','name':'Scene A','assets':[{'name':'BGM.opus'}]},
      {'id':'3','name':'Scene A','nodes':[{'name':'キャラクター'}]},
    ];
    List<Object?> ids(String q)=>filterFolderAssets(source,q).map((a)=>a['id']).toList();
    expect(ids(''),['1','3','2']);expect(ids('  SCENE bgm  '),['1']);expect(ids('背景'),['2']);expect(ids('not found'),isEmpty);
    expect(source.map((a)=>a['id']),['2','1','3']);
  });
}
