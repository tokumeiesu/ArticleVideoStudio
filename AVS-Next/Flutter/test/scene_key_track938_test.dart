import 'package:avs_next/scene_key_track846.dart';
import 'package:flutter_test/flutter_test.dart';

void main(){
  test('legacy scene key clocks default to zero source trim',(){
    final base=<String,dynamic>{'start':50,'duration':100,'legacy':{
      'scene_pose_keys_v1':[{'tick':0},{'tick':25},{'tick':99},{'tick':100}],
    }};
    final track=SceneKeyTrack846(base,50,150,false);
    expect(track.trim,0);
    expect(track.sourceAt(50),0);
    expect(track.sourceAt(149),99);
    expect(track.sourceAt(150),isNull);
    expect(track.sourceKeys,[0,25,99]);
    final trimmed=SceneKeyTrack846({...base,'source_in':25},50,150,false);
    expect(trimmed.sourceAt(50),25);
    expect(trimmed.sourceKeys,[25,99,100]);
    final repeat=SceneKeyTrack846(base,50,250,true);
    expect(repeat.sourceAt(151),1);
  });
}
