import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/daw_live_plugin.dart';
import '../lib/daw_lane_stream_pdc.dart';
import '../lib/daw_timeline_instrument.dart';

void main(){
  test('fixed instrument latency is trimmed before lane FX, once per placement',()async{
    for(final delay in [0,17,256,273,48000]){
      final ring=Float32List(delay);var cursor=0,blocks=0,held=false;
      final plan=DawInstrumentPlan.fromJson({'frames':24512,'notes':[[30,512,0,60,100]]});
      final instrument=DawTimelineInstrumentStream(137,807,plan,(events)async{
        blocks++;final bytes=Uint8List(2048),data=ByteData.sublistView(bytes);
        for(var i=0;i<256;i++){
          for(final e in events.where((e)=>e.offset==i)){held=e.velocity!=0;}
          var v=held ? .25 : 0.0;
          if(delay>0){final old=ring[cursor];ring[cursor]=v;cursor=(cursor+1)%delay;v=old;}
          data.setFloat32(i*8,v,Endian.little);data.setFloat32(i*8+4,-v,Endian.little);
        }return bytes;
      },latencyFrames:delay);
      final output=BytesBuilder();
      for(final n in [127,91,256,3,277,246]){output.add(await instrument.pull(n));}
      final pcm=ByteData.sublistView(output.takeBytes());
      expect(blocks,(670+delay+255)~/256);
      for(var i=0;i<1000;i++){
        final expected=i>=167&&i<649 ? .25 : 0.0;
        expect(pcm.getFloat32(i*8,Endian.little),expected);
        expect(pcm.getFloat32(i*8+4,Endian.little),-expected);
      }
    }
  });
  test('capture mixes instrument once before delayed lane chain, including empty chain lane',()async{
    const frames=2051;
    var captured=0,rendered=0;
    final plan=DawInstrumentPlan.fromJson({'frames':24512,'notes':[[1,512,0,60,100]]});
    final stream=DawTimelineInstrumentStream(13,783,plan,(events)async{
      rendered++;final b=Uint8List(2048),v=ByteData.sublistView(b);
      for(var i=0;i<512;i++){v.setFloat32(i*4,.25,Endian.little);}return b;
    });
    final pdc=DawLaneStreamPdc(frames,{'a':[_InstrumentTestDelay(273)],'b':[]},(emit)async{
      final n=(frames-captured).clamp(0,1024).toInt();
      final dry=Uint8List(n*8),data=ByteData.sublistView(dry);
      for(var i=0;i<n*2;i++){data.setFloat32(i*4,.125,Endian.little);}
      emit('a',await mixDawInstrumentLane(dry,[stream]));emit('b',dry);captured+=n;return n;
    });
    for(var i=0;i<frames;i+=1024){
      final n=(frames-i).clamp(0,1024).toInt();
      final a=ByteData.sublistView(await pdc.read('a',n)),b=ByteData.sublistView(await pdc.read('b',n));
      for(var j=0;j<n;j++){
        expect(a.getFloat32(j*8,Endian.little),i+j>=13&&i+j<783 ? .375 : .125);
        expect(b.getFloat32(j*8,Endian.little),.125);
      }
    }
    expect(captured,frames);expect(rendered,4);
  });

  test('arbitrary clip offset and uneven mixer blocks, one continuous worker',()async{
    final plan=DawInstrumentPlan.fromJson({'frames':24770,'notes':[[30,300,0,60,127],[200,501,0,67,127]]});
    final held=<int>{};var blocks=0;
    final stream=DawTimelineInstrumentStream(137,807,plan,(events)async{
      blocks++;final pcm=Uint8List(2048),v=ByteData.sublistView(pcm);
      for(var f=0;f<256;f++){
        for(final e in events.where((e)=>e.offset==f)){if(e.velocity==0){held.remove(e.key);}else{held.add(e.key);}}
        for(var ch=0;ch<2;ch++)v.setFloat32((f*2+ch)*4,held.length*.2,Endian.little);
      }return pcm;
    });
    final out=BytesBuilder();for(final n in [127,91,256,3,277,246]){out.add(await stream.pull(n));}
    final data=ByteData.sublistView(out.takeBytes());expect(data.lengthInBytes,8000);expect(blocks,3);
    for(var f=0;f<1000;f++){final t=f-137;final wanted=(t>=30&&t<300 ? .2 : 0)+(t>=200&&t<501 ? .2 : 0);expect(data.getFloat32(f*8,Endian.little),closeTo(wanted,1e-6));expect(data.getFloat32(f*8+4,Endian.little),closeTo(wanted,1e-6));}
  });
  test('session binding keeps original project and admits mixed audio lane, rejects changed placement',(){
    final p=<String,dynamic>{'tick_rate':1000,'lanes':[{'id':'l'}],'assets':[{'id':'a','kind':'midi','legacy':{'midi_score':{}}},{'id':'b','kind':'audio'}],'nodes':[{'id':'n','lane':'l','asset':'a','start':17,'duration':1000,'source_in':0}]};
    final config=DawLiveInsert(python:'python',plugin:'test.clap',name:'',parameters:[]);
    final binding=DawTimelineInstrument(p,'n',config,{'frames':24512,'notes':[[1,512,0,60,100]]},'hash');
    expect(binding.window(p,0,false),(816,48816));expect(binding.audioSnapshot(p)['nodes'],isEmpty);expect(p['nodes'],hasLength(1));
    expect(binding.window(p,18,false),(-48,47952));expect(()=>binding.window(p,0,true),throwsStateError);
    (p['nodes'] as List).add({'id':'other','asset':'b','lane':'l'});expect(binding.window(p,0,false),(816,48816));expect((dawInstrumentAudioSnapshot(p,[binding])['nodes'] as List).single['id'],'other');
    (p['nodes'] as List).removeLast();(p['nodes'] as List).first['start']=18;expect(()=>binding.window(p,0,false),throwsStateError);
  });

  test('two live placements on a mixed lane sum with dry PCM',()async{
    DawTimelineInstrumentStream stream(int start,int end,double value)=>DawTimelineInstrumentStream(start,end,DawInstrumentPlan.fromJson({'frames':24003,'notes':[[0,2,0,60,100]]}),(events)async{
      final b=Uint8List(2048),v=ByteData.sublistView(b);for(var j=0;j<512;j++){v.setFloat32(j*4,value,Endian.little);}return b;
    });
    final streams=[stream(1,5,.2),stream(3,7,.3)];
    final out=<double>[];for(final n in [2,3,3]){final dry=Uint8List(n*8),d=ByteData.sublistView(dry);for(var i=0;i<n*2;i++){d.setFloat32(i*4,.4,Endian.little);}final wet=ByteData.sublistView(await mixDawInstrumentLane(dry,streams));for(var i=0;i<n;i++){out.add(wet.getFloat32(i*8,Endian.little));}}
    final expected=[.4,.6,.6,.9,.9,.7,.7,.4];for(var i=0;i<out.length;i++){expect(out[i],closeTo(expected[i],1e-6));}
    final p=<String,dynamic>{'tick_rate':1000,'lanes':[{'id':'l'}],'assets':[{'id':'a','kind':'midi','legacy':{'midi_score':{}}},{'id':'b','kind':'audio'}],'nodes':[for(final id in ['n','m']){'id':id,'lane':'l','asset':'a','start':17,'duration':1000,'source_in':0},{'id':'dry','lane':'l','asset':'b'}]};
    final config=DawLiveInsert(python:'python',plugin:'test.clap',name:'',parameters:[]);
    final instruments=[for(final id in ['n','m'])DawTimelineInstrument(p,id,config,{'frames':24512,'notes':[[1,512,0,60,100]]},'hash')];
    validateDawTimelineInstruments(instruments,['l']);expect(()=>validateDawTimelineInstruments([instruments.first,instruments.first],[]),throwsStateError);expect(()=>validateDawTimelineInstruments(instruments,List.generate(8,(i)=>'other$i')),throwsStateError);
    expect((dawInstrumentAudioSnapshot(p,instruments)['nodes'] as List).single['id'],'dry');expect(p['nodes'],hasLength(3));
  });
  test('export snapshot keeps approved identity and independent configuration',(){
    final p=<String,dynamic>{'tick_rate':1000,'lanes':[{'id':'l'}],'assets':[{'id':'a','kind':'midi','legacy':{'midi_score':{}}}],'nodes':[{'id':'n','lane':'l','asset':'a','start':17,'duration':1000,'source_in':0}]};
    final config=DawLiveInsert(python:'python',plugin:'test.clap',name:'',parameters:[]);
    final original=DawTimelineInstrument(p,'n',config,{'frames':24512,'notes':[[1,512,0,60,100]]},'hash');
    final snapshot=original.exportSnapshot(p);
    expect(snapshot.config,isNot(same(config))); // separate approved instance config
    expect(snapshot.sourceHash,original.sourceHash);expect(snapshot.window(p,0,false),original.window(p,0,false));
    expect(snapshot.freshPlan(),isNot(same(original.freshPlan())));
    (p['nodes'] as List).first['start']=18;
    expect(()=>original.exportSnapshot(p),throwsStateError);
    expect(()=>snapshot.window(p,0,false),throwsStateError);
  });

  test('saved instrument is inert and blocks silent substitution',(){
    final project=<String,dynamic>{'tick_rate':1000,'lanes':[{'id':'l'}],'assets':[{'id':'a','kind':'midi','legacy':{'midi_score':{'notes':[]}}}],'nodes':[{'id':'n','lane':'l','asset':'a','start':17,'duration':1000,'source_in':0}]};
    final config=DawLiveInsert(python:'python',plugin:'test.clap',name:'test',parameters:[]);
    final binding=DawTimelineInstrument(project,'n',config,{'frames':24512,'notes':[[1,512,0,60,100]]},List.filled(64,'a').join());
    final entry=binding.savedEntry(project);
    project['daw_saved_instruments']=[entry];
    expect(()=>requireSavedDawInstruments(project,[]),throwsStateError);
    expect(()=>requireSavedDawInstruments(project,[binding]),returnsNormally);
    expect((dawInstrumentAudioSnapshot(project,[binding])['daw_saved_instruments'] as List),isEmpty);
    expect(savedDawInstruments(project),hasLength(1));
    entry['plugin']='changed.clap';
    expect(()=>requireSavedDawInstruments(project,[binding]),throwsStateError);
  });

  test('opaque preset survives project and export snapshot; old bindings remain valid',(){
    final project=<String,dynamic>{'tick_rate':1000,'lanes':[{'id':'l'}],'assets':[{'id':'a','kind':'midi','legacy':{'midi_score':{'notes':[]}}}],'nodes':[{'id':'n','lane':'l','asset':'a','start':17,'duration':1000,'source_in':0}]};
    final config=DawLiveInsert(python:'python',plugin:'test.clap',name:'test',parameters:[]);
    final original=DawTimelineInstrument(project,'n',config,{'frames':24512,'notes':[[1,512,0,60,100]]},List.filled(64,'a').join());
    final bytes=Uint8List.fromList([0,1,2,3]);final edited=original.withState(project,bytes);bytes[0]=99;
    final entry=edited.savedEntry(project);expect(entry['state'],'AAECAw==');expect(original.savedEntry(project).containsKey('state'),isFalse);
    expect(decodeDawInstrumentState(entry),[0,1,2,3]);expect(decodeDawInstrumentState(original.savedEntry(project)),isNull);
    project['daw_saved_instruments']=[entry];expect(()=>requireSavedDawInstruments(project,[original]),throwsStateError);
    expect(()=>requireSavedDawInstruments(project,[edited.exportSnapshot(project)]),returnsNormally);
    for(final bad in ['', 'AAA', 'AA!A','AAECAx==']){expect(()=>decodeDawInstrumentState({'state':bad}),throwsFormatException);}
  });

}

class _InstrumentTestDelay extends DawLiveEffectSession {
  _InstrumentTestDelay(int delay):ring=Uint8List(delay*8),super(DawLiveInsert(python:'unused',plugin:'unused',name:'unused',parameters:[]),allowLanePreviewLatency:true){latencyFrames=delay;}
  final Uint8List ring;int cursor=0;
  @override Future<Uint8List> process(Uint8List pcm)async{
    final wet=Uint8List(pcm.length);
    for(var i=0;i<pcm.length;i++){wet[i]=ring[cursor];ring[cursor]=pcm[i];cursor=(cursor+1)%ring.length;}
    return wet;
  }
}
