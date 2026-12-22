import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/workflow_canvas435.dart';
void main(){
 final field={'name':'model','kind':'STRING','required':true,'default':'b','choices473':['a','b']};
 final lyrics={'name':'lyrics','kind':'STRING','required':true,'default':List.filled(200,'歌\n').join(),'multiline473':true};
 Map<String,dynamic> node(Map<String,dynamic> f)=>{'name':'Audio473','inputs':[f,lyrics],'outputs':['AUDIO']};
 test('choice defaults and multiline metadata; STRING connections retained',(){
  final c=parseCatalog467([node(field),{'name':'Text473','inputs':[],'outputs':['STRING','INT']}]);
  final g=<String,dynamic>{'a':{'class_type':'Audio473','inputs':defaults467('Audio473',c)},'t':{'class_type':'Text473','inputs':{}}};
  expect(g['a']['inputs']['model'],'b');expect(g['a']['inputs']['lyrics'],lyrics['default']);
  expect(fields467(g['a'],c)['model']!['choices473'],['a','b']);
  expect(fields467(g['a'],c)['lyrics']!['multiline473'],true);
  expect(socketOptions435(g,'a','model',c),[('t',0)]);
  g['a']['inputs']['model']=['t',0];checkGraph435(g,c);disconnect467(g['a'],'model',c);expect(g['a']['inputs']['model'],'b');
 });
 test('reject malformed choices',(){
  for(final invalid in [<String>[],['a','a'],['x'],[2,'b'],['a\n','b']]){
   expect(()=>parseCatalog467([node({...field,'choices473':invalid})]),throwsFormatException);
  }
 });
}
