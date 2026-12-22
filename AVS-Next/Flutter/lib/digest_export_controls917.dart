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
         title:const Text('選んだダイジェストの範囲だけを書き出す'),
         value:available&&enabled,onChanged:available?(v)=>onChanged(v==true):null,
         subtitle:Text(available?'オフのときは通常どおり、再生ヘッドから末尾までを書き出します。':
           '使うには、タイムラインで書き出したいダイジェストのクリップを1つ選んでください。')),
       if(available)...[
         if(isolationCallback!=null||!isolationAvailable)...[
           CheckboxListTile(key:const ValueKey('digest-export-918-isolate'),
             contentPadding:EdgeInsets.zero,controlAffinity:ListTileControlAffinity.leading,
             title:const Text('ダイジェストだけを書き出す'),
             value:isolation,onChanged:isolationCallback!=null&&enabled&&(isolationAvailable||isolation)?
               (v)=>isolationCallback(v==true):null,
             subtitle:Text(!enabled?'この設定を使うには、先に上の範囲指定をオンにします。':
               'オフなら、指定した時間のタイムライン全体を書き出します。')),
           if(enabled&&!isolationAvailable)Text(
             isolation?'ダイジェストだけの書き出しができません。範囲を確認し直すか、この設定をオフにしてください。理由：$reason':
               'ダイジェストだけの書き出しができません。理由：$reason',
             key:const ValueKey('digest-export-918-isolation-reason')),
         ],
         Text(
           '開始：${formatDigestExportTime917(range.start,rate)}　終了：${formatDigestExportTime917(range.end,rate)}\n'
           '長さ：${formatDigestExportTime917(range.duration,rate)}',
           key:const ValueKey('digest-export-917-range')),
         if(!isolation)const Text('この時間帯に表示・再生されるタイムライン全体が対象です。ダイジェスト以外の素材も含まれます。',
           key:ValueKey('digest-export-917-composition')),
         if(isolation&&isolationAvailable)const Text('ダイジェストの映像・音声と、追加した冒頭ナレーション・文字起こしテロップ・章見出しが対象です。同じ時間に重なっていても、それ以外の映像・画像・音声は含めません。タイムライン上のマーカーは画面には表示されません。',
           key:ValueKey('digest-export-918-isolated-composition')),
       ],
     ]);
 }
}
