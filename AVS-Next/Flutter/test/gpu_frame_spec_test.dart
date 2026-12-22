import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:avs_next/gpu_frame.dart';
import 'package:avs_next/core.dart';
void main(){
  test('readback spec preserves aspect and stable request across transport-only changes',(){
    final layers=<Json>[{'id':'a','path':'a.png','transform':{'x':0,'y':0,'scale':1,'rotation':0,'opacity':1},'name':'A'}];
    final a=GpuFrameSpec.from(layers,const Size(1920,1080))!;
    expect([a.width,a.height],[768,432]);
    final b=GpuFrameSpec.from([ {...layers.first,'id':'b','name':'changed'} ],const Size(1920,1080))!;
    expect(a.request,b.request);
    final v0=GpuFrameSpec.from([{...layers.first,'source_time':[0,30]}],const Size(1920,1080))!;
    final v1=GpuFrameSpec.from([{...layers.first,'source_time':[1,30]}],const Size(1920,1080))!;
    expect(v0.scene,v1.scene);expect(v0.content,isNot(v1.content));
    final dragged=GpuFrameSpec.from([{...layers.first,'source_time':[0,30],'transform':{...(layers.first['transform'] as Json),'x':0.25}}],const Size(1920,1080))!;
    expect(dragged.content,v0.content);expect(dragged.request,isNot(v0.request));expect(v0.request,isNot(v1.request));
    expect(jsonDecode(v1.request)['layers'][0]['source_time'],[1,30]);
    expect(jsonDecode(v1.request)['layers'][0]['stream_id'],'a');
    final repeated=GpuFrameSpec.from([{...layers.first,'source_time':[0,30]},{...layers.first,'id':'b','source_time':[3,30]}],const Size(1920,1080))!;
    expect((jsonDecode(repeated.request)['layers'] as List).map((l)=>l['stream_id']).toList(),['a','b']);
    final c=GpuFrameSpec.from([ {...layers.first,'transform':{...(layers.first['transform'] as Json),'x':0.5}} ],const Size(1920,1080))!;
    expect(c.request,isNot(a.request));
    expect(jsonDecode(c.request)['layers'][0]['transform']['x'],0.5);
    final blend=GpuFrameSpec.from([{...layers.first,'transform':{...(layers.first['transform'] as Json),'blend':'screen'}}],const Size(1920,1080))!;
    expect(blend.request,isNot(a.request));expect(blend.scene,isNot(a.scene));expect(jsonDecode(blend.request)['layers'][0]['transform']['blend'],'screen');
    expect(GpuFrameSpec.from([],const Size(100,100)),isNull);
    expect(GpuFrameSpec.from(layers,Size.zero),isNull);
  });
}
