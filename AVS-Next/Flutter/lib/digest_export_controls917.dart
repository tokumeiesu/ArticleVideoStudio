import 'avs_language822.dart';
import 'package:flutter/material.dart';
import 'digest_export_range917.dart';

String formatDigestExportTime917(int ticks,int ticksPerSecond){
 if(ticks<0||ticksPerSecond<=0)return '—';
 final whole=ticks~/ticksPerSecond;
 final ms=(ticks%ticksPerSecond)*1000~/ticksPerSecond;
 String pad(int v,int digits)=>v.toString().padLeft(digits,'0');
 return '${pad(whole~/3600,2)}:${pad(whole~/60%60,2)}:${pad(whole%60,2)}.${pad(ms,3)}';
}

class DigestExportRangeControl917 extends StatelessWidget {
 const DigestExportRangeControl917({super.key,required this.digest,required this.enabled,
   required this.onChanged,required this.rate,this.isolated=false,
   this.onIsolatedChanged,this.isolationError});

 final DigestExportRange917? digest;
 final bool enabled;
 final ValueChanged<bool> onChanged;
 final int rate;
 final bool isolated;
 final ValueChanged<bool>? onIsolatedChanged;
 final String? isolationError;

 @override Widget build(BuildContext context){
   final range=digest,available=range!=null&&rate>0&&range.start>=0&&range.end>range.start;
   final isolation=available&&enabled&&isolated;
   final isolationCallback=onIsolatedChanged,reason=isolationError?.trim();
   final isolationAvailable=reason==null||reason.isEmpty;
   return Column(crossAxisAlignment:CrossAxisAlignment.stretch,
     mainAxisSize:MainAxisSize.min,children:[
       CheckboxListTile(key:const ValueKey('digest-export-917-toggle'),
         contentPadding:EdgeInsets.zero,controlAffinity:ListTileControlAffinity.leading,
         title: Text(avsMessage822(context,'gui.60e4a7d9aa50a953')),
         value:available&&enabled,onChanged:available?(v)=>onChanged(v==true):null,
         subtitle:Text(available?avsMessage822(context,'gui.56f7c1655e975083'):
           avsMessage822(context,'gui.4d6e90efaca6762e'))),
       if(available)...[
         if(isolationCallback!=null||!isolationAvailable)...[
           CheckboxListTile(key:const ValueKey('digest-export-918-isolate'),
             contentPadding:EdgeInsets.zero,controlAffinity:ListTileControlAffinity.leading,
             title: Text(avsMessage822(context,'gui.3e880ff912d5c2eb')),
             value:isolation,onChanged:isolationCallback!=null&&enabled&&(isolationAvailable||isolation)?
               (v)=>isolationCallback(v==true):null,
             subtitle:Text(!enabled?avsMessage822(context,'gui.6e0a7644dd8e59e8'):
               avsMessage822(context,'gui.7124c9784d79d8de'))),
           if(enabled&&!isolationAvailable)Text(
             isolation?avsFormat822(context,'format.5b2c202b428636f2',{'v1': (reason).toString()}):
               avsFormat822(context,'format.6d9b774a550391ff',{'v1': (reason).toString()}),
             key:const ValueKey('digest-export-918-isolation-reason')),
         ],
         Text(
           avsFormat822(context,'digest.export.range',{'start':formatDigestExportTime917(range.start,rate),
             'end':formatDigestExportTime917(range.end,rate),'duration':formatDigestExportTime917(range.duration,rate)}),
           key:const ValueKey('digest-export-917-range')),
         if(!isolation) Text(avsMessage822(context,'gui.19f71dfd85322ddd'),
           key:ValueKey('digest-export-917-composition')),
         if(isolation&&isolationAvailable) Text(avsMessage822(context,'gui.f197820b623f41b1'),
           key:ValueKey('digest-export-918-isolated-composition')),
       ],
     ]);
 }
}
