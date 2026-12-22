import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/inference_memory.dart';
import 'package:avs_next/platform/memory_probe.dart';

void main(){
 test('legacy peak formulas and input bounds',(){
  expect(inferencePeak(InferenceWork.llm,memoryGiB),3*memoryGiB);
  expect(inferencePeak(InferenceWork.image,memoryGiB),5*memoryGiB);
  expect(inferencePeak(InferenceWork.bert,memoryGiB),4*memoryGiB);
  expect(()=>inferencePeak(InferenceWork.speech,0),throwsArgumentError);
 });
 test('outstanding estimates block competing host claims and release is idempotent',(){
  final m=InferenceMemory(),now=DateTime.now();final b=MemoryBudget(now,8*memoryGiB);
  final a=m.reserve(b,const MemoryNeed('A',4*memoryGiB),now);
  expect(()=>m.reserve(b,const MemoryNeed('B',3*memoryGiB),now),throwsStateError);
  expect(m.reservedHost,4*memoryGiB);a.release();a.release();
  final c=m.reserve(b,const MemoryNeed('B',3*memoryGiB),now);c.release();expect(m.claims,isEmpty);
 });
 test('stale/future samples and unverified dedicated pool refused',(){
  final m=InferenceMemory(),now=DateTime.now();const n=MemoryNeed('A',memoryGiB);
  for(final t in [now.subtract(const Duration(seconds:16)),now.add(const Duration(seconds:1))]){expect(()=>m.reserve(MemoryBudget(t,8*memoryGiB),n,now),throwsStateError);}
  expect(()=>m.reserve(MemoryBudget(now,8*memoryGiB),const MemoryNeed('gpu',memoryGiB,devicePool:'physical-0',device:memoryGiB),now),throwsStateError);
  expect(m.claims,isEmpty);
 });
 test('dedicated physical pool is distinct, shared memory counted once',(){
  final m=InferenceMemory(),now=DateTime.now();final b=MemoryBudget(now,16*memoryGiB,devicePool:'gpu-0',device:4*memoryGiB);
  final a=m.reserve(b,const MemoryNeed('A',memoryGiB,devicePool:'gpu-0',device:2*memoryGiB),now);
  expect(()=>m.reserve(b,const MemoryNeed('B',memoryGiB,devicePool:'gpu-0',device:2*memoryGiB),now),throwsStateError);
  final shared=m.reserve(b,const MemoryNeed('shared',2*memoryGiB),now);expect(m.reservedHost,3*memoryGiB);shared.release();a.release();
 });
 test('async failure and cancellation after probe do not leak reservations',()async{
  final m=InferenceMemory();const need=MemoryNeed('A',memoryGiB);Future<int?> probe()async=>8*memoryGiB;
  await expectLater(m.run<void>(need,()async{throw StateError('worker failed');},probe:probe),throwsStateError);expect(m.claims,isEmpty);
  var cancelled=false;final p=Completer<int?>();final job=m.run<void>(need,()async{fail('must not start');},probe:()=>p.future,check:(){if(cancelled)throw StateError('cancelled');});cancelled=true;p.complete(8*memoryGiB);await expectLater(job,throwsStateError);expect(m.claims,isEmpty);
  await expectLater(m.run<void>(need,()async{fail('must not start');},probe:()async=>null,advisory:false),throwsStateError);
 });
 test('async dedicated probe reserves both pools and releases on failure',()async{
  final m=InferenceMemory();const need=MemoryNeed('CUDA image',memoryGiB,devicePool:'nvidia-single-0',device:2*memoryGiB);
  final gate=Completer<void>(),started=Completer<void>();
  final job=m.run(need,()async{started.complete();await gate.future;},probe:()async=>16*memoryGiB,deviceProbe:()async=>4*memoryGiB);
  await started.future;expect(m.reservedDevice,2*memoryGiB);expect(m.reservedHost,memoryGiB);
  await expectLater(m.run<void>(need,()async{fail('no competing claim');},probe:()async=>16*memoryGiB,deviceProbe:()async=>4*memoryGiB,advisory:false),throwsStateError);
  gate.complete();await job;expect(m.reservedDevice,0);expect(m.reservedHost,0);
  await expectLater(m.run<void>(need,()async{throw StateError('worker failed');},probe:()async=>16*memoryGiB,deviceProbe:()async=>4*memoryGiB),throwsStateError);expect(m.claims,isEmpty);
 });
 test('async missing device probe and cancellation cannot start a dedicated job',()async{
  final m=InferenceMemory();const need=MemoryNeed('CUDA image',memoryGiB,devicePool:'nvidia-single-0',device:memoryGiB);
  await expectLater(m.run<void>(need,()async{fail('unknown VRAM');},probe:()async=>8*memoryGiB,advisory:false),throwsStateError);
  var cancelled=false;final pending=Completer<int?>(),started=Completer<void>();
  final job=m.run<void>(need,()async{fail('cancelled');},probe:()async=>8*memoryGiB,deviceProbe:(){started.complete();return pending.future;},check:(){if(cancelled)throw StateError('cancelled');});
  await started.future;cancelled=true;pending.complete(8*memoryGiB);await expectLater(job,throwsStateError);expect(m.claims,isEmpty);
 });
 test('exclusive initial setup blocks reservations until worker exits',()async{
  final m=InferenceMemory();final p=Completer<void>();final f=m.runExclusiveSetup('image',()=>p.future);
  expect(m.exclusiveSetup,'image');final now=DateTime.now();expect(()=>m.reserve(MemoryBudget(now,16*memoryGiB),const MemoryNeed('A',memoryGiB),now),throwsStateError);
  p.complete();await f;expect(m.exclusiveSetup,isNull);
  await expectLater(m.runExclusiveSetup<void>('llm',()async{throw StateError('failed');}),throwsStateError);expect(m.exclusiveSetup,isNull);
 });
 test('exclusive lease notifies exactly once on acquire and release',(){
  final m=InferenceMemory();var count=0;m.addListener(()=>count++);
  final lease=m.claimExclusive('setup');expect(count,1);lease.release();lease.release();
  expect(count,2);expect(m.exclusiveSetup,isNull);m.dispose();
 });
 test('session lease retains admission and stale release cannot clear a new session',(){
  final m=InferenceMemory();final a=m.claimExclusive('Aivis');
  expect(()=>m.claimExclusive('Teto'),throwsStateError);
  final now=DateTime.now();expect(()=>m.reserve(MemoryBudget(now,16*memoryGiB),const MemoryNeed('speech',memoryGiB),now),throwsStateError);
  a.release();final b=m.claimExclusive('Teto');a.release();expect(m.exclusiveSetup,'Teto');b.release();expect(m.exclusiveSetup,isNull);
 });
 test('CUDA LLM shares the CUDA image pool and holds both leases until completion',()async{
  final m=InferenceMemory();final now=DateTime.now();final budget=MemoryBudget(now,24*memoryGiB,devicePool:'nvidia-single-0',device:8*memoryGiB);
  final image=m.reserve(budget,const MemoryNeed('image',memoryGiB,devicePool:'nvidia-single-0',device:3*memoryGiB),now);
  final routes=<String>[];await m.runWindowsLlama<void>(512*memoryMiB,(route)async{routes.add(route);},cuda:true,vulkan:true,report:(_){},probe:()async=>24*memoryGiB,deviceProbe:()async=>8*memoryGiB);
  expect(routes,['generate-cpu']);expect(m.reservedDevice,3*memoryGiB);image.release();
  await m.runWindowsLlama<void>(512*memoryMiB,(route)async{expect(route,'generate-cuda');expect(m.reservedDevice,5632*memoryMiB);expect(m.reservedHost,5120*memoryMiB);},cuda:true,vulkan:true,report:(_){},probe:()async=>24*memoryGiB,deviceProbe:()async=>8*memoryGiB);
  expect(m.claims,isEmpty);
 });
 test('Vulkan exclusive admission and no fallback after CUDA worker starts',()async{
  final m=InferenceMemory();final routes=<String>[];
  await m.runWindowsLlama<void>(512*memoryMiB,(route)async{routes.add(route);expect(m.exclusiveSetup,isNotNull);},cuda:true,vulkan:true,report:(_){},probe:()async=>24*memoryGiB,deviceProbe:()async=>null);
  await expectLater(m.runWindowsLlama<void>(512*memoryMiB,(route)async{routes.add(route);throw StateError('worker failed');},cuda:true,vulkan:true,report:(_){},probe:()async=>24*memoryGiB,deviceProbe:()async=>8*memoryGiB),throwsStateError);
  expect(routes,['generate-vulkan','generate-cuda']);expect(m.claims,isEmpty);expect(m.exclusiveSetup,isNull);
 });
 test('cancellation during CUDA sampling does not select another backend',()async{
  final m=InferenceMemory();var cancelled=false;final started=Completer<void>(),sample=Completer<int?>();
  final task=m.runWindowsLlama<void>(512*memoryMiB,(_)async{fail('cancelled');},cuda:true,vulkan:true,report:(_){},probe:()async=>24*memoryGiB,deviceProbe:(){started.complete();return sample.future;},check:(){if(cancelled)throw StateError('cancelled');});
  await started.future;cancelled=true;sample.complete(8*memoryGiB);await expectLater(task,throwsStateError);expect(m.claims,isEmpty);expect(m.exclusiveSetup,isNull);
 });
 test('advisory memory permits larger models and unknown samples',()async{
  final m=InferenceMemory();const need=MemoryNeed('large model',200*memoryGiB,devicePool:'gpu',device:100*memoryGiB);
  for(final host in <int?>[0,null,512*memoryMiB]){await m.run(need,()async{expect(m.reservedHost,need.host);expect(m.reservedDevice,need.device);},probe:()async=>host,deviceProbe:()async=>0);expect(m.claims,isEmpty);}
 });
 test('OS sample parsers never substitute total memory',(){
  expect(parseMemAvailable('MemTotal: 4000000 kB\nMemAvailable: 2000000 kB\n'),2048000000);
  expect(parseMemAvailable('MemTotal: 4000000 kB'),isNull);
  expect(parseVmStat('Mach Virtual Memory Statistics: (page size of 16384 bytes)\nPages free: 10.\nPages inactive: 20.\n'),491520);
  expect(parseVmStat('Pages free: 10.'),isNull);
 });
}
