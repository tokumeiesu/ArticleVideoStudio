import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/gpu_frame.dart';
void main(){
  test('identical outstanding frames share a single render, not completed frames',() async {
    final frames=InFlightFrames<int>();final gate=Completer<int>();var calls=0;
    Future<int> render(){calls++;return gate.future;}
    final a=frames.run(('scene',768,432),render);
    final b=frames.run(('scene',768,432),render);
    expect(identical(a,b),isTrue);
    gate.complete(7);expect(await a,7);expect(await b,7);expect(calls,1);
    expect(await frames.run(('scene',768,432),() async {calls++;return 8;}),8);expect(calls,2);
  });
  test('different requests and sizes never alias; failures allow retry',() async {
    final frames=InFlightFrames<int>();
    final a=frames.run(('a',768,432),() async=>1);
    final b=frames.run(('b',768,432),() async=>2);
    final c=frames.run(('a',384,216),() async=>3);
    expect(await Future.wait([a,b,c]),[1,2,3]);
    await expectLater(frames.run(('a',768,432),() async=>throw StateError('failed')),throwsStateError);
    expect(await frames.run(('a',768,432),() async=>4),4);
  });
  test('overlapping decode requests clone handles and release original once',() async {
    final frames=SharedDecodedFrames<Object>();final gate=Completer<Object>();
    final original=Object();var creates=0,clones=0,releases=0;
    Future<Object> create(){creates++;return gate.future;}
    Object clone(Object value){expect(identical(value,original),isTrue);clones++;return Object();}
    void release(Object value){expect(identical(value,original),isTrue);releases++;}
    final a=frames.acquire(('a',10,10),create,clone,release);
    final b=frames.acquire(('a',10,10),create,clone,release);
    gate.complete(original);
    final handles=await Future.wait([a,b]);
    expect(identical(handles[0],handles[1]),isFalse);
    expect([creates,clones,releases],[1,2,1]);
    await frames.acquire(('a',10,10),create,clone,release);
    expect([creates,clones,releases],[2,3,2]);
  });
  test('decode failure clears shared entry for retry',() async {
    final frames=SharedDecodedFrames<Object>();final gate=Completer<Object>();var releases=0;
    Future<Object> create()=>gate.future;
    Object clone(Object value)=>Object();void release(Object value){releases++;}
    final a=frames.acquire(('a',10,10),create,clone,release);
    final b=frames.acquire(('a',10,10),create,clone,release);
    final checks=Future.wait([expectLater(a,throwsStateError),expectLater(b,throwsStateError)]);
    gate.completeError(StateError('decode'));await checks;expect(releases,0);
    await frames.acquire(('a',10,10),() async=>Object(),clone,release);expect(releases,1);
  });
}
