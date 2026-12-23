import 'avs_language822.dart';
import 'dart:typed_data';
import 'caption_appearance945.dart';
import 'dart:convert';
import 'installed_caption_fonts944.dart';
import 'dart:math' as math;
import 'jizura_manual831.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'core.dart';
import 'dock_services.dart';
import 'platform/native_library.dart' as platform;
import 'property_docks.dart';


class SubtitleStyle827 {
  const SubtitleStyle827(this.name,this.label,this.foreground,this.background,{
    this.centered=false,this.fontFamily,this.weight=5,this.stroke=0,this.outside=true,this.gradient,
    this.size=42,this.align=1,this.anchor=2,this.margin=70,this.spacing=120,this.strokeColor=Colors.black,this.systemFace944,this.gradientAngle944=90,this.appearance945,

  });
  final bool centered,outside;
  final String name,label;
  final String? fontFamily,systemFace944;
  final CaptionAppearance945? appearance945;
  final int gradientAngle944;
  final Color foreground,background;
  final Color? gradient;
  final int weight,size,align,anchor,margin,spacing;
  final Color strokeColor;
  final double stroke;
  static const white=SubtitleStyle827('white','白 / 標準',Colors.white,Color(0xb9000000)),
    mint=SubtitleStyle827('mint','ミント',Color(0xff85f1d6),Color(0xe6172528)),
    amber=SubtitleStyle827('amber','琥珀',Color(0xffffd783),Color(0xe6281c15)),
    paper=SubtitleStyle827('paper','紙面 / 中央',Color(0xff191b20),Color(0xffeeeae2),centered:true),
    caution=SubtitleStyle827('caution','コーション / 中央',Color(0xff252014),Color(0xffffd641),centered:true);
  static const values=[white,mint,amber,paper,caution];
  static const fontChoices=<String?>[null,'sans-serif','serif','monospace'];
  static SubtitleStyle827 custom(String label,Color fg,Color bg,int font,int w,int line,bool outside,Color? grad){
    final hex=<int>[fg.toARGB32(),bg.toARGB32(),font,w,line,outside?1:0,grad?.toARGB32()??0,grad==null?0:1];
    final id='c941_'+hex.map((v)=>v.toRadixString(16)).join('_');
    return SubtitleStyle827(id,label,fg,bg,fontFamily:fontChoices[font],weight:w,stroke:line.toDouble(),outside:outside,gradient:grad);
  }

  static SubtitleStyle827 extended942(String label,Color fg,Color bg,int font,int w,int line,bool outside,Color? grad,{
    required int size,required int align,required int anchor,required int margin,required int spacing,required Color strokeColor,
    String? systemFace944,int gradientAngle944=90,CaptionAppearance945? appearance945,
  }){
    final base=custom(label,fg,bg,font,w,line,outside,grad);
    final extra=[size,align,anchor,margin,spacing,strokeColor.toARGB32()].map((x)=>x.toRadixString(16)).join('_');
    final fontCode=systemFace944==null?'0':utf8.encode(systemFace944).map((x)=>x.toRadixString(16).padLeft(2,'0')).join();
    final encoded=base.name.substring(5)+'_'+extra;
    final baseId=systemFace944!=null||gradientAngle944!=90?'c944_${encoded}_${gradientAngle944.toRadixString(16)}_$fontCode':'c942_$encoded';
    final id=appearance945==null?baseId:"c945~$baseId~${appearance945.encode()}";
    return SubtitleStyle827(id,label,fg,bg,
      fontFamily:base.fontFamily,weight:w,stroke:line.toDouble(),outside:outside,gradient:grad,
      size:size,align:align,anchor:anchor,margin:margin,spacing:spacing,strokeColor:strokeColor,systemFace944:systemFace944,gradientAngle944:gradientAngle944,appearance945:appearance945);
  }
  static SubtitleStyle827 restore(Object? id,{String label='カスタム'}){
    for(final style in values){if(style.name==id)return style;}


    if(id is String&&id.startsWith('c945~')&&id.length<640){
      final p=id.split('~');
      if(p.length==3&&(p[1].startsWith('c942_')||p[1].startsWith('c944_'))){
        final base=restore(p[1],label:label),fx=CaptionAppearance945.restore(p[2]);
        if(fx!=null&&base.name==p[1])return extended942(label,base.foreground,base.background,
          fontChoices.indexOf(base.fontFamily),base.weight,base.stroke.toInt(),base.outside,base.gradient,
          size:base.size,align:base.align,anchor:base.anchor,margin:base.margin,spacing:base.spacing,strokeColor:base.strokeColor,
          systemFace944:base.systemFace944,gradientAngle944:base.gradientAngle944,appearance945:fx);
      }
      return white;
    }
    if(id is String&&id.startsWith('c944_')){
      final p=id.split('_');
      if(p.length==17){
        final ordinary=restore('c942_'+p.sublist(1,15).join('_'),label:label);
        final angle=int.tryParse(p[15],radix:16);
        final field=p[16];
        if(ordinary.name.startsWith('c942_')&&angle!=null&&angle>=0&&angle<=359&&
           (field=='0'||field.length.isEven&&RegExp(r'^[0-9a-f]{2,240}$').hasMatch(field))){
          try{
            final face=field=='0'?null:utf8.decode([for(var i=0;i<field.length;i+=2)int.parse(field.substring(i,i+2),radix:16)]);
            return extended942(label,ordinary.foreground,ordinary.background,fontChoices.indexOf(ordinary.fontFamily),ordinary.weight,
              ordinary.stroke.toInt(),ordinary.outside,ordinary.gradient,size:ordinary.size,align:ordinary.align,anchor:ordinary.anchor,
              margin:ordinary.margin,spacing:ordinary.spacing,strokeColor:ordinary.strokeColor,systemFace944:face,gradientAngle944:angle);
          } on FormatException {return white;}
        }
      }
      return white;
    }
    if(id is String&&RegExp(r'^c942_[0-9a-f]{1,8}_[0-9a-f]{1,8}_[0-3]_[0-8]_[0-9a-c]_[01]_[0-9a-f]{1,8}_[01]_[0-9a-f]{1,2}_[0-2]_[0-2]_[0-9a-f]{1,2}_[0-9a-f]{1,2}_[0-9a-f]{1,8}$').hasMatch(id)){
      final x=id.split('_').skip(1).map((v)=>int.parse(v,radix:16)).toList();
      if(x[8]>=18&&x[8]<=120&&x[11]<=200&&x[12]>=80&&x[12]<=220){
        return extended942(label,Color(x[0]),Color(x[1]),x[2],x[3],x[4],x[5]==1,x[7]==1?Color(x[6]):null,
          size:x[8],align:x[9],anchor:x[10],margin:x[11],spacing:x[12],strokeColor:Color(x[13]));
      }
    }
    if(id is! String||!RegExp(r'^c941_[0-9a-f]{1,8}_[0-9a-f]{1,8}_[0-3]_[0-8]_[0-9a-c]_[01]_[0-9a-f]{1,8}_[01]$').hasMatch(id))return white;
    final v=id.split('_').skip(1).map((x)=>int.parse(x,radix:16)).toList();
    return custom(label,Color(v[0]),Color(v[1]),v[2],v[3],v[4],v[5]==1,v[7]==1?Color(v[6]):null);
  }
}

/// Raster subtitle clips use the same image preview/export pipeline as other
/// assets. Text metadata is preserved for non-destructive text edits.
Future<void> publishSubtitles436(BuildContext context,String id,int revision,{SubtitleStyle827 style827=SubtitleStyle827.white})async{
 bool valid(){if(!context.mounted)return false;final s=DockServices.of(context);final nodes=selectedPlacements(s);return s.writable&&!s.playing&&s.ai?.busy!=true&&s.snapshot['revision']==revision&&nodes.length==1&&nodes.single['id']==id&&s.transfers.editable(id);}
 if(!valid())throw StateError('字幕対象が変更されました');
 final s=DockServices.of(context),plan=s.execute({'op':'plan_subtitles436','id':id,'expected_revision':revision});
 final all=(plan['subtitle_plan436'] as List).cast<Json>();
 if(all.isEmpty||all.length>6000)throw const FormatException('字幕区間数不正');
 if(!context.mounted)return;
 var offset=0;
 final chosen=await showDialog<int>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,update)=>AlertDialog(title: Text(avsMessage822(context,'gui.83c97b408e71fa24')),content:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[if(all.length>200)DropdownButton<int>(isExpanded:true,value:offset,items:[for(var i=0;i<all.length;i+=200)DropdownMenuItem(value:i,child:Text(avsFormat822(context,'format.9e250fe4d8388180',{'v1': (i + 1).toString(), 'v2': ((i + 200).clamp(0, all.length)).toString(), 'v3': (all.length).toString()})))],onChanged:(v){if(v!=null)update(()=>offset=v);}),Text(avsFormat822(context,'format.b2c09d0ef1058bbc',{'v1': ((all.length - offset).clamp(0, 200)).toString()}))]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,offset),child: Text(avsMessage822(context,'gui.e430c32225a823c8')))])));
 if(chosen==null)return;if(!valid())throw StateError('字幕対象が変更されました');
 final cues=all.skip(chosen).take(200).toList();
 final root=Directory('${(await platform.applicationDataRoot()).path}/assets');await root.create(recursive:true);
 final dir=await root.createTemp('subtitles436-');var committed=false;
 try{final paths=<String>[];
  for(var i=0;i<cues.length;i++){
   if(!valid())throw StateError('字幕対象が変更されました');
   final path='${dir.path}/cue-$i.png';await renderSubtitle437((cues[i]['text'] as String).trim(),path,style827:style827);paths.add(path);
  }
  if(!valid())throw StateError('字幕対象が変更されました');
  DockServices.of(context).execute({'op':'publish_subtitles436','id':id,'paths':paths,'offset':chosen,'expected_revision':revision});committed=true;
 }finally{if(!committed&&await dir.exists())await dir.delete(recursive:true);}
}

Future<void> renderSubtitle437(String text,String path,{SubtitleStyle827 style827=SubtitleStyle827.white,bool heading916=false})async{
 final bytes=await rasterCaption945(text,style827:style827,heading916:heading916);
 await File(path).writeAsBytes(bytes,flush:true);
}

Future<Uint8List> rasterCaption945(String text,{required SubtitleStyle827 style827,bool heading916=false,bool compact=false})async{
 if(text.trim().isEmpty||text.length>4000||text.contains('\u0000'))throw const FormatException('字幕の文字数・内容を確認してください');
   final installed=style827.systemFace944;
   final face=installed==null?null:await loadCaptionSystemFont944(installed);
   final recorder=ui.PictureRecorder();final canvas=Canvas(recorder);if(compact)canvas.scale(.25);final align=[TextAlign.left,TextAlign.center,TextAlign.right][style827.align];final painter=TextPainter(textDirection:TextDirection.ltr,textAlign:align,maxLines:heading916?2:5);
       try{
     final fx=style827.appearance945,plain=captionPlain945(text);
     if(plain.trim().isEmpty)throw const FormatException('テロップ本文が空です');
     late TextStyle fontStyle;
     TextSpan span(Color color)=>TextSpan(children:captionSpans945(text,fontStyle.copyWith(color:color)));
     for(final size in [style827.size.toDouble(),for(final n in [36,30,24,20,18,16])if(n<style827.size)n.toDouble()]){
       fontStyle=TextStyle(color:style827.foreground,fontSize:size,fontFamily:face??style827.fontFamily,
         fontWeight:FontWeight.values[face==null?style827.weight:3],fontFamilyFallback:face==null?null:[if(style827.fontFamily!=null)style827.fontFamily!],
         height:style827.spacing/100,letterSpacing:(fx?.tracking??0)*size/1000);
       painter.text=span(style827.foreground);painter.layout(maxWidth:1140);if(!painter.didExceedMaxLines)break;
     }
     if(painter.didExceedMaxLines)throw const FormatException('長すぎる字幕があります。文字起こしを短い区間に分割してください。');
     final left=switch(style827.align){0=>70.0,2=>1210-painter.width,_=>(1280-painter.width)/2};
     final margin=style827.margin.toDouble();
     final top=heading916?56.0:style827.centered||style827.anchor==1?(720-painter.height)/2:
       style827.anchor==0?margin:720-margin-painter.height;
     final origin=Offset(left,top),box=Rect.fromLTWH(left,top,painter.width,painter.height);
     if(fx!=null){
       final pivot=box.center;
       canvas.save();canvas.translate(pivot.dx+fx.positionX,pivot.dy+fx.positionY);
       canvas.rotate(fx.rotation*math.pi/180);canvas.scale(fx.scale/100);canvas.translate(-pivot.dx,-pivot.dy);
       if(fx.opacity<100)canvas.saveLayer(null,Paint()..color=Colors.white.withValues(alpha:fx.opacity/100));
     }
     final padding=(fx?.backgroundPadding??14).toDouble();
     if(style827.background.a>0)canvas.drawRRect(RRect.fromRectAndRadius(fx==null?Rect.fromLTWH(left-14,top-8,painter.width+28,painter.height+16):box.inflate(padding),
       Radius.circular((fx?.backgroundRadius??8).toDouble())),Paint()..color=style827.background);
     final gradient=style827.gradient;
     final boxes=painter.getBoxesForSelection(TextSelection(baseOffset:0,extentOffset:plain.length));
     final glyphs=(boxes.isEmpty?Rect.fromLTWH(0,0,painter.width,painter.height):
       boxes.map((b)=>b.toRect()).reduce((a,b)=>a.expandToInclude(b))).shift(origin);
     TextPainter ink(Color color)=>TextPainter(text:span(color),textDirection:TextDirection.ltr,textAlign:align,maxLines:heading916?2:5)..layout(maxWidth:1140);
     final needMask=gradient!=null||style827.stroke>0||(fx?.secondStroke??0)>0||fx?.fill==false;
     if(fx!=null&&(fx.shadowDistance>0||fx.shadowBlur>0)&&fx.shadowColor.a>0){
       final a=(fx.shadowAngle-90)*math.pi/180;
       final delta=Offset(math.cos(a),math.sin(a))*fx.shadowDistance.toDouble();
       final sh=ink(fx.shadowColor);
       if(fx.shadowBlur>0)canvas.saveLayer(glyphs.shift(delta).inflate(fx.shadowBlur*4+4),
         Paint()..imageFilter=ui.ImageFilter.blur(sigmaX:fx.shadowBlur/2,sigmaY:fx.shadowBlur/2));
       sh.paint(canvas,origin+delta);sh.dispose();
       if(fx.shadowBlur>0)canvas.restore();
     }
     if(!needMask){painter.paint(canvas,origin);}else{
       final mask=ink(Colors.white),mode=fx?.edgeMode??(style827.outside?0:1);
       final radius=style827.stroke*(mode == 1 ? 0.5 : 1.0);
       final outer=(fx?.secondStroke??0)+radius;
       final area=glyphs.inflate(outer+6);
       Offset d(int i,double r)=>Offset(math.cos(i*math.pi/8),math.sin(i*math.pi/8))*r;
       void stencil(BlendMode op,Offset at){
         canvas.saveLayer(area, Paint()..blendMode=op);mask.paint(canvas,at);canvas.restore();
       }
       void ring(Color color,double r){
         if(r<=0)return;
         final pen=ink(color);canvas.saveLayer(area,Paint());
         pen.paint(canvas,origin);for(var i=0;i<16;i++)pen.paint(canvas,origin+d(i,r));
         stencil(BlendMode.dstOut,origin);canvas.restore();pen.dispose();
       }
       try{
         if((fx?.secondStroke??0)>0)ring(fx!.secondColor,outer);
         if(mode!=2)ring(style827.strokeColor,radius);
         if(mode!=0&&radius>0){
           final pen=ink(style827.strokeColor);pen.paint(canvas,origin);pen.dispose();
         }
         if(fx?.fill!=false){
           canvas.saveLayer(area,Paint());
           mask.paint(canvas,origin);
           if(mode!=0&&radius>0)for(var i=0;i<16;i++)stencil(BlendMode.dstIn,origin+d(i,radius));
           final fill=Paint()..color=style827.foreground..blendMode=BlendMode.srcIn;
           if(gradient!=null){
             final rad=style827.gradientAngle944*math.pi/180,dx=math.cos(rad),dy=math.sin(rad),offset=(fx?.gradientOffset??0)/50;
             fill.shader=LinearGradient(begin:Alignment(dx*(offset-1),dy*(offset-1)),end:Alignment(dx*(offset+1),dy*(offset+1)),
               colors:[style827.foreground,gradient]).createShader(glyphs);
           }
           canvas.drawRect(area,fill);canvas.restore();
         }
       }finally{mask.dispose();}
     }
     if(fx!=null){if(fx.opacity<100)canvas.restore();canvas.restore();}
final picture=recorder.endRecording();
    try{
      final image=await picture.toImage(compact?320:1280,compact?180:720);
      try{
        final bytes=await image.toByteData(format:ui.ImageByteFormat.png);
        if(bytes==null)throw StateError('字幕PNG生成失敗');
        return bytes.buffer.asUint8List(bytes.offsetInBytes,bytes.lengthInBytes);
      }finally{image.dispose();}
    }finally{picture.dispose();}

   }finally{painter.dispose();if(recorder.isRecording)recorder.endRecording().dispose();}
}
Future<void> editSubtitle437(BuildContext context,String id,int revision,String previous)async{
 bool valid(){if(!context.mounted)return false;final s=DockServices.of(context);final nodes=selectedPlacements(s);return s.writable&&!s.playing&&s.ai?.busy!=true&&s.snapshot['revision']==revision&&nodes.length==1&&nodes.single['id']==id&&s.transfers.editable(id);}
 if(!valid())throw StateError('字幕対象が変更されました');
 final s=DockServices.of(context),selected=selectedPlacements(s).single,asset=placementAsset(s,selected);
 final legacy=asset?['legacy'],caption=legacy is Map?legacy['subtitle436']:null;
 final styleId=caption is Map?caption['style900']:null;
 final style=SubtitleStyle827.restore(styleId);
 final controller=TextEditingController(text:previous);String? text;
 try{text=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.edce85f5f86e22b3')),content:TextField(controller:controller,minLines:2,maxLines:5,maxLength:4000),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,controller.text.trim()),child: Text(avsMessage822(context,'gui.26f3161d96c7ddfc')))]));}finally{controller.dispose();}
 if(text==null||text==previous)return;if(!valid())throw StateError('字幕対象が変更されました');
 final root=Directory('${(await platform.applicationDataRoot()).path}/assets');await root.create(recursive:true);final dir=await root.createTemp('subtitle-edit437-');var committed=false;
 try{final path='${dir.path}/subtitle.png';await renderSubtitle437(text,path,style827:style,heading916:caption is Map&&caption['heading916']==true);if(!valid())throw StateError('字幕対象が変更されました');DockServices.of(context).execute({'op':'edit_subtitle437','id':id,'text':text,'path':path,'expected_revision':revision});committed=true;}finally{if(!committed&&await dir.exists())await dir.delete(recursive:true);}
}

Future<void> publishManualJizura831(BuildContext context,JizuraManual831 manual,SubtitleStyle827 style)async{
 final s=DockServices.of(context),revision=s.snapshot['revision'],generation=manual.generation;
 final rows=validateJizura831(manual.rows);
 bool valid()=>context.mounted&&DockServices.of(context).writable&&!DockServices.of(context).playing&&
   DockServices.of(context).snapshot['revision']==revision&&manual.generation==generation;
 if(rows.isEmpty||!valid())throw StateError('配置する歌詞と再生状態を確認してください。');
 final root=Directory((await platform.applicationDataRoot()).path+'/assets');
 await root.create(recursive:true);
 final dir=await root.createTemp('jizura831-');
 var committed=false;
 try{
  final render=<Json>[];
  for(var i=0;i<rows.length;i++){
   if(!valid())throw StateError('配置中に歌詞またはプロジェクトが変わりました。');
   final r=rows[i],path=dir.path+'/lyric-'+i.toString()+'.png';
   await renderSubtitle437(r.text,path,style827:style);
   render.add({'start':r.start,'duration':r.duration,'text':r.text,'path':path});
  }
  if(!valid())throw StateError('配置中に歌詞またはプロジェクトが変わりました。');
  DockServices.of(context).execute({'op':'publish_jizura831','rows':render,'expected_revision':revision});
  committed=true;
 }finally{if(!committed&&await dir.exists())await dir.delete(recursive:true);}
}

