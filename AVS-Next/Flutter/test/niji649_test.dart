import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_export649.dart';
import 'niji641_test.dart' show grid641;
import 'niji647_test.dart' show TestRaster651;

Future<void> wait649(bool Function() ready)async{
 final clock=Stopwatch()..start();while(!ready()){if(clock.elapsed>const Duration(seconds:10))throw StateError('test handshake timeout');await Future<void>.delayed(const Duration(milliseconds:5));}
}
void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 test('ordinary project uses existing native path without a bridge',()async{
  final r=await PuppetExport649.run({'assets':[]},{},()async=>{'message':'ok'});expect(r['message'],'ok');
 });
 test('bridge rasterizes two placements and retains memory leases until acknowledgement',()async{
  final root=await Directory.systemTemp.createTemp('niji649-');
  try{
   final model=File('${root.path}/model.inx');await model.writeAsBytes(grid641().encode());
   final store=TestRaster651();final r=await PuppetExport649.run({'assets':[{'kind':'puppet'}]},{'control':root.path},()async{
    final d=Directory('${root.path}/.puppet649'),request=File('${d.path}/request.json'),reply=File('${d.path}/reply.json');
    for(var i=0;i<2;i++){
     final pending=File('${d.path}/request.partial');await pending.writeAsString(jsonEncode({'index':i,'layers':[for(final id in ['a','b']){'path':model.path,'puppet_time647':[i,30],'puppet_id647':id,'puppet_animation648':''}]}));await pending.rename(request.path);
     await wait649(reply.existsSync);final data=jsonDecode(await reply.readAsString());expect(data['index'],i);final paths=(data['paths'] as List).cast<String>();expect(paths.length,2);for(final path in paths){expect(store.read(path).length,768*432*4);expect(File(path).existsSync(),isFalse);}
     await request.delete();await reply.delete();await wait649(()=>store.frames.isEmpty);
    }
    return {'message':'ok'};
   },rasterStore651:store);expect(r['message'],'ok');expect(Directory('${root.path}/.puppet649').existsSync(),isFalse);expect(model.existsSync(),isTrue);
  }finally{await root.delete(recursive:true);}
 });
 test('native preflight failure cleans bridge',()async{
  final root=await Directory.systemTemp.createTemp('niji649-fail-');try{
   await expectLater(PuppetExport649.run({'assets':[{'kind':'puppet'}]},{'control':root.path},()async=>throw StateError('preflight')),throwsStateError);
   expect(Directory('${root.path}/.puppet649').existsSync(),isFalse);
  }finally{await root.delete(recursive:true);}
 });
}
