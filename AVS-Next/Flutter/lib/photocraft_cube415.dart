import 'avs_language822.dart';
// Embedded RGB8 .cube files, red varies fastest. No external path dependency.
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:file_selector/file_selector.dart';

const cubeMaxSize415=33;
const cubeMaxFile415=4*1024*1024;
bool validCube415(int size,String hex)=>size>=2&&size<=cubeMaxSize415&&hex.length==size*size*size*6&&!RegExp(r'[^0-9a-f]').hasMatch(hex);
class CubeSettings415 {
 const CubeSettings415(this.size,this.linear,this.hex);
 final int size;final bool linear;final String hex;
}
// Reject unsupported formats/domains instead of changing their meaning silently.
CubeSettings415 parseCube415(String text,{bool linear=false}){
 if(text.length>cubeMaxFile415)throw const FormatException('LUTファイルが大きすぎます');
 int? size;var count=0;final out=StringBuffer();final seen=<String>{};
 for(final raw in text.replaceFirst('\ufeff','').split(RegExp(r'\r?\n'))){
  final line=raw.split('#').first.trim();if(line.isEmpty)continue;
  final fields=line.split(RegExp(r'\s+'));final key=fields.first;
  if(key=='TITLE'){if(count!=0||!seen.add(key))throw const FormatException('不正なTITLE');continue;}
  if(key=='LUT_3D_SIZE'){
   final n=fields.length==2?int.tryParse(fields[1]):null;
   if(n==null||n<2||n>cubeMaxSize415||size!=null||count!=0)throw const FormatException('LUT_3D_SIZE は2〜33のみ対応');size=n;continue;
  }
  if(key=='DOMAIN_MIN'||key=='DOMAIN_MAX'||key=='LUT_3D_INPUT_RANGE'){
   if(count!=0||!seen.add(key))throw const FormatException('重複または不正な入力範囲');
   final expected=key=='DOMAIN_MIN'?[0,0,0]:key=='DOMAIN_MAX'?[1,1,1]:[0,1];
   if(fields.length!=expected.length+1||List.generate(expected.length,(i)=>double.tryParse(fields[i+1])==expected[i]).contains(false))throw const FormatException('入力範囲0〜1のみ対応');continue;
  }
  if(size==null||fields.length!=3||count>=size*size*size)throw const FormatException('3D LUTの行数または形式が不正です');
  for(final f in fields){final v=double.tryParse(f);if(v==null||!v.isFinite||v<0||v>1)throw const FormatException('RGB出力値0〜1のみ対応');out.write((v*255).round().toRadixString(16).padLeft(2,'0'));}count++;
 }
 if(size==null||count!=size*size*size)throw const FormatException('3D LUTのデータが不足しています');
 return CubeSettings415(size,linear,out.toString());
}
// Flatten blue slices into a texture atlas. Nearest center reads in shader.
ui.Image cubeAtlas415(int n,String hex){
 if(!validCube415(n,hex))throw const FormatException('invalid cube');
 final recorder=ui.PictureRecorder(),paint=Paint()..isAntiAlias=false;final canvas=ui.Canvas(recorder);
 for(var i=0;i<n*n*n;i++){
  final rgb=int.parse(hex.substring(i*6,i*6+6),radix:16);
  paint.color=Color(0xff000000|rgb);
  canvas.drawRect(Rect.fromLTWH((i%(n*n)).toDouble(),(i~/(n*n)).toDouble(),1,1),paint);
 }
 final picture=recorder.endRecording();try{return picture.toImageSync(n*n,n);}finally{picture.dispose();}
}
class CubeDialog415 extends StatefulWidget {
 const CubeDialog415({super.key,this.initial,this.onPreview});final CubeSettings415? initial;final ValueChanged<CubeSettings415>? onPreview;
 @override State<CubeDialog415> createState()=>_CubeDialog415State();
}
class _CubeDialog415State extends State<CubeDialog415>{
 late CubeSettings415? value=widget.initial;late bool linear=value?.linear??false;
 bool busy=false;String? error,name;
 Future<void> choose()async{
  setState((){busy=true;error=null;});
  try{
   final f=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'3D LUT (.cube)',extensions:['cube'],uniformTypeIdentifiers:['public.data'])]);if(f==null||!mounted)return;
   if(await f.length()>cubeMaxFile415)throw const FormatException('最大4 MiB');
   final parsed=parseCube415(await f.readAsString(),linear:linear);
   if(mounted)setState((){value=parsed;name=f.name;});
  }catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>busy=false);}
 }
 @override Widget build(BuildContext context){
 if(widget.onPreview!=null&&value!=null&&!busy){final draft=CubeSettings415(value!.size,linear,value!.hex);WidgetsBinding.instance.addPostFrameCallback((_){if(mounted)widget.onPreview?.call(draft);});}
 return AlertDialog(title: Text(avsMessage822(context,'gui.6326c7534da8b45f')),content:SizedBox(width:380,child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
  if(widget.onPreview!=null) Text(avsMessage822(context,'gui.2bee04025c356ce8')),
   Text(avsMessage822(context,'gui.67c62b891e0e9edb')),
  OutlinedButton.icon(onPressed:busy?null:choose,icon:const Icon(Icons.folder_open),label:Text(name??(value==null?avsMessage822(context,'gui.73d81df76b9c5f41'):avsMessage822(context,'gui.4bbb03ca389ab1bf')))),
  if(value!=null)Text(avsFormat822(context,'format.52991c72fa40d729',{'v1': (value!.size).toString(), 'v2': (value!.size).toString(), 'v3': (value!.size).toString()})),
  if(busy)const LinearProgressIndicator(),if(error!=null)Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
  const SizedBox(height:8), Text(avsMessage822(context,'gui.311159483215a922')),
  RadioListTile<bool>(value:false,groupValue:linear,onChanged:busy?null:(v)=>setState(()=>linear=v??false),title: Text(avsMessage822(context,'gui.ad6eff86d0d7dea3'))),
  RadioListTile<bool>(value:true,groupValue:linear,onChanged:busy?null:(v)=>setState(()=>linear=v??true),title: Text(avsMessage822(context,'gui.872d416a903429e5'))),
   Text(avsMessage822(context,'gui.908b85c723ad34e1')),
 ])),actions:[TextButton(onPressed:busy?null:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),FilledButton(onPressed:busy||value==null?null:()=>Navigator.pop(context,CubeSettings415(value!.size,linear,value!.hex)),child:const Text('OK'))]);}
}
