import 'dart:convert';
import 'mesh_editor.dart';

const actionBankKey867='gltf_actions867';
class GltfActionBank867 {
  static const limit=2*1024*1024;
  static const skinKeys=['pose','trs858','animation857','strip859','layers860'];
  static Map<String,dynamic> snapshot(MeshDocument d,String name){
    final skin=d.skin?.toJson();
    return {'name':name,if(skin!=null)'bone':{for(final k in skinKeys)if(skin.containsKey(k))k:skin[k]},
      'shapes':[for(final m in d.shapeKeys852){'value':m.value,if(m.animation.isNotEmpty)'animation853':m.animation.map((k)=>k.toJson()).toList()}]};
  }
  static Map<String,dynamic> signature(MeshDocument d)=>{'armature':d.armature?.toJson(),'skin':d.skin!=null,'shapes':d.shapeKeys852.map((s)=>s.name).toList()};
  static Map<String,dynamic> create(MeshDocument active,int selected,List<Map<String,dynamic>> entries){
    if(entries.length<2||entries.length>16||selected<0||selected>=entries.length)throw const FormatException('アクション一覧が不正です');
    final bank={'active':selected,'binding':signature(active),'actions':entries};
    if(utf8.encode(jsonEncode(bank)).length>limit)throw const FormatException('アクション一覧が上限を超えました');
    return bank;
  }
  static (MeshDocument,Map<String,dynamic>) change(Map raw,int index){
    final doc=MeshDocument.parse(raw),bank=raw[actionBankKey867] as Map;
    final list=List<Map<String,dynamic>>.from(bank['actions'] as List),active=bank['active'] as int;
    if(index<0||index>=list.length||active<0||active>=list.length||jsonEncode(signature(doc))!=jsonEncode(bank['binding'])){
      throw const FormatException('骨格またはシェイプキーの構成が変わったため、元のアクションを切り替えられません');
    }
    final source=list[index],out=doc.toJson();
    list[active]={...snapshot(doc,list[active]['name'] as String),if(list[active].containsKey('bone_channels868'))'bone_channels868':list[active]['bone_channels868']};
    if(index==active)return (doc,create(doc,active,list));
    if(doc.skin!=null){
      final skin=Map<String,dynamic>.from(out['skin'] as Map);
      for(final k in skinKeys){skin.remove(k);}
      skin.addAll(Map<String,dynamic>.from(source['bone'] as Map));
      out['skin']=skin;
    }
    final old=(out['shape_keys852'] as List?)??[],track=source['shapes'] as List;
    if(old.length!=track.length)throw const FormatException('シェイプキーが一致しません');
    for(var i=0;i<old.length;i++){
      final next=Map<String,dynamic>.from(old[i] as Map)..remove('animation853');
      next.addAll(Map<String,dynamic>.from(track[i] as Map));old[i]=next;
    }
    final updated=MeshDocument.parse(out);
    return (updated,create(updated,index,list));
  }
}
