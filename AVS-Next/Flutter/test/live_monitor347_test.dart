import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/core.dart';
import 'package:avs_next/project_transport.dart';
import 'project_transport_test.dart' show FakeAudio,turn;

class MonitorAudio extends FakeAudio {
  Json? snapshot;
  bool repeating=false;
  @override Future<void> start(Json project,int start,int duration,{bool repeat=false}) {
    snapshot=project;repeating=repeat;expect(start,0);expect(duration,1000);
    return super.start(project,start,duration,repeat:repeat);
  }
}
Json monitorFixture()=>{'tick':500,'project':{'tick_rate':1000,
  'lanes':[{'id':'l','loop_enabled':true,'gain':1},{'id':'other','solo':true}],
  'assets':[{'id':'live','path':'avs-live://a','kind':'image'},{'id':'file','path':'f.wav','kind':'audio'}],
  'nodes':[{'id':'folder','lane':'l','start':100,'duration':500},{'id':'active','parent':'folder','asset':'live','lane':'l','start':200,'duration':10},{'id':'future','asset':'live','lane':'l','start':600,'duration':10},{'id':'file','asset':'file','lane':'other','start':0,'duration':1000}],
  'daw_bus':{'routes':{}},'daw_saved_fx':[{'lane':'l'}]}};
void main(){
  test('monitor snapshot selects live clips at fixed playhead and preserves all lanes',(){
    final state=monitorFixture();final t=ProjectTransport(readState:()=>state,canPlay:()=>true,seekCore:(v)=>state['tick']=v,changed:(){},reportError:(_){},createAudio:()=>FakeAudio(),createMonitorAudio:()=>MonitorAudio(),isCaptureAudioActive:(p)=>p=='avs-live://a');
    final p=t.liveMonitorSnapshot();expect((p['nodes'] as List).map((n)=>n['id']),['active']);expect(p['nodes'][0]['parent'],isNull);expect(p['nodes'][0]['start'],0);expect(p['nodes'][0]['duration'],1000);expect(p['lanes'],state['project']['lanes']);expect(p['daw_saved_fx'],isEmpty);expect(state['project']['nodes'][1]['parent'],'folder');t.close();
  });
  test('monitor does not move playhead and releases before playback',()async{
    final state=monitorFixture(),m=MonitorAudio(),a=FakeAudio();final errors=<String>[];
    final t=ProjectTransport(readState:()=>state,canPlay:()=>true,seekCore:(v)=>state['tick']=v,changed:(){},reportError:errors.add,createAudio:()=>a,createMonitorAudio:()=>m,isCaptureAudioActive:(p)=>p=='avs-live://a');
    final opening=t.toggleMonitor();await turn();expect(t.monitoring,isTrue);expect(t.running,isFalse);expect(m.repeating,isTrue);m.ready.complete();await opening;
    expect(state['tick'],500);t.updateMix(t.lanes);expect(m.mixes,1);await expectLater(t.capturePosition(500),throwsStateError);
    final playing=t.toggle();await turn();expect(m.closes,1);expect(a.starts,0);m.release.complete();await turn();expect(a.starts,1);a.ready.complete();await playing;
    t.stop();a.release.complete();await t.stopAndDrain();expect(errors,isEmpty);t.close();
  });
  test('capture loss stops pending monitor, never resumes implicitly',()async{
    final state=monitorFixture(),m=MonitorAudio();var active=true;
    final t=ProjectTransport(readState:()=>state,canPlay:()=>true,seekCore:(v)=>state['tick']=v,changed:(){},reportError:(_){},createAudio:()=>FakeAudio(),createMonitorAudio:()=>m,isCaptureAudioActive:(p)=>active&&p=='avs-live://a');
    final opening=t.toggleMonitor();await turn();active=false;t.captureChanged();expect(t.monitoring,isFalse);m.ready.complete();m.release.complete();await opening;await t.stopAndDrain();expect(m.closes,1);active=true;t.captureChanged();expect(t.monitoring,isFalse);expect(m.starts,1);t.close();
  });
}
