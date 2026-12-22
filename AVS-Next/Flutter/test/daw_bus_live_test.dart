import 'package:flutter_test/flutter_test.dart';
import '../lib/daw_bus_stages.dart';
import '../lib/daw_live_plugin.dart';
void main(){
 final project=<String,dynamic>{'daw_bus':{'groups':[{'gain':1,'output':0}],'returns':[{'gain':1,'output':1}],'routes':{}}};
 DawLiveInsert config()=>DawLiveInsert(python:'python',plugin:'test.clap',name:'',parameters:[]);
 test('RETURN precedes nested group, stable equal-depth order and cycle rejection',(){
   final nested=<String,dynamic>{'daw_bus':{'groups':[{'output':0},{'output':1},{'output':1},{'output':2}],'returns':[{'output':4},{'output':0}]}};
   expect(dawBusProcessingOrder(nested),[1,2,36,34,35,33]);
   expect(()=>dawBusProcessingOrder({'daw_bus':{'groups':[{'output':1}]}}),throwsStateError);
 });
 test('stage identities distinguish RETURN and BUS and snapshot independently',(){
   expect(dawBusStageIds(project),[1,33]);
   final a=DawBusPreviewInsert(1,dawBusGraphIdentity(project),config());final b=DawBusPreviewInsert(33,dawBusGraphIdentity(project),config());
   validateDawBusChain(project,[a,b]);expect(a.label,'RETURN 1');expect(b.label,'BUS 1');expect(a.exportSnapshot().config,isNot(same(a.config)));
   expect(()=>validateDawBusChain(project,[a,a]),throwsStateError);
   expect(()=>validateDawBusChain(project,[DawBusPreviewInsert(34,a.graph,config())]),throwsStateError);
   expect(()=>validateDawBusChain(project,List.generate(5,(_)=>DawBusPreviewInsert(1,a.graph,config()))),throwsStateError);
   final edited=<String,dynamic>{'daw_bus':{'groups':[{'gain':.5,'output':0}],'returns':[{'gain':1,'output':1}],'routes':{}}};
   expect(()=>validateDawBusChain(edited,[a]),throwsStateError);
 });
 test('saved BUS routes require matching authorized connection and order',(){
   final a=DawBusPreviewInsert(1,dawBusGraphIdentity(project),config());final b=DawBusPreviewInsert(33,a.graph,config());
   final saved={...project,'daw_saved_fx':[{'bus':1,'bus_graph':a.graph,'plugin':a.config.plugin,'name':a.config.name},{'bus':33,'bus_graph':b.graph,'plugin':b.config.plugin,'name':b.config.name}]};
   requireSavedDawBusFx(saved,[a,b]);
   expect(()=>requireSavedDawBusFx(saved,[]),throwsStateError);expect(()=>requireSavedDawBusFx(saved,[b,a]),throwsStateError);
   expect(()=>requireSavedDawBusFx({...saved,'daw_bus':{'groups':[],'returns':[],'routes':{}}},[a,b]),throwsStateError);
   requireSavedDawBusFx(project,[]);
 });
}
