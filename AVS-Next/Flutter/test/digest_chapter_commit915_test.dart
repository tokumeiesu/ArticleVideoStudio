import 'package:flutter_test/flutter_test.dart';
import '../lib/digest_chapter_commit915.dart';
import '../lib/core.dart';

void main(){
  final digest={'clips':[{'cue_id':'b','start':37559},{'cue_id':'a','start':39919}]};
  List<Json> rows()=>[{'cue_id':'b','title':'最初の章'},{'cue_id':'a','title':'次の章'}];
  Json marker(int time)=>{'legacy':{'timeline_markers843':[{'id':'old','name':'既存','tick':time}]}};
  test('freezes titles against reviewed post-intro starts and preserves old markers',(){
    final draft=rows(),project=marker(37558);
    final locked=snapshotDigestChapters915(draft,digest,project);
    draft.first['title']='変更';
    expect(locked.first['title'],'最初の章');
    expect(locked.map((v)=>v['cue_id']),['b','a']);
    expect(project,marker(37558));
    expect(()=>locked.first['title']='bad',throwsUnsupportedError);
  });
  test('rejects an occupied final tick or a mismatched/stale order',(){
    expect(()=>snapshotDigestChapters915(rows(),digest,marker(39919)),throwsStateError);
    expect(()=>snapshotDigestChapters915(rows().reversed.toList(),digest,{}),throwsFormatException);
    expect(()=>snapshotDigestChapters915([rows().first],digest,{}),throwsFormatException);
  });
  test('invalid title never reaches async rendering',(){
    for(final bad in ['', ' 見出し ', '改\n行',List.filled(121,'字').join()]){
      final r=rows()..first['title']=bad;
      expect(()=>snapshotDigestChapters915(r,digest,{}),throwsFormatException);
    }
  });
}
