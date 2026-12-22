import 'dart:io';
import 'package:flutter/material.dart';
import 'core.dart';
import 'dock_services.dart';
import 'platform/native_library.dart' as platform;
import 'property_docks.dart';
import 'subtitles436.dart';

class CaptionDraft900 extends ChangeNotifier {
 String text='';
 SubtitleStyle827 style=SubtitleStyle827.white;
 double seconds=2;
 void setText(String v){if(v!=text){text=v;notifyListeners();}}
 void setStyle(SubtitleStyle827 v){if(v!=style){style=v;notifyListeners();}}
 void setSeconds(double v){if(v!=seconds&&v.isFinite&&v>=.1&&v<=120){seconds=v;notifyListeners();}}
 void reset(){text='';style=SubtitleStyle827.white;seconds=2;notifyListeners();}
}

Json? selectedCaption900(DockServices s){
 final rows=selectedPlacements(s);
 if(rows.length!=1)return null;
 final n=rows.single,a=placementAsset(s,n),legacy=a?['legacy'];
 final m=legacy is Map?legacy['subtitle436']:null;
 if(m is! Map||m['text'] is! String||n['id'] is! String)return null;
 return {'id':n['id'],'text':m['text'],'style900':m['style900']??'white',if(m['heading916']==true)'heading916':true};
}

Future<void> createCaption900(BuildContext context,String text,int duration,SubtitleStyle827 style)
 => _writeCaption900(context,text,style,duration:duration);

Future<void> restyleCaption900(BuildContext context,String text,SubtitleStyle827 style)
 => _writeCaption900(context,text,style,edit:true);

Future<void> _writeCaption900(BuildContext context,String text,SubtitleStyle827 style,{int duration=0,bool edit=false})async{
 final s=DockServices.of(context),rev=s.snapshot['revision'],tick=s.snapshot['tick'];
 final draft=s.caption900;
 final epoch=s.raster?.controls.projectEpoch;
 final selected=edit?selectedCaption900(s):null;
 final id=selected?['id'],heading=selected?['heading916']==true;
 if(rev is! int||tick is! int||text.trim().isEmpty||text.length>4000||text.contains('\u0000')||
   (edit?id is! String:duration<1||duration>((s.project['tick_rate'] as int?)??1000)*120))throw const FormatException('文字と表示時間を確認してください');
 void check(){
   if(!context.mounted)throw StateError('ドックを閉じたため中止しました');
   final now=DockServices.of(context);
   if(now.caption900!=draft||now.raster?.controls.projectEpoch!=epoch||!now.writable||now.playing||now.snapshot['revision']!=rev||now.snapshot['tick']!=tick||
      (edit&&(selectedCaption900(now)?['id']!=id||!now.transfers.editable(id as String))))throw StateError('編集対象または再生位置が変わりました');
 }
 check();
 final root=Directory((await platform.applicationDataRoot()).path+'/assets');await root.create(recursive:true);
 final dir=await root.createTemp('caption900-');var committed=false;
 try{
   final path=dir.path+'/caption.png';
   await renderSubtitle437(text.trim(),path,style827:style,heading916:heading);
   check();
   DockServices.of(context).execute({
     'op':edit?'edit_caption900':'publish_caption900',
     if(edit)'id':id,if(!edit)...{'start':tick,'duration':duration},
     'text':text.trim(),'path':path,'style':style.name,'expected_revision':rev,'expected_tick':tick,
   });
   committed=true;
 }finally{if(!committed&&await dir.exists())await dir.delete(recursive:true);}
}

String? captionInstruction900(String input){
 if(input.length>2000)return null;
 final m=RegExp(r'^(?:テロップ|字幕)(?:を)?(?:追加|作成)(?:して)?[：:]\s*「([^「」\u0000]+)」[。.]?$').firstMatch(input.trim());
 final v=m?[1]?.trim();
 return v==null||v.isEmpty?null:v;
}
