import 'puppet_key_sample685.dart';
import 'puppet_path_nested671.dart';
import 'puppet_path614.dart';
import 'puppet_grid_deformer612.dart';
import 'core.dart';
import 'puppet_document.dart';
import 'puppet_pose606.dart';

/// INP1/Niji key editor. A key stores offsets, not absolute mesh positions.
/// Unknown fields and unrelated bindings stay untouched.
class PuppetKey609 {
  const PuppetKey609(this.parameter,this.x,this.y);
  final int parameter,x,y;
  static PuppetKey609 nearest(PuppetDocument doc,int p,(double,double) pos){
    final param=doc.parameters[p],ax=PuppetAxis606.read(param,0),ay=param['is_vec2']==true?PuppetAxis606.read(param,1):null;
    int closest(List<double> a,double v){var k=0;for(var i=1;i<a.length;i++){if((a[i]-v).abs()<(a[k]-v).abs())k=i;}return k;}
    return PuppetKey609(p,closest(ax.points,pos.$1),ay==null?0:closest(ay.points,pos.$2));
  }
  (double,double) position(PuppetDocument doc){final p=doc.parameters[parameter];return (PuppetAxis606.read(p,0).points[x],p['is_vec2']==true?PuppetAxis606.read(p,1).points[y]:0.0);}
  (int,int) dimensions(PuppetDocument doc){final p=doc.parameters[parameter];return (PuppetAxis606.read(p,0).points.length,p['is_vec2']==true?PuppetAxis606.read(p,1).points.length:1);}
  Json? binding(PuppetDocument doc,int part){final id=doc.parts[part].raw['uuid'];if(id is! int||doc.parts.where((p)=>p.raw['uuid']==id).length!=1)throw const FormatException('ノードUUID不正');final bs=doc.parameters[parameter]['bindings'];if(bs==null)return null;if(bs is! List)throw const FormatException('binding list');final matches=bs.whereType<Json>().where((b)=>b['node']==id&&b['param_name']=='deform').toList();if(matches.length>1)throw const FormatException('変形バインディング重複');return matches.isEmpty?null:matches.single;}
  void validateGrid(PuppetDocument doc,Json b){final (nx,ny)=dimensions(doc);final values=b['values'],defined=b['isSet'];if(values is! List||defined is! List||values.length!=nx||defined.length!=nx)throw const FormatException('binding grid');for(var i=0;i<nx;i++){if(values[i] is! List||defined[i] is! List||values[i].length!=ny||defined[i].length!=ny|| (defined[i] as List).any((v)=>v is! bool))throw const FormatException('binding grid');}}
  static int coordinateCount(PuppetPart p)=>p.raw['type']=='GridDeformer'?PuppetGridDeformer612.read(p).coordinateCount:p.raw['type']=='PathDeformer'?PuppetPath614.read(p).coordinateCount:p.vertices.length;
  List<double> offsets(PuppetDocument doc,int part){final n=coordinateCount(doc.parts[part]);final b=binding(doc,part);if(b==null)return List.filled(n,0.0);validateGrid(doc,b);if(b['isSet'][x][y]!=true)return List.filled(n,0.0);final val=b['values'][x][y];final v=puppetNumbers(val is Map?val['vertexOffsets']:val);if(v.length!=n)throw const FormatException('vertex key size');return v;}
  /// Effective value at an unset point; editing this value authors only that point.
  List<double> resolvedOffsets685(PuppetDocument doc,int part){
    final b=binding(doc,part);if(b==null)return offsets(doc,part);
    validateGrid(doc,b);if(b['isSet'][x][y]==true)return offsets(doc,part);
    final p=doc.parameters[parameter],xs=PuppetAxis606.read(p,0).points,ys=p['is_vec2']==true?PuppetAxis606.read(p,1).points:<double>[0];
    return PuppetKeySample685.read(xs,ys,b,coordinateCount(doc.parts[part]),(v)=>puppetNumbers(v is Map?v['vertexOffsets']:v)).sample((x,x,0.0),(y,y,0.0));
  }
  PuppetDocument moveResolved685(PuppetDocument doc,int part,int vertex,double dx,double dy){
    final v=resolvedOffsets685(doc,part);if(vertex<0||vertex>=v.length~/2)throw const FormatException('vertex index');
    v[vertex*2]+=dx;v[vertex*2+1]+=dy;return write(doc,part,v);
  }
  PuppetDocument write(PuppetDocument doc,int part,List<double> offsets,{bool unset=false}){
    final p=doc.parts[part],n=coordinateCount(p);final (nx,ny)=dimensions(doc);if((p.mesh==null&&!const {'GridDeformer','PathDeformer'}.contains(p.raw['type']))||n!=offsets.length||offsets.any((v)=>!v.isFinite||v.abs()>1e9)||x<0||y<0||x>=nx||y>=ny||nx*ny*n>1000000)throw const FormatException('変形キー範囲・容量不正');
    if(p.raw['type']=='PathDeformer'&&p.raw['dynamic_deformation']==true&&!PuppetPath614.directDynamicScope689(doc,part)&&!PuppetPathNested671.mixedScope708(doc,part))throw const FormatException('Dynamic Path編集範囲未対応');
    if(p.raw['type']=='GridDeformer'&&(!PuppetGridDeformer612.editableScope631(doc,part)))throw const FormatException('拡張Grid編集未対応');
    if(p.raw['type']=='PathDeformer'&&(PuppetPathNested671.root(doc,part)!=part||doc.parts.any((n)=>n.parent==part&&n.raw['type']=='PathDeformer'))&&!PuppetPathNested671.scope(doc,part)&&!PuppetPathNested671.mixedScope708(doc,part))throw const FormatException('拡張Path編集未対応');
    final previous=binding(doc,part);if(previous!=null)validateGrid(doc,previous);if(unset&&previous==null)return doc;
    List<List<double>> pairs(List<double> v)=>[for(var i=0;i<v.length;i+=2)[v[i],v[i+1]]];
    final zero=List<double>.filled(n,0.0);
    return doc.editRoot((root){final param=(root['param'] as List)[parameter] as Json;final bs=param['bindings'] as List? ?? <dynamic>[];param['bindings']=bs;
      final b=previous==null?<String,dynamic>{'node':p.raw['uuid'],'param_name':'deform','interpolate_mode':'Linear','isSet':List.generate(nx,(_)=>List.filled(ny,false)),'values':List.generate(nx,(_)=>List.generate(ny,(_)=>pairs(zero)))}:bs.whereType<Json>().firstWhere((b)=>b['node']==p.raw['uuid']&&b['param_name']=='deform');
      if(previous==null)bs.add(b);
      final old=b['values'][x][y];final value=pairs(unset?zero:offsets);
      // Preserve any extra properties in object-form legacy offsets.
      b['values'][x][y]=old is Map?{...old,'vertexOffsets':value}:value;
      b['isSet'][x][y]=!unset;
    });
  }
  PuppetDocument move(PuppetDocument doc,int part,int vertex,double dx,double dy){final v=offsets(doc,part);if(vertex<0||vertex>=v.length~/2)throw const FormatException('vertex index');v[vertex*2]+=dx;v[vertex*2+1]+=dy;return write(doc,part,v);}
}
