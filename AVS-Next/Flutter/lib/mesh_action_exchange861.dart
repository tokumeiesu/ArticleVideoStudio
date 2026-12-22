part of 'mesh_editor.dart';

extension _OffsetAction861 on BoneStrip859 {
  BoneStrip859 atOffset861(int offset) =>
      BoneStrip859(name,startUs,endUs,offset,repeat,speed,reverse);
}

/// A portable named Action snapshot; no mesh, paths, scripts or retargeting.
abstract final class BoneActionExchange861 {
  static const _kind='avs.bone-action';
  static const maxBytes=4*1024*1024;
  static const _types=[XTypeGroup(label:'AVS Action JSON',extensions:['json'],
    uniformTypeIdentifiers:['public.json'],mimeTypes:['application/json'])];
  static String _identity(MeshArmature rig) {
    final joints=rig.joints.toList()..sort((a,b)=>a.id.compareTo(b.id));
    return jsonEncode(joints.map((j)=>j.toJson()).toList());
  }
  static String encode(BoneLayer860 entry,MeshArmature rig) {
    BoneLayer860.parse([entry.toJson()],rig);
    final json=jsonEncode({'format':_kind,'version':1,'rig':jsonDecode(_identity(rig)),
      'action':entry.toJson()});
    if(utf8.encode(json).length>maxBytes)throw const FormatException('アクションファイルが大きすぎます');
    return json;
  }
  static (MeshArmature,BoneLayer860) read(String text) {
    if(text.length>maxBytes||utf8.encode(text).length>maxBytes)throw const FormatException('アクションファイルが大きすぎます');
    final data=jsonDecode(text);
    if(data is! Map||data.length!=4||!data.containsKey('action')||
       data['format']!=_kind||data['version'] is! int||data['version']!=1) {
      throw const FormatException('AVSアクション形式ではありません');
    }
    final source=MeshArmature.parse(data['rig']);
    return (source,BoneLayer860.parse([data['action']],source).single);
  }
  static bool sameRig(MeshArmature a,MeshArmature b)=>_identity(a)==_identity(b);
  static BoneLayer860 decode(String text,MeshArmature target) {
    final (rig,action)=read(text);
    if(!sameRig(rig,target))throw const FormatException('骨格が一致しません');
    return action;
  }
  static Future<String?> choose()async {
    final file=await openFile(acceptedTypeGroups:_types);
    if(file==null)return null;
    final bytes=<int>[];
    await for(final chunk in file.openRead(0,maxBytes+1)){
      if(bytes.length+chunk.length>maxBytes)throw const FormatException('アクションファイルが大きすぎます');
      bytes.addAll(chunk);
    }
    return utf8.decode(bytes);
  }
  static Future<bool> save(String text,String name) async {
    final safe=name.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'),'_');
    final filename='action-'+String.fromCharCodes(safe.runes.take(60))+'.avsa.json';
    final loc=await getSaveLocation(suggestedName:filename,acceptedTypeGroups:_types);
    if(loc==null)return false;
    await XFile.fromData(Uint8List.fromList(utf8.encode(text)),name:filename,mimeType:'application/json').saveTo(loc.path);
    return true;
  }
}
