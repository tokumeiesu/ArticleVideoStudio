
import 'package:flutter/material.dart';

class CaptionAppearance945{
  const CaptionAppearance945({this.secondStroke=0,this.secondColor=Colors.black,this.edgeMode=0,
    this.shadowColor=const Color(0x99000000),this.shadowBlur=0,this.shadowDistance=0,this.shadowAngle=135,
    this.backgroundPadding=10,this.backgroundRadius=8,this.positionX=0,this.positionY=0,
    this.scale=100,this.rotation=0,this.opacity=100,this.gradientOffset=0,this.tracking=0,this.fill=true});
  final int secondStroke,edgeMode,shadowBlur,shadowDistance,shadowAngle,backgroundPadding,backgroundRadius,
    positionX,positionY,scale,rotation,opacity,gradientOffset,tracking;
  final Color secondColor,shadowColor;
  final bool fill;
  String encode()=>[secondStroke,secondColor.toARGB32(),edgeMode,shadowColor.toARGB32(),shadowBlur,shadowDistance,
    shadowAngle,backgroundPadding,backgroundRadius,positionX+512,positionY+512,scale,rotation+180,
    opacity,gradientOffset+100,tracking+40,fill?1:0].map((x)=>x.toRadixString(16)).join('_');
  static CaptionAppearance945? restore(String recipe){
    final parts=recipe.split('_');
    const low=[0,0,0,0,0,0,0,0,0,0,0,25,0,0,0,0,0],high=[18,0xffffffff,2,0xffffffff,32,80,359,48,48,
      1024,1024,300,360,100,200,80,1];
    if(parts.length!=high.length)return null;
    final data=<int>[];
    for(var i=0;i<parts.length;i++){
      if(!RegExp(r'^[0-9a-f]{1,8}$').hasMatch(parts[i]))return null;
      final n=int.parse(parts[i],radix:16);if(n<low[i]||n>high[i])return null;data.add(n);
    }
    return CaptionAppearance945(secondStroke:data[0],secondColor:Color(data[1]),edgeMode:data[2],
      shadowColor:Color(data[3]),shadowBlur:data[4],shadowDistance:data[5],shadowAngle:data[6],
      backgroundPadding:data[7],backgroundRadius:data[8],positionX:data[9]-512,positionY:data[10]-512,
      scale:data[11],rotation:data[12]-180,opacity:data[13],gradientOffset:data[14]-100,
      tracking:data[15]-40,fill:data[16]==1);
  }
}

final _tag945=RegExp(r'<(/?)(b|i|u|s)>',caseSensitive:false);
List<TextSpan> captionSpans945(String text,TextStyle base){
  final out=<TextSpan>[],active=<String,int>{};
  var offset=0;
  void append(String string){
    if(string.isEmpty)return;
    bool on(String tag)=>(active[tag]??0)>0;
    out.add(TextSpan(text:string,style:base.copyWith(fontWeight:on('b')?FontWeight.bold:base.fontWeight,
      fontStyle:on('i')?FontStyle.italic:base.fontStyle,
      decoration:TextDecoration.combine([if(on('u'))TextDecoration.underline,if(on('s'))TextDecoration.lineThrough]))));
  }
  for(final token in _tag945.allMatches(text)){
    append(text.substring(offset,token.start));
    final tag=token[2]!.toLowerCase(),closing=token[1]=='/';
    final count=active[tag]??0;
    if(closing&&count==0){append(token[0]!);}else{active[tag]=closing?count-1:count+1;}
    offset=token.end;
  }
  append(text.substring(offset));
  return out;
}
String captionPlain945(String text)=>captionSpans945(text,const TextStyle()).map((x)=>x.text!).join();

TextEditingValue captionFormatSelection945(TextEditingValue old,String tag){
  if(!const ['b','i','u','s'].contains(tag)||!old.selection.isValid||old.selection.isCollapsed||
     old.selection.end>old.text.length)return old;
  final a=old.selection.start,b=old.selection.end,open='<$tag>',close='</$tag>';
  final selected=old.text.substring(a,b);
  if(selected.startsWith(open)&&selected.endsWith(close)&&selected.length>=open.length+close.length){
    final unwrapped=selected.substring(open.length,selected.length-close.length);
    return TextEditingValue(text:old.text.replaceRange(a,b,unwrapped),selection:TextSelection(baseOffset:a,extentOffset:a+unwrapped.length));
  }
  if(a>=open.length&&b+close.length<=old.text.length&&old.text.substring(a-open.length,a)==open&&old.text.substring(b,b+close.length)==close){
    return TextEditingValue(text:old.text.replaceRange(a-open.length,b+close.length,selected),
      selection:TextSelection(baseOffset:a-open.length,extentOffset:b-open.length));
  }
  return TextEditingValue(text:old.text.replaceRange(a,b,'$open$selected$close'),
    selection:TextSelection(baseOffset:a+open.length,extentOffset:b+open.length));
}
