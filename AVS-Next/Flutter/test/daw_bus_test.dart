import 'package:flutter_test/flutter_test.dart';
import '../lib/daw_bus.dart';
void main(){
 test('old project is direct MAIN, independent draft',(){final draft=dawBusDraft({});expect(draft['groups'],isEmpty);expect(draft['returns'],isEmpty);expect(busLabel(0),'MAIN');});
 test('editing a route draft does not mutate shared snapshot',(){final Map<String,dynamic> p={'daw_bus':{'groups':[{'gain':1.0,'output':0}],'returns':[{'gain':0.8,'a':41,'b':73,'output':0}],'routes':{'lane-1':{'output':1,'sends':[0.5]}}}};final d=dawBusDraft(p);d['groups'][0]['gain']=0.25;d['routes']['lane-1']['sends'][0]=0.1;final original=p['daw_bus']!;expect((original['groups'] as List)[0]['gain'],1.0);expect(((original['routes'] as Map)['lane-1']['sends'] as List)[0],0.5);});
 test('bus FX draft owns EQ array',(){final Map<String,dynamic> p={'daw_bus':{'groups':[{'gain':1.0,'output':0,'fx':{'eq':[0,0,0,0,0],'compressor':0.5,'reverb':0.0,'bypass':false}}]}};final d=dawBusDraft(p);d['groups'][0]['fx']['eq'][0]=6;expect((p['daw_bus']!['groups']![0]['fx'] as Map)['eq'][0],0);});
}
