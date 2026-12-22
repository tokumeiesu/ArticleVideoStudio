import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/core.dart';
import 'package:avs_next/deck_import560.dart';
import 'package:avs_next/deck_export565.dart';
import 'package:avs_next/deck_render560.dart';
Uint8List b(String s)=>Uint8List.fromList(utf8.encode(s));
void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 test('ZIP writer is readable by bounded CRC reader',(){final bytes=deckZipWrite565({'a.xml':b('<a/>'),'日本語.txt':b('日本語')});final z=DeckZip560(bytes);expect(utf8.decode(z.read('日本語.txt')),'日本語');expect(z.xml('a.xml').rootElement.name.local,'a');final bad=Uint8List.fromList(bytes);bad[35]^=1;expect(()=>DeckZip560(bad).read('a.xml'),throwsFormatException);});
 test('geometry uses evaluated world transform not original recipe position',(){final box=DeckBox565({'x':.25,'y':-.25,'scale':1.0,'scale_x':.5,'scale_y':.5,'rotation':90.0,'opacity':.5},1280,720);expect(box.left,640*9525);expect(box.top,0);expect(box.width,640*9525);expect(box.height,360*9525);expect(box.rotation,5400000);});
 test('ODP basics: text, image and section-independent order',(){final odp=deckZipWrite565({'mimetype':b('application/vnd.oasis.opendocument.presentation'),'content.xml':b('''<office:document-content xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" xmlns:draw="urn:oasis:names:tc:opendocument:xmlns:drawing:1.0" xmlns:svg="urn:oasis:names:tc:opendocument:xmlns:svg-compatible:1.0" xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" xmlns:xlink="http://www.w3.org/1999/xlink"><office:body><office:presentation><draw:page draw:name="First"><draw:frame svg:x="1cm" svg:y="2cm" svg:width="10cm" svg:height="3cm"><draw:text-box><text:p>日本語</text:p></draw:text-box></draw:frame><draw:frame svg:width="3cm" svg:height="3cm"><draw:image xlink:href="https://example.invalid/x.png"/></draw:frame></draw:page><draw:page draw:name="Second"/></office:presentation></office:body></office:document-content>''')});final r=parseOdp565(odp,1000);expect(r.slides.map((s)=>s['name']),['First','Second']);expect(r.slides[0]['elements'][1]['text'],'日本語');expect(r.slides[0]['elements'].length,2);expect(r.warnings.any((w)=>w.contains('外部')),isTrue);});
 testWidgets('real PPTX export and import: names, timings, notes, sections, native text and vector',(tester)async{await tester.runAsync(()async{final dir=await Directory.systemTemp.createTemp('deck565-test');try{
 final text=<String,dynamic>{'kind':'text','w':480,'h':120,'text':'A😀 & B\n次の段落','fontSize':24.0,'runs562':[{'start':1,'end':3,'style':{'bold':true}}]};final textPath=await stageDeckBacking561(dir,text,'text');final vectorPath=await stageDeckBacking561(dir,{'kind':'shape','shape':'ellipse','nativeVector561':true,'fill':0xff548bc5},'shape');
 final slides=<Json>[{'id':'s1','name':'One & Two','start':0,'duration':2500,'legacy':{'deck560':{'section565':'Intro & Body','notes':'Note 1\nNote 2'}}},{'id':'s2','name':'Second','start':2500,'duration':5000,'legacy':{'deck560':{'section565':'Conclusion','notes':'End'}}}];
 final nodes=<Json>[{'id':'t','parent':'s1','asset':'a','start':0,'duration':2500},{'id':'v','parent':'s1','asset':'b','start':0,'duration':2500}];final assets=<Json>[{'id':'a','kind':'image','legacy':{'deck560':text}},{'id':'b','kind':'vector'}];
 final plans=<List<Json>>[[{'id':'t','name':'Text','kind':'image','path':textPath,'transform':deckTransform560({'x':100,'y':100,'w':480,'h':120},480,120)},{'id':'v','name':'Shape','kind':'vector','path':vectorPath,'transform':deckTransform560({'x':700,'y':300,'w':240,'h':135},960,540)}],[]];
 final result=await exportDeck565(slides,plans,nodes,assets,1000);final parsed=parseDeck560(result.bytes,1000);expect(parsed.slides.length,2);expect(parsed.slides[0]['name'],'One & Two');expect(parsed.slides[0]['duration'],2500);expect(parsed.slides[0]['notes'],'Note 1\nNote 2');expect(parsed.slides[0]['section565'],'Intro & Body');expect(parsed.slides[1]['section565'],'Conclusion');final objects=(parsed.slides[0]['elements'] as List).cast<Json>();expect(objects.any((e)=>e['text']=='A😀 & B\n次の段落'),isTrue);expect(objects.any((e)=>e['shape']=='ellipse'),isTrue);
 }finally{await dir.delete(recursive:true);}});});
}
