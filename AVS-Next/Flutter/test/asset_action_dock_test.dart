import 'package:flutter_test/flutter_test.dart';
import '../lib/asset_action_dock.dart';
void main(){test('asset action preview stays local with eased segments',(){final track=<String,dynamic>{'property':'opacity','keys':[{'millisecond':100,'value':0.0,'ease_out':'ease-in'},{'millisecond':500,'value':1.0}]};expect(sampleActionTrack(track,0),0);expect(sampleActionTrack(track,300),.25);expect(sampleActionTrack(track,1000),1);});}
