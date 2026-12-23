import 'avs_language822.dart';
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
  Widget row(String label,bool? ok)=>ListTile(dense:true,contentPadding:EdgeInsets.zero,title:Text(label),trailing:Text(ok==null?avsMessage822(context,'gui.ca061ef821c4b91c'):ok?avsMessage822(context,'gui.bc27327c68f499b1'):avsMessage822(context,'gui.f1444a0091831f72')));
  @override Widget build(BuildContext context)=>Card.filled(child:ExpansionTile(
    leading:const Icon(Icons.video_settings_outlined),title: Text(avsMessage822(context,'gui.849133181def2fdd')),
    childrenPadding:const EdgeInsets.all(12),children:[
      row('HEVC + AAC / Enhanced FLV',result?.hevcFlv),
      row('HEVC + AAC / Hybrid MP4',result?.hevcHybrid),
      row('AV1 + AAC / Hybrid MP4',result?.av1Hybrid),
       Text(avsMessage822(context,'gui.a76266c1c06ac4a1')),
      if(!liveFormatProbeSupported) Text(avsMessage822(context,'gui.7e5bdf702080dcda')),
      if(error!=null)Text(error!),
      FilledButton.tonalIcon(onPressed:busy||!liveFormatProbeSupported?null:run,icon:const Icon(Icons.fact_check_outlined),label:Text(busy?avsMessage822(context,'gui.f466feeeaf33010d'):avsMessage822(context,'gui.ae2b31b79e244dc4'))),
      if(busy)const LinearProgressIndicator(),
    ]));
}
