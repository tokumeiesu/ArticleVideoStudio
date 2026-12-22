import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/workflow_canvas435.dart';
void main(){
 final schema=parseCatalog467([
 {'name':'Producer','inputs':[],'outputs':['INT','STRING','BOOLEAN','IMAGE']},
 {'name':'Consumer','inputs':[{'name':'gain','kind':'FLOAT','required':true,'default':1},{'name':'image','kind':'IMAGE','required':true,'default':null},{'name':'enabled','kind':'BOOLEAN','required':false,'default':true}],'outputs':['IMAGE']}
 ]);
 test('declared ports are available before wiring and scalar controls retain defaults',(){
  final g=<String,dynamic>{'p':{'class_type':'Producer','inputs':{}},'c':{'class_type':'Consumer','inputs':defaults467('Consumer',schema)}};
  expect(graphOutputs450(g,'p',schema),['INT','STRING','BOOLEAN','IMAGE']);
  expect(graphOutputs450(g,'p'),[unknownPort450]);
  expect(graphInputType450(g['c'],'gain',schema),'FLOAT');
  expect(socketOptions435(g,'c','gain',schema),[('p',0)]);
  expect(socketOptions435(g,'c','image',schema),[('p',3)]);
  expect(g['c']['inputs'].containsKey('enabled'),false);
  g['c']['inputs']['enabled']=true;expect(socketOptions435(g,'c','enabled',schema),[('p',2)]);
  g['c']['inputs']['gain']=['p',0];checkGraph435(g,schema);
  disconnect467(g['c'],'gain',schema);expect(g['c']['inputs']['gain'],1.0);
  for(final index in [1,2,3,4]){g['c']['inputs']['gain']=['p',index];expect(()=>checkGraph435(g,schema),throwsFormatException);}
 });
 test('catalog rejects collisions and malformed schemas',(){
  expect(()=>parseCatalog467([{'name':'SaveImage','inputs':[],'outputs':['INT']}]),throwsFormatException);
  expect(()=>parseCatalog467([{'name':'Bad','inputs':[],'outputs':['BOGUS']}]),throwsFormatException);
 });
}
