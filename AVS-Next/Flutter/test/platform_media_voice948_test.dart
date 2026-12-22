import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:avs_next/media_mp4_export.dart';
import 'package:avs_next/openutau_admission.dart';
import 'package:avs_next/comfy_portable758.dart';
import 'package:avs_next/mesh_texture.dart';
import 'package:avs_next/workflow_canvas435.dart';
import 'package:flutter_test/flutter_test.dart';

void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 test('macOS uses AVFoundation first with FFmpeg fallback; desktop 8K does not try AVFoundation',(){
   expect(mp4Routes948('ffi_ffmpeg',false),['native','ffmpeg']);
   expect(mp4Routes948('ffi_ffmpeg',true),['ffmpeg']);
   expect(mp4Routes948('ffi',false),['native']);
   expect(mp4Routes948('channel',false),['native']);
   expect(mp4Routes948('ffmpeg',false),['ffmpeg']);
 });
 test('Teto needs official matching receipts and actual host, bank descriptor, oto and WAV',()async{
   final root=await Directory.systemTemp.createTemp('avs-teto948');addTearDown(()=>root.delete(recursive:true));
   final rid='osx-arm64',base=List.filled(64,'a').join();
   final entries=['host/AvsOpenUtauHost','voicebanks/teto/character.txt','voicebanks/teto/oto.ini','voicebanks/teto/a.wav'];
   final manifest=jsonEncode({'schema':1,'engine':'OpenUtau 0.1.565','files':{for(final e in entries)e:{'bytes':3}}});
   final hash=sha256.convert(utf8.encode(manifest)).toString();
   final bundle=Directory('${root.path}/openutau-voices/$hash/bundle');
   Future<void> file(String path,String content)async{
    final f=File(path);await f.parent.create(recursive:true);await f.writeAsString(content);
   }
   await file('${root.path}/receipt.json',jsonEncode({'rid':rid,'manifestSha256':base}));
   await file('${root.path}/teto-receipt.json',jsonEncode({'baseManifestSha256':base,'manifestSha256':hash,
     'source':'https://kasaneteto.jp/assets/download/utau/TETO-OUset240323.zip','license':'https://kasaneteto.jp/guideline/voice.html'}));
   expect(await officialTetoBundle948(root,rid),isNull);
   await file('${bundle.path}/manifest.json',manifest);
   for(final e in entries){await file('${bundle.path}/$e','abc');}
   expect((await officialTetoBundle948(root,rid))?.path,bundle.path);
   expect(await officialTetoBundle948(root,'linux-x64'),isNull);
   await file('${bundle.path}/voicebanks/teto/a.wav','shortened-or-different-length');
   expect(await officialTetoBundle948(root,rid),isNull);
 });
 test('portable mask composition has typed ports and bounded exact output pixels',()async{
   for(final (op,expected) in [('multiply','808080606060'),('add','808080ffffff'),('subtract','808080000000'),('and','808080000000'),('or','808080ffffff'),('xor','808080ffffff')]){
     final g=<String,dynamic>{
       '1':{'class_type':'SolidMask','inputs':{'width':2,'height':1,'value':0.5}},
       '2':{'class_type':'SolidMask','inputs':{'width':2,'height':1,'value':0.75}},
       '3':{'class_type':'MaskComposite','inputs':{'destination':['1',0],'source':['2',0],'x':1,'y':0,'operation':op}},
       '4':{'class_type':'MaskToImage','inputs':{'mask':['3',0]}},
       '5':{'class_type':'PreviewImage','inputs':{'images':['4',0]}},
     };
     checkGraph435(g);
     expect(graphInputType450(g['3'],'source'),'MASK');
     final row=(runPortableComfy758({'op':'portable_graph758','images':{},'workflow':g})['outputs'] as List).single as Map;
     expect((await MeshTexture.fromEncoded(base64Decode(row['png'] as String))).rgbHex,expected,reason:op);
   }
 });
}
