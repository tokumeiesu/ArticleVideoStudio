import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/ai_production.dart';
import 'package:avs_next/reference_media.dart';

void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Commons and Openverse provenance; reject non HTTPS',(){
    final commons=parseReferenceResults({'query':{'pages':{'1':{'title':'File:Cat.jpg','imageinfo':[{'thumburl':'https://upload.wikimedia.org/a.jpg','descriptionurl':'https://commons.wikimedia.org/a','extmetadata':{'Artist':{'value':'<b>Author</b>'},'LicenseShortName':{'value':'CC BY 4.0'}}}]},'2':{'title':'bad','imageinfo':[{'url':'http://example.org/a','descriptionurl':'https://example.org/b'}]}}}},'Commons',articleUri);
    expect(commons.length,1);expect(commons.single.author,'Author');expect(commons.single.license,'CC BY 4.0');
    final open=parseReferenceResults({'results':[{'title':'Image','url':'https://example.org/a.png','foreign_landing_url':'https://example.org/page','license':'cc0','license_version':'1.0','creator':'Test'}]},'Openverse',articleUri);
    expect(open.single.provenance['source_url'],'https://example.org/page');expect(open.single.license,'cc0 1.0');
    expect(()=>parseReferenceResults({'error':'failure'},'Commons',articleUri),throwsFormatException);
  });
  test('links bounded and only public HTTPS syntax, metadata handoff not file path',(){
    final page=parseArticle(articleUri('https://example.org/a'),'<article>本文 <a href="/b">次</a><a href="http://example.org/c">除外</a></article>');expect(page.links,['https://example.org/b']);
    final m=materialContext({'name':'画像','kind':'image','path':'/private/file.png','legacy':{'VisionDescription':'海と船','VisionModel':'vision','ReferenceProvenance':{'source_url':'https://example.org/a','author':'著者','image_url':'https://example.org/b'}}});
    expect(m['VisionDescription'],'海と船');expect(m['VisionModel'],'vision');expect(jsonEncode(m),isNot(contains('/private/')));expect(jsonEncode(m),isNot(contains('image_url')));
    expect(()=>parseVisionDescription('<THINK>不完全'),throwsFormatException);
  });
  test('vision context preserves model provenance, not original path',(){
    final sha='${List.filled(64,'a').join()}/${List.filled(64,'b').join()}';
    final asset={'name':'素材','kind':'image','path':'/private/file.png','legacy':{'VisionDescription':'海と船','VisionModel':'llama.cpp vision $sha'}};
    final c=videoMaterialContext438(asset,{'source_in':0,'duration':1000},1000);
    expect(c['visual_description'],'海と船');expect(c['visual_model'],'llama.cpp vision $sha');expect(jsonEncode(c),isNot(contains('/private/')));
  });
  test('reject non image and invalid length before decode',()async{
    final c=ReferenceCandidate('a','https://example.org/a','https://example.org/b','','','article');
    await expectLater(decodeReference(c,Uint8List.fromList(utf8.encode('<html>not png</html>'))),throwsFormatException);
  });
}
