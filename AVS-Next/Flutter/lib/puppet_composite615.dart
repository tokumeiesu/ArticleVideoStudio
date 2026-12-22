import 'dart:typed_data';
import 'dart:ui' as ui;
import 'core.dart';
import 'puppet_document.dart';

/// INP1/nicxlive blend identifiers. Standard RGBA modes only: the upstream
/// multi-target emissive/bump passes and special GL equations are not mapped.
class PuppetComposite615 {
  static const names=['Normal','Multiply','Screen','Overlay','Darken','Lighten','ColorDodge','LinearDodge','AddGlow','ColorBurn','HardLight','SoftLight','Difference','Exclusion','Subtract','Inverse','DestinationIn','ClipToLower','SliceFromLower'];
  static const modes=<int,ui.BlendMode>{0:ui.BlendMode.srcOver,1:ui.BlendMode.multiply,2:ui.BlendMode.screen,3:ui.BlendMode.overlay,4:ui.BlendMode.darken,5:ui.BlendMode.lighten,6:ui.BlendMode.colorDodge,9:ui.BlendMode.colorBurn,10:ui.BlendMode.hardLight,11:ui.BlendMode.softLight,12:ui.BlendMode.difference,13:ui.BlendMode.exclusion};
  static int? blendId(Json raw){final v=raw['avs_blend']??raw['blend_mode'];if(v==null)return 0;if(v is num&&v.isFinite&&v>=0&&v<names.length&&v==v.toInt())return v.toInt();if(v is String){final key=v.toLowerCase();final i=names.indexWhere((n)=>n.toLowerCase()==key);if(i>=0)return i;}return null;}
  static ui.BlendMode? blend(Json raw)=>modes[blendId(raw)];
  static int maskMode(dynamic value){if(value==0||value=='Mask'||value=='mask')return 0;if(value==1||value=='DodgeMask'||value=='dodgeMask')return 1;throw const FormatException('未対応マスクモード');}
  static List<Json> links(Json raw){final out=<Json>[];final old=raw['masked_by'];if(old!=null){if(old is! List)throw const FormatException('masked_by');for(final id in old){out.add({'source':id,'mode':raw['mask_mode']??0});}}
    final current=raw['masks'];if(current!=null){if(current is! List)throw const FormatException('masks');for(final item in current){if(item is! Map)throw const FormatException('mask entry');out.add(Map<String,dynamic>.from(item));}}
    if(out.length>32)throw const FormatException('マスク数上限');return out;
  }
  static PuppetPart source(PuppetDocument doc,PuppetPart target,Json link){final id=link['source'];if(id==null||id==0)throw const FormatException('マスクUUID不正');final found=doc.parts.where((p)=>p.raw['uuid']==id).toList();if(found.length!=1||found.single.index==target.index||found.single.mesh==null||!const {'Part','Mask'}.contains(found.single.raw['type']))throw const FormatException('マスク元不正');return found.single;}
  static double threshold(Json raw){final t=raw['mask_threshold']??.5;if(t is! num||!t.isFinite||t<0||t>1)throw const FormatException('マスクしきい値不正');return t.toDouble();}
  static bool legacyClip(Json raw)=>raw['avs_clip_node'] is num&&(raw['avs_clip_node'] as num)>=0;
  static String? issue(PuppetDocument doc,PuppetPart p,{Map<int,ui.Image>? images}){
    try{if(p.raw['type']!='Part')return '特殊ノード';if(blend(p.raw)==null)return '未対応合成';if(legacyClip(p.raw))return '旧AVSクリップ';if(p.textureIndex<0||p.textureIndex>=doc.textureCount||(images!=null&&!images.containsKey(p.textureIndex)))return 'テクスチャなし';
      for(final link in links(p.raw)){maskMode(link['mode']);final s=source(doc,p,link);if(s.raw['type']=='Mask'){if(links(s.raw).isNotEmpty)return '階層Mask未対応';continue;}threshold(s.raw);if(s.textureIndex<0||s.textureIndex>=doc.textureCount||(images!=null&&!images.containsKey(s.textureIndex)))return 'マスク元テクスチャなし';}
      return null;
    }catch(e){return '$e';}
  }
  static bool canAdd(PuppetDocument doc,int target,int sourceIndex){try{if(target==sourceIndex||doc.parts[target].raw['type']!='Part')return false;final s=doc.parts[sourceIndex],t=doc.parts[target];final id=s.raw['uuid'];if(id is! int||id<=0)return false;source(doc,t,{'source':id});final ls=links(t.raw);return ls.length<32&&!ls.any((l)=>l['source']==id);}catch(_){return false;}}
  static PuppetDocument changeLinks(PuppetDocument doc,int index,List<Json> next){if(next.length>32)throw const FormatException('マスク数上限');final p=doc.parts[index];if(p.raw['type']!='Part')throw const FormatException('Partを選択');for(final l in next){source(doc,p,l);maskMode(l['mode']);}
    return doc.changed(index,(r){r.remove('masked_by');r.remove('mask_mode');if(next.isEmpty){r.remove('masks');}else{r['masks']=next;}});
  }
  static PuppetDocument add(PuppetDocument doc,int target,int sourceIndex){if(!canAdd(doc,target,sourceIndex))throw const FormatException('マスク元追加不可');final p=doc.parts[target];return changeLinks(doc,target,[...links(p.raw),{'source':doc.parts[sourceIndex].raw['uuid'],'mode':'Mask'}]);}
  static PuppetDocument changeBlend(PuppetDocument doc,int index,int mode){if(!modes.containsKey(mode))throw const FormatException('合成モード未対応');return doc.changed(index,(r){final numeric=r['blend_mode'] is num;r.remove('avs_blend');r['blend_mode']=numeric?mode:names[mode];});}

  /// Alpha is 8-bit with the existing nearest sampled textures. The matrix
  /// maps alpha <= floor(threshold*255) to 0 and the next code to 255.
  /// GPU precision/edge coverage requires real renderer validation.
  static ui.ColorFilter alphaThreshold(double t)=>ui.ColorFilter.matrix(<double>[0,0,0,0,255,0,0,0,0,255,0,0,0,0,255,0,0,0,255,-255.0*(t*255).floor()]);
  static void _mesh(ui.Canvas c,PuppetPart p,ui.Offset Function(double,double) project,ui.Paint paint,{ui.Image? image,double opacity=1}){
    final xy=p.worldVertices,uv=image==null?<double>[]:puppetNumbers(p.mesh!['uvs']);
    final vertices=ui.Vertices(ui.VertexMode.triangles,[for(var i=0;i<xy.length;i+=2)project(xy[i],xy[i+1])],indices:p.indices,textureCoordinates:image==null?null:[for(var i=0;i<uv.length;i+=2)ui.Offset(uv[i].clamp(0,1).toDouble()*(image.width-1),uv[i+1].clamp(0,1).toDouble()*(image.height-1))],colors:image==null?null:List.filled(xy.length~/2,ui.Color.fromRGBO(255,255,255,opacity)));
    ui.ImageShader? shader;try{if(image!=null){shader=ui.ImageShader(image,ui.TileMode.clamp,ui.TileMode.clamp,Float64List.fromList([1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1]));paint.shader=shader;}c.drawVertices(vertices,ui.BlendMode.modulate,paint);}finally{vertices.dispose();shader?.dispose();}
  }
  static bool draw(ui.Canvas c,ui.Rect bounds,PuppetDocument doc,PuppetPart p,Map<int,ui.Image> images,ui.Offset Function(double,double) project){
    if(issue(doc,p,images:images)!=null)return false;
    final ls=links(p.raw),mode=blend(p.raw)!;final image=images[p.textureIndex]!;
    void body(ui.BlendMode b)=>_mesh(c,p,project,ui.Paint()..blendMode=b..filterQuality=ui.FilterQuality.none,image:image,opacity:p.opacity.clamp(0,1).toDouble());
    if(ls.isEmpty){body(mode);return true;}
    // First isolate the source Part, then apply the ordered stencil coverage
    // as dstIn, and finally composite the resulting Part onto the model.
    c.saveLayer(bounds,ui.Paint()..blendMode=mode);
    try{body(ui.BlendMode.srcOver);c.saveLayer(bounds,ui.Paint()..blendMode=ui.BlendMode.dstIn);
      try{if(!ls.any((l)=>maskMode(l['mode'])==0))c.drawRect(bounds,ui.Paint()..color=const ui.Color(0xffffffff));
        final seen=<(Object?,int)>{};for(final l in ls){final m=maskMode(l['mode']);if(!seen.add((l['source'],m)))continue;final s=source(doc,p,l),b=m==0?ui.BlendMode.srcOver:ui.BlendMode.dstOut;
          final paint=ui.Paint()..color=const ui.Color(0xffffffff)..blendMode=b..filterQuality=ui.FilterQuality.none;
          if(s.raw['type']=='Mask'){_mesh(c,s,project,paint);}else{paint.colorFilter=alphaThreshold(threshold(s.raw));_mesh(c,s,project,paint,image:images[s.textureIndex]!);}
        }
      }finally{c.restore();}
    }finally{c.restore();}return true;
  }
}
