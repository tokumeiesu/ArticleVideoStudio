part of 'mesh_gltf.dart';

/// Library animations are independent takes on a shared mesh and rig.
/// The active take is read from live editable keys, not its stale snapshot.
class MeshActionLibrary871 {
  MeshActionLibrary871._(this.geometry,this._takes);
  final MeshDocument geometry;
  final List<(MeshDocument,MeshMotionGltf863)> _takes;
  List<String> get names=>List.unmodifiable(_takes.map((t)=>t.$2.name));

  factory MeshActionLibrary871.fromAvsm(Map raw,{int fps=30}){
    final bank=raw[actionBankKey867];
    if(bank is! Map||bank['actions'] is! List||!MeshMotionGltf863.rates.contains(fps)){
      MeshGltf._fail('アクションライブラリまたはサンプルレートが無効です');
    }
    final entries=bank['actions'] as List;
    if(entries.length<2||entries.length>16)MeshGltf._fail('アクションは2〜16件です');
    final (geometry,_)=GltfActionBank867.change(raw,bank['active'] as int);
    final takes=<(MeshDocument,MeshMotionGltf863)>[];
    for(var i=0;i<entries.length;i++){
      final name=(entries[i] as Map)['name'] as String;
      final source=i==bank['active']?geometry:GltfActionBank867.change(raw,i).$1;
      final skin=source.skin;
      // Edit-mode NLA strips/overlay are deliberately separate from library export.
      final direct=skin==null?source:source.withSkin(MeshSkin.parse(
        {...skin.toJson()}..remove('strip859')..remove('layers860'),
        source.armature,source.vertices.length));
      if(direct.skin==null&&direct.shapeKeys852.isEmpty)MeshGltf._fail('骨格またはシェイプキーが必要です');
      final end=MeshMotionGltf863.documentEnd(direct);
      if(end>MeshMotionGltf863.maxSeconds*1000000)MeshGltf._fail('各アクションは最大300秒です');
      takes.add((direct,MeshMotionGltf863(0,end,fps,name:name)));
    }
    return MeshActionLibrary871._(geometry,List.unmodifiable(takes));
  }
}
