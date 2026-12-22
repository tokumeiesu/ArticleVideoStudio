part of 'mesh_editor.dart';

/// Bounded software approximation for the editor's render preview only.
/// The final compositor uses a per-pixel 512-square GPU depth map.
class MeshShadowPreview {
  static const size=256;
  final Float64List depth;
  final List<List<double>> basis;
  MeshShadowPreview._(this.depth,this.basis);
  static double dot(List<double> a,List<double> b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2];
  static List<double> cross(List<double> a,List<double> b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]];
  static List<double> unit(List<double> a){final l=math.sqrt(dot(a,a));return a.map((x)=>x/l).toList();}
  List<double> project(List<double> p)=>[(.5+dot(basis[0],p)/24)*size,(.5-dot(basis[1],p)/24)*size,dot(basis[2],p)];
  static double edge(List<double> a,List<double> b,double x,double y)=>(b[0]-a[0])*(y-a[1])-(b[1]-a[1])*(x-a[0]);
  static MeshShadowPreview build(MeshDocument doc,List<List<double>> vertices,MeshRenderSettings r){
    final l=unit(r.light),up=l[1].abs()>.99?<double>[1,0,0]:<double>[0,1,0];
    final x=unit(cross(up,l)),y=cross(l,x);
    final result=MeshShadowPreview._(Float64List(size*size)..fillRange(0,size*size,double.negativeInfinity),[x,y,l]);
    final projected=vertices.map(result.project).toList();
    for(var i=0;i<doc.faces.length;i++){
      final settings=doc.materialAt(i)?.apply(r)??r,graph=doc.graphAtSlot(doc.slotAt(i));
      if(settings.opacity<1||(settings.pbr&&!settings.unlit&&graph?.live==true&&graph!.spatialOpacity))continue;
      final f=doc.faces[i],a=projected[f[0]],b=projected[f[1]],c=projected[f[2]],area=edge(a,b,c[0],c[1]);
      if(area.abs()<1e-9)continue;
      int lo(int axis)=>math.min(a[axis],math.min(b[axis],c[axis])).floor().clamp(0,size).toInt();
      int hi(int axis)=>math.max(a[axis],math.max(b[axis],c[axis])).ceil().clamp(0,size).toInt();
      final x0=lo(0),x1=hi(0),y0=lo(1),y1=hi(1);
      for(var py=y0;py<y1;py++){for(var px=x0;px<x1;px++){
        final u=edge(b,c,px+.5,py+.5)/area,v=edge(c,a,px+.5,py+.5)/area,w=1-u-v;
        if(u< -1e-9||v< -1e-9||w< -1e-9)continue;
        final z=u*a[2]+v*b[2]+w*c[2],index=py*size+px;
        if(z>result.depth[index])result.depth[index]=z;
      }}
    }
    return result;
  }
  double visibility(List<double> p,MeshRenderSettings r){
    final q=project(p),x=q[0].floor(),y=q[1].floor();
    // A single sample avoids exaggerated PCF self-shadowing at the smaller preview resolution.
    return x>=0&&y>=0&&x<size&&y<size&&depth[y*size+x]>q[2]+r.shadowBias?1-r.shadowStrength:1.0;
  }
}
