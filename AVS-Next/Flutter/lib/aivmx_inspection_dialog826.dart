import 'avs_language822.dart';
import 'dart:io';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'aivmx_inspection826.dart';

Future<String?> _pick826() async => (await openFile(acceptedTypeGroups: const [
  XTypeGroup(label:'AIVMX',extensions:['aivmx']),
]))?.path;

Future<void> showAivmxInspection826(BuildContext context,
    {Future<String?> Function()? pick}) async {
  String? path;
  try {path=await (pick??_pick826)();}
  catch(_){
    if(context.mounted)ScaffoldMessenger.maybeOf(context)?.showSnackBar(
       SnackBar(content:Text(avsMessage822(context,'gui.f69e5f43e28cfc7f'))));
    return;
  }
  if(path==null||!context.mounted)return;
  final job=inspectAivmx826(File(path));
  await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(
    title: Text(avsMessage822(context,'gui.2d4e80a6ada229b9')),
    content:SizedBox(width:480,child:FutureBuilder<AivmxInfo826>(
      future:job,builder:(context,snapshot) {
       if(snapshot.hasError)return  Text(
         avsMessage822(context,'gui.285c1092f2db3482'));
       if(!snapshot.hasData)return const LinearProgressIndicator();
       final i=snapshot.data!;
       return SingleChildScrollView(child:SelectableText([
         i.name, '形式: '+i.architecture, if(i.sampleRate!=null) i.sampleRate.toString()+' Hz',
         'サイズ: '+(i.bytes/1048576).toStringAsFixed(1)+' MiB',
         'SHA-256: '+i.digest,'','利用条件: '+
         (i.license.trim().isEmpty?'記載なし。配布元で確認してください。':i.license),
         '', '情報の確認のみです。音源はまだ登録・実行されていません。',
       ].join('\n')));
      })),
    actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.603bc62f3f34e958')))]));
}
