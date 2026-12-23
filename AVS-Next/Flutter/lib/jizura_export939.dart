import 'avs_language822.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'core.dart';
import 'dock_services.dart';
import 'media_mp4_export.dart';
import 'platform/native_library.dart' as platform;

typedef JizuraExport939=({Json project,int start,int end,int rate});

/// Export copies placements; never bake over or delete the originals.
JizuraExport939? jizuraExportPlan939(Json input,List<String> selected){
 if(selected.length<2 || selected.toSet().length!=selected.length)return null;
 final copies=jsonDecode(jsonEncode(input)) as Json;
 final raw=copies['nodes'];
 final rate=copies['tick_rate'];
 if(raw is! List||rate is! int||rate<=0)return null;
 final byId=<String,Json>{
  for(final n in raw.whereType<Json>()) if(n['id'] is String)n['id'] as String:n,
 };
 final keep=<String>{};
 bool owned(String id){
  final ancestors=<String>{};
  while(ancestors.add(id)){
   final n=byId[id];if(n==null)return false;
   final legacy=n['legacy'];
   if(legacy is Map&&legacy['jizura835'] is Map&&n['asset']==null)return true;
   final parent=n['parent'];if(parent is! String)return false;id=parent;
  }
  return false;
 }
 for(final id in selected){if(!owned(id))return null;}
 final ids=selected.toSet();
 final children=<String,List<String>>{};
 for(final entry in byId.entries){
  final parent=entry.value['parent'];
  if(parent is String)(children[parent]??=[]).add(entry.key);
 }
 final tree=<String>{};
 final pending=[...selected];
 while(pending.isNotEmpty){
  final id=pending.removeLast();if(!tree.add(id))continue;
  pending.addAll(children[id]??const []);
 }
 keep.addAll(tree);
 for(final id in ids){
  var parent=byId[id]?['parent'];
  while(parent is String&&keep.add(parent)){parent=byId[parent]?['parent'];}
 }
 if(tree.every((id)=>byId[id]?['asset']==null))return null;
 int? start,end;
 for(final id in ids){
  final n=byId[id]!, a=n['start'],d=n['duration'];
  if(a is! int||d is! int||a<0||d<=0)return null;
  start=start==null?a:math.min(start,a);
  end=end==null?a+d:math.max(end,a+d);
 }
 if(start==null||end==null||end<=start)return null;
 copies['nodes']=raw.whereType<Json>().where((n)=>keep.contains(n['id'])).toList();
 return (project:copies,start:start,end:end,rate:rate);
}

Future<void> saveJizuraMp4939(BuildContext context,JizuraExport939 plan)async{
 final s=DockServices.of(context);
 if(s.playing||s.jobs.get('export.video')?.active==true)return;
 try{
  final root=Directory('${(await platform.applicationDataRoot()).path}/exports');
  await root.create(recursive:true);
  if(!context.mounted)return;
  final dir=await root.createTemp('jizura-mp4-');
  try{
   final path='${dir.path}/JIZURA.mp4',cancel=File('${dir.path}/cancel');
   final result=await s.jobs.run('export.video',(reporter)=>exportMp4(plan.project,path,dir,
       plan.start,plan.end-plan.start,plan.rate,24,1280,720,hevc:false,report:reporter.report),
     onCancel:()=>cancel.writeAsStringSync('cancel',flush:true));
   if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:SelectableText(result['message'] as String)));
  }finally{
   // The encoder already clears partial frames; retain only the explicit MP4.
   for(final name in ['cancel','mix.wav','progress.txt']){
    final file=File('${dir.path}/$name');if(await file.exists())await file.delete();
   }
   if(!await File('${dir.path}/JIZURA.mp4').exists()&&await dir.list().isEmpty)await dir.delete();
  }
 }catch(e){
  if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(avsFormat822(context,'format.543f073dc839a6dd',{'v1': (e).toString()}))));
 }
}
