import 'core.dart';
import 'digest_caption_publish912.dart';
import 'digest_export_range917.dart';

class DigestIsolation918 {
  const DigestIsolation918._(this.plan,this.project);
  final Json plan,project;
}

/// The engine decides the groups from saved links. This boundary additionally
/// refuses a writer snapshot containing any unapproved timeline placement.
DigestIsolation918 parseDigestIsolation918(Json value,Json expected){
  final plan=value['plan'],project=value['project'];
  if(value.length!=2||plan is! Map<String,dynamic>||project is! Map<String,dynamic>||
     !sameDigestReceipt912(plan,expected)){
    throw const FormatException('承認したダイジェストと分離した書き出し範囲が一致しません。');
  }
  DigestExportRange917.parse(plan);
  final ids=<String>{};
  void add(Object? id){
    if(id is! String||id.isEmpty||id.length>128||!ids.add(id)){
      throw const FormatException('ダイジェストの素材リンクが不正です。');
    }
  }
  for(final key in ['members','captions','headings']){
    final rows=plan[key];
    if(rows is! List||rows.length>3||(key=='members'&&rows.isEmpty)){
      throw const FormatException('ダイジェストの素材一覧を確認できません。');
    }
    for(final id in rows){add(id);}
  }
  if(plan['intro']!=null)add(plan['intro']);
  final nodes=project['nodes'];
  if(nodes is! List||nodes.length!=ids.length){
    throw const FormatException('選んでいない素材が含まれるため書き出せません。');
  }
  for(final n in nodes){
    if(n is! Map||n['parent']!=null||!ids.remove(n['id'])){
      throw const FormatException('選んでいない素材が含まれるため書き出せません。');
    }
  }
  return DigestIsolation918._(plan,project);
}
