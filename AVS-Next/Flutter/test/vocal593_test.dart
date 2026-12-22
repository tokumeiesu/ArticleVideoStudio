import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import '../lib/aivis_hub591.dart';
import '../lib/daw_runtime.dart';
void main(){
 test('Hub receipt validates UUID and source',(){const id='a59cb814-0083-4369-8542-f51a29e72af7';final row={'id':id,'source':'https://hub.aivis-project.com/aivm-models/$id','name':'音源','license':'条件','trial':true};expect(aivisHubReceipt593('$id.json',jsonEncode(row)),row);expect(aivisHubReceipt593('$id.json',jsonEncode({...row,'source':'https://invalid.example'})),isNull);expect(aivisHubReceipt593('../bad.json',jsonEncode(row)),isNull);});
 test('custom bank must match current registry and preserve terms',(){final model={'digest':'a','singer':'id','phonemizer':'p'},receipt={'manifestSha256':'a','source':'source','license':'terms'},registry={'singers':[{'id':'id'}],'phonemizers':['p']};expect(customConfig593(model,receipt,registry)['license'],'terms');expect(()=>customConfig593({...model,'digest':'b'},receipt,registry),throwsFormatException);});
}
