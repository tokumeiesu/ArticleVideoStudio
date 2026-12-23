import 'avs_language822.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'environment_tasks.dart';
import 'environment_python.dart';
import 'niji_embedded696.dart';
import 'platform/native_library.dart' as platform;
import 'platform/portable_data.dart';

const nijiTrackerEnvironment697='niji.tracker.desktop';
bool get nijiTrackerSetupSupported697=>['win-x64','linux-x64','osx-arm64'].contains(platform.environmentLlamaRid);

/// Reuses the single environment coordinator. The pinned asset contains only
/// upstream tracker sources, model and licenses; the upstream build recipes
/// fetch their pinned dependencies. The probe never opens the camera.
Future<bool> setupNijiTracker697(BuildContext context)async{
  if(!nijiTrackerSetupSupported697||NijiEmbedded696.sessionActive||NijiEmbedded696.listing698||NijiEmbedded696.installing697||environmentTasks.active!=null)return false;
  NijiEmbedded696.installing697=true;
  try{
    return await environmentTasks.run<bool>(nijiTrackerEnvironment697,(report)async{
      final approved=await showDialog<bool>(context:context,barrierDismissible:false,builder:(ctx)=>AlertDialog(
        title:const Text('内蔵nijitrack 環境の導入・検証'),
        content:const SingleChildScrollView(child:SelectableText('同梱のnijiexpose / nijitrackソースと固定MediaPipeモデルを使用し、SDL3・MediaPipe・Halideを上流の固定版レシピで取得・構築します。CMake 3.24以上、C/C++・Git、WindowsはVisual Studio 2022 C++とPowerShell 7、LinuxはClang・Ninja・JDK・X11/Xtst等、macOS Apple SiliconはXcode Command Line Tools・HomebrewのCMake/Ninja/jq/pkg-configとJDKが必要です。macOSの不足ツールは明示します。Intel Macは対象外です。Debian/Ubuntu系では不足分をapt-getで導入します（必要に応じて管理者承認。パッケージ処理中の中断は完了後に反映）。他のディストリビューションでは不足環境を明示します。依存取得とビルドは大きな空き容量を使用します。上流の依存導入スクリプトを実行します。合成画像1枚で推論とプレビューRGBA転送とVideo/Wireの4組の表示を検査し、カメラは起動しません。既存SDKは上書きしません。')),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('承認・導入'))]));
      if(approved!=true||!context.mounted)return null;
      final python=await resolveDesktopPython(context,report);if(python==null||!context.mounted)return null;
      final root=await portableDataRoot(),job=await Directory.systemTemp.createTemp('avs-niji697-');
      final cancel=File('${job.path}/cancel');var cancelled=false;
      environmentTasks.setCancellation(nijiTrackerEnvironment697,(){cancelled=true;cancel.writeAsStringSync('cancel',flush:true);});
      try{
        for(final name in ['niji_tracker697_install.py','niji_tracker697_source.zip','niji_preview699.hpp']){
          final bytes=await rootBundle.load('assets/environment/$name');
          await File('${job.path}/$name').writeAsBytes(bytes.buffer.asUint8List(bytes.offsetInBytes,bytes.lengthInBytes),flush:true);
        }
        if(cancelled)return null;
        String? cmake;
        for(final path in platform.environmentToolCandidates('cmake')){if(await File(path).exists()){cmake=path;break;}}
        report('固定ソース検査・ビルドを開始');
        final p=await Process.start(python,['-I','-S','-B','-u','${job.path}/niji_tracker697_install.py','--platform',platform.nijiTrackerPlatform697,'--data-root',root.path,'--source','${job.path}/niji_tracker697_source.zip','--cancel',cancel.path,'--preview','--controls',if(platform.nijiTrackerLinuxDeps697)'--install-linux-deps',if(cmake!=null)...['--cmake',cmake]],workingDirectory:job.path,runInShell:false);
        final errors=<String>[];
        final drains=Future.wait([p.stdout.transform(utf8.decoder).transform(const LineSplitter()).forEach(report),p.stderr.transform(const Utf8Decoder(allowMalformed:true)).transform(const LineSplitter()).forEach((s){errors.add(s);if(errors.length>20)errors.removeAt(0);})]);
        final code=await p.exitCode;await drains;
        if(cancelled)return null;
        if(code!=0)throw StateError('nijitrack 導入失敗 ($code): ${errors.join("\n")}\nログ: ${root.path}/NijiTracker/build700-${platform.nijiTrackerPlatform697}/install.log');
        if(!await NijiEmbedded696.sdkPresent697()||!await NijiEmbedded696.controlsSdkPresent700())throw StateError('SDKの公開を確認できません');
        return true;
      }finally{environmentTasks.setCancellation(nijiTrackerEnvironment697,null);await job.delete(recursive:true);}
    },readyMessage:'合成画像の推論・プレビュー転送検査成功（実カメラ未検査）')==true;
  }catch(_){return false;}finally{NijiEmbedded696.installing697=false;}
}
