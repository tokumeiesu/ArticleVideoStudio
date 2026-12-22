part of 'mesh_editor.dart';

sealed class _Component850 {
  const _Component850();
  _Geometry849 asMesh()=>switch(this){
    _Mesh850(:final mesh)=>mesh,
    _=>throw const FormatException('Geometry Nodes: メッシュを接続してください。インスタンスは先に実体化できます。')
  };
  List<List<double>> asPoints(){
    final v=switch(this){
      _Points850(:final points)=>points,_Mesh850(:final mesh)=>mesh.v,
      _=>throw const FormatException('Geometry Nodes: ポイントまたはメッシュの頂点を接続してください。')
    };
    if(v.length>512)throw const FormatException('Geometry Nodes: ポイントは512個までです。');
    return v;
  }
  _Geometry849 realize(){
    final result=this;
    if(result is _Mesh850)return result.mesh;
    if(result is! _Instances850)throw const FormatException('Geometry Nodes: ポイントは「ポイントにインスタンス作成」に接続してください。');
    final points=result.points,p=result.prototype,n=points.length;
    if(n==0)throw const FormatException('Geometry Nodes: インスタンスがありません。密度かシードを変更してください。');
    if(n>512||n*p.v.length>MeshDocument.maxVertices||n*p.f.length>MeshDocument.maxFaces)throw const FormatException('Geometry Nodes: 実体化後のメッシュ上限を超えます。');
    final template=[for(final vertex in p.v)_basisPoint880(result.basis,vertex)];
    final v=<List<double>>[],f=<List<int>>[],slots=<int>[],uv=p.uv==null?null:<Offset>[];
    for(final q in points){
      final start=v.length;
      for(final r in template){v.add([q[0]+r[0],q[1]+r[1],q[2]+r[2]]);}
      f.addAll(p.f.map((face)=>face.map((i)=>i+start).toList()));
      slots.addAll(p.slots);uv?.addAll(p.uv!);
    }
    return _Geometry849(v,f,slots,uv);
  }
}
final class _Mesh850 extends _Component850{
  const _Mesh850(this.mesh);
  final _Geometry849 mesh;
}
final class _Points850 extends _Component850{
  const _Points850(this.points);
  final List<List<double>> points;
}
final class _Instances850 extends _Component850{
  const _Instances850(this.points,this.prototype,this.basis);
  final List<List<double>> points;
  final _Geometry849 prototype;
  final List<List<double>> basis;
}
List<List<double>> _transformPoints850(List<List<double>> v,List<double> rotation,List<double> scale,List<double> position){
  final r=rotation.map((x)=>x*math.pi/180).toList(),s=r.map(math.sin).toList(),c=r.map(math.cos).toList();
  return [for(final p in v)(){
    var x=p[0]*scale[0],y=p[1]*scale[1],z=p[2]*scale[2];
    (y,z)=(c[0]*y-s[0]*z,s[0]*y+c[0]*z);(x,z)=(c[1]*x+s[1]*z,-s[1]*x+c[1]*z);
    return [c[2]*x-s[2]*y+position[0],s[2]*x+c[2]*y+position[1],z+position[2]];
  }()];
}
_Points850 _distribute850(_Geometry849 geo,double density,int seed){
  var random=seed;
  double unit(){random=(random*1664525+1013904223)&0xffffffff;return random/4294967296;}
  final v=<List<double>>[];
  for(final f in geo.f){
    final a=geo.v[f[0]],b=geo.v[f[1]],c=geo.v[f[2]],normal=MeshDocument.normal(geo.v,f);
    final expected=math.sqrt(MeshDocument.dot(normal,normal))*.5*density,initial=expected.floor();
    final count=initial+(unit()<expected-initial?1:0);
    if(v.length+count>512)throw const FormatException('Geometry Nodes: ポイントは512個までです。');
    for(var i=0;i<count;i++){
      final u=math.sqrt(unit()),q=unit();
      v.add([for(var j=0;j<3;j++)(1-u)*a[j]+u*(1-q)*b[j]+u*q*c[j]]);
    }
  }
  return _Points850(v);
}

// Column-major affine basis. Keep it separate from instance origins and the shared prototype.
const _identity880=[[1.0,0.0,0.0],[0.0,1.0,0.0],[0.0,0.0,1.0]];
List<double> _basisPoint880(List<List<double>> a,List<double> p)=>
  [for(var d=0;d<3;d++)a[0][d]*p[0]+a[1][d]*p[1]+a[2][d]*p[2]];
List<double> _blenderPoint880(List<double> p)=>[p[0],p[2],-p[1]];
_Instances850 _translateInstances880(_Instances850 i,List<double> translation,bool local){
  return _Instances850(_offset879(i.points,local?_basisPoint880(i.basis,translation):translation),i.prototype,i.basis);
}
_Instances850 _scaleInstances880(_Instances850 i,List<double> s,List<double> c,bool local){
  final next=[for(var j=0;j<3;j++)[for(var d=0;d<3;d++)i.basis[j][d]*(local?s[j]:s[d])]];
  final shift=[for(var d=0;d<3;d++)c[d]*(1-s[d])];
  if(local)return _Instances850(_offset879(i.points,_basisPoint880(i.basis,shift)),i.prototype,next);
  final points=[for(final p in i.points)[for(var d=0;d<3;d++)s[d]*p[d]+shift[d]]];
  if(points.expand((p)=>p).any((p)=>!p.isFinite||p.abs()>12))throw const FormatException('インスタンス: 位置が範囲外です');
  return _Instances850(points,i.prototype,next);
}
