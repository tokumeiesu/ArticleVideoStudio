import 'dart:io';
import 'dart:math' as math;

// Called only by the Linux/Android or macOS adapters. OS-specific collection
// stays behind the adapter; admission does not assume total RAM is available.
int? parseMemAvailable(String text){
 final m=RegExp(r'^MemAvailable:\s+([0-9]+) kB\s*$',multiLine:true).firstMatch(text);
 final kb=m==null?null:int.tryParse(m.group(1)!);return kb==null||kb<0||kb>1024*1024*1024*1024?null:kb*1024;
}
Future<int?> procAvailableBytes()async{
 try{
  final host=parseMemAvailable(await File('/proc/meminfo').readAsString());if(host==null)return null;
  // Honor visible cgroup v2 limits; some mobile sandboxes cannot read these.
  final max=File('/sys/fs/cgroup/memory.max'),current=File('/sys/fs/cgroup/memory.current');
  if(await max.exists()&&await current.exists()){
   final cap=(await max.readAsString()).trim();if(cap!='max'){final c=int.tryParse(cap),used=int.tryParse((await current.readAsString()).trim());if(c==null||used==null||c<0||used<0)return null;return math.min(host,math.max(0,c-used));}
  }
  return host;
 }catch(_){return null;}
}
int? parseVmStat(String text){
 final page=RegExp(r'page size of ([0-9]+) bytes').firstMatch(text),free=RegExp(r'^Pages free:\s+([0-9]+)\.$',multiLine:true).firstMatch(text),inactive=RegExp(r'^Pages inactive:\s+([0-9]+)\.$',multiLine:true).firstMatch(text);
 if(page==null||free==null||inactive==null)return null;
 final p=int.tryParse(page.group(1)!),f=int.tryParse(free.group(1)!),i=int.tryParse(inactive.group(1)!);
 if(p==null||f==null||i==null||p<4096||p>65536||f>1<<34||i>1<<34)return null;return p*(f+i);
}
Future<int?> macAvailableBytes()async{
 try{final result=await Process.run('/usr/bin/vm_stat',[]).timeout(const Duration(seconds:5));return result.exitCode==0&&result.stdout is String?parseVmStat(result.stdout as String):null;}catch(_){return null;}
}
