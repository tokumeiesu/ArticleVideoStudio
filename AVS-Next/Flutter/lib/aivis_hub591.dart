import 'dart:convert';

/// Bounded public catalogue. The identifier is data, never a URL supplied by the catalogue.
List<Map<String,dynamic>> parseAivisHub591(String raw){
 if(raw.isEmpty||utf8.encode(raw).length>512*1024)throw const FormatException('AivisHub一覧容量上限');
 final decoded=jsonDecode(raw);Object? rows=decoded;
 if(decoded is Map){rows=null;for(final k in ['aivm_models','models','items','results','data']){if(decoded[k] is List){rows=decoded[k];break;}}}
 if(rows is! List)throw const FormatException('AivisHub一覧形式不正');
 String field(Map row,List<String> keys){for(final k in keys){final v=row[k];if(v is String)return v;}return '';}
 String limit(String s,int n)=>String.fromCharCodes(s.runes.take(n));
 final out=<Map<String,dynamic>>[],seen=<String>{};
 for(final row in rows){if(row is! Map)continue;final id=field(row,['model_uuid','aivm_model_uuid','uuid','id']).toLowerCase(),name=field(row,['name','model_name','title']).trim();
 if(!RegExp(r'^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$').hasMatch(id)||id=='00000000-0000-0000-0000-000000000000'||name.isEmpty||!seen.add(id))continue;
 var license=field(row,['license_type','license','license_name']);if(license.isEmpty&&row['license'] is Map)license=field(row['license'] as Map,['type','name','license_type']);
 out.add({'id':id,'name':limit(name,160),'license':limit(license,160),'description':limit(field(row,['description']),300)});if(out.length>=30)break;
 }return out;
}

/// Receipt metadata is not an assertion that the engine still has the model.
Map<String,dynamic>? aivisHubReceipt593(String filename,String raw){
 if(utf8.encode(raw).length>65536)return null;
 final id=filename.endsWith('.json')?filename.substring(0,filename.length-5):'';
 if(!RegExp(r'^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$').hasMatch(id)||id=='00000000-0000-0000-0000-000000000000')return null;
 try{final m=jsonDecode(raw);if(m is! Map<String,dynamic>||m['id']!=id||m['trial']!=true||m['source']!='https://hub.aivis-project.com/aivm-models/$id'||m['name'] is! String||m['license'] is! String)return null;return m;}catch(_){return null;}
}
