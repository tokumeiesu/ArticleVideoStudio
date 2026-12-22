import 'dart:isolate';
import 'dart:ui';
import 'core.dart';
import 'puppet_document.dart';
import 'puppet_bone625.dart';
import 'puppet_bone626.dart';
import 'puppet_depth619.dart';
import 'puppet_depth_view620.dart';
import 'puppet_depth_tools621.dart';
import 'puppet_skin627.dart';

/// Fit Z to Depth for AVS's authored-rest FK subset. Sample in rig space,
/// using exactly the same depth units as PuppetSkin628. Never invalidate a
/// previously baked rig; the upstream live-rest solver is not yet ported.
class PuppetDepthFit682 {
  static Future<(PuppetDocument,int)> run(PuppetDocument d,int selected)=>
      Isolate.run(()=>fit(d,selected));
  static (PuppetDocument,int) fit(PuppetDocument d,int selected){
    PuppetBone625.check(d);
    final rig=PuppetBone625.rigOf(d,selected);
    if(rig==null||!PuppetBone625.types.contains(d.parts[selected].raw['type']))throw const FormatException('Depth rig / bone required');
    PuppetSkin627.planar(d,rig);
    final bones=PuppetBone625.bones(d,rig),links=PuppetBone625.bindings(d.parts[rig]);
    if(bones.isEmpty||bones.length>128||links.isEmpty||links.length>64)throw const FormatException('Depth fit capacity / no linked cages');
    final protectedIds={for(final b in bones)b.raw['uuid'],for(final l in links)l['target']};
    for(final p in d.parameters){
      final bs=p['bindings'];
      if(bs==null)continue;
      if(bs is! List||bs.any((b)=>b is! Map||protectedIds.contains(b['node'])))throw const FormatException('Fit Z requires an unbaked depth rig');
    }
    final rm=d.parts[rig].matrix;
    final samples=<(Json,List<Offset>,List<double>,double)>[];
    var total=0;
    for(final l in links){
      final target=d.parts.firstWhere((p)=>p.raw['uuid']==l['target']);
      if(!PuppetDepth619.editable(d,target.index))throw const FormatException('Unsupported depth target');
      if(PuppetDepth619.read(target)==null)continue;
      PuppetSkin627.planar(d,target.index);
      final cage=PuppetDepthCage620.read(target);
      final points=[for(final p in cage.points)PuppetSkin627.inverse(rm,PuppetSkin627.point(target.matrix,p))];
      total+=points.length;
      if(total>32768)throw const FormatException('Depth sample capacity');
      samples.add((l,points,cage.depths,PuppetDepthTools621.displayScale(points)));
    }
    final fitted=<int,double>{};
    final selectedBones=selected==rig?bones:bones.where((b)=>b.index==selected).toList();
    for(final b in selectedBones){
      if(b.raw['lockTranslation']==true)throw const FormatException('DepthBone translation locked');
      final id=b.raw['uuid'] as int,h=PuppetBone625.head(b);
      final direct=samples.where((s)=>PuppetBone625.sources(s.$1).contains(id)).toList();
      final use=direct.isEmpty?samples:direct;
      if(use.isEmpty)throw const FormatException('No authored depth samples');
      var sum=0.0;
      for(final s in use){
        final scale=direct.isEmpty?1.0:PuppetBone626.sourceValue(s.$1,id,'depthScale');
        final offset=direct.isEmpty?0.0:PuppetBone626.sourceValue(s.$1,id,'depthOffset');
        if(scale<=0||(!direct.isEmpty&&PuppetBone626.sourceValue(s.$1,id,'rotation')!=0))throw const FormatException('Unsupported depth source settings');
        var nearest=0,best=double.infinity;
        for(var i=0;i<s.$2.length;i++){
          final q=(s.$2[i]-Offset(h[0],h[1])).distanceSquared;
          if(q<best){best=q;nearest=i;}
        }
        sum+=(s.$3[nearest]*scale+offset)*s.$4;
      }
      final z=sum/use.length;
      if(!z.isFinite||z.abs()>1e9)throw const FormatException('Depth fit range');
      fitted[b.index]=z;
    }
    // Preserve bone direction/length, including unfitted descendants. Rebuild
    // only Z translations from the resulting absolute authored rest heads.
    var next=d;
    for(final b in bones){
      final h=PuppetBone625.head(b),t=PuppetBone625.tail(b),z=fitted[b.index]??h[2];
      final parent=b.parent;
      if(parent==null||(parent!=rig&&d.parts[parent].raw['type']!='DepthBone'))throw const FormatException('Unsupported bone hierarchy');
      final parentZ=parent==rig?0.0:(fitted[parent]??PuppetBone625.head(d.parts[parent])[2]);
      final raw=b.raw['transform'];
      if(raw is! Json)throw const FormatException('Missing bone transform');
      final trans=PuppetBone625.vec(raw['trans']);
      final delta=z-h[2];
      if(delta==0&&trans[2]==z-parentZ)continue;
      h[2]=z;t[2]+=delta;trans[2]=z-parentZ;
      PuppetBone625.vec(t);PuppetBone625.vec(trans);
      next=next.changed(b.index,(r){r['restHead']=h;r['restTail']=t;(r['transform'] as Json)['trans']=trans;});
    }
    return (next,fitted.length);
  }
}
