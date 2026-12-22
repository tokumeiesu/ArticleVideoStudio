import 'dart:convert';
import 'dart:io';
import 'package:avs_next/comfy_portable758.dart';
import 'package:avs_next/mesh_texture.dart';
import 'package:avs_next/platform/macos_capture_adapter.dart';
import 'package:avs_next/speech_install_readiness949.dart';
import 'package:avs_next/workflow_canvas435.dart';
import 'package:flutter_test/flutter_test.dart';

void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 test('iOS rejects unselected, other-app, and unavailable full-display scopes',(){
   for(final scope in ['', 'application','window']){
    expect(()=>iosCapturePath762(scope,available:true,audio:false),throwsUnsupportedError);
   }
   expect(()=>iosCapturePath762('monitor',available:false,audio:false),throwsUnsupportedError);
   expect(iosCapturePath762('monitor',available:true,audio:false),'display');
   expect(iosCapturePath762('system',available:false,audio:false),'self');
 });
 test('read-only readiness does not trust Aivis and VOICEVOX install receipts alone',()async{
   final root=await Directory.systemTemp.createTemp('avs-speech949');addTearDown(()=>root.delete(recursive:true));
   Future<File> file(String rel,String text)async{
    final f=File('${root.path}/$rel');await f.parent.create(recursive:true);return f.writeAsString(text);
   }
   final python=await file('python','dummy executable not run');
   await file('python-path.json',jsonEncode(python.absolute.path));
   await file('1.2.0/.avs-receipt.json',jsonEncode({'entry':'engine/run.exe','files':{'engine/run.exe':'receipt'}}));
   await file('0.16.4/.avs-receipt.json','{}');
   await file('0.16.4/voicevox/manifest.json',jsonEncode({'onnxruntime':'lib.dll','dictionary':'dict'}));
   expect(await desktopAivisFiles949(root,'win-x64'),isFalse);
   expect(await desktopVoicevoxFiles949(root),isFalse);
   await file('1.2.0/engine/run.exe','engine');
   await file('0.16.4/voicevox/0.vvm','model');
   await file('0.16.4/voicevox/dict/sys.dic','dictionary');
   await file('0.16.4/voicevox/lib.dll','library');
   expect(await desktopAivisFiles949(root,'win-x64'),isTrue);
   expect(await desktopVoicevoxFiles949(root),isTrue);
   expect(await desktopAivisFiles949(root,'osx-arm64'),isFalse);
   await python.delete();
   expect(await desktopVoicevoxFiles949(root),isFalse);
 });
 test('direct MASK preview executes and decodes real grayscale PNG pixels',()async{
   final g=<String,dynamic>{
    'mask':{'class_type':'SolidMask','inputs':{'width':2,'height':1,'value':0.25}},
    'preview':{'class_type':'MaskPreview','inputs':{'mask':['mask',0]}},
   };
   checkGraph435(g);
   expect(portableComfyGraph758(g),true);
   expect(graphInputType450(g['preview'],'mask'),'MASK');
   final row=(runPortableComfy758({'op':'portable_graph758','images':{},'workflow':g})['outputs'] as List).single as Map;
   expect((await MeshTexture.fromEncoded(base64Decode(row['png'] as String))).rgbHex,'404040404040');
 });
}
