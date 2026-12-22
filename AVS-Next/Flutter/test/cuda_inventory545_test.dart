import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/cuda_inventory545.dart';
import 'package:avs_next/inference_memory.dart';
void main(){
 final first={'uuid':'GPU-00000000-0000-0000-0000-000000000001','ordinal':0,'arch':89,'free':4*memoryGiB,'total':8*memoryGiB};
 final second={'uuid':'GPU-00000000-0000-0000-0000-000000000002','ordinal':1,'arch':120,'free':8*memoryGiB,'total':16*memoryGiB};
 test('physical CUDA identities and distinct memory',(){final rows=parseCudaInventory545(jsonEncode([first,second]));expect(rows[1].label,'CUDA1 · SM 12.0');expect(rows[0].free,4*memoryGiB);expect(rows[1].total,16*memoryGiB);});
 test('malformed, duplicate, stale ordinal and impossible memory rejected',(){for(final bad in [[first,{...second,'uuid':first['uuid']}],[first,{...second,'ordinal':0}],[{...first,'free':9*memoryGiB}],[{...first,'uuid':'cuda0'}]]){expect(()=>parseCudaInventory545(jsonEncode(bad)),throwsFormatException);}});
 test('device pool accounting never mixes physical GPUs',(){final m=InferenceMemory(),now=DateTime.now();final a=m.reserve(MemoryBudget(now,32*memoryGiB,devicePool:first['uuid'] as String,device:8*memoryGiB),MemoryNeed('A',memoryGiB,devicePool:first['uuid'] as String,device:3*memoryGiB),now);final b=m.reserve(MemoryBudget(now,32*memoryGiB,devicePool:second['uuid'] as String,device:16*memoryGiB),MemoryNeed('B',memoryGiB,devicePool:second['uuid'] as String,device:4*memoryGiB),now);expect(m.reservedDeviceFor(first['uuid'] as String),3*memoryGiB);expect(m.reservedDeviceFor(second['uuid'] as String),4*memoryGiB);expect(m.reservedDevice,7*memoryGiB);a.release();expect(m.reservedDeviceFor(first['uuid'] as String),0);b.release();expect(m.claims,isEmpty);});
}
