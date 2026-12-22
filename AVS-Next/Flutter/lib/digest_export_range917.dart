import 'dart:io';

class DigestExportRange917 {
  const DigestExportRange917(this.start,this.end);
  final int start,end;
  int get duration=>end-start;
  static DigestExportRange917 parse(Map<String,dynamic> receipt){
    final start=receipt['start'],end=receipt['end'],duration=receipt['duration'],id=receipt['id'];
    if(start is! int||end is! int||duration is! int||id is! String||id.isEmpty||
       start<0||end<=start||end>3600000000||duration!=end-start){
      throw const FormatException('ダイジェストの書き出し範囲を確認できません。');
    }
    return DigestExportRange917(start,end);
  }
}

/// New owned container under a user-approved existing parent. No caller-chosen
/// file is opened for writing or replaced: formats publish fresh named children.
class DigestExportTarget917 {
  DigestExportTarget917._(this.root,this.path);
  final Directory root;
  final String path;
  bool _published=false;
  static Future<DigestExportTarget917> create(Directory parent,String format) async{
    if(!const ['h264','hevc','avi','png'].contains(format))throw const FormatException('書き出し形式を確認してください。');
    if(!await parent.exists())throw StateError('選んだ保存先フォルダーが見つかりません。');
    final root=await parent.createTemp('AVS-Digest-');
    final name=switch(format){'h264'||'hevc'=>'digest.mp4','avi'=>'AVI',_=>'PNG'};
    return DigestExportTarget917._(root,'${root.path}/$name');
  }
  void markPublished()=>_published=true;
  Future<void> discard() async{
    if(!_published&&await root.exists())await root.delete(recursive:true);
  }
}
