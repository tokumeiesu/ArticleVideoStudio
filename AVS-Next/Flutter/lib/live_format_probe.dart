import 'package:flutter/material.dart';
import 'platform/encoder_probe.dart';

/// Common UI: explicitly distinguish local codec/container probes from a live session.
class LiveFormatProbePanel extends StatefulWidget {
  const LiveFormatProbePanel({super.key});
  @override State<LiveFormatProbePanel> createState()=>_LiveFormatProbePanelState();
}
class _LiveFormatProbePanelState extends State<LiveFormatProbePanel>{
  bool busy=false;
  LiveFormatProbeResult? result;
  String? error;
  Future<void> run()async{
    if(busy)return;
    setState((){busy=true;result=null;error=null;});
    try{final value=await probeLiveFormats();if(mounted)setState(()=>result=value);}
    catch(_){if(mounted)setState(()=>error='ローカルFFmpeg検査を実行できません。環境導入状態を確認してください。');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Widget row(String label,bool? ok)=>ListTile(dense:true,contentPadding:EdgeInsets.zero,title:Text(label),trailing:Text(ok==null?'未検査':ok?'通過':'非対応 / 失敗'));
  @override Widget build(BuildContext context)=>Card.filled(child:ExpansionTile(
    leading:const Icon(Icons.video_settings_outlined),title:const Text('配信・録画形式の検査'),
    childrenPadding:const EdgeInsets.all(12),children:[
      row('HEVC + AAC / Enhanced FLV',result?.hevcFlv),
      row('HEVC + AAC / Hybrid MP4',result?.hevcHybrid),
      row('AV1 + AAC / Hybrid MP4',result?.av1Hybrid),
      const Text('テスト映像と無音だけをローカルで生成・復号します。配信・録画は開始しません。ソフトウェアエンコーダーの検査で、GPU・実配信・キャプチャーの動作保証ではありません。'),
      if(!liveFormatProbeSupported)const Text('このOSのネイティブ形式検査は未接続です。'),
      if(error!=null)Text(error!),
      FilledButton.tonalIcon(onPressed:busy||!liveFormatProbeSupported?null:run,icon:const Icon(Icons.fact_check_outlined),label:Text(busy?'検査中':'ローカル形式検査')),
      if(busy)const LinearProgressIndicator(),
    ]));
}
