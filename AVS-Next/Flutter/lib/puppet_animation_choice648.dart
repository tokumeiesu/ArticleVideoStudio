import 'avs_language822.dart';
import 'package:flutter/material.dart';
import 'core.dart';
import 'puppet_document.dart';
import 'puppet_timeline642.dart';

/// Absent = automatic (one animation only), empty = explicit rest, other = name.
/// No sentinel names can collide with real animation names.
class PuppetAnimationChoice648 {
  static String? choice(Json clip){final m=clip['legacy'];final v=m is Map?m['puppet_animation648']:null;return v as String?;}
  static String? resolve(List<String> names,String? choice){
    if(choice==null)return names.length==1&&names.single.isNotEmpty?names.single:null;
    if(choice.isEmpty)return null;
    if(!names.contains(choice))throw FormatException('アニメーションが見つかりません: $choice');
    return choice;
  }
  static PuppetAnimation642? animation(PuppetDocument doc,String? choice){final name=resolve(PuppetAnimation642.names(doc),choice);return name==null?null:PuppetAnimation642.read(doc,name);}
  static String label(String? choice)=>choice==null?'自動':choice.isEmpty?'Rest / 既定姿勢':choice;
}
class PuppetAnimationPicker648 extends StatelessWidget {
  const PuppetAnimationPicker648({super.key,required this.doc,required this.choice,this.onChanged});
  final PuppetDocument doc;final String? choice;final ValueChanged<String?>? onChanged;
  @override Widget build(BuildContext context){
    final names=PuppetAnimation642.names(doc).where((n)=>n.isNotEmpty).toList();
    if(choice!=null&&choice!.isNotEmpty&&!names.contains(choice))names.add(choice!);
    final options=<String?>[null,'',...names];
    return DropdownButton<int>(isExpanded:true,value:options.indexOf(choice),items:[for(var i=0;i<options.length;i++)DropdownMenuItem(value:i,child:Text(avsText822(context,PuppetAnimationChoice648.label(options[i])),overflow:TextOverflow.ellipsis))],onChanged:onChanged==null?null:(i){if(i==null)return;try{PuppetAnimationChoice648.animation(doc,options[i]);onChanged!(options[i]);}catch(e){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}});
  }
}
