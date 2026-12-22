import 'dart:math' as math;
import 'puppet_document.dart';
import 'puppet_keys609.dart';

/// Mirror offsets (not base vertices). For Flip/Symmetrize, require a unique
/// exact local-X symmetric vertex pairing; arbitrary meshes need upstream's
/// spatial deformation transfer and are not approximated.
class PuppetMirror612 {
  static PuppetDocument apply(PuppetDocument doc,PuppetKey609 key,int part,String action){
    final b=key.binding(doc,part);if(b==null)throw const FormatException('登録済みキーが必要です');key.validateGrid(doc,b);if(b['isSet'][key.x][key.y]!=true)throw const FormatException('登録済みキーが必要です');
    final v=key.offsets(doc,part);if(action=='mirrorX'||action=='mirrorY')return key.write(doc,part,[for(var i=0;i<v.length;i++)if(i%2==(action=='mirrorX'?0:1))-v[i] else v[i]]);
    if(action!='flipDeform'&&action!='symmetrize')throw const FormatException('ミラー操作未対応');
    final xy=doc.parts[part].vertices,n=xy.length~/2;if(n>4096)throw const FormatException('対称頂点検査上限');
    final extent=xy.fold<double>(1,(a,b)=>math.max(a,b.abs()));final tolerance=math.max(1e-7,extent*1e-7);final pairs=<int>[];
    for(var i=0;i<n;i++){int? match;for(var j=0;j<n;j++){if((xy[i*2]+xy[j*2]).abs()<=tolerance&&(xy[i*2+1]-xy[j*2+1]).abs()<=tolerance){if(match!=null)throw const FormatException('対称頂点が一意ではありません');match=j;}}if(match==null)throw const FormatException('原点X=0に対称なメッシュのみ対応');pairs.add(match);}
    for(var i=0;i<n;i++){if(pairs[pairs[i]]!=i)throw const FormatException('対称頂点対応不正');}
    final flipped=<double>[for(final j in pairs)...[-v[j*2],v[j*2+1]]];
    return key.write(doc,part,action=='symmetrize'?List.generate(v.length,(i)=>(v[i]+flipped[i])/2):flipped);
  }
}
