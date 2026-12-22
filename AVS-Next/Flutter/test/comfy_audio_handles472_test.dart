import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/workflow_canvas435.dart';
void main(){
 test('job handle sockets accept only matching declarations',(){
  final catalog=parseCatalog467([
   {'name':'Load472','inputs':[],'outputs':['MODEL','CLIP','VAE','CONDITIONING','LATENT']},
   {'name':'Use472','inputs':[{'name':'model','kind':'MODEL','required':true,'default':null},{'name':'latent','kind':'LATENT','required':true,'default':null}],'outputs':['AUDIO']},
  ]);
  final g=<String,dynamic>{'a':{'class_type':'Load472','inputs':{}},'b':{'class_type':'Use472','inputs':defaults467('Use472',catalog)}};
  expect(graphOutputs450(g,'a',catalog),['MODEL','CLIP','VAE','CONDITIONING','LATENT']);
  expect(socketOptions435(g,'b','model',catalog),[('a',0)]);
  expect(socketOptions435(g,'b','latent',catalog),[('a',4)]);
  g['b']['inputs']['model']=['a',0];g['b']['inputs']['latent']=['a',4];checkGraph435(g,catalog);
  g['b']['inputs']['model']=['a',1];expect(()=>checkGraph435(g,catalog),throwsFormatException);
  disconnect467(g['b'],'model',catalog);expect(g['b']['inputs']['model'],isNull);
  expect(()=>parseCatalog467([{'name':'Bad','inputs':[{'name':'model','kind':'MODEL','required':true,'default':'pretend'}],'outputs':['LATENT']}]),throwsFormatException);
 });
}
