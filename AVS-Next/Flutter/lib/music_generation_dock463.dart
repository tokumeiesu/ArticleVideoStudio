import 'avs_language822.dart';
import 'package:flutter/material.dart';
import 'dock_services.dart';
import 'dock_transfer.dart';
import 'ai_docks.dart' show aiNotice;
import 'music_generation463.dart';

Widget buildMusicGenerationDock468(String id)=>ListView(padding:const EdgeInsets.all(8),children:const [MusicGenerationPanel463()]);

class MusicGenerationPanel463 extends StatefulWidget {
  const MusicGenerationPanel463({super.key});
  @override State<MusicGenerationPanel463> createState()=>_MusicGenerationPanel463State();
}
class _MusicGenerationPanel463State extends State<MusicGenerationPanel463>{
  final prompt=TextEditingController();int bpm=100,bars=2,program=0,partCount=1;bool committing=false,split465=false;
  @override void dispose(){prompt.dispose();super.dispose();}
  @override Widget build(BuildContext context){
    final s=DockServices.of(context),a=s.ai;if(a==null)return const SizedBox.shrink();
    return ListenableBuilder(listenable:a,builder:(context,_) {
    final enabled=!a.busy&&!committing&&!s.playing;
    return ExpansionTile(title: Text(avsMessage822(context,'gui.c2978a697a0fd8bb')),subtitle: Text(avsMessage822(context,'gui.db48618f64ae38a1')),children:[
       Text(avsMessage822(context,'gui.9afb5ccc9738a313')),
      TextField(controller:prompt,enabled:enabled,maxLength:1000,maxLines:3,decoration: InputDecoration(labelText:avsMessage822(context,'gui.bb3f9da2987f02c5'),border:InputBorder.none)),
      Text(avsFormat822(context,'format.ab9cc4719292c71b',{'v1': (bpm).toString()})),Slider(value:bpm.toDouble(),min:40,max:240,divisions:200,onChanged:enabled?(v)=>setState(()=>bpm=v.round()):null),
      Wrap(spacing:6,children:[for(final n in [1,2,4])ChoiceChip(label:Text(avsFormat822(context,'format.07133e9877409313',{'v1': (n).toString()})),selected:bars==n,onSelected:enabled?(_)=>setState(()=>bars=n):null)]),
      DropdownButton<int>(value:program,onChanged:enabled?(v){if(v!=null)setState(()=>program=v);}:null,items: [DropdownMenuItem(value:0,child:Text(avsMessage822(context,'gui.61a4303d86625dde'))),DropdownMenuItem(value:4,child:Text(avsMessage822(context,'gui.3278fe0b1dc5cff8'))),DropdownMenuItem(value:24,child:Text(avsMessage822(context,'gui.6815988a5567f91f'))),DropdownMenuItem(value:48,child:Text(avsMessage822(context,'gui.3c860b66f1f5d663'))),DropdownMenuItem(value:80,child:Text(avsMessage822(context,'gui.bbbd45c4e92e0224')))]),
      Wrap(spacing:6,children:[for(final count in [1,2,3])ChoiceChip(label:Text(['単一楽器','主旋律＋ベース','主旋律＋ベース＋ドラム'][count-1]),selected:partCount==count,onSelected:enabled?(_)=>setState(()=>partCount=count):null)]),
      if(partCount>1) Text(avsMessage822(context,'gui.830b22bc40ed8cbb')),
      if(a.generatedMusic463.any((m)=>m.parts464.isNotEmpty))SwitchListTile(title: Text(avsMessage822(context,'gui.b6023e1880b32344')),subtitle: Text(avsMessage822(context,'gui.5f6dedf84cce4c26')),value:split465,onChanged:enabled?(v)=>setState(()=>split465=v):null),
      FilledButton.icon(onPressed:enabled&&a.generatedMusic463.length<2?()async{if(partCount==1){await a.generateMusic463(s.jobs,prompt.text,bpm,bars,program);}else{await a.generateArrangement464(s.jobs,prompt.text,bpm,bars,program,partCount);}}:null,icon:const Icon(Icons.music_note),label: Text(avsMessage822(context,'gui.3bc2c67bedf46d52'))),
      Text(avsFormat822(context,'format.66a7df7c84f73c05',{'v1': (a.generatedMusic463.length).toString()})),
      for(final music in a.generatedMusic463)Card(key:ValueKey(music.promptId),child:Column(children:[
        Draggable<GeneratedMusicDrag463>(data:GeneratedMusicDrag463(music,s.snapshot['revision'] as int,a.generation,split465:split465&&music.parts464.isNotEmpty),maxSimultaneousDrags:enabled&&s.writable?1:0,feedback: Material(child:Chip(avatar:Icon(Icons.music_note),label:Text(avsMessage822(context,'gui.31cf2fc804842d02')))),child:ListTile(leading:const Icon(Icons.music_note),title: Text(avsMessage822(context,'gui.b2ed40cba37c10ac')),subtitle:Text(avsFormat822(context,'format.8b3804ac4270720a',{'v1': (music.bars).toString(), 'v2': (music.bpm).toString(), 'v3': (music.seconds.toStringAsFixed(2)).toString(), 'v4': (music.noteCount).toString(), 'v5': (music.parts464.isEmpty ? 1 : music.parts464.length).toString()})))),
        if(music.parts464.isEmpty)SizedBox(height:88,width:double.infinity,child:CustomPaint(painter:_MusicPreview463(music,Theme.of(context).colorScheme.primary)))
        else for(final part in music.parts464)...[Text(part.role),SizedBox(height:56,width:double.infinity,child:CustomPaint(painter:_MusicPreview463(music,Theme.of(context).colorScheme.primary,part:part)))],
        Text(music.prompt,maxLines:2,overflow:TextOverflow.ellipsis),
        FilledButton.tonal(onPressed:enabled&&s.writable&&s.registerGeneratedMusic463!=null?()async{setState(()=>committing=true);try{await s.registerGeneratedMusic463!(music,s.snapshot['revision'] as int,a.generation,split465:split465&&music.parts464.isNotEmpty);}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null,child: Text(avsMessage822(context,'gui.cf60cb91d36f389b'))),
        TextButton(onPressed:enabled?()=>a.removeGeneratedMusic463(music):null,child: Text(avsMessage822(context,'gui.bd94165e161d5428'))),
      ])),
    ]);
    });
  }
}
class _MusicPreview463 extends CustomPainter{
  const _MusicPreview463(this.music,this.color,{this.part});final GeneratedMusic463 music;final Color color;final MusicPart464? part;
  @override void paint(Canvas canvas,Size size){
    final grid=Paint()..color=color.withAlpha(40),note=Paint()..color=color;
    final step=size.width/(music.bars*16);for(var i=0;i<=music.bars*16;i+=4){canvas.drawLine(Offset(i*step,0),Offset(i*step,size.height),grid);}
    final notes=part?.notes??music.notes;final low=notes.map((n)=>n[2]).reduce((a,b)=>a<b?a:b),high=notes.map((n)=>n[2]).reduce((a,b)=>a>b?a:b);final h=size.height/(high-low+1);
    for(final n in notes){canvas.drawRect(Rect.fromLTWH(n[0]*step,(high-n[2])*h,n[1]*step,h*.85),note);}
  }
  @override bool shouldRepaint(covariant _MusicPreview463 old)=>old.music!=music||old.color!=color||old.part!=part;
}
