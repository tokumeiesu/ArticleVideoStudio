import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/core.dart';
import '../lib/image_canvas.dart';
import '../lib/raster_docks.dart';
import '../lib/dock_registry.dart';
import '../lib/workspace_contract.dart';

void main(){
  test('focused source projection contains only its image and vector descendants, including hidden layers',(){
    Json folder(String id,String? parent,{bool visible=true})=>{'id':id,'asset':null,'parent':parent,'lane':'front','visible':visible};
    Json leaf(String id,String asset,String? parent,String lane)=>{'id':id,'asset':asset,'parent':parent,'lane':lane,'visible':true};
    final nodes=[folder('focus',null),folder('hidden','focus',visible:false),leaf('image','i','focus','front'),leaf('vector','v','focus','back'),leaf('hiddenImage','i','hidden','back'),leaf('sound','a','focus','back'),leaf('outside','i',null,'front')];
    final assets=<Json>[{'id':'i','kind':'image','path':'a.png','name':'I'},{'id':'v','kind':'vector','path':'v.avsv','name':'V'},{'id':'a','kind':'audio','path':'a.wav','name':'A'}];
    final layers=rasterFolderLayers(nodes,assets,[{'id':'front'},{'id':'back'}],'focus');
    expect(layers.map((l)=>l['id']).toSet(),{'image','vector','hiddenImage'});
    expect(layers.indexWhere((l)=>l['id']=='vector'),lessThan(layers.indexWhere((l)=>l['id']=='image')));
    expect(layers.singleWhere((l)=>l['id']=='hiddenImage')['effective_visible'],false);
    expect(layers.singleWhere((l)=>l['id']=='vector')['renderable'],true);
    expect(rasterFolderLayers(nodes,assets,[],'outside'),isEmpty);
    expect(rasterFolderLayers(nodes,assets,[],null),isEmpty);
  });
  test('shared controls retain separate failed drafts and clear on project switch',(){
    final c=RasterControls();addTearDown(c.dispose);
    c.tool('erase');expect(c.currentTool,'erase');c.tool('pick');expect(c.currentTool,'pick');
    c.view(2,at:const Offset(0,1));expect(c.center,const Offset(.25,.75));
    final a=c.draft('folder/a/path')!,b=c.draft('folder/b/path')!;
    a.strokes.add(CanvasStroke(samples:const [CanvasSample(Offset(10,10),1)],color:Colors.red,width:3));
    expect(identical(c.draft('folder/a/path'),a),true);expect(b.strokes,isEmpty);expect(c.hasDraft,true);
    final owner=Object();var count=0;c.publish(owner,{'save':()=>count++},inProgress:false);c.run('save');expect(count,1);
    c.detach(Object());expect(c.can('save'),true);c.detach(owner);expect(c.can('save'),false);
    c.resetProject();expect(c.hasDraft,false);expect(c.projectEpoch,1);expect(c.zoom,1);
  });
  test('all eight raster roles use global compiled module registry',(){
    const names=['画像キャンバス','画像ツール','サブツール','ツールプロパティ','カラーサークル','画像レイヤー','ナビゲーター','画像コマンド'];
    for(final n in names){expect(dockRegistration(n,[])?.role,DockRole.module);expect(primaryDockCatalog([]),contains(n));}expect(dockRegistration('画像編集',[])?.role,DockRole.module);expect(workspaceDefaults['画像編集'],containsAll(['画像キャンバス','プレイビュー','画像編集','画像ツール']));
  });
}
