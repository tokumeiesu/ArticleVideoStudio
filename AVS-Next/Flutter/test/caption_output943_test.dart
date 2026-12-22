
import 'package:avs_next/caption_interchange942.dart';
import 'package:flutter_test/flutter_test.dart';

void main(){
  test('normal video sidecar is clipped and rebased; overlaps retain both distinct lines and not duplicate text',(){
    final p=<String,dynamic>{'assets':[
      {'id':'a','legacy':{'subtitle436':{'text':'A'}}},
      {'id':'b','legacy':{'subtitle436':{'text':'B'}}},
      {'id':'media','legacy':null},
    ],'lanes':[{'id':'c'},{'id':'mute','muted':true}],
    'nodes':[
      {'id':'a1','lane':'c','asset':'a','start':0,'duration':2000},
      {'id':'b1','lane':'c','asset':'b','start':1500,'duration':1800},
      {'id':'a2','lane':'c','asset':'a','start':1600,'duration':250},
      {'id':'hidden','lane':'mute','asset':'b','start':0,'duration':6000},
      {'id':'video','lane':'c','asset':'media','start':0,'duration':5000},
    ]};
    expect(captionSidecar943(p,1000,3000,1000),[
      (start:0,end:500,text:'A'),(start:500,end:1000,text:'A\nB'),(start:1000,end:2000,text:'B')]);
    final clean=withoutRootCaptionClips943(p);
    expect((clean['nodes'] as List).map((n)=>n['id']),['video']);
    expect((p['nodes'] as List).length,5);
  });
}
