import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/core.dart';
import 'package:avs_next/project_transport.dart';

class FakeAudio implements TransportAudio {
  final events=StreamController<void>.broadcast(sync:true);
  final ready=Completer<void>();
  final release=Completer<void>();
  int starts=0,closes=0,mixes=0;
  @override Stream<void> get completed=>events.stream;
  @override Future<void> start(Json project,int start,int duration,{bool repeat=false}){starts++;return ready.future;}
  @override Future<Duration?> position() async=>Duration.zero;
  @override int get consumedFrames=>0;
  @override Json get meters=>{};
  @override void updateMix(List<Json> lanes){mixes++;}
  @override Future<void> close() async{closes++;await ready.future;await release.future;await events.close();}
}
class FailingAudio601 extends FakeAudio {
  @override Future<void> close() async {closes++;await events.close();}
}
Json fixture()=>{'tick':0,'project':{'tick_rate':1000,'assets':[{'id':'a','kind':'audio'}],'lanes':[{'id':'l'}],'nodes':[{'id':'n','asset':'a','lane':'l','start':0,'duration':1000}]}};
Future<void> turn()=>Future<void>.delayed(Duration.zero);
void main(){
  test('one transport serializes old device release before a restart',()async{
    final state=fixture();final a=FakeAudio(),b=FakeAudio();var created=0;final errors=<String>[];
    final t=ProjectTransport(readState:()=>state,canPlay:()=>true,seekCore:(v)=>state['tick']=v,changed:(){},reportError:errors.add,createAudio:()=>created++==0?a:b);
    final first=t.toggle();await turn();expect(a.starts,1);expect(t.running,isTrue);
    t.stop();final second=t.toggle();await turn();expect(a.closes,1);expect(b.starts,0);
    a.ready.complete();await first;await turn();expect(b.starts,0);
    a.release.complete();await turn();expect(b.starts,1);
    b.ready.complete();await second;expect(t.canUpdateMix,isTrue);t.updateMix(t.lanes);expect(b.mixes,1);
    b.events.add(null);expect(state['tick'],1000);expect(t.running,isFalse);
    b.release.complete();await turn();expect(b.closes,1);expect(errors,isEmpty);t.close();
  });
  test('PCM startup failure keeps the visual clock running',()async{
    final state=fixture(),audio=FailingAudio601();final errors=<String>[];
    final t=ProjectTransport(readState:()=>state,canPlay:()=>true,seekCore:(v)=>state['tick']=v,changed:(){},reportError:errors.add,createAudio:()=>audio);
    final opening=t.toggle();await turn();audio.ready.completeError(StateError('PCM fixture'));await opening;
    expect(t.running,isTrue);expect(t.hasAudio,isFalse);expect(errors.single,contains('PCM fixture'));
    await Future<void>.delayed(const Duration(milliseconds:60));expect(state['tick'],greaterThan(0));
    audio.release.complete();t.close();
  });
  test('busy and closed transports reject play; seek stops pending audio',()async{
    final state=fixture();final audio=FakeAudio();var allowed=false,created=0;final errors=<String>[];
    final t=ProjectTransport(readState:()=>state,canPlay:()=>allowed,seekCore:(v)=>state['tick']=v,changed:(){},reportError:errors.add,createAudio:(){created++;return audio;});
    await t.toggle();expect(created,0);t.setRepeat(true);expect(t.repeat,isTrue);
    allowed=true;final start=t.toggle();await turn();expect(created,1);t.seek(400);expect(state['tick'],400);expect(t.running,isFalse);
    audio.ready.complete();audio.release.complete();await start;await turn();expect(audio.closes,1);expect(errors,isEmpty);
    t.close();await t.toggle();t.seek(500);expect(state['tick'],400);expect(created,1);
  });
  test('overdub clock uses device position and drain releases playback',()async{
    final state=fixture(),audio=FakeAudio();
    state['tick']=120;
    final t=ProjectTransport(readState:()=>state,canPlay:()=>true,seekCore:(v)=>state['tick']=v,changed:(){},reportError:(_){},createAudio:()=>audio);
    await expectLater(t.capturePosition(120),throwsStateError);
    final opening=t.toggle();await turn();await expectLater(t.capturePosition(120),throwsStateError);
    audio.ready.complete();await opening;
    state['tick']=150;expect(await t.capturePosition(120),120);
    final draining=t.stopAndDrain();await turn();expect(t.running,isFalse);expect(audio.closes,1);
    audio.release.complete();await draining;await expectLater(t.capturePosition(120),throwsStateError);t.close();
  });
  test('exclusive instrument preview drains previous audio and blocks timeline',()async{
    final state=fixture();final audio=FakeAudio();var created=0,acquired=false;
    final t=ProjectTransport(readState:()=>state,canPlay:()=>true,seekCore:(v)=>state['tick']=v,changed:(){},reportError:(_){},createAudio:(){created++;return audio;});
    final start=t.toggle();await turn();audio.ready.complete();await start;t.stop();
    final lease=t.acquireInstrumentPreview().then((release){acquired=true;return release;});await turn();
    expect(t.running,isTrue);expect(acquired,isFalse);await t.toggle();expect(created,1);
    await expectLater(t.acquireInstrumentPreview(),throwsStateError);
    audio.release.complete();final release=await lease;expect(acquired,isTrue);release();expect(t.running,isFalse);
    final second=await t.acquireInstrumentPreview();release();expect(t.running,isTrue);second();expect(t.running,isFalse);t.close();
  });
}
