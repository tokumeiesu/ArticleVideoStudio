import 'dart:convert';
import 'dart:io';

class GraphicsDevice546 {
 const GraphicsDevice546(this.name,this.kind,this.free,this.total,{this.uuid,this.metalBootId});
 final String name,kind;
 final int? free,total;
 final String? uuid,metalBootId;
 String get memoryLabel=>total==null?'メモリ情報不明':'${(free!/1073741824).toStringAsFixed(2)} / ${(total!/1073741824).toStringAsFixed(2)} GiB（バックエンド報告・${kind=="shared"?"共有メモリ":"GPUメモリ"}）';
}
List<GraphicsDevice546> parseGraphicsInventory546(String raw,String backend){
 if(!const ['vulkan','metal'].contains(backend)||raw.length>32768)throw const FormatException('GPU一覧不正');
 final data=jsonDecode(raw);if(data is! List||data.isEmpty||data.length>128)throw const FormatException('GPU一覧不正');
 final rows=<GraphicsDevice546>[],seen=<String>{},identities=<String>{};
 final pattern=RegExp(backend=='metal'?r'^metal[0-9]*$':r'^vulkan[0-9]+$',caseSensitive:false);
 for(final row in data){
  if(row is! Map||(row.length!=4&&row.length!=5)||!row.containsKey('free')||!row.containsKey('total'))throw const FormatException('GPU情報不正');
  final name=row['name'],kind=row['kind'],free=row['free'],total=row['total'],uuid=row['uuid'],metalBootId=row['metal_boot_id'];
  if(row.length==5&&!(backend=='vulkan'&&uuid is String&&validVulkanUuid548(uuid)&&identities.add(uuid)||backend=='metal'&&metalBootId is String&&validMetalBootId549(metalBootId)&&data.length==1))throw const FormatException('GPU識別情報不正');
  if(row.length==4&&(row.containsKey('uuid')||row.containsKey('metal_boot_id')))throw const FormatException('GPU情報不正');
  if(name is! String||name.length>16||!pattern.hasMatch(name)||!seen.add(name.toLowerCase())||kind is! String||!const ['gpu','shared'].contains(kind))throw const FormatException('GPU識別不正');
  if((free!=null||total!=null)&&(free is! int||total is! int||free<0||total<=0||free>total||total>1125899906842624))throw const FormatException('GPUメモリ情報不正');
  rows.add(GraphicsDevice546(name,kind,free as int?,total as int?,uuid:uuid as String?,metalBootId:metalBootId as String?));
 }
 return List.unmodifiable(rows);
}
final _cudaUuid=RegExp(r'^GPU-[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$');
Future<String?> readCudaPreference546(File file)async{
 final type=await FileSystemEntity.type(file.path,followLinks:false);
 if(type==FileSystemEntityType.notFound)return null;
 if(type!=FileSystemEntityType.file||await file.length()>64)throw const FormatException('CUDA GPU設定不正');
 final value=await file.readAsString();if(value=='auto')return null;
 if(!_cudaUuid.hasMatch(value))throw const FormatException('CUDA GPU設定不正');return value;
}
Future<void> writeCudaPreference546(File file,String? uuid)async{
 if(uuid!=null&&!_cudaUuid.hasMatch(uuid))throw const FormatException('CUDA UUID不正');
 await file.parent.create(recursive:true);
 final type=await FileSystemEntity.type(file.path,followLinks:false);
 if(type!=FileSystemEntityType.notFound&&type!=FileSystemEntityType.file)throw const FormatException('CUDA GPU設定パス不正');
 final tmp=await file.parent.createTemp('.cuda-device546-');
 try{final candidate=File('${tmp.path}/selection');await candidate.writeAsString(uuid??'auto',flush:true);await candidate.rename(file.path);}finally{await tmp.delete(recursive:true);}
}

final _vulkanUuid548=RegExp(r'^[0-9a-f]{32}$');
bool validVulkanUuid548(String value)=>_vulkanUuid548.hasMatch(value)&&value!='00000000000000000000000000000000';
Future<String?> readVulkanPreference548(File file)async{
 final type=await FileSystemEntity.type(file.path,followLinks:false);
 if(type==FileSystemEntityType.notFound)return null;
 if(type!=FileSystemEntityType.file||await file.length()>32)throw const FormatException('Vulkan GPU設定不正');
 final value=await file.readAsString();if(value=='auto')return null;
 if(!validVulkanUuid548(value))throw const FormatException('Vulkan GPU設定不正');return value;
}
Future<void> writeVulkanPreference548(File file,String? uuid)async{
 if(uuid!=null&&!validVulkanUuid548(uuid))throw const FormatException('Vulkan UUID不正');
 await file.parent.create(recursive:true);
 final type=await FileSystemEntity.type(file.path,followLinks:false);
 if(type!=FileSystemEntityType.notFound&&type!=FileSystemEntityType.file)throw const FormatException('Vulkan GPU設定パス不正');
 final tmp=await file.parent.createTemp('.vulkan-device548-');
 try{final candidate=File('${tmp.path}/selection');await candidate.writeAsString(uuid??'auto',flush:true);await candidate.rename(file.path);}finally{await tmp.delete(recursive:true);}
}

final _metalBootId549=RegExp(r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}:[0-9a-f]{16}$');
bool validMetalBootId549(String value)=>value.length==53&&_metalBootId549.hasMatch(value)&&!value.startsWith('00000000-0000-0000-0000-000000000000:')&&!value.endsWith(':0000000000000000');
Future<String?> readMetalPreference549(File file)async{
 final type=await FileSystemEntity.type(file.path,followLinks:false);
 if(type==FileSystemEntityType.notFound)return null;
 if(type!=FileSystemEntityType.file||await file.length()>53)throw const FormatException('Metal GPU設定不正');
 final value=await file.readAsString();if(value=='auto')return null;
 if(!validMetalBootId549(value))throw const FormatException('Metal GPU設定不正');return value;
}
Future<void> writeMetalPreference549(File file,String? id)async{
 if(id!=null&&!validMetalBootId549(id))throw const FormatException('Metal GPU識別情報不正');
 await file.parent.create(recursive:true);
 final type=await FileSystemEntity.type(file.path,followLinks:false);
 if(type!=FileSystemEntityType.notFound&&type!=FileSystemEntityType.file)throw const FormatException('Metal GPU設定パス不正');
 final tmp=await file.parent.createTemp('.metal-device549-');
 try{final candidate=File('${tmp.path}/selection');await candidate.writeAsString(id??'auto',flush:true);await candidate.rename(file.path);}finally{await tmp.delete(recursive:true);}
}
