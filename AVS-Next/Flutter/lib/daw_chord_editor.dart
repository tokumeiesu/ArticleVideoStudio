import 'avs_language822.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'core.dart';
import 'dock_services.dart';
import 'daw_chord_track.dart';
import 'daw_tempo.dart';
import 'daw_instruments.dart' show reportDaw;
import 'platform/native_library.dart' show applicationDataRoot;
const chordTypes=['メジャー','マイナー','dim','aug','sus2','sus4','5'];
const chordExt=['6','7','maj7','♭9','add9','♯9','11','♯11','♭13','13'];
Json _newChord()=>{'root':0,'kind':0,'bass':0,'ext':<int>[]};
String _label(Json? c)=>c==null?'休符':'${chordRoots[c['root'] as int]}${const ['', 'm','dim','aug','sus2','sus4','5'][c['kind'] as int]}${(c['ext'] as List).map((i)=>chordExt[i as int]).join(' ')}${c['root']==c['bass']?'':'/${chordRoots[c['bass'] as int]}'}';
Future<void> createDawChordProgression(BuildContext context,DockServices s)async{
 final at=s.transport.tick,rev=s.snapshot['revision'],rate=s.transport.rate;final tempo=TempoMap.fromProject(s.project);final bpm=tempo.at(tempo.tickAt(at/rate)).bpm;
 final chords=<Json?>[_newChord()];var active=0;
 final result=await showDialog<List<Json?>>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh){
  final c=chords[active];
  Widget pick(String title,int v,List<String> choices,ValueChanged<int> changed)=>Row(children:[SizedBox(width:80,child:Text(title)),Expanded(child:DropdownButton<int>(isExpanded:true,value:v,items:[for(var i=0;i<choices.length;i++)DropdownMenuItem(value:i,child:Text(choices[i]))],onChanged:(x){if(x!=null)changed(x);}))]);
  return AlertDialog(title: Text(avsMessage822(context,'gui.8fb0be7efcc23c8f')),content:SizedBox(width:500,child:SingleChildScrollView(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,mainAxisSize:MainAxisSize.min,children:[Text(avsFormat822(context,'format.5cc143ce94a268c7',{'v1': (bpm.toStringAsFixed(1)).toString()})),Wrap(spacing:4,runSpacing:4,children:[for(var i=0;i<chords.length;i++)ChoiceChip(label:Text('${i+1} ${_label(chords[i])}'),selected:active==i,onSelected:(_)=>refresh(()=>active=i)),ActionChip(label:const Text('+'),onPressed:chords.length<64?()=>refresh((){chords.add(_newChord());active=chords.length-1;}):null)]),Row(children:[TextButton(onPressed:chords.length>1?()=>refresh((){chords.removeAt(active);if(active>=chords.length)active=chords.length-1;}):null,child: Text(avsMessage822(context,'gui.8deafb711f09a3a2'))),TextButton(onPressed:()=>refresh(()=>chords[active]=c==null?_newChord():null),child:Text(c==null?avsMessage822(context,'gui.b59a7b870dff0b5d'):avsMessage822(context,'gui.e20fd9d31dc56a30')))]),if(c!=null)KeyedSubtree(key:ValueKey(active),child:Column(children:[pick('ルート音',c['root'] as int,chordRoots,(v)=>refresh((){if(c['bass']==c['root'])c['bass']=v;c['root']=v;})),pick('種類',c['kind'] as int,chordTypes,(v)=>refresh(()=>c['kind']=v)),pick('ベース音',c['bass'] as int,chordRoots,(v)=>refresh(()=>c['bass']=v)),const SizedBox(height:8),Wrap(spacing:4,children:[for(var i=0;i<chordExt.length;i++)FilterChip(label:Text(chordExt[i]),selected:(c['ext'] as List).contains(i),onSelected:(v)=>refresh((){final ext=c['ext'] as List;if(v){ext.add(i);ext.sort();}else{ext.remove(i);}}))])]))]))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:chords.any((c)=>c!=null)?()=>Navigator.pop(ctx,chords):null,child: Text(avsMessage822(context,'gui.c7a486fad4742250')))]);
 }));
 if(result==null||!context.mounted)return;
 Directory? dir;var registered=false;
 try{final root=Directory('${(await applicationDataRoot()).path}/assets');await root.create(recursive:true);dir=await root.createTemp('chord-');if(!context.mounted)return;final latest=DockServices.of(context);if(!latest.writable||latest.playing||latest.snapshot['revision']!=rev||latest.transport.tick!=at)throw StateError('作成先が変更されました');latest.execute({'op':'create_midi_placement','name':'コード進行','path':'${dir.path}/score.mid','parent':null,'start':at,'bpm':bpm,'chords':result,'expected_revision':rev,'expected_tick':at});registered=true;latest.openDock?.call('ピアノロール・歌唱');}catch(e){reportDaw(context,e);}finally{if(!registered&&dir!=null&&await dir.exists())await dir.delete(recursive:true);}
}
