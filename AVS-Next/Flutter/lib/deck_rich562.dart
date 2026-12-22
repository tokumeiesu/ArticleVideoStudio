import 'dart:ui' show TextRange;
import 'package:flutter/material.dart';
import 'core.dart';

// UTF-16 ranges use Flutter's selection offsets. No separate document; only
// sparse overrides in the ordinary asset recipe, serialized with the project.
const deckRunKeys562 = ['fontSize','fontFamily','bold','italic','underline','textColor'];
int _boundary(String text,int i){i=i.clamp(0,text.length).toInt();if(i>0&&i<text.length&&text.codeUnitAt(i)>=0xdc00&&text.codeUnitAt(i)<=0xdfff&&text.codeUnitAt(i-1)>=0xd800&&text.codeUnitAt(i-1)<=0xdbff)return i-1;return i;}
List<Json> deckRuns562(Json recipe){
 final text=recipe['text']?.toString()??'',raw=recipe['runs562'];if(raw is! List)return [];
 final out=<Json>[];var end=0;
 for(final v in raw.take(512)){if(v is! Map||v['start'] is! int||v['end'] is! int||v['style'] is! Map)continue;
  final a=v['start'] as int,b=v['end'] as int;if(a<end||a<0||b<=a||b>text.length||_boundary(text,a)!=a||_boundary(text,b)!=b)continue;
  final style=<String,dynamic>{};final s=v['style'] as Map;
  for(final k in deckRunKeys562){final x=s[k];if((['bold','italic','underline'].contains(k)&&x is bool)||(k=='fontSize'&&x is num&&x.isFinite&&x>=6&&x<=180)||(k=='fontFamily'&&x is String&&x.length<=120)||(k=='textColor'&&x is int&&x>=0&&x<=0xffffffff))style[k]=x;}
  if(style.isNotEmpty){out.add({'start':a,'end':b,'style':style});end=b;}
 }return out;
}
Json deckStyleAt562(Json recipe,int offset)=>_styleAt(deckRuns562(recipe),offset);
Json _styleAt(List<Json> runs,int offset){for(final r in runs){if(offset>=(r['start'] as int)&&offset<(r['end'] as int))return Map<String,dynamic>.from(r['style'] as Map);}return {};}
void _add(List<Json> out,int a,int b,Json style){if(a>=b||style.isEmpty)return;if(out.isNotEmpty&&out.last['end']==a&&_same(out.last['style'] as Map,style)){out.last['end']=b;return;}out.add({'start':a,'end':b,'style':Map<String,dynamic>.of(style)});}
bool _same(Map a,Map b)=>a.length==b.length&&a.keys.every((k)=>a[k]==b[k]);
Json deckFormatRange562(Json recipe,int start,int end,Json patch){
 final text=recipe['text']?.toString()??'';final a=_boundary(text,start),b=_boundary(text,end);if(a>=b)return deckWholeFormat562(recipe,patch);
 final runs=deckRuns562(recipe),cuts=<int>{0,text.length,a,b,for(final r in runs)...[r['start'] as int,r['end'] as int]}.toList()..sort();final out=<Json>[];
 for(var i=0;i+1<cuts.length;i++){final x=cuts[i],y=cuts[i+1];final style=_styleAt(runs,x);if(x>=a&&y<=b)style.addAll(patch);_add(out,x,y,style);}
 if(out.length>512)throw const FormatException('文字書式の分割数が上限を超えました');return {...recipe,'runs562':out};
}
Json deckWholeFormat562(Json recipe,Json patch){final runs=<Json>[];for(final r in deckRuns562(recipe)){final style=Map<String,dynamic>.from(r['style'] as Map);for(final k in patch.keys){style.remove(k);}_add(runs,r['start'] as int,r['end'] as int,style);}final paragraphs=deckParagraphs563(recipe);for(final p in paragraphs){for(final k in patch.keys){p.remove(k);}}return {...recipe,...patch,'runs562':runs,'paragraphs563':paragraphs};}
Json deckReplaceText562(Json recipe,String next){
 final old=recipe['text']?.toString()??'';if(old==next)return recipe;var a=0;while(a<old.length&&a<next.length&&old.codeUnitAt(a)==next.codeUnitAt(a)){a++;}a=_boundary(old,_boundary(next,a));
 var suffix=0;while(suffix<old.length-a&&suffix<next.length-a&&old.codeUnitAt(old.length-1-suffix)==next.codeUnitAt(next.length-1-suffix)){suffix++;}
 while(suffix>0&&(_boundary(old,old.length-suffix)!=old.length-suffix||_boundary(next,next.length-suffix)!=next.length-suffix)){suffix--;}
 final oldEnd=old.length-suffix,newEnd=next.length-suffix,delta=next.length-old.length,runs=deckRuns562(recipe),out=<Json>[];
 for(final r in runs){final x=r['start'] as int,y=r['end'] as int;_add(out,x,y<a?y:a,Map<String,dynamic>.from(r['style'] as Map));}
 _add(out,a,newEnd,_styleAt(runs,a>0?a-1:a));
 for(final r in runs){final x=r['start'] as int,y=r['end'] as int;_add(out,(x>oldEnd?x:oldEnd)+delta,y+delta,Map<String,dynamic>.from(r['style'] as Map));}
 if(out.length>512)throw const FormatException('文字書式の分割数が上限を超えました');return {...recipe,'text':next,'runs562':out,'paragraphs563':deckRebaseParagraphs563(recipe,next,a,oldEnd,newEnd)};
}
TextSpan deckRichSpan562(Json recipe,TextStyle Function(Json) style,{TextRange? composing}){
 final text=recipe['text']?.toString()??'',runs=deckRuns562(recipe);final cuts=<int>{0,text.length,for(final r in runs)...[r['start'] as int,r['end'] as int],if(composing!=null&&composing.isValid)...[_boundary(text,composing.start),_boundary(text,composing.end)]}.toList()..sort();
 return TextSpan(style:style(recipe),children:[for(var i=0;i+1<cuts.length;i++)TextSpan(text:text.substring(cuts[i],cuts[i+1]),style:style({...recipe,..._styleAt(runs,cuts[i])}).copyWith(decoration:composing!=null&&composing.isValid&&cuts[i]>=composing.start&&cuts[i+1]<=composing.end?TextDecoration.underline:null))]);
}
class DeckRichController562 extends TextEditingController{
 DeckRichController562(this.recipe,this.style):super(text:recipe['text']?.toString()??'');
 Json recipe;final TextStyle Function(Json) style;
 @override TextSpan buildTextSpan({required BuildContext context,TextStyle? style,required bool withComposing}){try{return deckRichSpan562(deckReplaceText562(recipe,text),this.style,composing:withComposing?value.composing:null);}on FormatException{return super.buildTextSpan(context:context,style:style,withComposing:withComposing);}}
}

// Paragraph overrides are indexed by logical newline, independent of UTF-16 runs.
List<Json> deckParagraphs563(Json recipe){
 final raw=recipe['paragraphs563'],count=(recipe['text']?.toString()??'').split('\n').length;
 if(raw is! List)return [];
 return [for(final v in raw.take(count.clamp(0,512).toInt())) _paragraphStyle563(v)];
}
Json _paragraphStyle563(Object? raw){if(raw is! Map)return {};final out=<String,dynamic>{};
 if(['left','center','right','justify'].contains(raw['align']))out['align']=raw['align'];
 for(final k in ['lineHeight','after']){final n=raw[k];if(n is num&&n.isFinite&&n>=(k=='after'?0:.8)&&n<=(k=='after'?80:3))out[k]=n;}
 if(raw['bullet'] is bool)out['bullet']=raw['bullet'];return out;
}
int _paragraphAt563(String text,int offset)=>'\n'.allMatches(text.substring(0,offset.clamp(0,text.length).toInt())).length;
Json deckFormatParagraphs563(Json recipe,int start,int end,Json patch){
 final text=recipe['text']?.toString()??'',count=text.split('\n').length;if(count>512)throw const FormatException('段落書式は512段落まで');
 final a=_paragraphAt563(text,start),b=_paragraphAt563(text,end>start?end-1:end),old=deckParagraphs563(recipe);
 final styles=List<Json>.generate(count,(i)=>i<old.length?old[i]:<String,dynamic>{});
 for(var i=a;i<=b;i++){styles[i].addAll(_paragraphStyle563(patch));}
 return {...recipe,'paragraphs563':styles};
}
List<Json> deckRebaseParagraphs563(Json recipe,String next,int a,int oldEnd,int newEnd){
 final old=recipe['text']?.toString()??'',styles=deckParagraphs563(recipe);if(styles.isEmpty)return [];
 final count=next.split('\n').length;if(count>512)throw const FormatException('段落書式は512段落まで');
 final first=_paragraphAt563(old,a),oldLast=_paragraphAt563(old,oldEnd),newLast=_paragraphAt563(next,newEnd);
 final keepLast=oldEnd>0&&newEnd>0&&old.codeUnitAt(oldEnd-1)==10&&next.codeUnitAt(newEnd-1)==10;
 return List<Json>.generate(count,(i){final j=i<first?i:(i<newLast||(i==newLast&&!keepLast))?first:i-newLast+oldLast;return j<styles.length?Map<String,dynamic>.of(styles[j]):<String,dynamic>{};});
}
/// Slice a paragraph's UTF-16 run spans without changing the persisted recipe.
Json deckParagraphSlice563(Json recipe,int start,int end,Json style){
 final text=recipe['text']?.toString()??'';final runs=<Json>[];
 for(final r in deckRuns562(recipe)){final a=(r['start'] as int)>start?r['start'] as int:start,b=(r['end'] as int)<end?r['end'] as int:end;if(a<b)runs.add({'start':a-start,'end':b-start,'style':r['style']});}
 return {...recipe,...style,'text':text.substring(start,end),'runs562':runs};
}
