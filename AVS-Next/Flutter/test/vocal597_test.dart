import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import '../lib/midi_docks.dart';
import '../lib/vocal_wave587.dart';

void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('gray envelope stays below notes and does not paint rests',(tester)async{
    await tester.runAsync(() async {
    final recorder=ui.PictureRecorder(),canvas=ui.Canvas(recorder);
    final clock=MidiClock(480,[{'tick':0,'us':500000}]);
    const envelope=VocalEnvelope587(1,.05,[255,255,255,255,255,255,255,255,255,255,0,0,0,0,0,0,0,0,0,0]);
    VocalWavePainter597(envelope,clock,0,960,[{'start':0,'length':480,'pitch':60}],60,22,-1).paint(canvas,const ui.Size(200,100));
    final picture=recorder.endRecording();final image=await picture.toImage(200,100);final bytes=await image.toByteData(format:ui.ImageByteFormat.rawRgba);
    int alpha(int x,int y)=>bytes!.getUint8((y*200+x)*4+3);
    expect(alpha(30,37),greaterThan(0));expect(alpha(30,10),0);expect(alpha(150,37),0);image.dispose();picture.dispose();
    });
    expect(tester.takeException(),isNull);
  }, timeout: const Timeout(Duration(seconds: 90)));
}
