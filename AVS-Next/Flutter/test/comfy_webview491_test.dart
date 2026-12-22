import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/comfy_webview491.dart';
void main(){
  final uri=Uri.parse('http://127.0.0.1:43721/');
  test('only the exact internal origin may navigate',(){
    for(final url in ['http://127.0.0.1:43721/','http://127.0.0.1:43721/manager?q=x#y']){
      expect(comfyWebViewOrigin491(uri,Uri.parse(url)),isTrue);
    }
    for(final url in ['https://127.0.0.1:43721/','http://127.0.0.1:43722/','http://localhost:43721/','http://127.0.0.1.evil.test:43721/','http://user@127.0.0.1:43721/','file:///etc/passwd','javascript:alert(1)','data:text/html,hi','http://[::1]:43721/']){
      expect(comfyWebViewOrigin491(uri,Uri.parse(url)),isFalse,reason:url);
    }
    expect(comfyWebViewOrigin491(uri,null),isFalse);
  });
  test('invalid initial origin cannot authorize a matching page',(){
    for(final url in ['http://127.0.0.1/','https://127.0.0.1:43721/','http://example.com:43721/','http://user@127.0.0.1:43721/']){
      final bad=Uri.parse(url);expect(comfyWebViewOrigin491(bad,bad),isFalse);
    }
  });
}
