part of 'mesh_editor.dart';

// Bounded exact-plane CSG for two convex closed triangulated solids. Keep
// source triangle provenance; split all T-junctions before triangulation.
typedef _CsgPlane=({List<double> n,double h});
typedef _CsgCorner=({List<double> p,Offset uv});
typedef _CsgPoly=({List<_CsgCorner> corners,int slot});
class MeshConvexBoolean {
  static const eps=1e-8;
  static const bad=FormatException('ブーリアンには閉じた凸多面体（各128三角面まで）が必要です。接触・退化・容量超過は未対応です');
  static double dot(List<double> a,List<double> b)=>MeshUv.dot(a,b);
  static List<double> sub(List<double> a,List<double> b)=>MeshUv.sub(a,b);
  static List<double> lerp(List<double> a,List<double> b,double t)=>List.generate(3,(i)=>a[i]+(b[i]-a[i])*t);
  static double distance2(List<double> a,List<double> b)=>MeshDocument._distance2(a,b);
  static List<_CsgPlane> planes(MeshDocument d,List<List<double>> v){
    if(d.faces.length>128||d.hasModifiers||!d.weights.isEmpty||v.length>128||v.any((p)=>p.any((x)=>!x.isFinite||x.abs()>4)))throw bad;
    d._boundaries(d.faces,closed:true);
    if(d.faces.expand((f)=>f).toSet().length!=v.length||v.length-d.edges.length+d.faces.length!=2)throw bad;
    final out=<_CsgPlane>[];
    for(final f in d.faces){final n=MeshUv.unit(MeshDocument.normal(v,f)),h=dot(n,v[f.first]);
      if(v.any((p)=>dot(n,p)>h+eps))throw bad;
      if(!out.any((q)=>dot(q.n,n)>1-1e-10&&(q.h-h).abs()<eps))out.add((n:n,h:h));
    }
    if(out.length<4)throw bad;
    return out;
  }
  static (List<_CsgCorner>,List<_CsgCorner>) split(List<_CsgCorner> poly,_CsgPlane plane){
    final inside=<_CsgCorner>[],outside=<_CsgCorner>[];
    final ds=poly.map((c)=>dot(plane.n,c.p)-plane.h).toList();
    if(!ds.any((d)=>d>eps))return (poly,outside);
    if(!ds.any((d)=>d< -eps))return (inside,poly);
    for(var i=0;i<poly.length;i++){
      final j=(i+1)%poly.length,a=poly[i],b=poly[j],x=ds[i],y=ds[j];
      if(x<=eps)inside.add(a);if(x>=-eps)outside.add(a);
      if((x< -eps&&y>eps)||(x>eps&&y< -eps)){
        final t=x/(x-y),c=(p:lerp(a.p,b.p,t),uv:Offset.lerp(a.uv,b.uv,t)!);inside.add(c);outside.add(c);
      }
    }
    return (inside,outside);
  }
  static MeshDocument evaluate(MeshDocument a,MeshDocument b,{required String operation,required int material,List<double> offset=const [.43,.21,.13],double scale=.8,double angle=17,List<Offset>? operandUv}){
    if(!['union','difference','intersection'].contains(operation)||material<0||material>a.slots.length||offset.length!=3||!scale.isFinite||scale<=0||!angle.isFinite)throw bad;
    final radians=angle*math.pi/180,cs=math.cos(radians),sn=math.sin(radians);
    final bv=b.vertices.map((p)=>[scale*(cs*p[0]-sn*p[1])+offset[0],scale*(sn*p[0]+cs*p[1])+offset[1],scale*p[2]+offset[2]]).toList();
    final ap=planes(a,a.vertices),bp=planes(b,bv);
    // Coincident support planes require a separate coplanar arrangement.
    for(final x in ap){for(final y in bp){final d=dot(x.n,y.n);if(d.abs()>1-1e-10&&(x.h-(d>0?y.h:-y.h)).abs()<eps)throw const FormatException('同一平面の重なりは未対応です。演算素材の位置・角度を調整してください');}}
    final polys=<_CsgPoly>[];
    void emit(List<_CsgCorner> p,int slot,bool reverse){if(p.length<3)return;if(polys.length>=1024)throw bad;polys.add((corners:reverse?p.reversed.toList():p,slot:slot));}
    void collect(MeshDocument d,List<List<double>> v,List<_CsgPlane> cutters,{required bool operand}){
      final keepInside=operation=='intersection'||(operand&&operation=='difference');
      final reverse=operand&&operation=='difference';
      final tex=a.uv==null?null:operand?(operandUv??MeshUv.unwrap(v,d.faces)):a.uv;
      for(var i=0;i<d.faces.length;i++){
        var poly=<_CsgCorner>[for(var j=0;j<3;j++)(p:v[d.faces[i][j]],uv:tex?[i*3+j]??Offset.zero)];final slot=operand?material:a.slotAt(i);
        for(final plane in cutters){if(poly.length<3)break;final (inner,outer)=split(poly,plane);if(!keepInside)emit(outer,slot,false);poly=inner;}
        if(keepInside)emit(poly,slot,reverse);
      }
    }
    collect(a,a.vertices,bp,operand:false);collect(b,bv,ap,operand:true);
    if(polys.isEmpty)throw const FormatException('結果が空です（空メッシュは未対応）');
    final v=<List<double>>[],loops=<List<int>>[];
    int id(List<double> p){for(var i=0;i<v.length;i++){if(distance2(v[i],p)<=eps*eps)return i;}if(v.length>=2048)throw bad;v.add(p);return v.length-1;}
    for(final poly in polys){final ids=poly.corners.map((c)=>id(c.p)).toList();if(ids.toSet().length!=ids.length)throw bad;loops.add(ids);}
    final f=<List<int>>[],slots=<int>[],groups=<List<int>>[],uv=a.uv==null?null:<Offset>[];
    if(loops.fold<int>(0,(sum,r)=>sum+r.length)*v.length>8000000)throw const FormatException('ブーリアンの辺再構築容量を超えています');
    // All candidate vertices are registered before edge subdivision. A cut
    // on the opposite source's triangle diagonal is therefore shared too.
    for(var i=0;i<polys.length;i++){
      final poly=polys[i],ids=loops[i],ring=<int>[],coords=<int,Offset>{};
      for(var j=0;j<ids.length;j++){
        final k=(j+1)%ids.length,x=ids[j],y=ids[k],p=v[x],q=v[y],delta=sub(q,p),len=dot(delta,delta),cuts=<(double,int)>[];
        if(len<=eps*eps)throw bad;
        ring.add(x);coords[x]=poly.corners[j].uv;
        for(var z=0;z<v.length;z++){if(z==x||z==y)continue;final t=dot(sub(v[z],p),delta)/len;if(t<=eps||t>=1-eps)continue;if(distance2(v[z],lerp(p,q,t))<=eps*eps)cuts.add((t,z));}
        cuts.sort((a,b)=>a.$1.compareTo(b.$1));for(final (t,z) in cuts){ring.add(z);coords[z]=Offset.lerp(poly.corners[j].uv,poly.corners[k].uv,t)!;}
      }
      if(ring.length>66||ring.toSet().length!=ring.length)throw bad;
      final origin=v[ring.first],u=MeshUv.unit(sub(v[ring[1]],origin));
      final original=poly.corners.map((c)=>c.p).toList();final n=[0.0,0.0,0.0];
      for(var j=0;j<original.length;j++){final c=MeshUv.cross(sub(original[j],origin),sub(original[(j+1)%original.length],origin));for(var k=0;k<3;k++){n[k]+=c[k];}}
      final w=MeshUv.cross(MeshUv.unit(n),u);
      Offset project(int j){final q=sub(v[j],origin);return Offset(dot(q,u),dot(q,w));}
      final group=<int>[];
      for(final tri in MeshKnife.triangles(ring,project)){if(f.length>=MeshDocument.maxFaces)throw bad;group.add(f.length);f.add(tri);slots.add(poly.slot);uv?.addAll(tri.map((j)=>coords[j]!));}groups.add(group);
    }
    // Detect point/edge contacts, cracks and double faces rather than returning
    // a silently broken solid. No heuristic deletion of degenerate triangles.
    a._boundaries(f,closed:true);
    final used=f.expand((t)=>t).toSet();if(used.length!=v.length)throw bad;
    var volume=0.0;for(final t in f){volume+=dot(v[t[0]],MeshUv.cross(v[t[1]],v[t[2]]))/6;}
    if(volume<=eps)throw bad;
    return a.geometry(v,f,assignments:slots,uvMapping:uv,logicalMapping:groups);
  }
}

// A bounded, independent snapshot in the target's local coordinates.
class MeshBooleanOperand {
  MeshBooleanOperand._(this.mesh,this.material);
  final MeshDocument mesh;
  final int material;
  static MeshBooleanOperand capture(MeshDocument b,int material,List<double> offset,double scale,double angle){
    final r=angle*math.pi/180,c=math.cos(r),s=math.sin(r);
    final v=b.vertices.map((p)=>[scale*(c*p[0]-s*p[1])+offset[0],scale*(s*p[0]+c*p[1])+offset[1],scale*p[2]+offset[2]]).toList();
    MeshConvexBoolean.planes(b,v);
    return parse({'vertices':v,'faces':b.faces,'uv':MeshUv.json(MeshUv.unwrap(v,b.faces)),'material':material});
  }
  static MeshBooleanOperand parse(Object? raw){
    if(raw is! Map||raw.length!=4||!['vertices','faces','uv','material'].every(raw.containsKey)||raw['vertices'] is! List||raw['faces'] is! List||raw['vertices'].length>128||raw['faces'].length>128||raw['material'] is! int||raw['material']<0||raw['material']>15)throw MeshConvexBoolean.bad;
    final m=MeshDocument.parse({...MeshDocument.initial().toJson(),'schema':2,'vertices':raw['vertices'],'faces':raw['faces'],'uv':raw['uv']});
    MeshConvexBoolean.planes(m,m.vertices);return MeshBooleanOperand._(m,raw['material'] as int);
  }
  Json toJson()=>{'vertices':mesh.vertices,'faces':mesh.faces,'uv':MeshUv.json(mesh.uv!),'material':material};
  MeshDocument evaluate(MeshDocument source,int mode)=>MeshConvexBoolean.evaluate(source,mesh,operation:['union','difference','intersection'][mode],material:material,offset:const [0,0,0],scale:1,angle:0,operandUv:mesh.uv);
}

class _ConvexBooleanDialog extends StatefulWidget {
  const _ConvexBooleanDialog(this.source,this.material,this.sources,{this.nonDestructive=false});
  final MeshDocument source;final int material;final bool nonDestructive;
  final List<({String name,Future<MeshDocument> Function() load})> sources;
  @override State<_ConvexBooleanDialog> createState()=>_ConvexBooleanDialogState();
}
class _ConvexBooleanDialogState extends State<_ConvexBooleanDialog>{
  MeshDocument operand=MeshDocument.initial().edit(primitive:'pyramid');String name='四角錐',op='difference',error='';double scale=.8,angle=17;List<double> offset=[.43,.21,.13];bool loading=false;MeshDocument? result;MeshModifier? pending;
  void change(VoidCallback action)=>setState((){action();result=null;pending=null;error='';});
  Future<void> load(Future<MeshDocument?> Function() read,String label)async{
    change(()=>loading=true);try{final value=await read();if(mounted&&value!=null)change((){operand=value;name=label;});}catch(e){if(mounted)setState(()=>error='$e');}finally{if(mounted)setState(()=>loading=false);}
  }
  Future<MeshDocument?> readFile()async{final file=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'AVSM',extensions:['avsm'],uniformTypeIdentifiers:['public.data'])]);if(file==null)return null;if(await file.length()>MeshDocument.maxBytes)throw const FormatException('AVSMが大きすぎます');return MeshDocument.parse(jsonDecode(await file.readAsString()));}
  void calculate(){try{final m=widget.nonDestructive?MeshModifier('mesh_boolean',axis:['union','difference','intersection'].indexOf(op),offset:0,count:1,operand:MeshBooleanOperand.capture(operand,widget.material,offset,scale,angle)):null;final next=m?.evaluate(widget.source)??MeshConvexBoolean.evaluate(widget.source,operand,operation:op,material:widget.material,offset:offset,scale:scale,angle:angle);setState((){result=next;pending=m;error='';});}on FormatException catch(e){setState((){result=null;pending=null;error=e.message;});}}
  @override Widget build(BuildContext context)=>AlertDialog(scrollable:true,title:Text(widget.nonDestructive?avsMessage822(context,'gui.abb3ee14bbd9186b'):avsMessage822(context,'gui.c1f21f98651a2846')),content:SizedBox(width:420,child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
    Wrap(spacing:4,children:[for(final p in [('union','和'),('difference','差'),('intersection','積')])ChoiceChip(label:Text(p.$2),selected:op==p.$1,onSelected:loading?null:(_)=>change(()=>op=p.$1))]),
    Wrap(spacing:4,children:[for(final p in [('cube','立方体'),('pyramid','四角錐'),('cylinder','円柱'),('sphere','球体')])OutlinedButton(onPressed:loading?null:()=>change((){operand=MeshDocument.initial().edit(primitive:p.$1);name=p.$2;}),child:Text(p.$2)),OutlinedButton(onPressed:loading?null:()=>load(readFile,'外部AVSM'),child: Text(avsMessage822(context,'gui.2078d1463d62c840')))]),
    if(widget.sources.isNotEmpty)DropdownButton<int>(isExpanded:true,hint: Text(avsMessage822(context,'gui.b146145f40a1d54a')),items:[for(var i=0;i<widget.sources.length;i++)DropdownMenuItem(value:i,child:Text(widget.sources[i].name,overflow:TextOverflow.ellipsis))],onChanged:loading?null:(i){if(i!=null)load(widget.sources[i].load,widget.sources[i].name);}),
    Text(avsFormat822(context,'format.09545e7e35eda923',{'v1': (name).toString(), 'v2': (operand.faces.length).toString()})),
    for(var i=0;i<3;i++)Row(children:[Text('XYZ'[i]),Expanded(child:Slider(min:-2,max:2,value:offset[i],onChanged:loading?null:(v)=>change(()=>offset[i]=v))),Text(offset[i].toStringAsFixed(2))]),
    Row(children:[ Text(avsMessage822(context,'gui.3072c2b88154c8df')),Expanded(child:Slider(min:.25,max:1.5,value:scale,onChanged:loading?null:(v)=>change(()=>scale=v))),Text(scale.toStringAsFixed(2))]),
    Row(children:[ Text(avsMessage822(context,'gui.7827bbaa145f5592')),Expanded(child:Slider(min:-180,max:180,value:angle,onChanged:loading?null:(v)=>change(()=>angle=v))),Text('${angle.round()}°')]),
     Text(avsMessage822(context,'gui.bebb7fd7ed906acd')),
    if(loading)const LinearProgressIndicator(),if(error.isNotEmpty)Text(error,style:TextStyle(color:Theme.of(context).colorScheme.error)),
    OutlinedButton(onPressed:loading?null:calculate,child: Text(avsMessage822(context,'gui.5dfb64d5faef6725'))),
    if(result!=null)...[Text(avsFormat822(context,'format.e8126647b3a73f18',{'v1': (result!.vertices.length).toString(), 'v2': (result!.faces.length).toString()})),AspectRatio(aspectRatio:16/9,child:CustomPaint(painter:MeshPainter(result!,true)))],
  ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:loading||result==null?null:()=>Navigator.pop(context,widget.nonDestructive?pending:result),child: Text(avsMessage822(context,'gui.27c55bf4ef6632d4')))]);
}
