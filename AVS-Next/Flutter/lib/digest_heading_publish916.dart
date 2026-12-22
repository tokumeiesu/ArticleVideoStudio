import 'dart:async';
import 'dart:io';
import 'core.dart';
import 'digest_caption_publish912.dart';
import 'subtitles436.dart';

class DigestHeadingRequest916 {
  DigestHeadingRequest916(this.style,List<Json> titles,this.markers):titles=List<Json>.unmodifiable(
    titles.map((v)=>Map<String,dynamic>.unmodifiable(v)));
  final SubtitleStyle827 style;
  final List<Json> titles;
  final bool markers;
}

/// Uses the same staged PNG lifecycle as synchronized captions, but paints a
/// separate top-zone layout and commits only through the typed transaction.
Future<void> publishDigestHeadings916(Directory root,List<Json> titles,SubtitleStyle827 style,
    {required void Function() check,required FutureOr<void> Function(List<Json>) commit,
     PaintDigestCaption912? paint}) async{
  final frozen=List<Json>.unmodifiable(titles.map((v)=>Map<String,dynamic>.unmodifiable(v)));
  await publishDigestCaptionPaths912(root,[for(final row in frozen) row['title'] as String],check:check,
    paint:paint??(text,path)=>renderSubtitle437(text,path,style827:style,heading916:true),
    commit:(paths)=>commit(List<Json>.unmodifiable([
      for(var i=0;i<paths.length;i++)Map<String,dynamic>.unmodifiable({
        'cue_id':frozen[i]['cue_id'],'title':frozen[i]['title'],'path':paths[i],'style':style.name,
      }),
    ])));
}
