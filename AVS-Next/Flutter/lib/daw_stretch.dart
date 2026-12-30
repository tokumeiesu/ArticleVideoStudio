import 'avs_language822.dart';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'audio_jobs.dart';
import 'core.dart';
import 'dock_services.dart';
import 'platform/native_library.dart' show applicationDataRoot;

/// All five OSes share this editor and the Rust WSOLA render job.
Future<void> editDawStretch(BuildContext context) async {
 final s=DockServices.of(context);if(!s.writable||s.playing||s.jobs.get('波形時間変形')?.active==true)return;
 final ids=(s.snapshot['selection'] as List?)??[];
 void message(String v){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(v)));}
 if(ids.length!=1){message(avsText822(context,'音声配置を1件選択してください'));return;}
 final id=ids.single as String,node=s.items('nodes').firstWhere((n)=>n['id']==id,orElse:()=> <String,dynamic>{});
 final asset=s.items('assets').firstWhere((a)=>a['id']==node['asset']&&a['kind']=='audio',orElse:()=> <String,dynamic>{});
 final source=asset['path'];if(source is! String||node['parent']!=null||node['source_in']!=0||node['time_locked']==true||!s.transfers.editable(id)||s.items('lanes').any((l)=>l['id']==node['lane']&&l['loop_enabled']==true)){message('未トリム・未ロック・非ループの音声を選択してください');return;}
 final revision=s.snapshot['revision'];Directory? dir;var committed=false;
 try{
  await s.jobs.run('波形時間変形',(reporter)async{
   final info=await runAudioJob({'op':'inspect_daw_stretch','source':source});reporter.report(15);
   if(!context.mounted)return;
   final frames=info['frames'] as int;final peaks=(info['peaks'] as List).map((v)=>(v as num).toDouble()).toList();
   final result=await showDialog<Json>(context:context,builder:(_)=>_WarpDialog(frames:frames,peaks:peaks));if(result==null||!context.mounted)return;
   final root=Directory('${(await applicationDataRoot()).path}/assets');await root.create(recursive:true);final work=await root.createTemp('daw-warp-');dir=work;final path='${work.path}/warped.opus';
   final rendered=await runAudioJob({'op':'render_daw_stretch','source':source,'path':path,'source_sha256':info['source_sha256'],...result});reporter.report(85);
   if(!context.mounted)return;final latest=DockServices.of(context);
   if(!identical(latest.jobs,s.jobs)||latest.focusGeneration!=s.focusGeneration||!latest.writable||latest.playing||latest.snapshot['revision']!=revision||!latest.transfers.editable(id))throw StateError('編集中に対象が変更されました');
   latest.execute({'op':'replace_daw_stretch','id':id,'path':path,'source_sha256':info['source_sha256'],'output_frames':rendered['frames'],'expected_revision':revision});committed=true;
  });if(committed)message(avsText822(context,'波形を時間変形しました。Undoで元に戻せます'));
 }catch(e){message('波形時間変形: $e');}finally{final d=dir;if(!committed&&d!=null&&await d.exists())await d.delete(recursive:true);}
}
class _WarpDialog extends StatefulWidget{
 const _WarpDialog({required this.frames,required this.peaks});final int frames;final List<double> peaks;
 @override State<_WarpDialog> createState()=>_WarpDialogState();
}
class _WarpDialogState extends State<_WarpDialog>{
 late int sourceAnchor=widget.frames~/2,outputAnchor=sourceAnchor,total=widget.frames;bool preserve=true;
 int get minTotal=>math.max(480,(sourceAnchor+1)~/2)+math.max(480,(widget.frames-sourceAnchor+1)~/2);
 int get low=>math.max(math.max(480,(sourceAnchor+1)~/2),total-2*(widget.frames-sourceAnchor));
 int get high=>math.min(2*sourceAnchor,total-math.max(480,(widget.frames-sourceAnchor+1)~/2));
 void setTotal(int n){final fraction=outputAnchor/total;total=n.clamp(minTotal,widget.frames*2).toInt();outputAnchor=(total*fraction).round().clamp(low,high).toInt();}
 void setSourceAnchor(double v){sourceAnchor=v.round().clamp(480,widget.frames-480).toInt();setTotal(total);}
 @override Widget build(BuildContext context){final colors=Theme.of(context).colorScheme;final changed=total!=widget.frames||sourceAnchor!=outputAnchor;
 return AlertDialog(title: Text(avsMessage822(context,'gui.e6682726b4bb07c6')),content:SizedBox(width:620,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
  Text(avsMessage822(context,'gui.2d2779e3ab8d1b7c')),
 Text(avsFormat822(context,'format.b2feccf1b22d1e31',{'v1': ((sourceAnchor / 48000).toStringAsFixed(3)).toString()})),Slider(min:480,max:(widget.frames-480).toDouble(),value:sourceAnchor.toDouble(),onChanged:widget.frames==960?null:(v)=>setState(()=>setSourceAnchor(v))),
 LayoutBuilder(builder:(ctx,b)=>GestureDetector(onHorizontalDragStart:(d)=>setState(()=>outputAnchor=(d.localPosition.dx/b.maxWidth*total).round().clamp(low,high).toInt()),onHorizontalDragUpdate:(d)=>setState(()=>outputAnchor=(d.localPosition.dx/b.maxWidth*total).round().clamp(low,high).toInt()),onTapDown:(d)=>setState(()=>outputAnchor=(d.localPosition.dx/b.maxWidth*total).round().clamp(low,high).toInt()),child:SizedBox(width:b.maxWidth,height:160,child:CustomPaint(painter:_WarpWave(widget.peaks,sourceAnchor/widget.frames,outputAnchor/total,colors))))),
 Text(avsFormat822(context,'format.58fc3d05181eb40a',{'v1': ((outputAnchor / 48000).toStringAsFixed(3)).toString()})),Slider(min:low.toDouble(),max:high.toDouble(),value:outputAnchor.toDouble(),onChanged:low==high?null:(v)=>setState(()=>outputAnchor=v.round().clamp(low,high).toInt())),
 Text(avsFormat822(context,'format.6e46c5e7419afa1e',{'v1': ((total / 48000).toStringAsFixed(3)).toString(), 'v2': ((100 * total / widget.frames).round()).toString()})),Slider(min:minTotal.toDouble(),max:(widget.frames*2).toDouble(),value:total.toDouble(),onChanged:(v)=>setState(()=>setTotal(v.round()))),
 SwitchListTile(title: Text(avsMessage822(context,'gui.27ca262992c5e3cb')),subtitle: Text(avsMessage822(context,'gui.b0e7610ecf8234f5')),value:preserve,onChanged:(v)=>setState(()=>preserve=v)),
  Text(avsMessage822(context,'gui.6acfb133bf3fded3')),
 ]))),actions:[TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),TextButton(onPressed:()=>setState((){sourceAnchor=widget.frames~/2;outputAnchor=sourceAnchor;total=widget.frames;preserve=true;}),child: Text(avsMessage822(context,'gui.1a7caec234151169'))),FilledButton(onPressed:!changed?null:()=>Navigator.pop(context,{'map':{'source_anchor':sourceAnchor,'output_anchor':outputAnchor,'output_frames':total},'preserve_pitch':preserve}),child: Text(avsMessage822(context,'gui.9c482e954f473133')))]);}
}
class _WarpWave extends CustomPainter{
 _WarpWave(this.peaks,this.source,this.output,this.colors);final List<double> peaks;final double source,output;final ColorScheme colors;
 @override void paint(Canvas canvas,Size size){canvas.clipRect(Offset.zero&size);canvas.drawRect(Offset.zero&size,Paint()..color=colors.surfaceContainerHighest);final center=size.height/4;
  for(var row=0;row<2;row++){final y=center*(1+2*row);canvas.drawLine(Offset(0,y),Offset(size.width,y),Paint()..color=colors.outlineVariant);for(var i=0;i<peaks.length;i++){final f=(i+.5)/peaks.length;final t=row==0?f:f<=source?f/source*output:output+(f-source)/(1-source)*(1-output);final x=t*size.width,h=peaks[i]*center*.82;canvas.drawLine(Offset(x,y-h),Offset(x,y+h),Paint()..color=colors.primary..strokeWidth=2);}final x=(row==0?source:output)*size.width;canvas.drawLine(Offset(x,y-center),Offset(x,y+center),Paint()..color=colors.tertiary..strokeWidth=2);canvas.drawCircle(Offset(x,y),5,Paint()..color=colors.tertiary);}
 }
 @override bool shouldRepaint(covariant _WarpWave oldDelegate)=>oldDelegate.source!=source||oldDelegate.output!=output||oldDelegate.colors!=colors;
}
