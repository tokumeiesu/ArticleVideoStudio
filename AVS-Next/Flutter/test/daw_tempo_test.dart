import 'package:flutter_test/flutter_test.dart';
import '../lib/daw_tempo.dart';
import '../lib/dock_registry.dart';
import '../lib/music_docks.dart';
void main(){
 test('old project defaults to 120 4/4, changes keep musical and project time separate',(){final old=TempoMap.fromProject({});expect(old.seconds(1920),2);final map=TempoMap(const [TempoPoint(0,120,4,4),TempoPoint(1920,60,3,4)]);expect(map.seconds(2400),3);expect(map.tickAt(3),2400);expect(map.snappedTick(2.13),2040);expect(map.grid(0,6,100).any((m)=>m.label=='2.1'&&m.seconds==2),true);expect(map.grid(0,6,100).any((m)=>m.label=='3.1'&&m.seconds==5),true);});
 test('tempo-only change does not start another measure',(){final map=TempoMap(const [TempoPoint(0,120,4,4),TempoPoint(480,60,4,4)]);expect(map.grid(0,4,100).firstWhere((m)=>m.label=='2.1').seconds,3.5);expect(map.grid(1,2,100).every((m)=>m.seconds>=1&&m.seconds<=2),true);});
 test('mixer and transport registered and meters use real stereo values',(){for(final name in ['ミキサー','音楽トランスポート']){expect(dockRegistration(name,[])?.role,DockRole.module);expect(primaryDockCatalog([]),contains(name));}expect(stereoPeaks([.5,.25]),[.5,.25]);expect(stereoPeaks(null),[0,0]);expect(dbLabel(1),'0.0 dB');});
}
