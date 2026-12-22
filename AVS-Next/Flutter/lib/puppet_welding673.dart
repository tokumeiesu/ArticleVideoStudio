import 'puppet_weld_refine675.dart';
import 'core.dart';
import 'puppet_document.dart';

/// Native nicxlive weldedLinks schema. Restricted to disjoint reciprocal
/// pairs or dense-to-coarse links on disjoint seams. Shared vertices across
/// distinct Part pairs remain unsupported (order-dependent upstream filters).
typedef PuppetWeldTerm694 = (int,double,double,double); // vertex, peer world X/Y, weight

class PuppetWelding673 {
  static bool has(PuppetDocument d)=>d.parts.any((p)=>p.raw.keys.any((k)=>k.toLowerCase().contains('weld')));
  static List<Json> links(PuppetPart p){
    final raw=p.raw['weldedLinks'];
    if(p.raw.keys.any((k)=>k!='weldedLinks'&&k.toLowerCase().contains('weld')))throw const FormatException('Welding形式未対応');
    if(raw==null)return [];
    if(raw is! List||raw.length>64||raw.any((v)=>v is! Map<String,dynamic>))throw const FormatException('Welding複数リンク未対応');
    return raw.cast<Json>();
  }
  static bool _part(PuppetDocument d,PuppetPart p){
    if(p.raw['type']!='Part'||p.mesh==null||p.vertices.isEmpty||p.vertices.length.isOdd||p.vertices.length>12000||d.parts.any((n)=>n.parent==p.index))return false;
    final m=p.matrix,det=m[0]*m[3]-m[1]*m[2];
    if(!det.isFinite||det.abs()<1e-10)return false;
    int? i=p.index;
    while(i!=null){final n=d.parts[i];if(!const {'Part','Node','GridDeformer','PathDeformer'}.contains(n.raw['type'])||n.raw['lockToRoot']==true||n.raw['pinToMesh']==true||n.raw['autoResizedMesh']==true)return false;
      final tr=n.raw['transform'];if(tr is Map){final rot=tr['rot'],pos=tr['trans'];if(rot is List&&rot.take(2).any((v)=>v is! num||v!=0)||pos is List&&pos.length>2&&pos[2]!=0)return false;}i=n.parent;}
    return true;
  }
  static PuppetPart target(PuppetDocument d,Json link)=>d.parts.singleWhere((p)=>p.raw['uuid']==link['targetUUID']);
  static List<int> _indices(Json l,int n,int m){final v=l['indices'];if(v is! List||v.length!=n||v.any((x)=>x is! int||x< -1||x>=m))throw const FormatException('Welding頂点対応不正');return v.cast<int>();}
  static double _weight(Json l){final w=l['weight'];if(w is! num||!w.isFinite||w<0||w>1)throw const FormatException('Welding weight');return w.toDouble();}
  // Dense side contains all pairs; the sparse reciprocal stores one representative
  // per target. Accept any surviving representative (upstream mesh remap does so).
  static bool _covers(List<int> forward,List<int> reverse){
    for(var i=0;i<forward.length;i++){final j=forward[i];if(j>=0&&(reverse[j]<0||forward[reverse[j]]!=j))return false;}
    for(var j=0;j<reverse.length;j++){final i=reverse[j];if(i>=0&&forward[i]!=j)return false;}
    return true;
  }
  static bool _denseFirst(List<int> a,List<int> b){
    final ab=_covers(a,b),ba=_covers(b,a);
    if(!ab&&!ba)throw const FormatException('Welding相互リンク不正');
    return ab;
  }
  static void validate(PuppetDocument d){
    final ids=<Object?>{};for(final p in d.parts){final id=p.raw['uuid'];if(id is! int||!ids.add(id))throw const FormatException('Welding UUID不正');}
    for(final p in d.parts){final ls=links(p);if(ls.isEmpty)continue;
      final used=<int>{},targets=<Object?>{};
      for(final l in ls){
      if(!targets.add(l['targetUUID']))throw const FormatException('Welding target重複');
      final q=target(d,l);if(p.index==q.index||!_part(d,p)||!_part(d,q)||p.raw['uuid'] is! int||q.raw['uuid'] is! int)throw const FormatException('Welding Part未対応');
      final back=links(q).where((v)=>v['targetUUID']==p.raw['uuid']).toList();if(back.length!=1||(_weight(l)+_weight(back.single)-1).abs()>1e-5)throw const FormatException('Welding相互リンク不正');
      final a=_indices(l,p.vertices.length~/2,q.vertices.length~/2),b=_indices(back.single,q.vertices.length~/2,p.vertices.length~/2);
      if(!a.any((i)=>i>=0))throw const FormatException('Welding対応なし');
      _denseFirst(a,b);
      // Both sides have one entry per involved local vertex, even on a dense seam.
      for(var i=0;i<a.length;i++){if(a[i]>=0&&!used.add(i))throw const FormatException('Welding接合頂点重複未対応');}
      }
    }
  }
  /// Upstream nearest match, strict distance < 4 model units. Multiple
  /// source vertices may select the same anchor.
  static List<int> match(List<double> a,List<double> b){
    if(a.length.isOdd||b.length.isOdd||a.length>12000||b.length>12000||[...a,...b].any((v)=>!v.isFinite))throw const FormatException('Welding座標不正');
    final out=List<int>.filled(a.length~/2,-1),used=<int>{},bins=<(int,int),List<int>>{};
    for(var j=0;j<b.length~/2;j++){bins.putIfAbsent(((b[2*j]/4).floor(),(b[2*j+1]/4).floor()),()=>[]).add(j);}
    for(var i=0;i<out.length;i++){var best=16.0;final gx=(a[2*i]/4).floor(),gy=(a[2*i+1]/4).floor();
      for(var u=gx-1;u<=gx+1;u++){for(var v=gy-1;v<=gy+1;v++){for(final j in bins[(u,v)]??const <int>[]){final x=a[i*2]-b[j*2],y=a[i*2+1]-b[j*2+1],dist=x*x+y*y;if(dist<best||(dist==best&&out[i]>=0&&j<out[i])){best=dist;out[i]=j;}}}}
      if(out[i]>=0)used.add(out[i]);}
    if(used.isEmpty)throw const FormatException('4単位以内の対応頂点なし');return out;
  }
  static bool canAdd(PuppetDocument d,int a,int b){try{if(a==b||d.extensions.isNotEmpty)return false;validate(d);final p=d.parts[a],q=d.parts[b];return _part(d,p)&&_part(d,q)&&links(p).length<64&&links(q).length<64&&!links(p).any((l)=>l['targetUUID']==q.raw['uuid'])&&!links(q).any((l)=>l['targetUUID']==p.raw['uuid'])&&p.raw['uuid'] is int&&q.raw['uuid'] is int&&p.raw['uuid']!=q.raw['uuid'];}catch(_){return false;}}
  static PuppetDocument _edit(PuppetDocument d,Map<int,List<Json>> replacements)=>d.editRoot((r){var i=0;void walk(Json n){final ls=replacements[i++];if(ls!=null){if(ls.isEmpty){n.remove('weldedLinks');}else{n['weldedLinks']=ls;}}for(final c in n['children'] as List? ?? []){walk(c as Json);}}walk(r['nodes'] as Json);});
  static PuppetDocument add(PuppetDocument d,int a,int b){
    if(!canAdd(d,a,b))throw const FormatException('Welding追加不可');
    // The existing Inspector drop is one atomic edit, including safe seam splits.
    if(!has(d)){d=PuppetWeldRefine675.refine(d,a,b);d=PuppetWeldRefine675.refine(d,b,a);}
    final p=d.parts[a],q=d.parts[b];final f=match(p.worldVertices,q.worldVertices),r=List<int>.filled(q.vertices.length~/2,-1);
    for(var i=0;i<f.length;i++){if(f[i]>=0)r[f[i]]=i;}
    final next=_edit(d,{a:[...links(p),{'targetUUID':q.raw['uuid'],'indices':f,'weight':.5}],b:[...links(q),{'targetUUID':p.raw['uuid'],'indices':r,'weight':.5}]});validate(next);return next;
  }
  static PuppetDocument change(PuppetDocument d,int a,{int? targetIndex,double? weight,bool remove=false}){
    validate(d);final p=d.parts[a],ls=links(p);
    final l=targetIndex==null?ls.single:ls.singleWhere((v)=>target(d,v).index==targetIndex);
    final q=target(d,l),back=links(q),r=back.singleWhere((v)=>v['targetUUID']==p.raw['uuid']);
    if(remove)return _edit(d,{a:[for(final v in ls)if(!identical(v,l))v],q.index:[for(final v in back)if(!identical(v,r))v]});
    if(weight==null||!weight.isFinite||weight<0||weight>1)throw const FormatException('Welding weight');
    return _edit(d,{a:[for(final v in ls)if(identical(v,l)){...v,'weight':weight}else v],q.index:[for(final v in back)if(identical(v,r)){...v,'weight':1-weight}else v]});
  }
  static PuppetDocument scopeDocument(PuppetDocument d){if(!has(d))return d;validate(d);return stripped(d);}
  static PuppetDocument stripped(PuppetDocument d)=>_edit(d,{for(final p in d.parts)if(p.raw.containsKey('weldedLinks'))p.index:[]});
  /// Run after all parent cages. Dense-side pairs use the upstream scatter-add
  /// rule: compute each delta from the same pre-weld snapshot, then accumulate.
  /// A shared anchor is NOT an averaged centroid. Preserve serialized links.
  static PuppetDocument apply(PuppetDocument authored,PuppetDocument posed,{Map<int,List<PuppetWeldTerm694>>? gpuTerms694}){
    // Only indexed vertices reach the shader. Orphan vertices still receive the
    // exact canonical CPU welding below, but cannot consume its fixed GPU budget.
    final rendered733=<int,Set<int>>{};
    void record(int part,PuppetWeldTerm694 term){
      if(gpuTerms694==null)return;
      if(!rendered733.putIfAbsent(part,()=>posed.parts[part].indices.toSet()).contains(term.$1))return;
      final terms=gpuTerms694.putIfAbsent(part,()=>[]);if(terms.length<6000)terms.add(term);
    }

    final changed=<int,List<double>>{};
    List<double> local(PuppetPart p,double x,double y){final m=p.matrix,det=m[0]*m[3]-m[1]*m[2];if(!det.isFinite||det.abs()<1e-10)throw const FormatException('Welding逆変換不可');final a=x-m[4],b=y-m[5];final v=[(m[3]*a-m[2]*b)/det,(-m[1]*a+m[0]*b)/det];if(v.any((x)=>!x.isFinite||x.abs()>1e9))throw const FormatException('Welding範囲不正');return v;}
    for(final p in authored.parts){for(final l in links(p)){final q=target(authored,l);if(p.index>q.index)continue;
      final back=links(q).singleWhere((v)=>v['targetUUID']==p.raw['uuid']);
      final fwd=_indices(l,p.vertices.length~/2,q.vertices.length~/2),rev=_indices(back,q.vertices.length~/2,p.vertices.length~/2);
      final first=_denseFirst(fwd,rev),a=posed.parts[first?p.index:q.index],b=posed.parts[first?q.index:p.index];
      final f=first?fwd:rev,w=_weight(first?l:back),av=a.worldVertices,bv=b.worldVertices;
      final ax=changed.putIfAbsent(a.index,()=>a.vertices),bx=changed.putIfAbsent(b.index,()=>b.vertices),baseB=b.vertices;
      for(var i=0;i<f.length;i++){
        final j=f[i];if(j<0)continue;
        record(a.index,(i,bv[j*2],bv[j*2+1],1-w));
        record(b.index,(j,av[i*2],av[i*2+1],w));
        final x=av[i*2]*w+bv[j*2]*(1-w),y=av[i*2+1]*w+bv[j*2+1]*(1-w);
        ax.setRange(i*2,i*2+2,local(a,x,y));
        final goal=local(b,x,y);
        for(var k=0;k<2;k++){
          final index=j*2+k;bx[index]+=goal[k]-baseB[index];
          if(!bx[index].isFinite||bx[index].abs()>1e9)throw const FormatException('Welding範囲不正');
        }
      }
      changed[a.index]=ax;changed[b.index]=bx;
    }}
    return posed.editRoot((r){var i=0;void walk(Json n){final id=i++,xy=changed[id],l=authored.parts[id].raw['weldedLinks'];if(xy!=null)(n['mesh'] as Json)['verts']=xy;if(l!=null)n['weldedLinks']=l;for(final c in n['children'] as List? ?? []){walk(c as Json);}}walk(r['nodes'] as Json);});
  }
}
