import 'puppet_document.dart';
import 'puppet_grid_deformer612.dart';
import 'puppet_bone625.dart';

/// nijigenerate ExDepthMapped editor metadata. This is NOT depth rendering,
/// rotation baking or DepthBone evaluation. Do not create an independent
/// AVS format. Never edit a procedural depth operation's cached output.
class PuppetDepth619 {
  static int count(PuppetPart part){
    final r=part.raw;
    if(r['type']=='GridDeformer')return PuppetGridDeformer612.read(part).coordinateCount~/2;
    if(r['type']=='PathDeformer'){
      final raw=r['vertices'];
      final List<double> xy;
      if(raw!=null){xy=puppetNumbers(raw);}else{final cp=r['controlPoints'];if(cp is! List||cp.any((p)=>p is! Map))throw const FormatException('Path control points');xy=puppetNumbers([for(final p in cp)...[p['x'],p['y']]]);}
      if(xy.length<4||xy.length.isOdd)throw const FormatException('Path control points');return xy.length~/2;
    }
    throw const FormatException('Depth mapping: Grid/Path only');
  }
  static List<double>? read(PuppetPart part){
    final raw=part.raw['depths'];if(raw==null)return null;
    if(raw is! List||raw.length!=count(part)||raw.any((v)=>v is! num||!v.isFinite||v.abs()>1e9))throw const FormatException('depths length/value mismatch');
    return raw.cast<num>().map((v)=>v.toDouble()).toList();
  }
  static bool editable(PuppetDocument doc,int index){
    final p=doc.parts[index];
    // Document edits re-encode the original INP1 tail / INP2 vendor extension
    // map unchanged. Only procedural depth fields on this node block editing.
    if(doc.extensions.keys.any((k)=>!PuppetBone625.safeEditExtensions.contains(k))||p.raw.keys.any((k)=>k!='depths'&&k.toLowerCase().contains('depth')))return false;
    try{count(p);read(p);return true;}catch(_){return false;}
  }
  static PuppetDocument write(PuppetDocument doc,int index,List<double>? values){
    if(!editable(doc,index))throw const FormatException('Depth operations/extension data are protected');
    if(values!=null&&(values.length!=count(doc.parts[index])||values.any((v)=>!v.isFinite||v.abs()>1e9)))throw const FormatException('depths length/value mismatch');
    return doc.changed(index,(r){if(values==null){r.remove('depths');}else{r['depths']=List<double>.of(values);}});
  }
}
