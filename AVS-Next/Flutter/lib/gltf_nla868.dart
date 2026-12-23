import 'avs_language822.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'gltf_action_bank867.dart';
import 'mesh_editor.dart';

const overlayKey868='action_nla868';
class ImportedNla868 {
  static List<Map<String,dynamic>> bones(Map action){
    final tracks=(action['bone'] as Map?)?['animation857'] as List? ?? [];
    final masks=action['bone_channels868'] as Map?;
    return [for(final raw in tracks.cast<Map>())
      if((masks==null?_moving(raw['keys'] as List):(masks['${raw['joint']}'] as int? ?? 0))!=0)
        {'joint':raw['joint'],'keys':raw['keys'],'mask':masks==null?_moving(raw['keys'] as List):masks['${raw['joint']}']}];
  }
  static int _moving(List keys){
    if(keys.length<2)return 0;
    bool changes(List? Function(Map) read){
      final ref=read(keys.first as Map);
      return keys.skip(1).any((row){
        final v=read(row as Map);
        if(v==null||ref==null)return v!=ref;
        return List.generate(3,(i)=>((v[i] as num)-(ref[i] as num)).abs()>1e-7).any((x)=>x);
      });
    }
    return (changes((x)=>x['rotation'] as List?)?1:0)
      |(changes((x)=>(x['trs858'] as Map?)?['location'] as List?)?2:0)
      |(changes((x)=>(x['trs858'] as Map?)?['scale'] as List?)?4:0);
  }
  static List<Map<String,dynamic>> shapes(Map action,List live){
    final source=action['shapes'] as List;
    if(source.length!=live.length)throw const FormatException('シェイプキー構成が一致しません');
    return [for(var i=0;i<source.length;i++)if((source[i]['animation853'] as List?)?.isNotEmpty==true)
      {'name':live[i]['name'],'keys':source[i]['animation853']}];
  }
  static (int,int)? span(Map action,List live){
    final ends=[...bones(action),...shapes(action,live)].expand((c)=>(c['keys'] as List)).map((k)=>k['us'] as int).toList()..sort();
    return ends.length<2||ends.first==ends.last?null:(ends.first,ends.last);
  }
  static Map<String,dynamic> prepare(Map raw,int index,int from,int to,int at,int weight,{int fadeIn=0,int fadeOut=0}){
    final bank=raw[actionBankKey867] as Map;
    final doc=MeshDocument.parse(raw);
    if(jsonEncode(GltfActionBank867.signature(doc))!=jsonEncode(bank['binding']))throw const FormatException('対象の骨格またはシェイプキーが変わっています');
    final action=(bank['actions'] as List)[index] as Map;
    final live=(raw['shape_keys852'] as List?)??[];
    final length=span(action,live);
    if(length==null||from<length.$1||to>length.$2||to<=from||at<0||at+to-from>86400000000||weight<0||weight>100||fadeIn<0||fadeOut<0||fadeIn>to-from||fadeOut>to-from)throw const FormatException('範囲または影響度が無効です');
    return {'index':index,'name':action['name'],'start_us':from,'end_us':to,'offset_us':at,
      'weight':weight,'fade_in_us':fadeIn,'fade_out_us':fadeOut,'bones':bones(action),'shapes':shapes(action,live)};
  }
}

class ImportedNlaDialog868 extends StatefulWidget {
  const ImportedNlaDialog868(this.raw,{super.key});
  final Map raw;
  @override State<ImportedNlaDialog868> createState()=>_ImportedNlaDialog868State();
}
class _ImportedNlaDialog868State extends State<ImportedNlaDialog868>{
  late final actions=(widget.raw[actionBankKey867] as Map)['actions'] as List;
  late final live=(widget.raw['shape_keys852'] as List?)??[];
  late final before=widget.raw[overlayKey868] as Map?;
  late final candidates=[for(var i=0;i<actions.length;i++)if(ImportedNla868.span(actions[i] as Map,live)!=null)i];
  late int? index=before?['index'] as int? ?? candidates.firstOrNull;
  final from=TextEditingController(),to=TextEditingController(),at=TextEditingController(),fadeIn=TextEditingController(),fadeOut=TextEditingController();
  late double weight=(before?['weight'] as int? ?? 100).toDouble();
  String? message;
  String s(int x)=>(x/1000000).toStringAsFixed(6);
  @override void initState(){super.initState();at.text=s((before?['offset_us'] as int?)??0);fadeIn.text=s((before?['fade_in_us'] as int?)??0);fadeOut.text=s((before?['fade_out_us'] as int?)??0);
    if(index!=null){final span=ImportedNla868.span(actions[index!] as Map,live);
      from.text=s((before?['start_us'] as int?)??span!.$1);to.text=s((before?['end_us'] as int?)??span!.$2);}
  }
  @override void dispose(){from.dispose();to.dispose();at.dispose();fadeIn.dispose();fadeOut.dispose();super.dispose();}
  int us(TextEditingController c){
    final d=double.tryParse(c.text);if(d==null||!d.isFinite||d<0||d>86400)throw const FormatException('時刻を秒で入力してください');
    return (d*1000000).round();
  }
  void save(){
    try{Navigator.pop(context,ImportedNla868.prepare(widget.raw,index!,us(from),us(to),us(at),weight.round(),fadeIn:us(fadeIn),fadeOut:us(fadeOut)));}
    on FormatException catch(e){setState(()=>message=e.message);}
  }
  @override Widget build(BuildContext context)=>AlertDialog(
    scrollable:true,title: Text(avsMessage822(context,'gui.b1efb2a55e522411')),
    content:SizedBox(width:400,child:Column(mainAxisSize:MainAxisSize.min,children:[
       Text(avsMessage822(context,'gui.bc97adc17915dc08')),
      DropdownButtonFormField<int>(initialValue:candidates.contains(index)?index:null,decoration: InputDecoration(labelText:avsMessage822(context,'gui.7d230679b4d4e61a')),items:[for(final i in candidates)DropdownMenuItem(value:i,child:Text(actions[i]['name'] as String))],
        onChanged:(i){if(i==null)return;final span=ImportedNla868.span(actions[i] as Map,live)!;setState((){index=i;from.text=s(span.$1);to.text=s(span.$2);message=null;});}),
      for(final row in [(from,'元範囲の開始（秒）'),(to,'元範囲の終了（秒）'),(at,'配置先の開始（秒）'),(fadeIn,'フェードイン（秒）'),(fadeOut,'フェードアウト（秒）')])
        TextField(controller:row.$1,decoration:InputDecoration(labelText:row.$2),keyboardType:const TextInputType.numberWithOptions(decimal:true)),
      Text(avsFormat822(context,'format.5e133a699a8da6c6',{'v1': (weight.round()).toString()})),
      Slider(value:weight,max:100,divisions:100,label:'${weight.round()}%',onChanged:(v)=>setState(()=>weight=v)),
      if(message!=null) Text(message!),
    ])),
    actions:[
      TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),
      FilledButton(onPressed:index==null?null:save,child: Text(avsMessage822(context,'gui.26f3161d96c7ddfc')))],
  );
}


List<Map<String,dynamic>> importedNlaStrips869(Object? raw)=>raw is Map
  ? [Map<String,dynamic>.from(raw)]
  : raw is List ? raw.map((s)=>Map<String,dynamic>.from(s as Map)).toList() : [];

class ImportedNlaStackDialog869 extends StatefulWidget {
  const ImportedNlaStackDialog869(this.raw,{super.key});
  final Map raw;
  @override State<ImportedNlaStackDialog869> createState()=>_ImportedNlaStackDialog869State();
}

class _ImportedNlaStackDialog869State extends State<ImportedNlaStackDialog869>{
  late final strips=importedNlaStrips869(widget.raw[overlayKey868]);
  String s(Object? us)=>(((us as int?)??0)/1000000).toStringAsFixed(3);
  int total(String field,List<Map<String,dynamic>> items)=>items.fold(0,(acc,item)=>
    acc+(item[field] as List).fold<int>(0,(count,t)=>count+(t['keys'] as List).length));
  String? problem;
  Future<void> edit([int? i])async{
    final raw={...widget.raw}..remove(overlayKey868);
    if(i!=null)raw[overlayKey868]=strips[i];
    final item=await showDialog<Map<String,dynamic>>(context:context,builder:(_)=>ImportedNlaDialog868(raw));
    if(!mounted||item==null)return;
    final next=[...strips];
    if(i==null){next.add(item);}else{next[i]=item;}
    if(next.length>8||total('bones',next)>8192||total('shapes',next)>16384){
      setState(()=>problem='ストリップ数またはキーの合計が上限を超えます');return;
    }
    setState((){strips..clear()..addAll(next);problem=null;});
  }
  void move(int from,int to)=>setState((){final row=strips.removeAt(from);strips.insert(to,row);});
  @override Widget build(BuildContext context)=>AlertDialog(scrollable:true,
    title: Text(avsMessage822(context,'gui.b1efb2a55e522411')),
    content:SizedBox(width:540,child:Column(mainAxisSize:MainAxisSize.min,children:[
       Text(avsMessage822(context,'gui.35d23dc97c19f1b7')),
      for(var i=0;i<strips.length;i++)Card(child:ListTile(
        title:Text('${i+1}. ${strips[i]['name']}'),
        subtitle:Text(avsFormat822(context,'format.be68d6d228f690b4',{'v1': (s(strips[i]['offset_us'])).toString(), 'v2': (strips[i]['weight']).toString(), 'v3': (s(strips[i]['fade_in_us'])).toString(), 'v4': (s(strips[i]['fade_out_us'])).toString()})),
        onTap:()=>edit(i),
        trailing:Wrap(children:[
          IconButton(tooltip:avsMessage822(context,'gui.5fbcf081f9f49a51'),onPressed:i>0?()=>move(i,i-1):null,icon:const Icon(Icons.arrow_upward)),
          IconButton(tooltip:avsMessage822(context,'gui.a0dfbaae598722b4'),onPressed:i+1<strips.length?()=>move(i,i+1):null,icon:const Icon(Icons.arrow_downward)),
          IconButton(tooltip:avsMessage822(context,'gui.e07a3c6bd562225b'),onPressed:()=>setState(()=>strips.removeAt(i)),icon:const Icon(Icons.delete_outline)),
        ]),
      )),
      OutlinedButton.icon(onPressed:strips.length<8?()=>edit():null,icon:const Icon(Icons.add),label: Text(avsMessage822(context,'gui.c72e8533e4071ed5'))),
      if(problem!=null)Text(problem!),
    ])),
    actions:[TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),
      FilledButton(onPressed:()=>Navigator.pop(context,strips),child: Text(avsMessage822(context,'gui.26f3161d96c7ddfc')))],
  );
}
