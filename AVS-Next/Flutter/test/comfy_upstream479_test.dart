import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/comfy_upstream479.dart';
import 'package:avs_next/workflow_canvas435.dart';
const zipFixture='UEsDBBQAAAAAALCijF2WkhoOBQAAAAUAAAAXAAAAQ29tZnlVSS1maXh0dXJlL21haW4ucHlwYXNzClBLAwQUAAAAAACwooxdNxtF/AYAAAAGAAAAIAAAAENvbWZ5VUktZml4dHVyZS9yZXF1aXJlbWVudHMudHh0dG9yY2gKUEsBAhQDFAAAAAAAsKKMXZaSGg4FAAAABQAAABcAAAAAAAAAAAAAAIABAAAAAENvbWZ5VUktZml4dHVyZS9tYWluLnB5UEsBAhQDFAAAAAAAsKKMXTcbRfwGAAAABgAAACAAAAAAAAAAAAAAAIABOgAAAENvbWZ5VUktZml4dHVyZS9yZXF1aXJlbWVudHMudHh0UEsFBgAAAAACAAIAkwAAAH4AAAAAAA==';
class FixtureTransport implements ComfySourceTransport479 {
 String tag='v1.2.3',commit=''.padLeft(40,'a'),published='2026-12-01T00:00:00Z';
 bool fail=false,truncate=false,prerelease=false;int downloads=0;
 @override Future<Map<String,dynamic>> json(Uri uri)async{
  expect(uri.host,'api.github.com');
  if(fail)throw const SocketException('offline');
  if(uri.path.endsWith('/releases/latest'))return {'tag_name':tag,'published_at':published,'draft':false,'prerelease':prerelease,'zipball_url':'https://invalid.example/archive'};
  expect(uri.path,'/repos/Comfy-Org/ComfyUI/commits/$tag');return {'sha':commit};
 }
 @override Future<void> download(Uri uri,File destination)async{
  expect(uri.toString(),'https://codeload.github.com/Comfy-Org/ComfyUI/zip/$commit');downloads++;
  final bytes=base64Decode(zipFixture);await destination.writeAsBytes(truncate?bytes.sublist(0,30):bytes);
 }
 @override void close(){}
}
void main(){
 late Directory root;late FixtureTransport transport;late ComfySourceStore479 store;
 setUp(()async{root=await Directory.systemTemp.createTemp('comfy479-');transport=FixtureTransport();store=ComfySourceStore479(root,transport);});
 tearDown(()async{await root.delete(recursive:true);});
 test('cache leaf accepts mixed Windows and POSIX path separators',(){
  expect(ComfySourceStore479.cacheLeaf(r'C:\fixture/session\aaaaaaaa'), 'aaaaaaaa');
  expect(ComfySourceStore479.cacheLeaf('/tmp/fixture/aaaaaaaa/'), 'aaaaaaaa');
  expect(ComfySourceStore479.cacheLeaf('/'),isEmpty);
 });
 test('stable release pinned and cached, no repeat download',()async{
  final v=await store.refresh((_){ });expect(v.tag,'v1.2.3');expect(transport.downloads,1);
  final receipt=jsonDecode(await File('${root.path}/${v.commit}/receipt.json').readAsString());expect(receipt['executed'],false);expect(receipt['publisherDigestVerified'],false);expect(receipt['sha256'],hasLength(64));
  expect((await store.cached())?.commit,v.commit);await store.refresh((_){ });expect(transport.downloads,1);
 });
 test('failed, truncated and prerelease updates preserve prior candidate',()async{
  final old=await store.refresh((_){ });transport.fail=true;await expectLater(store.refresh((_){ }),throwsA(isA<SocketException>()));transport.fail=false;
  transport.tag='v1.2.4';transport.commit=''.padLeft(40,'b');transport.published='2026-12-02T00:00:00Z';transport.truncate=true;
  await expectLater(store.refresh((_){ }),throwsFormatException);expect((await store.cached())?.commit,old.commit);expect(await root.list().length,1);
  transport.truncate=false;transport.prerelease=true;await expectLater(store.refresh((_){ }),throwsFormatException);expect(await root.list().length,1);
  transport.prerelease=false;final latest=await store.refresh((_){ });expect(latest.tag,'v1.2.4');expect(await root.list().length,2);
  transport.tag='v1.2.3';transport.commit=''.padLeft(40,'a');transport.published='2026-12-01T00:00:00Z';expect((await store.refresh((_){ })).tag,'v1.2.4');
 });
 test('tampered candidate does not become executable or get overwritten',()async{
  final v=await store.refresh((_){ });final f=File('${root.path}/${v.commit}/source.zip');final bytes=await f.readAsBytes();bytes[60]^=1;await f.writeAsBytes(bytes);
  expect(await store.cached(),isNull);await expectLater(store.refresh((_){ }),throwsA(isA<FileSystemException>()));expect(await f.readAsBytes(),bytes);
 });
 test('case insensitive node search and duplicate elimination',(){
  expect(searchNodes479(['SaveImage','ImageScale','SaveAudio','SaveImage'],'save'),['SaveAudio','SaveImage']);
  expect(searchNodes479(['SaveImage','ImageScale','SaveAudio'],'SAVE image'),['SaveImage']);
 });
}
