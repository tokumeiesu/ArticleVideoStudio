import 'dart:io';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/comfy_frontend_host482.dart';

void main(){
  late Directory root,tree;
  late Map<String,dynamic> receipt;
  late HttpClient client;
  ComfyFrontendHost482? host;
  const commit='aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
  setUp(()async{
    root=await Directory.systemTemp.createTemp('avs-frontend482-');
    tree=await Directory('${root.path}/$commit/frontend481/static/assets').create(recursive:true);
    final index=File('${tree.parent.path}/index.html'),js=File('${tree.path}/app.js');
    await index.writeAsString('<script src="/assets/app.js"></script>');await js.writeAsString('const example=1;');
    receipt={'commit':commit,'executed':false,'runtime_ready':false,'assets':{'index.html':sha256.convert(await index.readAsBytes()).toString(),'assets/app.js':sha256.convert(await js.readAsBytes()).toString()}};
    client=HttpClient();client.findProxy=(_)=>'DIRECT';
  });
  tearDown(()async{client.close(force:true);await host?.close();host=null;await root.delete(recursive:true);});
  Future<HttpClientResponse> request(String path,{String method='GET',String? origin})async{
    final req=await client.openUrl(method,host!.uri.resolve(path));if(origin!=null)req.headers.set('Origin',origin);return req.close();
  }
  test('serves verified index and ES module with MIME',()async{
    host=await ComfyFrontendHost482.start(root,receipt);expect(host!.uri.host,'127.0.0.1');
    final r=await request('/');expect(r.statusCode,200);expect(await utf8.decoder.bind(r).join(),contains('assets/app.js'));
    final js=await request('/assets/app.js');expect(js.headers.contentType!.mimeType,'text/javascript');expect(await utf8.decoder.bind(js).join(),'const example=1;');
  });
  test('backend routes fail honestly and no mutating method is permitted',()async{
    host=await ComfyFrontendHost482.start(root,receipt);
    for(final path in ['/api/object_info','/system_stats','/ws','/prompt']){final r=await request(path);expect(r.statusCode,503);expect(jsonDecode(await utf8.decoder.bind(r).join())['runtime_ready'],false);}
    final r=await request('/assets/app.js',method:'POST');expect(r.statusCode,405);await r.drain<void>();
  });
  test('unlisted, altered and cross-origin requests refused',()async{
    host=await ComfyFrontendHost482.start(root,receipt);
    await File('${tree.parent.path}/private.txt').writeAsString('private');
    final absent=await request('/private.txt');expect(absent.statusCode,404);await absent.drain<void>();
    final foreign=await request('/',origin:'https://example.org');expect(foreign.statusCode,403);await foreign.drain<void>();
    await File('${tree.path}/app.js').writeAsString('changed');final changed=await request('/assets/app.js');expect(changed.statusCode,409);await changed.drain<void>();
  });
  test('preview verifies both real responses; tampering and closed host fail',()async{
    final active=await ComfyFrontendHost482.start(root,receipt);host=active;
    await active.verifyPreview555();
    await File('${tree.parent.path}/index.html').writeAsString('tampered');
    await expectLater(active.verifyPreview555(),throwsStateError);
    await active.close();
    await expectLater(active.verifyPreview555(),throwsStateError);
  });
  test('invalid receipt paths and absent index rejected',()async{
    for(final assets in [{'../secret':List.filled(64,'a').join()},{'assets/app.js':List.filled(64,'a').join()}]){await expectLater(ComfyFrontendHost482.start(root,{...receipt,'assets':assets}),throwsFormatException);}
  });
}
