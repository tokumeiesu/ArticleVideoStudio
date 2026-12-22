import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/dock_identity.dart';
void main(){
  test('secondary timeline has its own stable identity',(){
    final cache=DockIdentityCache<Object>();
    final a=cache.obtain('編集','タイムライン',Object.new);
    final b=cache.obtain('編集',dockKind(secondaryTimelineDock),Object.new,slot:dockSlot(secondaryTimelineDock));
    expect(identical(a,b),false);expect(dockPlacement('タイムライン',1),secondaryTimelineDock);
    cache.retainPlacements({'編集':[secondaryTimelineDock]});expect(cache.length,1);
    expect(identical(cache.obtain('編集','タイムライン',Object.new,slot:1),b),true);
  });
  test('all eight preview slots round trip and retain independently',(){
    final names=['プレイビュー',...extraPreviewDocks];
    final cache=DockIdentityCache<Object>();
    final keys=[for(final n in names)cache.obtain('編集',dockKind(n),Object.new,slot:dockSlot(n))];
    expect(keys.toSet().length,8);
    for(var i=0;i<names.length;i++){expect(dockSlot(names[i]),i);expect(dockPlacement(dockKind(names[i]),i),names[i]);}
    cache.retainPlacements({'編集':[names[0],names[7]]});
    expect(cache.length,2);
    expect(identical(cache.obtain('編集','プレイビュー',Object.new,slot:7),keys[7]),isTrue);
    expect(dockKind('プレイビュー 9'),'プレイビュー 9');
  });
  test('second preview has separate identity and removal preserves first',(){
    final cache=DockIdentityCache<Object>();
    final a=cache.obtain('編集',dockKind('プレイビュー'),Object.new);
    final b=cache.obtain('編集',dockKind(secondaryPreviewDock),Object.new,slot:dockSlot(secondaryPreviewDock));
    expect(identical(a,b),isFalse);
    cache.retainPlacements({'編集':['プレイビュー',secondaryPreviewDock]});
    expect(cache.length,2);
    cache.retainPlacements({'編集':['プレイビュー']});
    expect(cache.length,1);
    expect(identical(cache.obtain('編集','プレイビュー',Object.new),a),isTrue);
  });
  test('structured identities are independent and stable',(){
    final cache=DockIdentityCache<Object>();
    final a=cache.obtain('a/b','c',Object.new);
    final b=cache.obtain('a','b/c',Object.new);
    final c=cache.obtain('a/b','c',Object.new,slot:1);
    expect(identical(a,b),isFalse);
    expect(identical(a,c),isFalse);
    expect(identical(cache.obtain('a/b','c',Object.new),a),isTrue);
    expect(cache.length,3);
  });
  test('removal prunes only removed placements',(){
    final cache=DockIdentityCache<Object>();
    final a=cache.obtain('編集','素材プール',Object.new);
    final b=cache.obtain('DAW','素材プール',Object.new);
    cache.retainPlacements({'編集':['素材プール'],'DAW':[]});
    expect(cache.length,1);
    expect(identical(cache.obtain('編集','素材プール',Object.new),a),isTrue);
    expect(identical(cache.obtain('DAW','素材プール',Object.new),b),isFalse);
    cache.clear();expect(cache.length,0);
  });
}
