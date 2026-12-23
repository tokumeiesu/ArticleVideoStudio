import 'avs_language822.dart';
import 'package:flutter/material.dart';
import 'core.dart';
import 'dock_services.dart';
import 'daw_instruments.dart' show reportDaw;

const _key='daw_lane_fx_v1';
const _frequencies=['80 Hz','250 Hz','1 kHz','4 kHz','12 kHz'];
String dawLaneFxLabel(Json lane){
 final legacy=lane['legacy'];final raw=legacy is Map?legacy[_key]:null;
 if(raw is! Map)return 'FX';
 if(raw['bypass']==true)return 'FX · OFF';
 final eq=raw['eq'];final active=eq is List&&eq.any((v)=>v is num&&v.abs()>.001)||(raw['compressor'] as num? ?? 0)>0||(raw['reverb'] as num? ?? 0)>0;
 return active?'FX · ON':'FX';
}
Future<void> editDawLaneFx(BuildContext context,DockServices s,Json lane)async{
 if(!s.writable||s.transport.running||lane['locked']==true)return;
 final revision=s.snapshot['revision'],id=lane['id'];
 final raw=(lane['legacy'] is Map?(lane['legacy'] as Map)[_key]:null) as Map? ?? const {};
 final eq=List<double>.generate(5,(i)=>((raw['eq'] as List?)?[i] as num? ?? 0).toDouble());
 var compressor=(raw['compressor'] as num? ?? 0).toDouble(),reverb=(raw['reverb'] as num? ?? 0).toDouble(),bypass=raw['bypass']==true;
 final settings=await showDialog<Json>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>AlertDialog(title:Text(avsFormat822(context,'format.c14f47c558d303b7',{'v1': (lane['name']).toString()})),content:SizedBox(width:420,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   Text(avsMessage822(context,'gui.5871f801cc9f539a')),
  SwitchListTile(contentPadding:EdgeInsets.zero,title: Text(avsMessage822(context,'gui.a88bcf1a79c88682')),value:bypass,onChanged:(v)=>refresh(()=>bypass=v)),
   Text(avsMessage822(context,'gui.226aed913a641b3c')),
  for(var i=0;i<5;i++)Row(children:[SizedBox(width:55,child:Text(_frequencies[i])),Expanded(child:Slider(min:-12,max:12,divisions:48,value:eq[i],onChanged:bypass?null:(v)=>refresh(()=>eq[i]=v))),SizedBox(width:56,child:Text('${eq[i].toStringAsFixed(1)} dB',textAlign:TextAlign.end))]),
  const Divider(),Text(avsFormat822(context,'format.571c501e7610011b',{'v1': ((compressor * 100).round()).toString()})),Slider(value:compressor,onChanged:bypass?null:(v)=>refresh(()=>compressor=v)),
  Text(avsFormat822(context,'format.ec596f539c876589',{'v1': ((reverb * 100).round()).toString()})),Slider(value:reverb,onChanged:bypass?null:(v)=>refresh(()=>reverb=v)),
  TextButton(onPressed:()=>refresh((){eq.fillRange(0,5,0.0);compressor=0;reverb=0;bypass=false;}),child: Text(avsMessage822(context,'gui.1a7caec234151169'))),
 ]))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,{'eq':eq,'compressor':compressor,'reverb':reverb,'bypass':bypass}),child: Text(avsMessage822(context,'gui.5e0e1efd1bae2265')))])));
 if(settings==null||!context.mounted)return;
 try{final latest=DockServices.of(context);if(!identical(latest.transport,s.transport)||latest.snapshot['revision']!=revision||latest.transport.running||!latest.writable)throw StateError('編集先または再生状態が変更されました');latest.execute({'op':'set_daw_lane_fx','id':id,'settings':settings,'expected_revision':revision});}catch(e){reportDaw(context,e);}
}
