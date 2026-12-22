import 'deck_render560.dart' show deckShapeKinds562;
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:xml/xml.dart';
import 'core.dart';

/// Bounded, read-only OPC ZIP reader. No archive paths are extracted to disk.
class _LimitSink implements Sink<List<int>> {
  _LimitSink(this.limit);final int limit;final BytesBuilder bytes=BytesBuilder(copy:false);int size=0;
  @override void add(List<int> data){size+=data.length;if(size>limit)throw const FormatException('ZIP 展開サイズ超過');bytes.add(data);}
  @override void close(){}
}
class DeckZip560 {
  DeckZip560(this.bytes){
    if(bytes.length>256*1024*1024||bytes.length<22)throw const FormatException('PPTX サイズ不正');
    var end=-1;for(var i=bytes.length-22;i>=math.max(0,bytes.length-65557);i--){if(u32(i)==0x06054b50&&i+22+u16(i+20)==bytes.length){end=i;break;}}
    if(end<0||u16(end+4)!=0||u16(end+6)!=0||u16(end+8)!=u16(end+10))throw const FormatException('PPTX ZIP 形式非対応');
    final count=u16(end+10),offset=u32(end+16),size=u32(end+12);if(count>10000||offset+size!=end)throw const FormatException('PPTX ZIP ディレクトリ不正');
    var at=offset;var total=0;
    for(var i=0;i<count;i++){
      if(at+46>end||u32(at)!=0x02014b50)throw const FormatException('ZIP entry 不正');
      final flags=u16(at+8),method=u16(at+10),packed=u32(at+20),plain=u32(at+24),nl=u16(at+28),extra=u16(at+30),comment=u16(at+32),local=u32(at+42);
      final next=at+46+nl+extra+comment;if(next>end||(flags&1)!=0||u16(at+34)!=0||!{0,8}.contains(method)||plain>64*1024*1024)throw const FormatException('ZIP entry 非対応');
      final name=utf8.decode(bytes.sublist(at+46,at+46+nl));
      if(name.startsWith('/')||name.contains('\\')||name.split('/').contains('..')||name.contains('\u0000')||entries.containsKey(name))throw const FormatException('ZIP entry パス不正');
      if(local+30>offset||u32(local)!=0x04034b50||u16(local+8)!=method||(u16(local+6)&1)!=0)throw const FormatException('ZIP local header 不正');
      final start=local+30+u16(local+26)+u16(local+28);if(start+packed>offset)throw const FormatException('ZIP データ範囲不正');
      total+=plain;if(total>512*1024*1024)throw const FormatException('PPTX 展開上限超過');entries[name]=(start,packed,plain,method,u32(at+16));at=next;
    }
    if(at!=end)throw const FormatException('ZIP ディレクトリ長不正');
  }
  final Uint8List bytes;final entries=<String,(int,int,int,int,int)>{};
  int u16(int n)=>ByteData.sublistView(bytes,n,n+2).getUint16(0,Endian.little);
  int u32(int n)=>ByteData.sublistView(bytes,n,n+4).getUint32(0,Endian.little);
  static final _crcTable=List<int>.generate(256,(i){var c=i;for(var j=0;j<8;j++){c=(c>>1)^((c&1)!=0?0xedb88320:0);}return c;},growable:false);
  static int crc(List<int> data){var c=0xffffffff;for(final b in data){c=(c>>8)^_crcTable[(c^b)&255];}return (c^0xffffffff)&0xffffffff;}
  Uint8List read(String name){final e=entries[name];if(e==null)throw FormatException('PPTX パーツなし: $name');final packed=Uint8List.sublistView(bytes,e.$1,e.$1+e.$2);final Uint8List result;
    if(e.$4==0){if(e.$2!=e.$3)throw const FormatException('ZIP stored size mismatch');result=Uint8List.fromList(packed);}else{final sink=_LimitSink(e.$3);final decoder=ZLibDecoder(raw:true).startChunkedConversion(sink);decoder.add(packed);decoder.close();result=sink.bytes.takeBytes();}
    if(result.length!=e.$3||crc(result)!=e.$5)throw const FormatException('ZIP CRC/サイズ不一致');return result;
  }
  XmlDocument xml(String name){final data=read(name);if(data.length>16*1024*1024)throw const FormatException('XML サイズ超過');final text=utf8.decode(data);if(RegExp(r'<!DOCTYPE|<!ENTITY',caseSensitive:false).hasMatch(text))throw const FormatException('DTD 非対応');return XmlDocument.parse(text);}
}
Iterable<XmlElement> deckChildren(XmlNode? e,String local)=>e?.children.whereType<XmlElement>().where((x)=>x.name.local==local)??const <XmlElement>[];
Iterable<XmlElement> deckDesc(XmlNode? e,String local)=>e?.descendants.whereType<XmlElement>().where((x)=>x.name.local==local)??const <XmlElement>[];
XmlElement? deckFirst(Iterable<XmlElement> e)=>e.isEmpty?null:e.first;
String? deckAttr(XmlElement? e,String key,{String? prefix}){if(e==null)return null;for(final a in e.attributes){if(a.name.local==key&&(prefix==null||a.name.prefix==prefix))return a.value;}return null;}
String deckTarget(String owner,String target){if(target.contains('\\')||target.contains(':')||target.contains('?')||target.contains('#'))throw const FormatException('外部または不正な relationship');final parts=target.startsWith('/')?<String>[]:(owner.split('/')..removeLast());for(final p in target.split('/')){if(p.isEmpty||p=='.')continue;if(p=='..'){if(parts.isEmpty)throw const FormatException('relationship 範囲外');parts.removeLast();}else{parts.add(p);}}return parts.join('/');}
Map<String,String> deckRels(DeckZip560 z,String owner){final parts=owner.split('/'),file=parts.removeLast();final rel=[...parts,'_rels','$file.rels'].join('/');if(!z.entries.containsKey(rel))return {};return {for(final r in deckDesc(z.xml(rel),'Relationship'))if(deckAttr(r,'TargetMode')!='External'&&deckAttr(r,'Id')!=null&&deckAttr(r,'Target')!=null)deckAttr(r,'Id')!:deckTarget(owner,deckAttr(r,'Target')!)};}
String? deckRelId(XmlElement? node,String key,Map<String,String> rels){if(node==null)return null;for(final a in node.attributes){if(a.name.local==key&&rels.containsKey(a.value))return a.value;}return null;}
XmlElement? deckPlaceholder(XmlElement shape)=>deckFirst(deckDesc(shape,'ph'));
XmlElement? deckMatchPlaceholder(XmlDocument? doc,XmlElement? ph){
 if(doc==null||ph==null)return null;final idx=deckAttr(ph,'idx')??'0',type=deckAttr(ph,'type')??'obj';final shapes=deckDesc(doc,'sp');
 for(final s in shapes){final p=deckPlaceholder(s);if(p!=null&&(deckAttr(p,'idx')??'0')==idx&&(deckAttr(p,'type')??'obj')==type)return s;}
 for(final s in shapes){final p=deckPlaceholder(s);if(p!=null&&(deckAttr(p,'idx')??'0')==idx)return s;}
 for(final s in shapes){final p=deckPlaceholder(s);if(p!=null&&(deckAttr(p,'type')??'obj')==type)return s;}
 return null;
}
XmlElement? deckXfrm(XmlElement? shape)=>deckFirst(deckChildren(deckFirst(deckChildren(shape,'spPr')),'xfrm'))??deckFirst(deckChildren(shape,'xfrm'));
int? _rgb563(String? rgb)=>rgb!=null&&RegExp(r'^[0-9A-Fa-f]{6}$').hasMatch(rgb)?0xff000000|int.parse(rgb,radix:16):null;
class DeckPptTheme563 {
 DeckPptTheme563(XmlDocument theme,XmlDocument? master,XmlDocument? layout,XmlDocument slide){
  final scheme=deckFirst(deckDesc(theme,'clrScheme'));for(final slot in scheme?.children.whereType<XmlElement>()??const <XmlElement>[]){final color=deckFirst(slot.children.whereType<XmlElement>());final rgb=_rgb563(deckAttr(color,'val'))??_rgb563(deckAttr(color,'lastClr'));if(rgb!=null)colors[slot.name.local]=rgb;}
  for(final e in [deckFirst(deckDesc(master,'clrMap')),deckFirst(deckDesc(layout,'overrideClrMapping')),deckFirst(deckDesc(slide,'overrideClrMapping'))]){if(e!=null)for(final a in e.attributes){if(colors.containsKey(a.value))mapping[a.name.local]=a.value;}}
  for(final name in ['major','minor']){final set=deckFirst(deckDesc(theme,'${name}Font'));final latin=deckAttr(deckFirst(deckChildren(set,'latin')),'typeface');if(latin!=null&&latin.isNotEmpty&&latin.length<=120)fonts[name]=latin;}
 }
 final colors=<String,int>{},mapping=<String,String>{'bg1':'lt1','tx1':'dk1','bg2':'lt2','tx2':'dk2'},fonts=<String,String>{};
 int? color(String? slot)=>colors[mapping[slot]??slot];
 String? font(String? name){if(name==null||name.isEmpty||name.length>120)return null;if(name=='+mj-lt')return fonts['major'];if(name=='+mn-lt')return fonts['minor'];return name.startsWith('+')?null:name;}
}
int deckColor(XmlNode? e,int fallback,{DeckPptTheme563? theme}){
 final rgbNode=deckFirst(deckDesc(e,'srgbClr')),rgb=_rgb563(deckAttr(rgbNode,'val'));if(rgb!=null){final a=int.tryParse(deckAttr(deckFirst(deckChildren(rgbNode,'alpha')),'val')??'');return a==null?rgb:(rgb&0xffffff)|((a.clamp(0,100000)*255/100000).round()<<24);}
 final sys=_rgb563(deckAttr(deckFirst(deckDesc(e,'sysClr')),'lastClr'));if(sys!=null)return sys;
 return theme?.color(deckAttr(deckFirst(deckDesc(e,'schemeClr')),'val'))??fallback;
}
/// Straight DrawingML connectors, including zero width/height endpoint boxes.
Json? deckReadConnector580(XmlElement shape,double scale,double ox,double oy,DeckPptTheme563? theme,List<String> warnings){
 final props=deckFirst(deckChildren(shape,'spPr')),xf=deckXfrm(shape),off=deckFirst(deckChildren(xf,'off')),ext=deckFirst(deckChildren(xf,'ext')),ln=deckFirst(deckChildren(props,'ln'));
 final name=deckAttr(deckFirst(deckDesc(shape,'cNvPr')),'name')??'Connector';final preset=deckAttr(deckFirst(deckChildren(props,'prstGeom')),'prst');
 if(!['line','straightConnector1'].contains(preset)||off==null||ext==null||deckChildren(ln,'noFill').isNotEmpty){warnings.add('$name: 非対応コネクタ形状');return null;}
 final x=_n(deckAttr(off,'x'),0)*scale+ox,y=_n(deckAttr(off,'y'),0)*scale+oy,w=_n(deckAttr(ext,'cx'),0)*scale,h=_n(deckAttr(ext,'cy'),0)*scale,rot=_n(deckAttr(xf,'rot'),0)/60000*math.pi/180;
 final dx=w*(['1','true'].contains(deckAttr(xf,'flipH'))?-1:1),dy=h*(['1','true'].contains(deckAttr(xf,'flipV'))?-1:1),length=math.sqrt(dx*dx+dy*dy);
 if(![x,y,w,h,rot,length].every((v)=>v.isFinite)||w<0||h<0||length<64||length>5120){warnings.add('$name: コネクタ寸法が共通変形範囲外');return null;}
 final head=deckAttr(deckFirst(deckChildren(ln,'headEnd')),'type'),tail=deckAttr(deckFirst(deckChildren(ln,'tailEnd')),'type'),headArrow=head!=null&&head!='none',tailArrow=tail!=null&&tail!='none';if(headArrow&&tailArrow)warnings.add('$name: 両矢印は片矢印に簡略化');
 final reverse=headArrow&&!tailArrow,angle=(math.atan2(dy,dx)+rot+(reverse?math.pi:0))*180/math.pi;final stroke=_n(deckAttr(ln,'w'),12700)*scale;if(!stroke.isFinite||stroke<=0){warnings.add('$name: 線幅不正');return null;}
 final height=math.max(36.0,stroke/.5).clamp(36.0,2880.0).toDouble(),adjust=(stroke/height).clamp(.04,(headArrow||tailArrow)? .58 : .9).toDouble();
 final a=int.tryParse(deckAttr(deckFirst(deckDesc(shape,'stCxn')),'id')??''),b=int.tryParse(deckAttr(deckFirst(deckDesc(shape,'endCxn')),'id')??'');
 return {'name':name,'kind':'shape','shape':headArrow||tailArrow?'arrow_connector':'line_connector','nativeVector561':true,'x':x+w/2-length/2,'y':y+h/2-height/2,'w':length,'h':height,'rotation':angle%360,'fill':deckColor(deckFirst(deckChildren(ln,'solidFill')),0xff202124,theme:theme),'adjust564':adjust,if(a!=null&&b!=null)'pptLink580':{'from':reverse?b:a,'to':reverse?a:b}};
}
String deckText(XmlNode? e)=>deckDesc(e,'p').map((p)=>deckDesc(p,'t').map((t)=>t.innerText).join()).join('\n');
double _n(String? s,double fallback)=>double.tryParse(s??'')??fallback;
// Preserve explicit OOXML run formatting instead of flattening everything to the first run.
Json deckReadRich562(XmlElement? body,double scale,{DeckPptTheme563? theme}){
 final text=StringBuffer(),runs=<Json>[],paragraphs=<Json>[];var offset=0,first=true;
 for(final para in deckDesc(body,'p')){
  if(!first){text.write('\n');offset++;}first=false;
  final pp=deckFirst(deckChildren(para,'pPr')),def=deckFirst(deckChildren(pp,'defRPr'));
  final paragraph=<String,dynamic>{};final align=deckAttr(pp,'algn');if(align!=null)paragraph['align']=switch(align){'ctr'=>'center','r'=>'right','just'=>'justify',_=>'left'};
  final pct=double.tryParse(deckAttr(deckFirst(deckDesc(deckFirst(deckChildren(pp,'lnSpc')),'spcPct')),'val')??'');if(pct!=null&&pct.isFinite)paragraph['lineHeight']=(pct/100000).clamp(.8,3.0).toDouble();
  final after=double.tryParse(deckAttr(deckFirst(deckDesc(deckFirst(deckChildren(pp,'spcAft')),'spcPts')),'val')??'');if(after!=null&&after.isFinite)paragraph['after']=(after/100*12700*scale).clamp(0.0,80.0).toDouble();
  if(deckFirst(deckChildren(pp,'buChar'))!=null)paragraph['bullet']=true;if(deckFirst(deckChildren(pp,'buNone'))!=null)paragraph['bullet']=false;
  if(paragraphs.length<512)paragraphs.add(paragraph);
  Json style(XmlElement? p){final out=<String,dynamic>{};if(p==null)return out;
   for(final attr in ['b','i']){final v=deckAttr(p,attr);if(v!=null)out[attr=='b'?'bold':'italic']=v=='1'||v=='true';}
   final u=deckAttr(p,'u');if(u!=null)out['underline']=u!='none';final sz=double.tryParse(deckAttr(p,'sz')??'');if(sz!=null&&sz.isFinite)out['fontSize']=(sz/100*12700*scale).clamp(6.0,180.0).toDouble();
   final color=deckColor(p,-1,theme:theme);if(color!=-1)out['textColor']=color;final rawFont=deckAttr(deckFirst(deckChildren(p,'latin')),'typeface');final font=theme?.font(rawFont)??rawFont;if(font!=null&&font.isNotEmpty&&!font.startsWith('+')&&font.length<=120)out['fontFamily']=font;return out;
  }
  for(final run in para.children.whereType<XmlElement>()){
   final k=run.name.local;if(k=='br'){text.write('\n');offset++;if(paragraphs.length<512)paragraphs.add(Map<String,dynamic>.of(paragraph));continue;}if(k!='r'&&k!='fld')continue;
   final value=deckDesc(run,'t').map((t)=>t.innerText).join();if(value.isEmpty)continue;
   final attrs={...style(def),...style(deckFirst(deckChildren(run,'rPr')))};
   text.write(value);if(attrs.isNotEmpty&&runs.length<512)runs.add({'start':offset,'end':offset+value.length,'style':attrs});offset+=value.length;
  }
 }
 return {'text':text.toString(),'runs562':runs,'paragraphs563':paragraphs};
}
/// Read native table merge anchors and basic cell styles. Keep old row strings.
void deckReadTable574(XmlElement table,Json e,DeckPptTheme563? theme,List<String> warnings,String name){
 final tr=deckChildren(table,'tr').toList(),rows=<List<String>>[],merges=<Json>[],styles=<String,dynamic>{};
 for(var y=0;y<tr.length;y++){final cells=deckChildren(tr[y],'tc').toList();rows.add([for(final cell in cells)deckText(cell)]);for(var x=0;x<cells.length;x++){final cell=cells[x],covered=['hMerge','vMerge'].any((k)=>['1','true'].contains(deckAttr(cell,k)));final h=int.tryParse(deckAttr(cell,'rowSpan')??'1')??1,w=int.tryParse(deckAttr(cell,'gridSpan')??'1')??1;if(!covered&&(h>1||w>1))merges.add({'row':y,'col':x,'rows':h,'cols':w});final props=deckFirst(deckChildren(cell,'tcPr')),run=deckFirst(deckDesc(cell,'rPr')),para=deckFirst(deckDesc(cell,'pPr')),style=<String,dynamic>{};final fill=deckColor(deckFirst(deckChildren(props,'solidFill')),-1,theme:theme),ink=deckColor(deckFirst(deckChildren(run,'solidFill')),-1,theme:theme);if(fill>=0xff000000&&fill<=0xffffffff)style['fill']=fill;if(ink>=0xff000000&&ink<=0xffffffff)style['textColor']=ink;if(deckAttr(run,'b')!=null)style['bold']=['1','true'].contains(deckAttr(run,'b'));final align=deckAttr(para,'algn');if(['l','ctr','r'].contains(align))style['align']=switch(align){'ctr'=>'center','r'=>'right',_=>'left'};final borders=[for(final side in ['lnL','lnR','lnT','lnB'])deckFirst(deckChildren(props,side))];if(borders.every((b)=>b!=null)){final widths=[for(final b in borders)deckChildren(b,'noFill').isNotEmpty?0.0:(_n(deckAttr(b,'w'),9525)/9525)],colors=[for(final b in borders)deckColor(deckFirst(deckChildren(b,'solidFill')),-1,theme:theme)];if(widths.every((v)=>v==widths.first)&&widths.first>=0&&widths.first<=8&&(widths.first==0||colors.every((v)=>v==colors.first&&v>=0xff000000&&v<=0xffffffff))){style['borderWidth575']=widths.first;if(widths.first>0)style['borderColor575']=colors.first;}}if(style.isNotEmpty)styles['$y:$x']=style;}}
 e['kind']='table';e['rows']=rows;final nr=rows.length,nc=rows.fold<int>(0,(a,b)=>math.max(a,b.length)),used=<String>{};if(nr>64||nc>32||nr<1||nc<1)throw const FormatException('PPTX 表のサイズ上限');
 var invalid=false;for(final m in merges){final y=m['row'] as int,x=m['col'] as int,h=m['rows'] as int,w=m['cols'] as int;if(h<1||w<1||h>nr-y||w>nc-x||[for(var j=y;j<y+h;j++)for(var i=x;i<x+w;i++)if(!used.add('$j:$i'))true].isNotEmpty){warnings.add('$name: 不正なセル結合は解除して取り込み');invalid=true;break;}}
 List<double>? weights(List<double> values,int count){if(values.length!=count||values.any((v)=>!v.isFinite||v<=0))return null;final max=values.reduce(math.max);final result=values.map((v)=>10000*v/max).toList();return result.any((v)=>v<.01)?null:result;}
 final rw=weights([for(final row in tr)_n(deckAttr(row,'h'),0)],nr),cw=weights([for(final col in deckChildren(deckFirst(deckChildren(table,'tblGrid')),'gridCol'))_n(deckAttr(col,'w'),0)],nc);if(rw!=null)e['rowWeights575']=rw;if(cw!=null)e['columnWeights575']=cw;
 if(!invalid&&merges.isNotEmpty)e['merges574']=merges;if(styles.isNotEmpty)e['cellStyles574']=styles;
}
/// Extra series are accepted only for a single supported chart type, dense cache,
/// and exactly matching category order. Other graphs retain the old fallback.
void deckReadSeries574(XmlDocument chart,Json e,List<String> labels,List<String> warnings,String name){
 final type=e['chartType564'],tag=type=='line'?'lineChart':type=='pie'?'pieChart':'barChart',groups=deckDesc(chart,tag).toList(),all=deckDesc(chart,'ser').toList();
 if(all.isEmpty)return;String title(XmlElement s,int i){final tx=deckFirst(deckChildren(s,'tx')),v=deckFirst(deckDesc(tx,'v'))?.innerText??'Series ${i+1}';return v.length<=128?v:'Series ${i+1}';}e['seriesName574']=title(all.first,0);
 final caption=deckFirst(deckDesc(chart,'title'));if(caption!=null){final t=deckDesc(caption,'t').map((v)=>v.innerText).join();if(t.isNotEmpty&&t.length<=256)e['chartTitle564']=t;}
 if(all.length<=1)return;if(type=='pie'||(type!='combo'&&(groups.length!=1||deckChildren(groups.first,'ser').length!=all.length))||all.length>8||labels.length!=(e['values'] as List).length){warnings.add('$name: 先頭系列・基本グラフとして取り込み');return;}
 final n=(e['values'] as List).length,firstPoints=deckDesc(deckFirst(deckChildren(all.first,'val')),'pt').toList(),extra=<Json>[];if(firstPoints.length!=n||[for(var j=0;j<n;j++)if(deckAttr(firstPoints[j],'idx')!='$j')true].isNotEmpty){warnings.add('$name: 先頭系列・基本グラフとして取り込み');return;}for(var i=1;i<all.length;i++){final s=all[i],cat=deckFirst(deckChildren(s,'cat')),val=deckFirst(deckChildren(s,'val')),ls=deckDesc(cat,'v').map((v)=>v.innerText).toList(),points=deckDesc(val,'pt').toList(),vs=deckDesc(val,'v').map((v)=>double.tryParse(v.innerText)).toList();if(ls.length!=n||vs.length!=n||points.length!=n||[for(var j=0;j<n;j++)if(ls[j]!=labels[j]||deckAttr(points[j],'idx')!='$j'||vs[j]==null||!vs[j]!.isFinite||vs[j]!.abs()>1e100)true].isNotEmpty){warnings.add('$name: 先頭系列・基本グラフとして取り込み');return;}extra.add({'name':title(s,i),'values':vs.cast<double>()});}e['series574']=extra;
}
bool deckIsCombo579(XmlDocument chart){
 final bars=deckDesc(chart,'barChart').toList(),lines=deckDesc(chart,'lineChart').toList();if(bars.length!=1||lines.length!=1)return false;
 final b=bars.single,l=lines.single,bs=deckChildren(b,'ser').toList(),ls=deckChildren(l,'ser').toList(),all=deckDesc(chart,'ser').toList();
 if(bs.length!=1||ls.isEmpty||all.length!=1+ls.length||all.first!=bs.first||all.length>8)return false;
 if(deckAttr(deckFirst(deckChildren(b,'barDir')),'val')!='col'||deckAttr(deckFirst(deckChildren(b,'grouping')),'val')!='clustered'||deckAttr(deckFirst(deckChildren(l,'grouping')),'val')!='standard')return false;
 final ba=deckChildren(b,'axId').map((x)=>deckAttr(x,'val')).toList(),la=deckChildren(l,'axId').map((x)=>deckAttr(x,'val')).toList();return ba.length==2&&la.length==2&&ba[0]==la[0]&&ba[1]==la[1];
}
bool deckReadScatter577(XmlDocument chart,Json e,List<String> warnings,String name){
 final groups=deckDesc(chart,'scatterChart').toList(),all=deckDesc(chart,'ser').toList();if(groups.length!=1||all.isEmpty||deckChildren(groups.first,'ser').length!=all.length){warnings.add('$name: 複合散布図は未対応');return false;}
 List<double>? numbers(XmlElement s,String key){final container=deckFirst(deckChildren(s,key)),pts=deckDesc(container,'pt').toList();if(pts.isEmpty||pts.length>64)return null;final out=<double>[];for(var i=0;i<pts.length;i++){final v=double.tryParse(deckFirst(deckChildren(pts[i],'v'))?.innerText??'');if(deckAttr(pts[i],'idx')!='$i'||v==null||!v.isFinite||v.abs()>1e100)return null;out.add(v);}return out;}
 final x=numbers(all.first,'xVal'),y=numbers(all.first,'yVal');if(x==null||y==null||x.length!=y.length){warnings.add('$name: 散布図の数値キャッシュ不正');return false;}
 String seriesName(XmlElement s,int i){final v=deckFirst(deckDesc(deckFirst(deckChildren(s,'tx')),'v'))?.innerText??'Series ${i+1}';return v.length<=128?v:'Series ${i+1}';}
 final extra=<Json>[];for(var i=1;i<all.length&&i<8;i++){final xx=numbers(all[i],'xVal'),yy=numbers(all[i],'yVal');if(xx==null||yy==null||xx.length!=x.length||yy.length!=x.length||[for(var j=0;j<x.length;j++)if(xx[j]!=x[j])j].isNotEmpty){warnings.add('$name: 系列ごとの異なるX座標は未対応・該当系列を省略');continue;}extra.add({'name':seriesName(all[i],i),'values':yy});}if(all.length>8)warnings.add('$name: 散布図8系列上限');
 final trends=deckDesc(chart,'trendline').toList();final linear=trends.length==all.length&&all.every((s)=>deckChildren(s,'trendline').length==1)&&trends.every((t)=>deckAttr(deckFirst(deckChildren(t,'trendlineType')),'val')=='linear'&&['intercept','forward','backward','dispEq','dispRSqr'].every((k)=>deckChildren(t,k).isEmpty));if(trends.isNotEmpty&&!linear)warnings.add('$name: 個別または詳細な近似曲線設定は未対応');final title=deckDesc(deckFirst(deckDesc(chart,'title')),'t').map((v)=>v.innerText).join();e.addAll({'kind':'chart',if(linear)'trendLinear579':true,'chartType564':'scatter','scatterX577':x,'values':y,'seriesName574':seriesName(all.first,0),'series574':extra,if(title.isNotEmpty&&title.length<=256)'chartTitle564':title});return true;
}
const deckPptShapes562={'doubleWave':'double_wave','ribbon2':'ribbon2','ellipseRibbon':'ellipse_ribbon','ellipseRibbon2':'ellipse_ribbon2','verticalScroll':'vertical_scroll','horizontalScroll':'horizontal_scroll','arc':'arc','circularArrow':'circular_arrow','bentUpArrow':'bent_up_arrow','uturnArrow':'uturn_arrow','curvedRightArrow':'curved_right_arrow','curvedLeftArrow':'curved_left_arrow','curvedUpArrow':'curved_up_arrow','curvedDownArrow':'curved_down_arrow','leftRightArrowCallout':'left_right_arrow_callout','upDownArrowCallout':'up_down_arrow_callout','quadArrowCallout':'quad_arrow_callout','pieWedge':'pie_wedge','chord':'chord','blockArc':'block_arc','cloud':'cloud','downArrowCallout':'down_arrow_callout','upArrowCallout':'up_arrow_callout','leftArrowCallout':'left_arrow_callout','rightArrowCallout':'right_arrow_callout','mathPlus':'math_plus','leftRightUpArrow':'left_right_up_arrow','swooshArrow':'swoosh_arrow','flowChartDisplay':'flowchart_display','moon':'moon','flowChartCollate':'flowchart_collate','flowChartOnlineStorage':'flowchart_online_storage','star7':'star7','star10':'star10','irregularSeal1':'seal16','irregularSeal2':'seal24','rect':'rectangle','ellipse':'ellipse','triangle':'triangle','diamond':'diamond','pentagon':'pentagon','hexagon':'hexagon','rightArrow':'right_arrow','chevron':'chevron','star5':'star5','roundRect':'rounded_rectangle','rtTriangle':'right_triangle','parallelogram':'parallelogram','trapezoid':'trapezoid','heptagon':'heptagon','octagon':'octagon','decagon':'decagon','dodecagon':'dodecagon','plus':'plus','leftArrow':'left_arrow','upArrow':'up_arrow','downArrow':'down_arrow','leftRightArrow':'left_right_arrow','upDownArrow':'up_down_arrow','notchedRightArrow':'notched_right_arrow','homePlate':'home_plate','flowChartPreparation':'flowchart_preparation','flowChartManualInput':'flowchart_manual_input','flowChartManualOperation':'flowchart_manual_operation','flowChartOffpageConnector':'flowchart_offpage_connector','flowChartSort':'flowchart_sort','star4':'star4','star6':'star6','star8':'star8','star12':'star12','star16':'star16','star24':'star24','star32':'star32','wedgeRectCallout':'wedge_rect_callout','foldedCorner':'folded_corner','lightningBolt':'lightning_bolt','snip1Rect':'snip1_rectangle','snip2DiagRect':'snip2_diag_rectangle','snip2SameRect':'snip2_same_rectangle','heart':'heart','teardrop':'teardrop','can':'can','cube':'cube','bevel':'bevel','frame':'frame','halfFrame':'half_frame','corner':'corner','diagStripe':'diag_stripe','mathMinus':'math_minus','mathMultiply':'math_multiply','quadArrow':'quad_arrow','bentArrow':'bent_arrow','leftUpArrow':'left_up_arrow','flowChartTerminator':'flowchart_terminator','flowChartDelay':'flowchart_delay','flowChartDocument':'flowchart_document','flowChartMerge':'flowchart_merge','flowChartExtract':'flowchart_extract','flowChartPunchedCard':'flowchart_punched_card','ribbon':'ribbon','wave':'wave','wedgeEllipseCallout':'wedge_ellipse_callout','wedgeRoundRectCallout':'wedge_round_rect_callout'};
class DeckImported560 {DeckImported560(this.slides,this.warnings);final List<Json> slides;final List<String> warnings;}
/// Standard OOXML only. Resolve actual slide order and embedded media relationships.
Future<DeckImported560> parseDeckOffThread560(Uint8List bytes,int rate)=>Isolate.run(()=>parseDeck560(bytes,rate));
DeckImported560 parseDeck560(Uint8List bytes,int rate){
 final z=DeckZip560(bytes),doc=z.xml('ppt/presentation.xml'),rels=deckRels(z,'ppt/presentation.xml');final size=deckFirst(deckDesc(doc,'sldSz'));final sw=_n(deckAttr(size,'cx'),12192000),sh=_n(deckAttr(size,'cy'),6858000);
 if(!sw.isFinite||!sh.isFinite||sw<=0||sh<=0)throw const FormatException('スライドサイズ不正');
 final scale=math.min(1280/sw,720/sh),ox=(1280-sw*scale)/2,oy=(720-sh*scale)/2;
 final ids=deckChildren(deckFirst(deckChildren(doc.rootElement,'sldIdLst')),'sldId').toList();if(ids.isEmpty||ids.length>128)throw const FormatException('スライド数 1〜128');final slides=<Json>[],warnings=<String>[];
 final sections=<String,String>{};for(final section in deckDesc(doc,'section')){final name=deckAttr(section,'name');if(name==null||name.trim().isEmpty||utf8.encode(name).length>512)continue;for(final item in deckChildren(deckFirst(deckChildren(section,'sldIdLst')),'sldId')){final id=deckAttr(item,'id');if(id!=null)sections.putIfAbsent(id,()=>name);}}
 for(final item in ids){final path=rels[deckRelId(item,'id',rels)];if(path==null)throw const FormatException('slide relationship 不正');final d=z.xml(path),r=deckRels(z,path);final tree=deckFirst(deckDesc(d,'spTree'));if(tree==null)throw const FormatException('slide tree 不正');
  final layoutPath=r.values.where((v)=>v.startsWith('ppt/slideLayouts/')&&v.endsWith('.xml')).firstOrNull;
  final layout=layoutPath==null?null:z.xml(layoutPath);
  final masterPath=layoutPath==null?null:deckRels(z,layoutPath).values.where((v)=>v.startsWith('ppt/slideMasters/')&&v.endsWith('.xml')).firstOrNull;
  final master=masterPath==null?null:z.xml(masterPath);
  final themePath=masterPath==null?null:deckRels(z,masterPath).values.where((v)=>v.startsWith('ppt/theme/')&&v.endsWith('.xml')).firstOrNull;
  final theme=themePath==null?null:DeckPptTheme563(z.xml(themePath),master,layout,d);
  if(theme!=null)warnings.add('スライド ${slides.length+1}: テーマ基本色・ラテンフォントを素材へ展開（色変換・マスター装飾の完全継承は未対応）');
  final bg=deckColor(deckFirst(deckDesc(d,'bg'))??deckFirst(deckDesc(layout,'bg'))??deckFirst(deckDesc(master,'bg')),0xffffffff,theme:theme);final elements=<Json>[{'name':'背景','kind':'background','x':0.0,'y':0.0,'w':1280.0,'h':720.0,'fill':bg}];
  for(final shape in tree.children.whereType<XmlElement>()){
   final type=shape.name.local;if({'nvGrpSpPr','grpSpPr','extLst'}.contains(type))continue;if(!{'sp','pic','graphicFrame','cxnSp'}.contains(type)){warnings.add('スライド ${slides.length+1}: $type は未対応');continue;}
   if(type=='cxnSp'){final line=deckReadConnector580(shape,scale,ox,oy,theme,warnings);if(line!=null){elements.add(line);if(line.containsKey('pptLink580'))warnings.add('${line['name']}: 対応するネイティブ図形への接続のみ復元');}if(elements.length>128)throw const FormatException('スライド要素上限 128');continue;}
   final ph=deckPlaceholder(shape),inLayout=deckMatchPlaceholder(layout,ph),inMaster=deckMatchPlaceholder(master,inLayout==null?ph:deckPlaceholder(inLayout));
   final props=deckFirst(deckChildren(shape,'spPr'));final xf=deckXfrm(shape)??deckXfrm(inLayout)??deckXfrm(inMaster);
   final off=deckFirst(deckChildren(xf,'off')),ext=deckFirst(deckChildren(xf,'ext'));if(off==null||ext==null){warnings.add('スライド ${slides.length+1}: マスター／レイアウト継承位置は未対応');continue;}
   final x=_n(deckAttr(off,'x'),0)*scale+ox,y=_n(deckAttr(off,'y'),0)*scale+oy,w=_n(deckAttr(ext,'cx'),0)*scale,h=_n(deckAttr(ext,'cy'),0)*scale;
   if(![x,y,w,h].every((v)=>v.isFinite)||w<1||h<1||w>5120||h>2880){warnings.add('スライド ${slides.length+1}: 範囲外の要素');continue;}
   final name=deckAttr(deckFirst(deckDesc(shape,'cNvPr')),'name')??type;
   final e=<String,dynamic>{'name':name.isEmpty?type:name,'x':x,'y':y,'w':w,'h':h,'rotation':(_n(deckAttr(xf,'rot'),0)/60000)%360,'fill':deckColor(deckFirst(deckChildren(props,'solidFill')),0x00000000,theme:theme),'textColor':0xff202124,'fontSize':24.0};
   if(type=='pic'){final id=deckRelId(deckFirst(deckDesc(shape,'blip')),'embed',r),media=r[id];if(media==null){warnings.add('$name: 外部画像は読み込みません');continue;}e['kind']='picture';e['bytes']=z.read(media);}
   else if(type=='graphicFrame'){final table=deckFirst(deckDesc(shape,'tbl'));if(table!=null){deckReadTable574(table,e,theme,warnings,name);}else{final chart=deckFirst(deckDesc(shape,'chart'));final cp=r[deckRelId(chart,'id',r)];if(cp==null){warnings.add('$name: 未対応の図表');continue;}final c=z.xml(cp);if(deckDesc(c,'scatterChart').isNotEmpty){if(!deckReadScatter577(c,e,warnings,name))continue;}else{final series=deckFirst(deckDesc(c,'ser'));final val=deckFirst(deckDesc(series,'val'));final vals=deckDesc(val,'v').map((v)=>double.tryParse(v.innerText)).toList();if(vals.isEmpty||vals.any((v)=>v==null||!v.isFinite||v.abs()>1e100)){warnings.add('$name: チャートキャッシュなし、または不正');continue;}e['kind']='chart';e['values']=vals.take(64).toList();final cat=deckFirst(deckDesc(series,'cat'));final labels=deckDesc(cat,'v').map((v)=>v.innerText).take(64).toList();if(labels.isNotEmpty)e['labels564']=labels;final grouping=deckAttr(deckFirst(deckDesc(deckFirst(deckDesc(c,'barChart')),'grouping')),'val'),stacked=grouping=='stacked',percent=grouping=='percentStacked',horizontal=deckAttr(deckFirst(deckDesc(c,'barDir')),'val')=='bar';final chartType=deckIsCombo579(c)?'combo':deckDesc(c,'lineChart').isNotEmpty?'line':deckDesc(c,'pieChart').isNotEmpty?'pie':percent?(horizontal?'percentBar':'percentColumn'):stacked?(horizontal?'stackedBar':'stackedColumn'):(horizontal?'bar':'column');e['chartType564']=chartType=='pie'&&(vals.any((v)=>v! < 0)||vals.every((v)=>v==0))?'column':chartType;if(!['barChart','lineChart','pieChart'].any((k)=>deckDesc(c,k).isNotEmpty)||e['chartType564']!=chartType)warnings.add('$name: 先頭系列・基本グラフとして取り込み');else deckReadSeries574(c,e,labels,warnings,name);}}}
   else{final tx=deckFirst(deckChildren(shape,'txBody'));final rich=theme==null?deckReadRich562(tx,scale):deckReadRich562(tx,scale,theme:theme);final text=rich['text'] as String;final run=deckFirst(deckDesc(inLayout,'defRPr'))??deckFirst(deckDesc(inMaster,'defRPr'));e.addAll(rich);e['fontSize']=(_n(deckAttr(run,'sz'),1800)/100*12700*scale).clamp(6.0,180.0);e['textColor']=deckColor(run,theme?.color('tx1')??0xff202124,theme:theme);final inheritedFont=theme?.font(deckAttr(deckFirst(deckChildren(run,'latin')),'typeface'));if(inheritedFont!=null)e['fontFamily']=inheritedFont;e['bold']=deckAttr(run,'b')=='1';e['italic']=deckAttr(run,'i')=='1';e['underline']=deckAttr(run,'u')!=null&&deckAttr(run,'u')!='none';final para=deckFirst(deckDesc(tx,'pPr'));e['align']=switch(deckAttr(para,'algn')){'ctr'=>'center','r'=>'right','just'=>'justify',_=>'left'};e['kind']=text.isNotEmpty?'text':'shape';final preset=deckAttr(deckFirst(deckDesc(props,'prstGeom')),'prst')??'rect';e['shape']=deckPptShapes562[preset]??'rectangle';if(!deckPptShapes562.containsKey(preset))warnings.add('$name: 未対応図形 $preset は矩形で代替');if(e['kind']=='shape'&&e['fill']==0&&deckDesc(props,'noFill').isEmpty)e['fill']=0xff3278cf;if(type=='sp'&&text.isEmpty&&deckShapeKinds562.contains(e['shape'])&&deckChildren(props,'ln').every((ln)=>deckChildren(ln,'noFill').isNotEmpty)&&deckDesc(deckFirst(deckDesc(props,'prstGeom')),'gd').isEmpty){e['nativeVector561']=true;}if(type=='cxnSp'){warnings.add('$name: コネクタは単純形状として取り込み');}}
   if(e['kind']=='text'&&ph!=null){final role=switch(deckAttr(ph,'type')){'title'||'ctrTitle'=>'title','subTitle'=>'subtitle','body'||'obj'=>elements.any((x)=>x['placeholder563']=='body')?'body2':'body',_=>null};if(role!=null&&!elements.any((x)=>x['placeholder563']==role))e['placeholder563']=role;}
   final source=int.tryParse(deckAttr(deckFirst(deckDesc(shape,'cNvPr')),'id')??'');if(source!=null&&source>0&&source<=0xffffffff&&e['nativeVector561']==true)e['pptSource580']=source;
   elements.add(e);if(elements.length>128)throw const FormatException('スライド要素上限 128');
  }
  final transition=deckFirst(deckDesc(d,'transition'));final ms=int.tryParse(deckAttr(transition,'advTm')??'');if(transition!=null)warnings.add('スライド ${slides.length+1}: 切替効果は未移植（時間のみ）');final duration=ms!=null&&ms>0?math.max(1,(ms*rate/1000).round()):rate*5;
  if(elements.length>32)warnings.add('スライド ${slides.length+1}: 共通プレビューは最大32素材（全要素はタイムラインに登録）');
  if(deckDesc(d,'timing').isNotEmpty)warnings.add('スライド ${slides.length+1}: アニメーション未移植');
  final notesPath=r.values.where((v)=>v.startsWith('ppt/notesSlides/')&&v.endsWith('.xml')).firstOrNull;
  final notesDoc=notesPath==null?null:z.xml(notesPath);final body=deckDesc(notesDoc,'sp').where((sp)=>deckAttr(deckFirst(deckDesc(sp,'ph')),'type')=='body').firstOrNull;final notes=body!=null?deckText(body):deckText(notesDoc);final section=sections[deckAttr(item,'id')];final title=deckAttr(deckFirst(deckChildren(d.rootElement,'cSld')),'name');final layoutKind=switch(deckAttr(layout?.rootElement,'type')){'blank'=>'blank','title'=>'title','obj'||'tx'=>'title_content','twoObj'=>'two_content','secHead'=>'section',_=>null};slides.add({'name':title!=null&&title.trim().isNotEmpty&&utf8.encode(title).length<=512?title:'スライド ${slides.length+1}','duration':duration,'elements':elements,'notes':notes,if(layoutKind!=null)'layout563':layoutKind,if(section!=null)'section565':section});
 }
 return DeckImported560(slides,warnings);
}

// ODF presentation subset. Uses the same bounded archive reader as PPTX.
// No external links, scripts, embedded objects, or Office processes are executed.
double? _odpLength565(String? value){final m=RegExp(r'^\s*(-?\d+(?:\.\d+)?)\s*(cm|mm|in|pt|pc|px)\s*$').firstMatch(value??'');if(m==null)return null;final n=double.tryParse(m[1]!);if(n==null||!n.isFinite)return null;return n*(switch(m[2]){'cm'=>96/2.54,'mm'=>96/25.4,'in'=>96.0,'pt'=>96/72,'pc'=>16.0,_=>1.0});}
String _odpText565(XmlElement parent)=>parent.descendants.whereType<XmlElement>().where((e)=>e.name.local=='p'||e.name.local=='h').map((e)=>e.innerText).join('\n');
Future<DeckImported560> parsePresentationOffThread565(Uint8List bytes,int rate,String extension)=>Isolate.run(()=>extension.toLowerCase()=='odp'?parseOdp565(bytes,rate):parseDeck560(bytes,rate));
DeckImported560 parseOdp565(Uint8List bytes,int rate){
 final z=DeckZip560(bytes);if(!z.entries.containsKey('mimetype')||utf8.decode(z.read('mimetype')).trim()!='application/vnd.oasis.opendocument.presentation')throw const FormatException('ODP 形式ではありません');
 final doc=z.xml('content.xml'),styleDoc=z.entries.containsKey('styles.xml')?z.xml('styles.xml'):null;
 final presentation=deckFirst(deckDesc(doc,'presentation'));if(presentation==null)throw const FormatException('ODP プレゼンテーションなし');
 final pages=deckChildren(presentation,'page').toList();if(pages.isEmpty||pages.length>128)throw const FormatException('ODP スライド数 1〜128');
 final layout=deckFirst(deckDesc(styleDoc,'page-layout-properties'))??deckFirst(deckDesc(doc,'page-layout-properties'));
 final sw=_odpLength565(deckAttr(layout,'page-width'))??1280,sh=_odpLength565(deckAttr(layout,'page-height'))??720;
 if(sw<=0||sh<=0)throw const FormatException('ODP ページサイズ不正');
 final scale=math.min(1280/sw,720/sh),ox=(1280-sw*scale)/2,oy=(720-sh*scale)/2;
 final slides=<Json>[],warnings=<String>['ODP 基本取り込み: スタイル・マスター・トランジション・埋め込みオブジェクトは完全再現しません。'];
 final styles=<String,XmlElement>{};for(final source in [styleDoc,doc]){for(final st in deckDesc(source,'style')){final name=deckAttr(st,'name');if(name!=null)styles[name]=st;}}
 for(final page in pages){final n=slides.length+1,elements=<Json>[{'name':'背景','kind':'background','x':0.0,'y':0.0,'w':1280.0,'h':720.0,'fill':0xffffffff}];
  for(final obj in page.children.whereType<XmlElement>()){
   final type=obj.name.local;if(type=='notes')continue;if(!['frame','rect','ellipse','custom-shape'].contains(type)){warnings.add('スライド $n: $type は未対応');continue;}
   if(deckAttr(obj,'transform')!=null){warnings.add('スライド $n: 回転・複合変形付き要素は未対応');continue;}
   final w=_odpLength565(deckAttr(obj,'width')),h=_odpLength565(deckAttr(obj,'height'));
   if(w==null||h==null||w*scale<1||h*scale<1||w*scale>5120||h*scale>2880){warnings.add('スライド $n: 要素のサイズ不正');continue;}
   final x=(_odpLength565(deckAttr(obj,'x'))??0)*scale+ox,y=(_odpLength565(deckAttr(obj,'y'))??0)*scale+oy;
   if(!x.isFinite||!y.isFinite||x.abs()>5120||y.abs()>2880){warnings.add('スライド $n: 要素の位置範囲外');continue;}
   final name=deckAttr(obj,'name')??type,sty=styles[deckAttr(obj,'style-name')],gp=deckFirst(deckChildren(sty,'graphic-properties'));
   int color(String? val,int fallback)=>val!=null&&RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(val)?0xff000000|int.parse(val.substring(1),radix:16):fallback;
   final e=<String,dynamic>{'name':name.isEmpty||utf8.encode(name).length>512?type:name,'x':x,'y':y,'w':w*scale,'h':h*scale,'rotation':0.0,'fill':deckAttr(gp,'fill')=='none'?0:color(deckAttr(gp,'fill-color'),0),'fontSize':24.0,'textColor':0xff202124};
   final img=deckFirst(deckChildren(obj,'image')),box=deckFirst(deckChildren(obj,'text-box'));
   if(img!=null){final href=deckAttr(img,'href')?.replaceFirst(RegExp(r'^\./'),'');if(href==null||!href.startsWith('Pictures/')||!z.entries.containsKey(href)){warnings.add('スライド $n: 外部・未対応画像');continue;}e['kind']='picture';e['bytes']=z.read(href);}
   else if(box!=null||type!='frame'){final text=_odpText565(box??obj);if(text.isNotEmpty){e['kind']='text';e['text']=text;final para=deckFirst(deckDesc(box??obj,'p')),ts=styles[deckAttr(para,'style-name')],tp=deckFirst(deckChildren(ts,'text-properties')),pp=deckFirst(deckChildren(ts,'paragraph-properties'));final fs=_odpLength565(deckAttr(tp,'font-size'));if(fs!=null)e['fontSize']=(fs*scale).clamp(6.0,180.0);e['textColor']=color(deckAttr(tp,'color'),0xff202124);e['bold']=deckAttr(tp,'font-weight')=='bold';e['italic']=deckAttr(tp,'font-style')=='italic';e['align']=switch(deckAttr(pp,'text-align')){'center'=>'center','end'||'right'=>'right','justify'=>'justify',_=>'left'};}
    else{if(type=='custom-shape'){warnings.add('スライド $n: カスタム図形は未対応');continue;}e['kind']='shape';e['shape']=type=='ellipse'?'ellipse':'rectangle';e['nativeVector561']=true;if(e['fill']==0)e['fill']=0xff3278cf;}}
   else{warnings.add('スライド $n: フレーム形式未対応');continue;}
   elements.add(e);if(elements.length>128)throw const FormatException('ODP スライド要素上限');
  }
  final name=deckAttr(page,'name'),notes=deckFirst(deckChildren(page,'notes'));slides.add({'name':name!=null&&name.trim().isNotEmpty&&utf8.encode(name).length<=512?name:'スライド $n','duration':rate*5,'elements':elements,'notes':notes==null?'':_odpText565(notes)});
 }
 return DeckImported560(slides,warnings);
}
