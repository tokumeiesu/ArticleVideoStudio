import 'avs_language822.dart';
import 'package:flutter/material.dart';
import 'core.dart';
import 'dock_services.dart';
import 'daw_instruments.dart' show reportDaw;

// StudioDawBus379 / WorkspaceWindow.DawBus367, using the shared project journal.
Json _busEntry(Map raw){
 final result=Map<String,dynamic>.from(raw);
 final fx=raw['fx'];if(fx is Map){result['fx']={...Map<String,dynamic>.from(fx),'eq':List<num>.from(fx['eq'] as List)};}
 return result;
}
Json dawBusDraft(Json project){
 final raw=project['daw_bus'] as Map? ?? const {};
 return {'groups':[for(final g in (raw['groups'] as List? ?? const []))_busEntry(g as Map)],'returns':[for(final r in (raw['returns'] as List? ?? const []))_busEntry(r as Map)],'routes':{for(final e in (raw['routes'] as Map? ?? const {}).entries)e.key.toString():{'output':e.value['output'],'sends':List<num>.from(e.value['sends'] as List)}}};
}
String busLabel(int id)=>id==0?'MAIN':'BUS $id';
Widget _output(int value,int count,ValueChanged<int> changed)=>DropdownButton<int>(isExpanded:true,value:value,items:[for(var i=0;i<=count;i++)DropdownMenuItem(value:i,child:Text(busLabel(i)))],onChanged:(v){if(v!=null)changed(v);});
Widget _level(String label,double value,double max,ValueChanged<double> changed)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('$label ${(value*100).round()}%'),Slider(value:value,max:max,onChanged:changed)]);
// Reuse the same five EQ bands and insert parameters as the lane editor.
Widget _busFx(BuildContext context,Map entry,StateSetter refresh){
 final fx=entry['fx'] as Map?;
 final eq=List<double>.generate(5,(i)=>((fx?['eq'] as List?)?[i] as num? ?? 0).toDouble());
 final comp=(fx?['compressor'] as num? ?? 0).toDouble(),rev=(fx?['reverb'] as num? ?? 0).toDouble(),bypass=fx?['bypass']==true;
 void update({List<double>? bands,double? compressor,double? reverb,bool? off})=>refresh(()=>entry['fx']={'eq':bands??eq,'compressor':compressor??comp,'reverb':reverb??rev,'bypass':off??bypass});
 final label=avsText822(context,'内蔵FX','Built-in effects');
 final state=bypass?' · OFF':eq.any((v)=>v.abs()>.001)||comp>0||rev>0?' · ON':'';
 return ExpansionTile(tilePadding:EdgeInsets.zero,title:Text(label+state),children:[
  SwitchListTile(contentPadding:EdgeInsets.zero,title:Text(avsText822(context,'バイパス','Bypass')),value:bypass,onChanged:(v)=>update(off:v)),
  for(var i=0;i<5;i++)Row(children:[SizedBox(width:58,child:Text(const ['80 Hz','250 Hz','1 kHz','4 kHz','12 kHz'][i])),Expanded(child:Slider(min:-12,max:12,divisions:48,value:eq[i],onChanged:bypass?null:(v){final bands=List<double>.of(eq);bands[i]=v;update(bands:bands);})),SizedBox(width:62,child:Text('${eq[i].toStringAsFixed(1)} dB'))]),
  Text(avsText822(context,'コンプレッサー ${(comp*100).round()}%','Compressor ${(comp*100).round()}%')),Slider(value:comp,onChanged:bypass?null:(v)=>update(compressor:v)),Text(avsText822(context,'リバーブ ${(rev*100).round()}%','Reverb ${(rev*100).round()}%')),Slider(value:rev,onChanged:bypass?null:(v)=>update(reverb:v)),
  TextButton(onPressed:()=>refresh(()=>entry.remove('fx')),child:Text(avsText822(context,'初期化','Reset'))),
 ]);
}
Future<void> editDawBuses(BuildContext context,DockServices s)async{
 if(!s.writable||s.transport.running)return;
 final revision=s.snapshot['revision'];
 final draft=dawBusDraft(s.project),groups=draft['groups'] as List,returns=draft['returns'] as List,routes=draft['routes'] as Map;
 String? error;
 final result=await showDialog<Json>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh){
  bool cycleFree(){for(var i=0;i<groups.length;i++){var at=i+1;final seen=<int>{};while(at!=0){if(at>groups.length||at<0||!seen.add(at))return false;at=groups[at-1]['output'] as int;}}return true;}
  bool groupUsed(int n)=>groups.any((g)=>g['output']==n)||returns.any((r)=>r['output']==n)||routes.values.any((r)=>r['output']==n);
  bool returnUsed(int index)=>routes.values.any((r){final sends=r['sends'] as List;return sends.length>index&&(sends[index] as num)!=0;});
  return AlertDialog(title: Text(avsMessage822(context,'gui.60c08d79613ba5b9')),content:SizedBox(width:480,child:SingleChildScrollView(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,mainAxisSize:MainAxisSize.min,children:[
    Text(avsMessage822(context,'gui.ea2d843c571f20b4')),
   for(var i=0;i<groups.length;i++)Card(child:Padding(padding:const EdgeInsets.all(8),child:Column(children:[Text('BUS ${i+1}'),_level(avsText822(ctx,'音量','Volume'),(groups[i]['gain'] as num).toDouble(),2,(v)=>refresh(()=>groups[i]['gain']=v)),_output(groups[i]['output'] as int,groups.length,(v)=>refresh((){groups[i]['output']=v;error=cycleFree()?null:avsText822(ctx,'循環するバス接続はできません','Circular bus routing is not allowed');})),_busFx(ctx,groups[i] as Map,refresh)]))),
   Wrap(children:[TextButton.icon(onPressed:groups.length>=32?null:()=>refresh(()=>groups.add({'gain':1.0,'output':0})),icon:const Icon(Icons.add),label: Text(avsMessage822(context,'gui.0a658897bedc9f01'))),TextButton(onPressed:groups.isEmpty||groupUsed(groups.length)?null:()=>refresh(()=>groups.removeLast()),child: Text(avsMessage822(context,'gui.8f832bbe361ac502')))]),
   const Divider(),
   for(var i=0;i<returns.length;i++)Card(child:Padding(padding:const EdgeInsets.all(8),child:Column(children:[Text('RETURN ${i+1}'),_level(avsText822(ctx,'音量','Volume'),(returns[i]['gain'] as num).toDouble(),2,(v)=>refresh(()=>returns[i]['gain']=v)),for(final k in ['a','b'])... [Text(avsFormat822(context,'format.f035fc1c418be2c5',{'v1': (k.toUpperCase()).toString(), 'v2': (returns[i][k]).toString()})),Slider(value:(returns[i][k] as num).toDouble(),min:1,max:500,divisions:499,onChanged:(v)=>refresh(()=>returns[i][k]=v.round()))],_output(returns[i]['output'] as int,groups.length,(v)=>refresh(()=>returns[i]['output']=v)),_busFx(ctx,returns[i] as Map,refresh)]))),
   Wrap(children:[TextButton.icon(onPressed:returns.length>=32?null:()=>refresh(()=>returns.add({'gain':1.0,'a':41,'b':73,'output':0})),icon:const Icon(Icons.add),label: Text(avsMessage822(context,'gui.60552d8a5a854c2b'))),TextButton(onPressed:returns.isEmpty||returnUsed(returns.length-1)?null:()=>refresh((){returns.removeLast();for(final r in routes.values){final sends=r['sends'] as List;if(sends.length>returns.length)sends.removeLast();}}),child: Text(avsMessage822(context,'gui.3a813754e66e72a9')))]),
   if(error!=null)Text(error!,style:TextStyle(color:Theme.of(ctx).colorScheme.error)),
  ]))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:cycleFree()?()=>Navigator.pop(ctx,draft):null,child: Text(avsMessage822(context,'gui.5e0e1efd1bae2265')))]);
 }));
 if(result==null||!context.mounted)return;
 try{final latest=DockServices.of(context);if(!identical(latest.transport,s.transport)||latest.snapshot['revision']!=revision||latest.transport.running||!latest.writable)throw StateError('編集先または再生状態が変更されました');latest.execute({'op':'set_daw_bus','settings':result,'expected_revision':revision});}catch(e){reportDaw(context,e);}
}
Future<void> editDawLaneRoute(BuildContext context,DockServices s,Json lane)async{
 final draft=dawBusDraft(s.project),groups=draft['groups'] as List,returns=draft['returns'] as List;
 final raw=(draft['routes'] as Map)[lane['id']] as Map? ?? const {};
 var output=(raw['output'] as int?)??0;final existing=raw['sends'] as List? ?? const [];
 final sends=List<double>.generate(returns.length,(i)=>i<existing.length?(existing[i] as num).toDouble():0.0);
 final result=await showDialog<Json>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>AlertDialog(title:Text(avsFormat822(context,'format.d5d979455271ad20',{'v1': (lane['name']).toString()})),content:SizedBox(width:350,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[ Text(avsMessage822(context,'gui.9b910cef879609d2')),_output(output,groups.length,(v)=>refresh(()=>output=v)),for(var i=0;i<sends.length;i++)_level(avsText822(ctx,'RETURN ${i+1} センド','RETURN ${i+1} send'),sends[i],1,(v)=>refresh(()=>sends[i]=v)),if(returns.isEmpty) Text(avsMessage822(context,'gui.c0247848b7fde736'))]))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,{'output':output,'sends':sends}),child: Text(avsMessage822(context,'gui.5e0e1efd1bae2265')))])));
 if(result==null||!context.mounted)return;
 try{s.execute({'op':'set_daw_lane_route','id':lane['id'],'route':result,'expected_revision':s.snapshot['revision']});}catch(e){reportDaw(context,e);}
}
