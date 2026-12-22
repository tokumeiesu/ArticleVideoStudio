import 'dart:io';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'core.dart';
import 'deck_rich562.dart';
import 'deck_diagram564.dart';
import 'vector_editor.dart' show vectorPolygon562,vectorPolygon564,vectorAdjustKinds564;

/// Object-level raster backing for the shared compositor. Recipe stays with the
/// individual ordinary image asset, never with an independent deck document.
Json deckTransform560(Json e,int w,int h){
 final fit=math.min(1280/w,720/h);
 final x=(e['x'] as num).toDouble(),y=(e['y'] as num).toDouble(),ww=(e['w'] as num).toDouble(),hh=(e['h'] as num).toDouble();
 final sx=ww/(w*fit),sy=hh/(h*fit);if(![sx,sy,x,y].every((n)=>n.isFinite)||sx<.05||sy<.05||sx>16||sy>16)throw const FormatException('図形サイズが共通変形範囲外です');
 return {'x':(x+ww/2-640)/1280,'y':(y+hh/2-360)/720,'scale':1.0,'scale_x':sx,'scale_y':sy,'rotation':((e['rotation'] as num?)??0).toDouble(),'opacity':1.0};
}
int _dimension(Object? v,int fallback)=>v is num&&v.isFinite?v.round().clamp(1,4096).toInt():fallback;
Color _color(Object? n,int fallback)=>Color((n is int) ? n : fallback);
Future<Uint8List> renderDeckObject560(Json recipe)async{
 final w=_dimension(recipe['w'],480),h=_dimension(recipe['h'],120);final size=Size(w.toDouble(),h.toDouble());final bounds=Offset.zero&size;
 final recorder=ui.PictureRecorder(),canvas=Canvas(recorder);final kind=recipe['kind'];
 final fill=_color(recipe['fill'],0x00000000),ink=_color(recipe['textColor'],0xff202124);
 final paint=Paint()..color=fill;
 final shape=recipe['shape'],polygon=recipe['adjust564'] is num?vectorPolygon564(recipe['shape']?.toString()??'',(recipe['adjust564'] as num).toDouble()):vectorPolygon562(recipe['shape']?.toString()??'');if(shape=='ellipse'){canvas.drawOval(bounds,paint);}else if(shape=='roundRect'){canvas.drawRRect(RRect.fromRectAndRadius(bounds,Radius.circular(math.min(w,h)*.14)),paint);}else if(shape=='triangle'){canvas.drawPath(Path()..moveTo(w/2,0)..lineTo(w.toDouble(),h.toDouble())..lineTo(0,h.toDouble())..close(),paint);}else if(polygon!=null){canvas.drawPath(Path()..addPolygon(polygon.map((p)=>Offset(p.dx*w,p.dy*h)).toList(),true),paint);}else{canvas.drawRect(bounds,paint);}
 void text(String value,Rect rect,{double? font,Color? color,bool? bold,TextAlign align=TextAlign.left}){
  if(rect.width<=0||rect.height<=0||value.isEmpty)return;
  if(kind=='text'&&deckParagraphs563(recipe).any((p)=>p.isNotEmpty)){paintDeckParagraphs563(canvas,rect,{...recipe,'text':value});return;}
  final painter=TextPainter(text:kind=='text'?deckRichSpan562({...recipe,'text':value},deckTextStyle561):TextSpan(text:value,style:deckTextStyle561(recipe).copyWith(color:color??ink,fontSize:font,fontWeight:bold==null?null:(bold?FontWeight.bold:FontWeight.normal))),textAlign:kind=='text'?deckTextAlign561(recipe):align,textDirection:TextDirection.ltr);
  try{painter.layout(maxWidth:rect.width);canvas.save();canvas.clipRect(rect);painter.paint(canvas,rect.topLeft);canvas.restore();}finally{painter.dispose();}
 }
 if(kind=='picture'){
  final bytes=recipe['bytes'];if(bytes is! Uint8List)throw const FormatException('画像データがありません');final buffer=await ui.ImmutableBuffer.fromUint8List(bytes);
  try{final descriptor=await ui.ImageDescriptor.encoded(buffer);try{if(descriptor.width>8192||descriptor.height>8192||descriptor.width*descriptor.height>32*1024*1024)throw const FormatException('画像の展開サイズ超過');final codec=await descriptor.instantiateCodec(targetWidth:math.min(w,descriptor.width),targetHeight:math.min(h,descriptor.height));
   try{final frame=await codec.getNextFrame();try{canvas.drawImageRect(frame.image,Rect.fromLTWH(0,0,frame.image.width.toDouble(),frame.image.height.toDouble()),bounds,Paint()..filterQuality=FilterQuality.medium);}finally{frame.image.dispose();}}finally{codec.dispose();}}finally{descriptor.dispose();}}finally{buffer.dispose();}
 }else if(kind=='table'){
  paintDeckTable574(canvas,bounds,recipe);
 }else if(kind=='chart'){
  paintDeckChart564(canvas,bounds,recipe);
 }else if(kind=='smartart'){paintDeckSmartArt564(canvas,bounds,recipe);
 }else{final margin=math.min(8.0,math.min(w,h)/5);text(recipe['text']?.toString()??'',bounds.deflate(margin));}
 final picture=recorder.endRecording();try{final image=await picture.toImage(w,h);try{final data=await image.toByteData(format:ui.ImageByteFormat.png);if(data==null)throw StateError('PNG生成失敗');return data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes);}finally{image.dispose();}}finally{picture.dispose();}
}
Future<Json> stageDeckObject560(Directory dir,Json input,int index)async{
 final w=_dimension(input['w'],480),h=_dimension(input['h'],120);final recipe=<String,dynamic>{...input,'w':w,'h':h};
 // The existing transform has a minimum scale; retain raster compatibility for very small imported objects.
 if(recipe['nativeVector561']==true&&((input['w'] as num)<64||(input['h'] as num)<36))recipe.remove('nativeVector561');
 final path=await stageDeckBacking561(dir,recipe,'object-$index');
 recipe.remove('bytes');final native=recipe['nativeVector561']==true;return {'name':input['name'],'path':path,'transform':deckTransform560(input,native?960:w,native?540:h),'recipe':recipe};
}

TextAlign deckTextAlign561(Json r)=>switch(r['align']){'center'=>TextAlign.center,'right'=>TextAlign.right,'justify'=>TextAlign.justify,_=>TextAlign.left};
TextStyle deckTextStyle561(Json r)=>TextStyle(color:_color(r['textColor'],0xff202124),fontSize:((r['fontSize'] as num?)??28).toDouble().clamp(6.0,180.0).toDouble(),fontWeight:r['bold']==true?FontWeight.bold:FontWeight.normal,fontStyle:r['italic']==true?FontStyle.italic:FontStyle.normal,decoration:r['underline']==true?TextDecoration.underline:TextDecoration.none,fontFamily:r['fontFamily'] as String?,height:((r['lineHeight'] as num?)??1.2).toDouble().clamp(.8,3.0).toDouble());
const deckShapeKinds562=['rectangle','ellipse','triangle','diamond','pentagon','hexagon','right_arrow','chevron','star5','right_triangle','parallelogram','trapezoid','heptagon','octagon','decagon','dodecagon','plus','left_arrow','up_arrow','down_arrow','left_right_arrow','up_down_arrow','notched_right_arrow','home_plate','flowchart_preparation','flowchart_manual_input','flowchart_manual_operation','flowchart_offpage_connector','flowchart_sort','star4','star6','star8','star12','star16','star24','star32','wedge_rect_callout','folded_corner','lightning_bolt','line_connector','elbow_connector','arrow_connector','rounded_rectangle','snip1_rectangle','snip2_diag_rectangle','snip2_same_rectangle','heart','teardrop','can','cube','bevel','frame','half_frame','corner','diag_stripe','math_minus','math_multiply','quad_arrow','bent_arrow','left_up_arrow','flowchart_terminator','flowchart_delay','flowchart_document','flowchart_merge','flowchart_extract','flowchart_punched_card','ribbon','wave','wedge_ellipse_callout','wedge_round_rect_callout','math_plus','inverse_trapezoid','left_right_up_arrow','swoosh_arrow','flowchart_display','moon','flowchart_collate','flowchart_online_storage','star7','star10','seal16','seal24','flowchart_manual_input_reverse','down_arrow_callout','up_arrow_callout','left_arrow_callout','right_arrow_callout','bent_up_arrow','uturn_arrow','curved_right_arrow','curved_left_arrow','curved_up_arrow','curved_down_arrow','left_right_arrow_callout','up_down_arrow_callout','quad_arrow_callout','pie_wedge','chord','block_arc','cloud','double_wave','ribbon2','ellipse_ribbon','ellipse_ribbon2','vertical_scroll','horizontal_scroll','arc','circular_arrow'];
Json nativeDeckVector561(Json recipe){
 final shape=recipe['shape'];if(recipe['kind']!='shape'||!deckShapeKinds562.contains(shape)||(recipe['text']?.toString()??'').isNotEmpty)throw const FormatException('ネイティブ基本図形のみ対応');
 final c=(recipe['fill'] as int?)??0xff3278cf;
 return {'schema':1,'shapes':[{'kind':shape,'x':0.0,'y':0.0,'w':1.0,'h':1.0,'rgba':[(c>>16)&255,(c>>8)&255,c&255,(c>>24)&255],if(vectorAdjustKinds564.contains(shape)&&recipe['adjust564'] is num)'adjust':recipe['adjust564']}]};
}
Future<String> stageDeckBacking561(Directory dir,Json recipe,String stem)async{
 if(recipe['nativeVector561']==true){final file=File('${dir.path}/$stem.avsv');await file.writeAsString(jsonEncode(nativeDeckVector561(recipe)),flush:true);return file.path;}
 final file=File('${dir.path}/$stem.png');await file.writeAsBytes(await renderDeckObject560(recipe),flush:true);return file.path;
}

void paintDeckParagraphs563(Canvas canvas,Rect rect,Json recipe){
 final paragraphs=(recipe['text']?.toString()??'').split('\n'),styles=deckParagraphs563(recipe);var offset=0,y=rect.top;
 canvas.save();canvas.clipRect(rect);
 try{for(var i=0;i<paragraphs.length&&y<rect.bottom;i++){
  final value=paragraphs[i],style=i<styles.length?styles[i]:<String,dynamic>{},r=deckParagraphSlice563(recipe,offset,offset+value.length,style);offset+=value.length+1;
  final indent=style['bullet']==true?math.min(rect.width*.2,deckTextStyle561(r).fontSize!*1.1):0.0;
  final painter=TextPainter(text:value.isEmpty?TextSpan(text:' ',style:deckTextStyle561(r)):deckRichSpan562(r,deckTextStyle561),textDirection:TextDirection.ltr,textAlign:deckTextAlign561(r));
  try{painter.layout(maxWidth:math.max(1.0,rect.width-indent));if(indent>0){final bullet=TextPainter(text:TextSpan(text:'•',style:deckTextStyle561(r)),textDirection:TextDirection.ltr);try{bullet.layout(maxWidth:indent);bullet.paint(canvas,Offset(rect.left,y));}finally{bullet.dispose();}}painter.paint(canvas,Offset(rect.left+indent,y));y+=painter.height+((style['after'] as num?)??0).toDouble();}finally{painter.dispose();}
 }}finally{canvas.restore();}
}
