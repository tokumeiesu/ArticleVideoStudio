import 'core.dart';
import 'puppet_document.dart';
import 'puppet_keys609.dart';
import 'puppet_pose606.dart';

/// Explicit linear fill of bounded gaps. Does not extrapolate or overwrite
/// authored keys, and is not a substitute for nijilive's full sparse solver.
class PuppetKeyTools611 {
  static PuppetDocument fill(PuppetDocument doc,PuppetKey609 key,int part){
    final b=key.binding(doc,part);if(b==null)throw const FormatException('変形キーがありません');
    key.validateGrid(doc,b);if(!const {null,'Linear','linear'}.contains(b['interpolate_mode']))throw const FormatException('線形バインディングのみ補完できます');
    final (nx,ny)=key.dimensions(doc);final n=PuppetKey609.coordinateCount(doc.parts[part]);
    if(nx*ny*n>1000000)throw const FormatException('キー容量上限');
    final grid=List.generate(nx,(x)=>List<List<double>?>.generate(ny,(y)=>b['isSet'][x][y]==true?PuppetKey609(key.parameter,x,y).offsets(doc,part):null));
    final p=doc.parameters[key.parameter],ax=PuppetAxis606.read(p,0).points,ay=p['is_vec2']==true?PuppetAxis606.read(p,1).points:<double>[0];
    List<double>? line(List<double> axis,int at,List<double>? Function(int) get){
      var lo=at-1,hi=at+1;while(lo>=0&&get(lo)==null){lo--;}while(hi<axis.length&&get(hi)==null){hi++;}
      if(lo<0||hi>=axis.length)return null;final a=get(lo)!,c=get(hi)!,t=(axis[at]-axis[lo])/(axis[hi]-axis[lo]);return List.generate(n,(i)=>a[i]+(c[i]-a[i])*t);
    }
    // Work in simultaneous rounds: x/y candidates are averaged if both exist.
    final added=<(int,int),List<double>>{};var rounds=0;
    while(true){if(++rounds>32)throw const FormatException('キー補完の反復上限');final next=<(int,int),List<double>>{};
      for(var x=0;x<nx;x++){for(var y=0;y<ny;y++){if(grid[x][y]!=null)continue;final a=line(ax,x,(i)=>grid[i][y]),c=line(ay,y,(i)=>grid[x][i]);if(a!=null&&c!=null){next[(x,y)]=List.generate(n,(i)=>(a[i]+c[i])/2);}else if(a!=null||c!=null){next[(x,y)]=(a??c)!;}}}
      if(next.isEmpty)break;for(final e in next.entries){grid[e.key.$1][e.key.$2]=e.value;}added.addAll(next);
    }
    if(added.isEmpty)return doc;
    return doc.editRoot((root){final bs=(root['param'] as List)[key.parameter]['bindings'] as List;final dest=bs.whereType<Json>().firstWhere((v)=>v['node']==b['node']&&v['param_name']=='deform');for(final e in added.entries){final (x,y)=e.key;final v=e.value;final pairs=[for(var i=0;i<v.length;i+=2)[v[i],v[i+1]]];final old=dest['values'][x][y];dest['values'][x][y]=old is Map?{...old,'vertexOffsets':pairs}:pairs;dest['isSet'][x][y]=true;}});
  }
  static PuppetDocument interpolation(PuppetDocument doc,PuppetKey609 key,int part,String mode){
    if(!const {'Nearest','Linear','Cubic','Step'}.contains(mode))throw const FormatException('補間モード未対応');final b=key.binding(doc,part);if(b==null)throw const FormatException('変形キーがありません');key.validateGrid(doc,b);
    return doc.editRoot((root){final bs=(root['param'] as List)[key.parameter]['bindings'] as List;bs.whereType<Json>().firstWhere((v)=>v['node']==b['node']&&v['param_name']=='deform')['interpolate_mode']=mode;});
  }
  static PuppetDocument invert(PuppetDocument doc,PuppetKey609 key,int part){final b=key.binding(doc,part);if(b==null||b['isSet'][key.x][key.y]!=true)throw const FormatException('登録済みキーを選択してください');return key.write(doc,part,key.offsets(doc,part).map((v)=>-v).toList());}
}
