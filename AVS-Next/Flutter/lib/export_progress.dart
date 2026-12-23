import 'avs_language822.dart';
import 'export_delivery946.dart';
import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'core.dart';
import 'production_jobs.dart';


const maxProgressBytes=32768;

/// Progress is reported by the Rust export worker, not a timer estimate.
class ExportProgress extends StatefulWidget {
  const ExportProgress({super.key,required this.job,required this.result,this.onProgress,this.onCancel});
  final Directory job;
  final Future<Json> result;
  final ValueChanged<int>? onProgress;
  final VoidCallback? onCancel;
  @override State<ExportProgress> createState()=>_ExportProgressState();
}
class _ExportProgressState extends State<ExportProgress> {
  Timer? timer;
  int done=0,total=0;
  bool cancelled=false,finished=false,success=false,encoding=false;
  String message='',cancelError='',saveNotice946='';
  final files946=<String>[];
  bool saving946=false;
  @override void initState(){
    super.initState();
    timer=Timer.periodic(const Duration(milliseconds:180),(_)=>poll());
    unawaited(waitForResult());
  }
  void poll(){
    if(!mounted||finished)return;
    try{
      final nextEncoding=File('${widget.job.path}/encoding').existsSync();if(nextEncoding!=encoding)setState(()=>encoding=nextEncoding);
      final file=File('${widget.job.path}/progress.txt');
      if(!file.existsSync()||file.lengthSync()>maxProgressBytes)return;
      // A concurrent write may leave a partial trailing line. Ignore it.
      final lines=file.readAsStringSync().split('\n');
      if(lines.length<2)return;
      final fields=lines[lines.length-2].trim().split(' ');
      if(fields.length!=2)return;
      final a=int.tryParse(fields[0]),b=int.tryParse(fields[1]);
      if(a==null||b==null||a<0||b<0||a>b)return;
      if(a!=done||b!=total){setState((){done=a;total=b;});if(b>0)widget.onProgress?.call(a*100~/b);}
    }on FileSystemException{/* worker may not have created its status yet */}
  }
  Future<void> waitForResult()async{
    try{
      final result=await widget.result;
      if(mounted)setState((){finished=true;success=true;message=result['message'] as String;files946.addAll((result['export_files946'] as List? ?? const []).whereType<String>());});
    }catch(e){
      if(mounted)setState((){finished=true;message=(e is ProductionCancelled||e.toString().contains('export cancelled'))?'書き出しを中止しました。':e.toString();});
    }finally{timer?.cancel();}
  }
  void cancel(){
    if(finished||cancelled)return;
    try{if(widget.onCancel!=null){widget.onCancel!();}else{File('${widget.job.path}/cancel').writeAsStringSync('',flush:true);}setState(()=>cancelled=true);}
    catch(e){setState(()=>cancelError='中止要求を送信できません: $e');}
  }
  @override void dispose(){timer?.cancel();super.dispose();}
  @override Widget build(BuildContext context)=>PopScope(canPop:finished&&!saving946,child:AlertDialog(
    title:Text(finished?(success?avsMessage822(context,'gui.c1b0a25644f40597'):avsMessage822(context,'gui.98cbb1fa54ec9ad7')):avsMessage822(context,'gui.28dd56399d1ebe0d')),
    content:SizedBox(width:420,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
      if(!finished)...[
        LinearProgressIndicator(value:encoding||total==0?null:done/total),
        const SizedBox(height:12),
        Text(cancelled?avsMessage822(context,'gui.469396555b43c1e1'):encoding?avsMessage822(context,'gui.fb397a5652d5d376'):total==0?avsMessage822(context,'gui.c3a87f149be01ffb'):done==total?avsMessage822(context,'gui.a14497230c640f11'):avsFormat822(context,'format.8164cc891fb80247',{'v1': (done).toString(), 'v2': (total).toString()})),
        if(cancelError.isNotEmpty)Text(cancelError),
      ]else ...[SelectableText(message),
        for(final path in files946)OutlinedButton.icon(
          key:ValueKey('export-save946-$path'),icon:const Icon(Icons.save_alt),
          onPressed:saving946?null:()async{
            setState((){saving946=true;saveNotice946='';});
            try{final ok=await savePublishedExport946(path);if(mounted)setState(()=>saveNotice946=ok?'選んだ場所に保存しました':'保存をキャンセルしました');}
            catch(e){if(mounted)setState(()=>saveNotice946='保存できませんでした。AVS内のファイルは保持しています。$e');}
            finally{if(mounted)setState(()=>saving946=false);}
          },label:Text(avsFormat822(context,'format.f52bde8a6bc91743',{'v1': (File(path).uri.pathSegments.last).toString()}))),
        if(saveNotice946.isNotEmpty)Text(saveNotice946),
      ],
    ]))),
    actions:[if(finished)TextButton(onPressed:saving946?null:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.603bc62f3f34e958')))else TextButton(onPressed:cancelled?null:cancel,child: Text(avsMessage822(context,'gui.b9aa4cadbc48762e')))],
  ));
}
