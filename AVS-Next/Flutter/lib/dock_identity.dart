/// A structured identity for a placed dock. The instance slot defaults to
/// the existing single placement; future multi-placement callers can use
/// distinct slots without changing the cache's key contract.
typedef DockIdentity = ({String workspace, String kind, int slot});

// Stable persisted placement names; bounded slots prevent unbounded rendering.
const secondaryPreviewDock = 'プレイビュー 2';
const extraPreviewDocks = [secondaryPreviewDock,'プレイビュー 3','プレイビュー 4','プレイビュー 5','プレイビュー 6','プレイビュー 7','プレイビュー 8'];
const secondaryTimelineDock = 'タイムライン 2';
String dockKind(String placement)=>placement==secondaryTimelineDock?'タイムライン':extraPreviewDocks.contains(placement)?'プレイビュー':placement;
int dockSlot(String placement)=>placement==secondaryTimelineDock?1:extraPreviewDocks.indexOf(placement)+1;
String dockPlacement(String kind,int slot)=>kind=='タイムライン'&&slot==1?secondaryTimelineDock:kind=='プレイビュー'&&slot>0&&slot<=extraPreviewDocks.length?extraPreviewDocks[slot-1]:kind;

class DockIdentityCache<T> {
  final Map<DockIdentity,T> _values = {};
  int get length => _values.length;
  T obtain(String workspace,String kind,T Function() create,{int slot=0}) =>
    _values.putIfAbsent((workspace:workspace,kind:kind,slot:slot),create);
  void retainPlacements(Map<String,List<String>> layouts){
    _values.removeWhere((id,_)=>!(layouts[id.workspace]?.contains(dockPlacement(id.kind,id.slot))??false));
  }
  void clear()=>_values.clear();
}

/// The live host keys by the persisted placement ID. Compatibility numbered
/// names are opaque IDs here, not a limit on future registered dock types.
typedef DockPlacementIdentity=({String workspace,String placement});
class DockPlacementCache<T>{
 final Map<DockPlacementIdentity,T> _values={};
 int get length=>_values.length;
 T obtain(String workspace,String placement,T Function() create)=>_values.putIfAbsent((workspace:workspace,placement:placement),create);
 void retainPlacements(Map<String,List<String>> layouts)=>_values.removeWhere((id,_)=>!(layouts[id.workspace]?.contains(id.placement)??false));
 void clear()=>_values.clear();
}

// Keep legacy layout IDs readable, but do not expose removed docks.
const retiredDocks={
  'AIセンター','シーンコレクション','3Dフォルダー確認',
  '2Dモデルキャンバス','2Dパーツ階層','2D属性','2Dメッシュ','2Dパラメータ','2D素材管理',
  ...extraPreviewDocks,secondaryTimelineDock,
};
