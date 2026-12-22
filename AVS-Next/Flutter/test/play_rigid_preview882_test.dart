import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/core.dart';
import 'package:avs_next/play_view_dock.dart';
import 'package:avs_next/project_session.dart';

void main(){
  const metadata={'folder':'a','start_tick':100,'end_tick':400,'body_count':2};
  test('seek keeps cache availability distinct from in-range draft rendering',(){
    expect(rigidPreviewVisible882({'scene_rigid_preview882':metadata},99),isFalse);
    expect(rigidPreviewVisible882({'scene_rigid_preview882':metadata},100),isTrue);
    expect(rigidPreviewVisible882({'scene_rigid_preview882':metadata},400),isTrue);
    expect(rigidPreviewVisible882({'scene_rigid_preview882':metadata},401),isFalse);
    expect(rigidPreviewVisible882({},150),isFalse);
  });
  test('shared lightweight seek updates or clears preview without replacing project',(){
    Map<String,dynamic>? active=metadata;
    final project=<String,dynamic>{'name':'real project','nodes':<Json>[]};
    final session=ProjectSession((cmd){
      final t=(cmd['tick'] as int?)??100;
      return <String,dynamic>{'revision':9,'tick':t,'project':project,'selection':[],
        'selection_properties':{},'preview':<Json>[],'composite_preview':<Json>[],
        'scene_render_preview':<Json>[],'message':'','scene_rigid_preview882':active};
    },(){});
    session.dispatch({'op':'state'});
    final before=session.project;
    expect(rigidPreviewVisible882(session.seekPreview(180),180),isTrue);
    expect(rigidPreviewVisible882(session.seekPreview(500),500),isFalse);
    expect(session.state['scene_rigid_preview882'],metadata);
    expect(rigidPreviewVisible882(session.seekPreview(130),130),isTrue);
    active=null;
    expect(rigidPreviewVisible882(session.seekPreview(130),130),isFalse);
    expect(session.state['scene_rigid_preview882'],isNull);
    expect(identical(session.project,before),isTrue);
    expect(session.revision,9);session.close();
  });
}
