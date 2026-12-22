import 'dart:math' as math;
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'platform/native_library.dart' as platform;

// Port of Foundation StudioInferenceMemoryR123a. Application-isolate admission
// accounting, not an allocator, a measurement of peak consumption or a VRAM probe.
const memoryMiB=1024*1024;
const memoryGiB=1024*memoryMiB;
const _maxBytes=1024*1024*memoryGiB;
enum InferenceWork { llm, whisper, image, speech, bert }
int inferencePeak(InferenceWork work,int modelBytes){
 if(modelBytes<=0)throw ArgumentError('モデル容量不正');
 return switch(work){InferenceWork.llm=>2*modelBytes+memoryGiB,InferenceWork.image=>2*modelBytes+3*memoryGiB,InferenceWork.whisper||InferenceWork.speech||InferenceWork.bert=>3*modelBytes+memoryGiB};
}
// Foundation StudioAutoAcceleratorR141ifix14f.DraftBytes at 16k context,
// plus the original 512 MiB dedicated margin. Same physical pool as CUDA SD.
int llamaCudaNeed(int modelBytes){
 if(modelBytes<=0)throw ArgumentError('LLMモデル容量不正');
 return inferencePeak(InferenceWork.llm,modelBytes)+3*memoryGiB+512*memoryMiB;
}
class MemoryBudget {
 const MemoryBudget(this.captured,this.host,{this.devicePool,this.device});
 final DateTime captured;final int host;final String? devicePool;final int? device;
}
class MemoryNeed {
 const MemoryNeed(this.work,this.host,{this.devicePool,this.device=0});
 final String work;final int host;final String? devicePool;final int device;
}
class MemoryLease {
 MemoryLease._(this._owner,this._id);
 InferenceMemory? _owner;final int _id;
 void release(){final owner=_owner;_owner=null;owner?._release(_id);}
}
class ExclusiveInferenceLease {
 ExclusiveInferenceLease._(this._owner);
 InferenceMemory? _owner;
 void release(){final owner=_owner;_owner=null;owner?._releaseExclusive();}
}
class InferenceMemory extends ChangeNotifier {
 final _claims=<int,MemoryNeed>{};int _next=0;String? _exclusiveSetup;
 String? get exclusiveSetup=>_exclusiveSetup;
 static const editingHost=512*memoryMiB,editingDevice=256*memoryMiB;
 static const maxAge=Duration(seconds:15);
 List<MemoryNeed> get claims=>List.unmodifiable(_claims.values);
 int get reservedDevice=>_claims.values.fold(0,(int sum,n)=>sum+n.device);
 int reservedDeviceFor(String? pool)=>_claims.values.where((n)=>n.devicePool==pool).fold(0,(int sum,n)=>sum+n.device);
 int get reservedHost=>_claims.values.fold(0,(int sum,n)=>sum+n.host);
 static bool fits(int available,int requested,int outstanding,int editing){
  if(available<0||available>_maxBytes||requested<0||outstanding<0||editing<0)return false;
  final safety=math.max(256*memoryMiB,(available+9)~/10);
  return available-safety-editing-outstanding>=requested;
 }
 MemoryLease reserve(MemoryBudget budget,MemoryNeed need,DateTime now,{bool advisory=false}){
  if(budget.captured.isAfter(now)||now.difference(budget.captured)>maxAge||need.work.trim().isEmpty||need.host<=0||need.device<0)throw StateError('メモリ予算・要求が不正または未確認');
  if(need.device==0?need.devicePool!=null:need.devicePool==null||need.devicePool!.trim().isEmpty||need.devicePool!=budget.devicePool||budget.device==null||budget.device!<0)throw StateError('専用メモリ予算未確認');
  if(_exclusiveSetup!=null)throw StateError('モデル導入・推論検査中: $_exclusiveSetup');
  if(_claims.length>=128)throw StateError('メモリ予約件数上限');
  if(!advisory&&!fits(budget.host,need.host,reservedHost,editingHost))throw StateError('編集余裕を含むRAM予約不足: ${need.work}');
  if(need.device>0){final outstanding=reservedDeviceFor(need.devicePool);if(!advisory&&!fits(budget.device!,need.device,outstanding,editingDevice))throw StateError('専用メモリ予約不足: ${need.work}');}
  final id=++_next;_claims[id]=need;notifyListeners();return MemoryLease._(this,id);
 }
 void _release(int id){if(_claims.remove(id)!=null)notifyListeners();}
 Future<T> run<T>(MemoryNeed need,Future<T> Function() work,{void Function()? check,Future<int?> Function()? probe,Future<int?> Function()? deviceProbe,bool advisory=true})async{
  check?.call();int? available,device;
  try{available=await (probe??platform.environmentHostAvailableBytes)();}catch(_){if(!advisory)rethrow;}
  check?.call();if(need.device>0){try{device=await deviceProbe?.call();}catch(_){if(!advisory)rethrow;}}check?.call();
  if(!advisory&&available==null)throw StateError('利用可能RAMを取得できません: ${need.work}');
  final now=DateTime.now();
  if(advisory&&(!fits(available??0,need.host,reservedHost,editingHost)||(need.device>0&&!fits(device??0,need.device,reservedDeviceFor(need.devicePool),editingDevice))))debugPrint('推定メモリ不足・実ランタイムで読込を試行: ${need.work}');
  final lease=reserve(MemoryBudget(now,available??0,devicePool:need.devicePool,device:need.device>0?(device??0):null),need,now,advisory:advisory);
  try{check?.call();return await work();}finally{lease.release();}
 }
 // Only admission failures may select another route. A started inference is
 // never retried. Vulkan lacks a verified physical pool, so serialize it with
 // every other managed inference rather than guess its GPU identity.
 Future<T> runWindowsLlama<T>(int size,Future<T> Function(String) work,{required bool cuda,required bool vulkan,required void Function(String) report,void Function()? check,Future<int?> Function()? probe,Future<int?> Function()? deviceProbe})async{
  check?.call();
  if(cuda){
   final started=DateTime.now();int? host;try{host=await (probe??platform.environmentHostAvailableBytes)();}catch(_){host=null;}check?.call();
   int? device;try{device=await (deviceProbe??platform.environmentCudaAvailableBytes)();}catch(_){device=null;}check?.call();
   MemoryLease? lease;
   if(host!=null&&device!=null){
    try{lease=reserve(MemoryBudget(started,host,devicePool:'nvidia-single-0',device:device),MemoryNeed('CUDA LLM',llamaCudaNeed(size)-512*memoryMiB,devicePool:'nvidia-single-0',device:llamaCudaNeed(size)),DateTime.now());}on StateError{lease=null;}
   }
   if(lease!=null){try{check?.call();return await work('generate-cuda');}finally{lease.release();}}
   report('CUDA予約不可・モデル読込前に別演算器を検査');
  }
  if(vulkan){
   ExclusiveInferenceLease? lease;
   try{lease=claimExclusive('LLM Vulkan（排他予約）');}on StateError{lease=null;}
   if(lease!=null){try{check?.call();return await work('generate-vulkan');}finally{lease.release();}}
   report('Vulkan排他予約不可・CPUを検査');
  }
  return run(MemoryNeed('LLM CPU',inferencePeak(InferenceWork.llm,size)),()=>work('generate-cpu'),check:check,probe:probe);
 }
 // The exact size of a new desktop model is resolved inside its worker. Hold
 // an exclusive setup slot, then that worker checks the actual file size and
 // fresh RAM for advisory routing before loading.
 void _releaseExclusive(){if(_exclusiveSetup!=null){_exclusiveSetup=null;notifyListeners();}}
 ExclusiveInferenceLease claimExclusive(String work){
  if(work.trim().isEmpty||_exclusiveSetup!=null||_claims.isNotEmpty)throw StateError('他のAI推論・モデル検査を終了してから開始してください');
  _exclusiveSetup=work;notifyListeners();return ExclusiveInferenceLease._(this);
 }
 Future<T> runExclusiveSetup<T>(String work,Future<T> Function() task,{void Function()? check})async{
  check?.call();final lease=claimExclusive(work);
  try{check?.call();return await task();}finally{lease.release();}
 }
 Future<T> runModel<T>(InferenceWork kind,int modelBytes,Future<T> Function() work,{void Function()? check})=>run(MemoryNeed(kind.name,inferencePeak(kind,modelBytes)),work,check:check);
}
final inferenceMemory=InferenceMemory();

// Selection records are untrusted inputs; the workers still validate the full
// descriptor and model SHA before inference. This is admission metadata only.
Future<int> inferenceSelectionBytes(File record,int? maximum,{bool allowMissing=false})async{
 final type=await FileSystemEntity.type(record.path,followLinks:false);
 if(type==FileSystemEntityType.notFound&&allowMissing&&maximum!=null)return maximum;
 if(type!=FileSystemEntityType.file||await record.length()>32768)throw StateError('モデル容量記録不正');
 final value=jsonDecode(await record.readAsString());final size=value is Map?value['size']:null;
 if(size is! int||size<=0||(maximum!=null&&size>maximum))throw StateError('モデル容量記録不正');return size;
}
