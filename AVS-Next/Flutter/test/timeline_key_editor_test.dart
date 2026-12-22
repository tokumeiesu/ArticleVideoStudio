import 'package:flutter_test/flutter_test.dart';
import '../lib/timeline_key_editor.dart';
void main(){
 test('outgoing channel ease uses the source clock',(){final n=<String,dynamic>{'start':100,'source_in':25,'transform_keys':[{'tick':75,'ease_out':[{'channel':'x','mode':'ease-in'}]}]};expect(channelEaseAt(n,'x',150),'ease-in');expect(channelEaseAt(n,'y',150),'linear');expect(channelEaseAt(n,'x',75),'linear');});
 test('legacy normalized segment progress',(){expect(keyProgress('ease-in',.5),.25);expect(keyProgress('ease-out',.5),.75);expect(keyProgress('ease-in-out',.5),.5);expect(keyProgress('step',.999),0);expect(keyProgress('step',1),1);for(final mode in keyEaseLabels.keys){expect(keyProgress(mode,-1),0);expect(keyProgress(mode,2),1);}});
}
