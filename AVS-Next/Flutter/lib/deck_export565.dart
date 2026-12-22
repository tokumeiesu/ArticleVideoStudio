import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'core.dart';
import 'deck_import560.dart';
import 'deck_rich562.dart';
import 'deck_diagram564.dart';
import 'vector_editor.dart' show VectorDocument, drawVectorArtwork;

// A fixed, locally generated OPC scaffold with blank layout + notes master.
// No external conversion service, no executable Office automation.
const _p='http://schemas.openxmlformats.org/presentationml/2006/main';
const _a='http://schemas.openxmlformats.org/drawingml/2006/main';
const _r='http://schemas.openxmlformats.org/officeDocument/2006/relationships';
const _rel='http://schemas.openxmlformats.org/package/2006/relationships';
const _p14='http://schemas.microsoft.com/office/powerpoint/2010/main';
const _ct='application/vnd.openxmlformats-officedocument.presentationml';
const _decl='<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
String _esc(Object? value){final s=String.fromCharCodes((value?.toString()??'').runes.where((c)=>c==9||c==10||c==13||(c>=32&&c<=0xd7ff)||(c>=0xe000&&c<=0xfffd)||(c>=0x10000&&c<=0x10ffff)));return s.replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;').replaceAll('"','&quot;').replaceAll("'",'&apos;');}
String _relationship(String id,String type,String target)=>'<Relationship Id="$id" Type="$_r/$type" Target="$target"/>';
String _relationships(String body)=>'$_decl<Relationships xmlns="$_rel">$body</Relationships>';
String _override(String path,String type)=>'<Override PartName="/$path" ContentType="$_ct.$type+xml"/>';
String _color(int color,double opacity){final alpha=(((color>>24)&255)/255*opacity*100000).round().clamp(0,100000);return '<a:srgbClr val="${(color&0xffffff).toRadixString(16).padLeft(6,'0')}"><a:alpha val="$alpha"/></a:srgbClr>';}
String _fill(int color,double opacity)=>((color>>24)&255)==0?'<a:noFill/>':'<a:solidFill>${_color(color,opacity)}</a:solidFill>';
int _emu(num px)=>(px*9525).round();
double _num(Object? n,double fallback)=>n is num&&n.isFinite?n.toDouble():fallback;
String deckSection565(Json slide){final meta=slide['legacy'];final d=meta is Map?meta['deck560']:null;final name=d is Map?d['section565']:null;return name is String?name:'';}
String _notes(Json slide){final m=slide['legacy'];final d=m is Map?m['deck560']:null;return d is Map?d['notes']?.toString()??'':'';}

/// Bounded ZIP32 writer, CRC calculated by the existing verified reader.
Uint8List deckZipWrite565(Map<String,Uint8List> parts){
 if(parts.isEmpty||parts.length>10000)throw const FormatException('PPTX part count');
 final out=BytesBuilder(copy:false),central=BytesBuilder(copy:false);var offset=0,total=0;
 for(final entry in parts.entries){final name=utf8.encode(entry.key),data=entry.value;total+=data.length;if(name.length>65535||total>240*1024*1024||data.length>64*1024*1024)throw const FormatException('PPTX 書き出し容量上限');
  final crc=DeckZip560.crc(data),local=ByteData(30),dir=ByteData(46);
  void u16(ByteData b,int p,int v)=>b.setUint16(p,v,Endian.little);
  void u32(ByteData b,int p,int v)=>b.setUint32(p,v,Endian.little);
  u32(local,0,0x04034b50);u16(local,4,20);u16(local,6,0x800);u16(local,12,33);u32(local,14,crc);u32(local,18,data.length);u32(local,22,data.length);u16(local,26,name.length);
  u32(dir,0,0x02014b50);u16(dir,4,20);u16(dir,6,20);u16(dir,8,0x800);u16(dir,14,33);u32(dir,16,crc);u32(dir,20,data.length);u32(dir,24,data.length);u16(dir,28,name.length);u32(dir,42,offset);
  out.add(local.buffer.asUint8List());out.add(name);out.add(data);central.add(dir.buffer.asUint8List());central.add(name);offset+=30+name.length+data.length;
 }
 final end=ByteData(22)..setUint32(0,0x06054b50,Endian.little)..setUint16(8,parts.length,Endian.little)..setUint16(10,parts.length,Endian.little)..setUint32(12,central.length,Endian.little)..setUint32(16,offset,Endian.little);
 out.add(central.takeBytes());out.add(end.buffer.asUint8List());return out.takeBytes();
}

class DeckExport565 {DeckExport565(this.bytes,this.warnings);final Uint8List bytes;final List<String> warnings;}
class DeckBox565 {
 DeckBox565(Json t,int sw,int sh):opacity=_num(t['opacity'],1).clamp(0.0,1.0).toDouble(),rotation=(_num(t['rotation'],0)%360*60000).round(){
  if(sw<=0||sh<=0)throw const FormatException('素材サイズ不正');final fit=math.min(1280/sw,720/sh);
  final w=sw*fit*_num(t['scale_x'],_num(t['scale'],1)),h=sh*fit*_num(t['scale_y'],_num(t['scale'],1));
  final x=1280*(.5+_num(t['x'],0))-w/2,y=720*(.5+_num(t['y'],0))-h/2;
  if(w<=0||h<=0||[x,y,w,h].any((v)=>!v.isFinite||v.abs()>200000))throw const FormatException('素材変形がPPTX範囲外');
  left=_emu(x);top=_emu(y);width=math.max(1,_emu(w));height=math.max(1,_emu(h));
 }
 late final int left,top,width,height;final int rotation;final double opacity;
 String get xml=>'<a:xfrm rot="$rotation"><a:off x="$left" y="$top"/><a:ext cx="$width" cy="$height"/></a:xfrm>';
}
String _run(String text,Json style,double opacity){final size=(_num(style['fontSize'],28)*75).round().clamp(100,400000),font=_esc(style['fontFamily']??'Arial'),color=style['textColor'] is int?style['textColor'] as int:0xff202124;
 return '<a:r><a:rPr lang="ja-JP" sz="$size" b="${style['bold']==true?1:0}" i="${style['italic']==true?1:0}" u="${style['underline']==true?'sng':'none'}">${_fill(color,opacity)}<a:latin typeface="$font"/><a:ea typeface="$font"/></a:rPr><a:t xml:space="preserve">${_esc(text)}</a:t></a:r>';
}
String deckTextXml565(Json recipe,double opacity){
 final text=recipe['text']?.toString()??'',runs=deckRuns562(recipe),paragraphs=deckParagraphs563(recipe),out=StringBuffer();var offset=0,index=0;
 for(final line in text.split('\n')){final end=offset+line.length,style=<String,dynamic>{...recipe,if(index<paragraphs.length)...paragraphs[index]};final cuts=<int>{offset,end,for(final r in runs)...[if((r['start'] as int)>offset&&(r['start'] as int)<end)r['start'] as int,if((r['end'] as int)>offset&&(r['end'] as int)<end)r['end'] as int]}.toList()..sort();
  final align=switch(style['align']){'center'=>'ctr','right'=>'r','justify'=>'just',_=>'l'},lineHeight=(_num(style['lineHeight'],1.2)*100000).round().clamp(80000,300000),after=(_num(style['after'],0)*75).round().clamp(0,6000),bullet=style['bullet']==true;
  out.write('<a:p><a:pPr algn="$align"${bullet?' marL="190500" indent="-95250"':''}><a:lnSpc><a:spcPct val="$lineHeight"/></a:lnSpc><a:spcAft><a:spcPts val="$after"/></a:spcAft>${bullet?'<a:buChar char="•"/>':'<a:buNone/>'}</a:pPr>');
  for(var i=0;i+1<cuts.length;i++){final start=cuts[i];out.write(_run(text.substring(start,cuts[i+1]),{...style,...deckStyleAt562(recipe,start)},opacity));}
  out.write('<a:endParaRPr lang="ja-JP"/></a:p>');offset=end+1;index++;
 }
 return '<p:txBody><a:bodyPr wrap="square" lIns="76200" rIns="76200" tIns="76200" bIns="76200"/><a:lstStyle/>$out</p:txBody>';
}
// Presets are editable in Office; adjusted geometries keep their exact raster fallback.
String? deckPptPreset575(String kind,double? adjustment)=>adjustment!=null?null:const {'rectangle':'rect','ellipse':'ellipse','triangle':'triangle','diamond':'diamond','pentagon':'pentagon','hexagon':'hexagon','right_triangle':'rtTriangle','parallelogram':'parallelogram','trapezoid':'trapezoid','octagon':'octagon','star5':'star5','chevron':'chevron','rounded_rectangle':'roundRect','plus':'plus','right_arrow':'rightArrow','left_arrow':'leftArrow','up_arrow':'upArrow','down_arrow':'downArrow','math_plus':'mathPlus','left_right_up_arrow':'leftRightUpArrow','swoosh_arrow':'swooshArrow','flowchart_display':'flowChartDisplay','moon':'moon','flowchart_collate':'flowChartCollate','flowchart_online_storage':'flowChartOnlineStorage','star7':'star7','star10':'star10','seal16':'irregularSeal1','seal24':'irregularSeal2','down_arrow_callout':'downArrowCallout','up_arrow_callout':'upArrowCallout','left_arrow_callout':'leftArrowCallout','right_arrow_callout':'rightArrowCallout','bent_up_arrow':'bentUpArrow','left_right_arrow_callout':'leftRightArrowCallout','up_down_arrow_callout':'upDownArrowCallout','quad_arrow_callout':'quadArrowCallout','pie_wedge':'pieWedge','double_wave':'doubleWave','ribbon2':'ribbon2','ellipse_ribbon':'ellipseRibbon','ellipse_ribbon2':'ellipseRibbon2','vertical_scroll':'verticalScroll','horizontal_scroll':'horizontalScroll'}[kind];
String _shape(int id,String name,DeckBox565 b,String preset,int fill,{Json? text})=>'<p:sp><p:nvSpPr><p:cNvPr id="$id" name="${_esc(name)}"/><p:cNvSpPr${text!=null?' txBox="1"':''}/><p:nvPr/></p:nvSpPr><p:spPr>${b.xml}<a:prstGeom prst="$preset"><a:avLst/></a:prstGeom>${_fill(fill,b.opacity)}<a:ln><a:noFill/></a:ln></p:spPr>${text==null?'':deckTextXml565(text,b.opacity)}</p:sp>';
/// Native straight connector. OOXML line extents describe the endpoint box, not the stroke box.
String deckConnectorXml580(int id,String name,DeckBox565 b,int color,double fraction,bool arrow,{(int,int,int,int)? sites}){
 final rad=b.rotation/60000*math.pi/180,dx=math.cos(rad)*b.width/2,dy=math.sin(rad)*b.width/2,cx=b.left+b.width/2,cy=b.top+b.height/2;
 final x1=(cx-dx).round(),y1=(cy-dy).round(),x2=(cx+dx).round(),y2=(cy+dy).round();final stroke=math.max(1,(b.height*fraction).round());
 final links=sites==null?'':'<a:stCxn id="${sites.$1}" idx="${sites.$2}"/><a:endCxn id="${sites.$3}" idx="${sites.$4}"/>';
 return '<p:cxnSp><p:nvCxnSpPr><p:cNvPr id="$id" name="${_esc(name)}"/><p:cNvCxnSpPr>$links</p:cNvCxnSpPr><p:nvPr/></p:nvCxnSpPr><p:spPr><a:xfrm flipH="${x2<x1?1:0}" flipV="${y2<y1?1:0}"><a:off x="${math.min(x1,x2)}" y="${math.min(y1,y2)}"/><a:ext cx="${(x2-x1).abs()}" cy="${(y2-y1).abs()}"/></a:xfrm><a:prstGeom prst="line"><a:avLst/></a:prstGeom><a:ln w="${stroke.clamp(1,20116800)}">${_fill(color,b.opacity)}${arrow?'<a:tailEnd type="triangle"/>':''}</a:ln></p:spPr></p:cxnSp>';
}
String _picture(int id,String name,DeckBox565 b,String rid)=>'<p:pic><p:nvPicPr><p:cNvPr id="$id" name="${_esc(name)}"/><p:cNvPicPr/><p:nvPr/></p:nvPicPr><p:blipFill><a:blip r:embed="$rid"><a:alphaModFix amt="${(b.opacity*100000).round()}"/></a:blip><a:stretch><a:fillRect/></a:stretch></p:blipFill><p:spPr>${b.xml}<a:prstGeom prst="rect"><a:avLst/></a:prstGeom></p:spPr></p:pic>';
String _frame574(int id,String name,DeckBox565 b,String uri,String content)=>'<p:graphicFrame><p:nvGraphicFramePr><p:cNvPr id="$id" name="${_esc(name)}"/><p:cNvGraphicFramePr/><p:nvPr/></p:nvGraphicFramePr><p:xfrm><a:off x="${b.left}" y="${b.top}"/><a:ext cx="${b.width}" cy="${b.height}"/></p:xfrm><a:graphic><a:graphicData uri="$uri">$content</a:graphicData></a:graphic></p:graphicFrame>';
String deckTableXml574(Json recipe,DeckBox565 b){final rows=deckTable564(recipe),merges=deckMerges574(recipe),styles=deckCellStyles574(recipe),nr=rows.length,nc=rows.first.length,output=StringBuffer('<a:tbl><a:tblPr/><a:tblGrid>');
 final widths=deckTableEmu575(deckTableWeights575(recipe,'columnWeights575',nc),b.width),heights=deckTableEmu575(deckTableWeights575(recipe,'rowWeights575',nr),b.height);for(var x=0;x<nc;x++)output.write('<a:gridCol w="${widths[x]}"/>');output.write('</a:tblGrid>');
 for(var y=0;y<nr;y++){output.write('<a:tr h="${heights[y]}">');for(var x=0;x<nc;x++){final m=deckMergeAt574(merges,y,x),covered=m!=null&&(m.row!=y||m.col!=x),style=(styles['${m?.row??y}:${m?.col??x}'] as Json?)??{},attrs=StringBuffer();if(m!=null){if(y==m.row&&m.rows>1)attrs.write(' rowSpan="${m.rows}"');if(x==m.col&&m.cols>1)attrs.write(' gridSpan="${m.cols}"');if(x!=m.col)attrs.write(' hMerge="1"');if(y!=m.row)attrs.write(' vMerge="1"');}
 final align=switch(style['align']){'center'=>'ctr','right'=>'r',_=>'l'},font=math.min(24.0,heights.sublist(m?.row??y,(m?.row??y)+(m?.rows??1)).fold<int>(0,(a,b)=>a+b)/9525*.45),text=covered?'':rows[y][x];
 output.write('<a:tc$attrs><a:txBody><a:bodyPr/><a:lstStyle/>${text.split('\n').map((line)=>'<a:p><a:pPr algn="$align"/>${_run(line,{...style,"fontSize":font},1)}</a:p>').join()}</a:txBody><a:tcPr marL="38100" marR="38100" marT="38100" marB="38100">');
 final border=((style['borderWidth575'] as num?)??1).toDouble(),ink=(style['borderColor575'] as int?)??0xff9ca6b4;for(final side in ['L','R','T','B'])output.write('<a:ln$side w="${(border*9525).round()}">${border==0?'<a:noFill/>':_fill(ink,1)}</a:ln$side>');output.write('${_fill(deckCellFill574(recipe,style,m?.row??y),1)}</a:tcPr></a:tc>');}output.write('</a:tr>');}output.write('</a:tbl>');return output.toString();}
const _c574='http://schemas.openxmlformats.org/drawingml/2006/chart';
const _s574='http://schemas.openxmlformats.org/spreadsheetml/2006/main';
String _column574(int i)=>String.fromCharCode(65+i);
String _strRef574(String range,List<String> values)=>'<c:strRef><c:f>$range</c:f><c:strCache><c:ptCount val="${values.length}"/>${[for(var i=0;i<values.length;i++)'<c:pt idx="$i"><c:v>${_esc(values[i])}</c:v></c:pt>'].join()}</c:strCache></c:strRef>';
String _numRef574(String range,List<double> values)=>'<c:numRef><c:f>$range</c:f><c:numCache><c:formatCode>General</c:formatCode><c:ptCount val="${values.length}"/>${[for(var i=0;i<values.length;i++)'<c:pt idx="$i"><c:v>${values[i]}</c:v></c:pt>'].join()}</c:numCache></c:numRef>';
/// Embedded workbook is a minimal, self-contained SpreadsheetML package.
Uint8List deckChartWorkbook574(Json r){final series=deckSeries574(r),labels=deckLabels564(r,series.first.values.length),rows=StringBuffer(),scatter=r['chartType564']=='scatter',xs=scatter?deckScatterX577(r):const <double>[];String cell(String ref,String v)=>'<c r="$ref" t="inlineStr"><is><t xml:space="preserve">${_esc(v)}</t></is></c>';
 rows.write('<row r="1">${cell('A1',scatter?'X':'Category')}${[for(var j=0;j<series.length;j++)cell('${_column574(j+1)}1',series[j].name)].join()}</row>');for(var i=0;i<labels.length;i++){final n=i+2;rows.write('<row r="$n">${scatter?'<c r="A$n"><v>${xs[i]}</v></c>':cell('A$n',labels[i])}${[for(var j=0;j<series.length;j++)'<c r="${_column574(j+1)}$n"><v>${series[j].values[i]}</v></c>'].join()}</row>');}
 return deckZipWrite565({for(final e in <String,String>{
 '[Content_Types].xml':'$_decl<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/></Types>',
 '_rels/.rels':_relationships(_relationship('rId1','officeDocument','xl/workbook.xml')),
 'xl/workbook.xml':'$_decl<workbook xmlns="$_s574" xmlns:r="$_r"><sheets><sheet name="Sheet1" sheetId="1" r:id="rId1"/></sheets></workbook>',
 'xl/_rels/workbook.xml.rels':_relationships(_relationship('rId1','worksheet','worksheets/sheet1.xml')),
 'xl/worksheets/sheet1.xml':'$_decl<worksheet xmlns="$_s574"><sheetData>$rows</sheetData></worksheet>'}.entries)e.key:Uint8List.fromList(utf8.encode(e.value))});}
String deckScatterXml577(Json r){final series=deckSeries574(r),xs=deckScatterX577(r),last=xs.length+1,out=StringBuffer('<c:scatterChart><c:scatterStyle val="marker"/><c:varyColors val="0"/>');
 for(var i=0;i<series.length;i++){final s=series[i],col=_column574(i+1),color=deckDiagramColor572(r,i,(r['chartAccent563'] as int?)??0xff3278cf);out.write('<c:ser><c:idx val="$i"/><c:order val="$i"/><c:tx>${_strRef574('Sheet1!\$$col\$1',[s.name])}</c:tx><c:spPr><a:ln><a:noFill/></a:ln></c:spPr><c:marker><c:symbol val="circle"/><c:size val="5"/><c:spPr>${_fill(color,1)}<a:ln><a:noFill/></a:ln></c:spPr></c:marker>${deckTrendEnabled579(r)&&xs.length>1&&xs.any((x)=>x!=xs.first)?'<c:trendline><c:trendlineType val="linear"/></c:trendline>':''}<c:xVal>${_numRef574('Sheet1!\$A\$2:\$A\$$last',xs)}</c:xVal><c:yVal>${_numRef574('Sheet1!\$$col\$2:\$$col\$$last',s.values)}</c:yVal></c:ser>');}
 out.write('<c:axId val="100"/><c:axId val="200"/></c:scatterChart>');for(final a in [(100,200,'b'),(200,100,'l')]){out.write('<c:valAx><c:axId val="${a.$1}"/><c:scaling><c:orientation val="minMax"/></c:scaling><c:delete val="0"/><c:axPos val="${a.$3}"/><c:majorGridlines/><c:tickLblPos val="nextTo"/><c:crossAx val="${a.$2}"/><c:crosses val="autoZero"/></c:valAx>');}
 final title=r['chartTitle564']?.toString()??'';return '$_decl<c:chartSpace xmlns:c="$_c574" xmlns:a="$_a" xmlns:r="$_r"><c:chart>${title.isEmpty?'':'<c:title><c:tx><c:rich><a:bodyPr/><a:lstStyle/><a:p><a:r><a:t>${_esc(title)}</a:t></a:r></a:p></c:rich></c:tx></c:title>'}<c:plotArea><c:layout/>$out</c:plotArea>${series.length>1?'<c:legend><c:legendPos val="b"/></c:legend>':''}<c:plotVisOnly val="1"/></c:chart><c:externalData r:id="rId1"><c:autoUpdate val="0"/></c:externalData></c:chartSpace>';}
String deckComboXml579(Json r){
 final series=deckSeries574(r),labels=deckLabels564(r,series.first.values.length),last=labels.length+1;
 final base=deckChartXml574({...r,'chartType564':'column','series574':<Json>[]});
 if(series.length==1)return base;
 final lines=StringBuffer('<c:lineChart><c:grouping val="standard"/><c:varyColors val="0"/>');
 for(var i=1;i<series.length;i++){final s=series[i],col=_column574(i+1),color=deckDiagramColor572(r,i,(r['chartAccent563'] as int?)??0xff3278cf);
 lines.write('<c:ser><c:idx val="$i"/><c:order val="$i"/><c:tx>${_strRef574('Sheet1!\$$col\$1',[s.name])}</c:tx><c:spPr><a:ln w="28575">${_fill(color,1)}</a:ln></c:spPr><c:marker><c:symbol val="circle"/><c:size val="5"/></c:marker><c:cat>${_strRef574('Sheet1!\$A\$2:\$A\$$last',labels)}</c:cat><c:val>${_numRef574('Sheet1!\$$col\$2:\$$col\$$last',s.values)}</c:val></c:ser>');}
 lines.write('<c:axId val="100"/><c:axId val="200"/></c:lineChart>');
 return base.replaceFirst('</c:barChart>','</c:barChart>$lines').replaceFirst('</c:plotArea>','</c:plotArea><c:legend><c:legendPos val="b"/></c:legend>');
}
String deckChartXml574(Json r){if(r['chartType564']=='combo')return deckComboXml579(r);if(r['chartType564']=='scatter')return deckScatterXml577(r);final series=deckSeries574(r),labels=deckLabels564(r,series.first.values.length),type=r['chartType564']??'column',pie=type=='pie',line=type=='line',stacked=deckStacked575(type),horizontal=type=='bar'||type=='stackedBar'||type=='percentBar',percent=deckPercent576(type),last=labels.length+1,tag=pie?'pieChart':line?'lineChart':'barChart',out=StringBuffer('<c:$tag>');
 if(!pie&&!line)out.write('<c:barDir val="${horizontal?'bar':'col'}"/><c:grouping val="${percent?'percentStacked':stacked?'stacked':'clustered'}"/>');if(line)out.write('<c:grouping val="standard"/>');out.write('<c:varyColors val="${pie?1:0}"/>');
 for(var i=0;i<series.length;i++){final col=_column574(i+1),color=deckDiagramColor572(r,i,(r['chartAccent563'] as int?)??0xff3278cf),s=series[i];out.write('<c:ser><c:idx val="$i"/><c:order val="$i"/><c:tx>${_strRef574('Sheet1!\$$col\$1',[s.name])}</c:tx>');if(!pie)out.write('<c:spPr>${line?'<a:ln w="28575">${_fill(color,1)}</a:ln>':_fill(color,1)}</c:spPr>');if(line)out.write('<c:marker><c:symbol val="circle"/><c:size val="5"/></c:marker>');if(pie){for(var j=0;j<labels.length;j++)out.write('<c:dPt><c:idx val="$j"/><c:spPr>${_fill(deckDiagramColor572(r,j,color),1)}</c:spPr></c:dPt>');}out.write('<c:cat>${_strRef574('Sheet1!\$A\$2:\$A\$$last',labels)}</c:cat><c:val>${_numRef574('Sheet1!\$$col\$2:\$$col\$$last',s.values)}</c:val></c:ser>');}
 if(!pie){if(!line)out.write('<c:gapWidth val="150"/><c:overlap val="${stacked?100:0}"/>');out.write('<c:axId val="100"/><c:axId val="200"/>');}out.write('</c:$tag>');
 if(!pie){out.write('<c:catAx><c:axId val="100"/><c:scaling><c:orientation val="minMax"/></c:scaling><c:delete val="0"/><c:axPos val="${horizontal?'l':'b'}"/><c:tickLblPos val="nextTo"/><c:crossAx val="200"/><c:crosses val="autoZero"/><c:auto val="1"/><c:lblAlgn val="ctr"/><c:lblOffset val="100"/></c:catAx><c:valAx><c:axId val="200"/><c:scaling><c:orientation val="minMax"/></c:scaling><c:delete val="0"/><c:axPos val="${horizontal?'b':'l'}"/><c:majorGridlines/>${percent?'<c:numFmt formatCode="0%" sourceLinked="0"/>':''}<c:tickLblPos val="nextTo"/><c:crossAx val="100"/><c:crosses val="autoZero"/><c:crossBetween val="between"/></c:valAx>');}
 final title=r['chartTitle564']?.toString()??'';return '$_decl<c:chartSpace xmlns:c="$_c574" xmlns:a="$_a" xmlns:r="$_r"><c:chart>${title.isEmpty?'':'<c:title><c:tx><c:rich><a:bodyPr/><a:lstStyle/><a:p><a:r><a:t>${_esc(title)}</a:t></a:r></a:p></c:rich></c:tx></c:title>'}<c:plotArea><c:layout/>$out</c:plotArea>${series.length>1||pie?'<c:legend><c:legendPos val="b"/></c:legend>':''}<c:plotVisOnly val="1"/></c:chart><c:externalData r:id="rId1"><c:autoUpdate val="0"/></c:externalData></c:chartSpace>';}
const _group='<p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr><p:grpSpPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/><a:chOff x="0" y="0"/><a:chExt cx="0" cy="0"/></a:xfrm></p:grpSpPr>';
String _slide(String name,String objects,int ms)=>'$_decl<p:sld xmlns:p="$_p" xmlns:a="$_a" xmlns:r="$_r" showMasterSp="0"><p:cSld name="${_esc(name)}"><p:bg><p:bgPr><a:solidFill><a:srgbClr val="000000"/></a:solidFill><a:effectLst/></p:bgPr></p:bg><p:spTree>$_group$objects</p:spTree></p:cSld><p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr><p:transition advClick="1" advTm="$ms"/></p:sld>';

Future<(Uint8List,int,int)> _raster(String path,{VectorDocument? vector})async{
 if(vector!=null){final recorder=ui.PictureRecorder();drawVectorArtwork(ui.Canvas(recorder),const ui.Size(960,540),vector.shapes);final pic=recorder.endRecording();try{final image=await pic.toImage(960,540);try{final bytes=await image.toByteData(format:ui.ImageByteFormat.png);if(bytes==null)throw StateError('AVSV PNG');return (bytes.buffer.asUint8List(bytes.offsetInBytes,bytes.lengthInBytes),960,540);}finally{image.dispose();}}finally{pic.dispose();}}
 final file=File(path);if(await file.length()>64*1024*1024)throw const FormatException('画像サイズ超過');final buffer=await ui.ImmutableBuffer.fromUint8List(await file.readAsBytes());try{final descriptor=await ui.ImageDescriptor.encoded(buffer);try{if(descriptor.width*descriptor.height>32*1024*1024)throw const FormatException('画像展開上限');final codec=await descriptor.instantiateCodec();try{final frame=await codec.getNextFrame();try{final data=await frame.image.toByteData(format:ui.ImageByteFormat.png);if(data==null)throw StateError('PNG変換失敗');return(data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes),frame.image.width,frame.image.height);}finally{frame.image.dispose();}}finally{codec.dispose();}}finally{descriptor.dispose();}}finally{buffer.dispose();}
}

/// Use slide-start snapshots from the common compositor (back-to-front order).
/// No separate deck model, no mutation of the project during export.
Future<DeckExport565> exportDeck565(List<Json> slides,List<List<Json>> plans,List<Json> nodes,List<Json> assets,int rate)async{
 if(slides.isEmpty||slides.length>128||slides.length!=plans.length||rate<=0)throw const FormatException('スライド出力範囲不正');
 final data=await rootBundle.load('assets/deck/blank565.pptx'),template=DeckZip560(data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes));
 String read(String path)=>utf8.decode(template.read(path));
 final parts=<String,Uint8List>{};var total=0;
 void put(String path,Uint8List bytes){total+=bytes.length-(parts[path]?.length??0);if(total>240*1024*1024)throw const FormatException('PPTX 書き出し容量上限');parts[path]=bytes;}
 void xml(String path,String text)=>put(path,Uint8List.fromList(utf8.encode(text)));
 for(final path in template.entries.keys){if(!path.startsWith('ppt/slides/')&&!path.startsWith('ppt/notesSlides/'))put(path,template.read(path));}
 final byNode={for(final n in nodes)n['id']:n},byAsset={for(final a in assets)a['id']:a};final warnings=<String>{};
 final ids=StringBuffer(),rels=StringBuffer(),types=StringBuffer('<Default Extension="png" ContentType="image/png"/>'),sections=<({String name,List<int> ids})>[];
 var media=0,chartCount=0;
 for(var i=0;i<slides.length;i++){
  final s=slides[i],n=i+1,id=256+i,rid='rId${100+n}',sid=s['id'];ids.write('<p:sldId id="$id" r:id="$rid"/>');rels.write(_relationship(rid,'slide','slides/slide$n.xml'));
  final meta566=s['legacy'];if(meta566 is Map&&meta566['deck560'] is Map&&meta566['deck560']['push566']!=null)warnings.add('切替効果はPPTXに未出力（表示時間のみ）');
  final section=deckSection565(s);if(sections.isEmpty||sections.last.name!=section)sections.add((name:section,ids:<int>[]));sections.last.ids.add(id);
  final objects=StringBuffer(),sr=StringBuffer(_relationship('rId1','slideLayout','../slideLayouts/slideLayout7.xml'))..write(_relationship('rId2','notesSlide','../notesSlides/notesSlide$n.xml'));
  var oid=1;final visibleIds=plans[i].map((v)=>v['id']).toSet();
  for(final node in nodes.where((v)=>v['parent']==sid&&v['asset']!=null&&v['visible']!=false)){
   final asset=byAsset[node['asset']];if(!visibleIds.contains(node['id'])||asset==null||!['image','vector'].contains(asset['kind']))warnings.add('スライド $n: 開始時点に描画されない素材・音声・動画等は未出力');if((node['transform_keys'] as List?)?.isNotEmpty==true||node['start']!=s['start']||node['duration']!=s['duration'])warnings.add('スライド $n: 時間差・キーフレームは開始時点のみ');
  }
  final exportIds=<Object?,int>{},rectangles=<Object?,DeckBox565>{};var nextId=1;
  for(final v in plans[i]){if(!['image','vector'].contains(v['kind'])||v['path'] is! String||v['transform'] is! Map)continue;exportIds[v['id']]=++nextId;
   if(v['kind']=='vector'){final f=File(v['path'] as String);if(await f.length()>128*1024)throw const FormatException('AVSV 容量超過');final doc=VectorDocument.parse(jsonDecode(await f.readAsString()));if(doc.shapes.length==1){final q=doc.shapes.single;if(q.kind=='rectangle'&&q.adjust==null&&q.x==0&&q.y==0&&q.w==1&&q.h==1){final b=DeckBox565(Map<String,dynamic>.from(v['transform'] as Map),960,540);if(b.rotation==0)rectangles[v['id']]=b;}}}
  }
  for(final v in plans[i]){
   final kind=v['kind'],path=v['path'],t=v['transform'];if(!['image','vector'].contains(kind)||path is! String||t is! Map){warnings.add('スライド $n: ${v['name']} ($kind) は未出力');continue;}
   final tr=Map<String,dynamic>.from(t);if(tr['blend']!=null&&tr['blend']!='normal'||(v['group_scopes'] as List?)?.isNotEmpty==true)warnings.add('スライド $n: ブレンド・グループ効果は未出力');
   final a=byAsset[byNode[v['id']]?['asset']],meta=a?['legacy'],raw=meta is Map?meta['deck560']:null,recipe=raw is Map?Map<String,dynamic>.from(raw):null;
   final name=v['name']?.toString()??'Object';oid++;
   VectorDocument? vector;
   if(kind=='vector'){final f=File(path);if(await f.length()>128*1024)throw const FormatException('AVSV 容量超過');vector=VectorDocument.parse(jsonDecode(await f.readAsString()));}
   if(v['route578'] is Map&&vector!=null&&vector.shapes.length==1){
    final route=Map<String,dynamic>.from(v['route578'] as Map);final points=route['points'] as List,radius=route['radius'] as List;final r=vector.shapes.single.rgba;
    final recorder=ui.PictureRecorder(),canvas=ui.Canvas(recorder);final outline=ui.Path();final rx=(radius[0] as num).toDouble(),ry=(radius[1] as num).toDouble();
    for(var j=1;j<points.length;j++){final a=points[j-1] as List,b=points[j] as List;final ax=(a[0] as num).toDouble(),ay=(a[1] as num).toDouble(),bx=(b[0] as num).toDouble(),by=(b[1] as num).toDouble();outline.addRect(ui.Rect.fromLTRB((math.min(ax,bx)-rx)*960,(math.min(ay,by)-ry)*540,(math.max(ax,bx)+rx)*960,(math.max(ay,by)+ry)*540));}
    canvas.drawPath(outline,ui.Paint()..color=ui.Color.fromARGB(r[3],r[0],r[1],r[2]));final picture=recorder.endRecording();try{final im=await picture.toImage(960,540);try{final data=await im.toByteData(format:ui.ImageByteFormat.png);if(data==null)throw StateError('connector PNG');final mid=++media,mediaPath='ppt/media/avs565-$mid.png',mr='rId${oid+10}';put(mediaPath,data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes));sr.write(_relationship(mr,'image','../media/avs565-$mid.png'));objects.write(_picture(oid,name,DeckBox565(tr,960,540),mr));warnings.add('スライド $n: $name は自動経路の静止画像として出力（接続関係はAVS内のみ保持）');}finally{im.dispose();}}finally{picture.dispose();}continue;
   }
   if(vector!=null&&vector.shapes.length==1){final shape=vector.shapes.single;
    if(['line_connector','arrow_connector'].contains(shape.kind)&&shape.x==0&&shape.y==0&&shape.w==1&&shape.h==1&&(tr['blend']==null||tr['blend']=='normal')&&(v['group_scopes'] as List?)?.isNotEmpty!=true){
     final b=DeckBox565(tr,960,540),c=shape.rgba,legacy=byNode[v['id']]?['legacy'],link=legacy is Map?legacy['deckConnector573']:null; (int,int,int,int)? sites;
     if(link is Map){final from=link['from'],to=link['to'],a=rectangles[from],z=rectangles[to],ai=exportIds[from],zi=exportIds[to];if(a!=null&&z!=null&&ai!=null&&zi!=null){final dx=(z.left+z.width/2)-(a.left+a.width/2),dy=(z.top+z.height/2)-(a.top+a.height/2);if(dy.abs()<2&&dx.abs()>2)sites=(ai,dx>0?3:1,zi,dx>0?1:3);else if(dx.abs()<2&&dy.abs()>2)sites=(ai,dy>0?2:0,zi,dy>0?0:2);}if(sites==null)warnings.add('スライド $n: $name の接続は固定直線として出力（非対応接続点）');}
     objects.write(deckConnectorXml580(oid,name,b,(c[3]<<24)|(c[0]<<16)|(c[1]<<8)|c[2],shape.adjust??.06,shape.kind=='arrow_connector',sites:sites));if(shape.kind=='arrow_connector')warnings.add('スライド $n: $name の矢印先端はOffice標準形状に変換');continue;
    }
    final preset=deckPptPreset575(shape.kind,shape.adjust);if(preset!=null&&shape.x==0&&shape.y==0&&shape.w==1&&shape.h==1){final c=shape.rgba;if(!['rectangle','ellipse','triangle'].contains(shape.kind))warnings.add('スライド $n: $name は編集可能なPPTX既定図形に変換（輪郭差あり）');objects.write(_shape(oid,name,DeckBox565(tr,960,540),preset,(c[3]<<24)|(c[0]<<16)|(c[1]<<8)|c[2]));continue;}}
   final image=await _raster(path,vector:vector),box=DeckBox565(tr,image.$2,image.$3);
   final flat=meta is Map&&!meta.containsKey('photo_effect_385')&&!meta.containsKey('photo_smart_v1');
   final fx=box.width/9525/image.$2,fy=box.height/9525/image.$3;
   if(recipe!=null&&kind=='image'&&flat&&recipe['kind']=='text'&&recipe['w']==image.$2&&recipe['h']==image.$3&&(fx-fy).abs()<.001&&fx>=.1&&fx<=10&&[null,'rectangle','roundRect','ellipse','triangle'].contains(recipe['shape'])){final fill=recipe['fill'] is int?recipe['fill'] as int:0;final scaled=<String,dynamic>{...recipe,'fontSize':_num(recipe['fontSize'],28)*fx,'runs562':deckRuns562(recipe).map((r){final style=Map<String,dynamic>.from(r['style'] as Map);if(style['fontSize'] is num)style['fontSize']=(_num(style['fontSize'],28)*fx).clamp(6.0,180.0);return {...r,'style':style};}).toList()};final preset=switch(recipe['shape']){'roundRect'=>'roundRect','ellipse'=>'ellipse','triangle'=>'triangle',_=>'rect'};objects.write(_shape(oid,name,box,preset,fill,text:scaled));continue;}
   if(recipe!=null&&kind=='image'&&flat&&recipe['w']==image.$2&&recipe['h']==image.$3&&box.opacity==1&&box.rotation==0&&(fx-fy).abs()<.001&&fx>=.1&&fx<=10&&(tr['blend']==null||tr['blend']=='normal')&&(v['group_scopes'] as List?)?.isNotEmpty!=true){
    if(recipe['kind']=='table'){final rows=deckTable564(recipe),merges=deckMerges574(recipe);if(merges.any((m)=>[for(var y=m.row;y<m.row+m.rows;y++)for(var x=m.col;x<m.col+m.cols;x++)if(y!=m.row||x!=m.col)rows[y][x]].any((v)=>v.isNotEmpty)))warnings.add('スライド $n: 結合セルの非表示文字はAVS内のみ保持');objects.write(_frame574(oid,name,box,'$_a/table',deckTableXml574(recipe,box)));continue;}
    if(recipe['kind']=='chart'){final cid=++chartCount,cr='rId${oid+10}',chartPath='ppt/charts/chart$cid.xml',book='avsChart$cid.xlsx';xml(chartPath,deckChartXml574(recipe));xml('ppt/charts/_rels/chart$cid.xml.rels',_relationships(_relationship('rId1','package','../embeddings/$book')));put('ppt/embeddings/$book',deckChartWorkbook574(recipe));types.write('<Override PartName="/$chartPath" ContentType="application/vnd.openxmlformats-officedocument.drawingml.chart+xml"/><Override PartName="/ppt/embeddings/$book" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"/>');sr.write(_relationship(cr,'chart','../charts/chart$cid.xml'));objects.write(_frame574(oid,name,box,_c574,'<c:chart xmlns:c="$_c574" r:id="$cr"/>'));continue;}
   }
   if(box.opacity!=1)warnings.add('スライド $n: 画像の透過率はPPTXへ出力（AVS再取り込み時の完全継承は未対応）');
   if(recipe?['kind']!='picture'&&recipe?['kind']!='background'||kind=='vector')warnings.add('スライド $n: ${name} は画像として出力（再編集制限）');
   final mid=++media,mediaPath='ppt/media/avs565-$mid.png',mr='rId${oid+10}';put(mediaPath,image.$1);sr.write(_relationship(mr,'image','../media/avs565-$mid.png'));objects.write(_picture(oid,name,box,mr));
  }
  final ms=((s['duration'] as int)*1000/rate).round().clamp(1,2147483647).toInt();
  xml('ppt/slides/slide$n.xml',_slide(s['name'].toString(),objects.toString(),ms));xml('ppt/slides/_rels/slide$n.xml.rels',_relationships(sr.toString()));
  final noteBody=_notes(s).split('\n').map((v)=>'<a:p><a:r><a:t xml:space="preserve">${_esc(v)}</a:t></a:r></a:p>').join();
  xml('ppt/notesSlides/notesSlide$n.xml',read('ppt/notesSlides/notesSlide1.xml').replaceFirst('<a:p><a:r><a:t>AVS_NOTES_TEMPLATE</a:t></a:r></a:p>',noteBody));
  xml('ppt/notesSlides/_rels/notesSlide$n.xml.rels',_relationships(_relationship('rId1','notesMaster','../notesMasters/notesMaster1.xml')+_relationship('rId2','slide','../slides/slide$n.xml')));
  types.write(_override('ppt/slides/slide$n.xml','slide'));types.write(_override('ppt/notesSlides/notesSlide$n.xml','notesSlide'));
 }
 var pres=read('ppt/presentation.xml').replaceFirst(RegExp(r'<p:sldIdLst>.*?</p:sldIdLst>',dotAll:true),'<p:notesMasterIdLst><p:notesMasterId r:id="rId8"/></p:notesMasterIdLst><p:sldIdLst>$ids</p:sldIdLst>').replaceFirst('type="screen4x3"','type="screen16x9"');
 if(sections.any((g)=>g.name.isNotEmpty)){final b=StringBuffer('<p:extLst><p:ext uri="{521415D9-36F7-43E2-AB2F-B90AF26B5E84}"><p14:sectionLst xmlns:p14="$_p14">');for(var i=0;i<sections.length;i++){final g=sections[i],guid='{00000000-0000-4000-8000-${(i+1).toString().padLeft(12,'0')}}';b.write('<p14:section name="${_esc(g.name.isEmpty?'既定のセクション':g.name)}" id="$guid"><p14:sldIdLst>${g.ids.map((v)=>'<p14:sldId id="$v"/>').join()}</p14:sldIdLst></p14:section>');}b.write('</p14:sectionLst></p:ext></p:extLst>');pres=pres.replaceFirst('</p:presentation>','$b</p:presentation>');}
 xml('ppt/presentation.xml',pres);
 xml('ppt/_rels/presentation.xml.rels',read('ppt/_rels/presentation.xml.rels').replaceFirst(RegExp(r'<Relationship Id="rId7"[^>]*/>'),'').replaceFirst('</Relationships>','$rels</Relationships>'));
 xml('[Content_Types].xml',read('[Content_Types].xml').replaceAll(RegExp(r'<Override PartName="/ppt/(?:slides/slide1|notesSlides/notesSlide1)\.xml"[^>]*/>'),'').replaceFirst('</Types>','$types</Types>'));
 xml('docProps/app.xml',read('docProps/app.xml').replaceFirst(RegExp(r'<Slides>\d+</Slides>'),'<Slides>${slides.length}</Slides>'));
 return DeckExport565(deckZipWrite565(parts),warnings.toList());
}
