import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import '../lib/core.dart';
import '../lib/digest_export_range917.dart';
import '../lib/project_session.dart';

void main(){
 test('range query validates identity without changing the shared project',(){
  var requests=0;
  final project=<String,dynamic>{'nodes':[
    {'id':'A','legacy':{'digest_export917':{'id':'A'}}},
    {'id':'B','legacy':{'digest_export917':{'id':'A'}}},
    {'id':'old','legacy':null},
  ],'assets':<Json>[]};
  var pick=['A','B'];
  final s=ProjectSession((command){
    if(command['op']=='plan_digest_export917'){
      requests++;
      expect(command,{'op':'plan_digest_export917','id':'A','expected_revision':33,'expected_tick':9999});
      return {'id':'A','start':31500,'duration':9659,'end':41159,'members':['A','B'],'intro':null,
        'captions':[],'headings':[],'unrelated_overlap_count':0};
    }
    return {'revision':33,'tick':9999,'project':project,'selection':pick};
  },(){});
  s.dispatch({'op':'state'});
  final snapshot=s.project;
  final receipt=s.planDigestExport917()!;
  expect(DigestExportRange917.parse(receipt).duration,9659);
  expect(s.project,same(snapshot));expect(s.state['tick'],9999);expect(requests,1);
  pick=['A','old'];s.dispatch({'op':'state'});
  expect(s.planDigestExport917,throwsStateError);
  pick=['old'];s.dispatch({'op':'state'});
  expect(s.planDigestExport917(),null);expect(requests,2);
 });
 test('malformed or inconsistent timeline range never reaches a writer',(){
  expect(()=>DigestExportRange917.parse({'id':'a','start':9,'end':10,'duration':2}),throwsFormatException);
  expect(()=>DigestExportRange917.parse({'id':'a','start':-1,'end':100,'duration':101}),throwsFormatException);
  expect(()=>DigestExportRange917.parse({'id':'a','start':10,'end':10,'duration':0}),throwsFormatException);
 });
 test('approved destination reserves only a fresh child and cleans own failures',()async{
  final parent=await Directory.systemTemp.createTemp('avs-test-917-');
  addTearDown(()=>parent.delete(recursive:true));
  final existing=File('${parent.path}/digest.mp4');
  await existing.writeAsString('leave unchanged');
  final a=await DigestExportTarget917.create(parent,'h264');
  final b=await DigestExportTarget917.create(parent,'avi');
  expect(a.path.endsWith('/digest.mp4'),true);
  expect(b.path.endsWith('/AVI'),true);
  expect(a.root.path,isNot(b.root.path));
  await File(a.path).writeAsString('own completed export');
  a.markPublished();await a.discard();await b.discard();
  expect(await existing.readAsString(),'leave unchanged');
  expect(await File(a.path).readAsString(),'own completed export');
  expect(await b.root.exists(),false);
 });
}
