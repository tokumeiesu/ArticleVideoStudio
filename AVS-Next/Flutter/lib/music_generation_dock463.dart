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
    return ExpansionTile(title:const Text('音楽生成（MIDI作曲）'),subtitle:const Text('内蔵LLM・編集可能な譜面'),children:[
      const Text('短いオリジナル器楽フレーズを生成します。音声波形の拡散生成ではありません。'),
      TextField(controller:prompt,enabled:enabled,maxLength:1000,maxLines:3,decoration:const InputDecoration(labelText:'曲調・用途・メロディーの指示',border:InputBorder.none)),
      Text('テンポ $bpm BPM'),Slider(value:bpm.toDouble(),min:40,max:240,divisions:200,onChanged:enabled?(v)=>setState(()=>bpm=v.round()):null),
      Wrap(spacing:6,children:[for(final n in [1,2,4])ChoiceChip(label:Text('$n 小節'),selected:bars==n,onSelected:enabled?(_)=>setState(()=>bars=n):null)]),
      DropdownButton<int>(value:program,onChanged:enabled?(v){if(v!=null)setState(()=>program=v);}:null,items:const [DropdownMenuItem(value:0,child:Text('ピアノ')),DropdownMenuItem(value:4,child:Text('エレクトリックピアノ')),DropdownMenuItem(value:24,child:Text('ギター')),DropdownMenuItem(value:48,child:Text('ストリングス')),DropdownMenuItem(value:80,child:Text('シンセリード'))]),
      Wrap(spacing:6,children:[for(final count in [1,2,3])ChoiceChip(label:Text(['単一楽器','主旋律＋ベース','主旋律＋ベース＋ドラム'][count-1]),selected:partCount==count,onSelected:enabled?(_)=>setState(()=>partCount=count):null)]),
      if(partCount>1)const Text('主旋律は選択楽器、ベースはGM 33、ドラムはGM打楽器。'),
      if(a.generatedMusic463.any((m)=>m.parts464.isNotEmpty))SwitchListTile(title:const Text('パート別に分割して登録'),subtitle:const Text('独立MIDI・直下の通常レーンへ同時配置。フォルダー内は一体MIDIを使用。'),value:split465,onChanged:enabled?(v)=>setState(()=>split465=v):null),
      FilledButton.icon(onPressed:enabled&&a.generatedMusic463.length<2?()async{if(partCount==1){await a.generateMusic463(s.jobs,prompt.text,bpm,bars,program);}else{await a.generateArrangement464(s.jobs,prompt.text,bpm,bars,program,partCount);}}:null,icon:const Icon(Icons.music_note),label:const Text('内蔵LLMで作曲・編曲')),
      Text('未登録 ${a.generatedMusic463.length}/2 件。登録後はピアノロールで編集できます。'),
      for(final music in a.generatedMusic463)Card(key:ValueKey(music.promptId),child:Column(children:[
        Draggable<GeneratedMusicDrag463>(data:GeneratedMusicDrag463(music,s.snapshot['revision'] as int,a.generation,split465:split465&&music.parts464.isNotEmpty),maxSimultaneousDrags:enabled&&s.writable?1:0,feedback:const Material(child:Chip(avatar:Icon(Icons.music_note),label:Text('AI作曲 MIDI'))),child:ListTile(leading:const Icon(Icons.music_note),title:const Text('AI作曲・タイムラインにドラッグ'),subtitle:Text('${music.bars} 小節 / ${music.bpm} BPM / ${music.seconds.toStringAsFixed(2)} 秒 / ${music.noteCount} 音符 / ${music.parts464.isEmpty?1:music.parts464.length} パート'))),
        if(music.parts464.isEmpty)SizedBox(height:88,width:double.infinity,child:CustomPaint(painter:_MusicPreview463(music,Theme.of(context).colorScheme.primary)))
        else for(final part in music.parts464)...[Text(part.role),SizedBox(height:56,width:double.infinity,child:CustomPaint(painter:_MusicPreview463(music,Theme.of(context).colorScheme.primary,part:part)))],
        Text(music.prompt,maxLines:2,overflow:TextOverflow.ellipsis),
        FilledButton.tonal(onPressed:enabled&&s.writable&&s.registerGeneratedMusic463!=null?()async{setState(()=>committing=true);try{await s.registerGeneratedMusic463!(music,s.snapshot['revision'] as int,a.generation,split465:split465&&music.parts464.isNotEmpty);}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null,child:const Text('素材プールへ登録')),
        TextButton(onPressed:enabled?()=>a.removeGeneratedMusic463(music):null,child:const Text('破棄')),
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
