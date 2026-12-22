import 'dart:typed_data';
import 'puppet_affine659.dart';

/// Render-owned, bounded cache of already checked GPU candidates. A hash or
/// matching parameter name alone is never sufficient to bypass admission.
/// All input chunks are compared in order, including their lengths.
class PuppetGpuMemo709 {
  PuppetGpuMemo709({this.maxScalars=250000,this.maxEntries=128});
  final int maxScalars,maxEntries;
  final _entries=<(int,bool,bool,String),_GpuEntry709>{};
  int retainedScalars=0,hits=0,misses=0;
  int get entries=>_entries.length;
  void clear(){_entries.clear();retainedScalars=0;hits=0;misses=0;}
  PuppetAffineGeometry659? resolve((int,bool,bool,String) slot,List<List<num>> chunks,PuppetAffineGeometry659? Function() build){
    return resolveBatch727(slot,chunks,(){final g=build();return g==null?null:[g];})?.single;
  }
  /// Same budget and LRU for single and multi-draw candidates. The batch
  /// slot must be distinct from the single-draw slot (including failures).
  List<PuppetAffineGeometry659>? resolveBatch727((int,bool,bool,String) slot,List<List<num>> chunks,List<PuppetAffineGeometry659>? Function() build){
    final old=_entries.remove(slot);
    if(old!=null){
      if(old.matches(chunks)){_entries[slot]=old;hits++;return old.geometries;}
      retainedScalars-=old.cost;
    }
    misses++;
    final geometries=build();
    final keySize=chunks.fold<int>(0,(n,c)=>n+c.length+1);
    final outputSize=geometries?.fold<int>(0,(n,g)=>n+g.vertices.length*6+g.indices.length+g.rows.length+(g.grid661?.length??0)+(g.lattice662?.length??0)+(g.lattice663?.length??0)+(g.large695?.length??0))??0;
    final cost=keySize+outputSize+1;
    if(maxEntries<=0||cost>maxScalars||chunks.any((c)=>c.any((v)=>!v.isFinite)))return geometries;
    // Cache failures as well as successes, but never expose mutable cached
    // arrays to later consumers. The packet encoder only reads these lists.
    final frozen=geometries==null?null:List<PuppetAffineGeometry659>.unmodifiable(geometries.map((geometry)=>PuppetAffineGeometry659.frozen710(geometry)));
    while(_entries.isNotEmpty&&(_entries.length>=maxEntries||retainedScalars+cost>maxScalars)){
      retainedScalars-=_entries.remove(_entries.keys.first)!.cost;
    }
    _entries[slot]=_GpuEntry709([for(final c in chunks)Float64List.fromList([for(final v in c)v.toDouble()])],frozen,cost);
    retainedScalars+=cost;
    return frozen;
  }
}
class _GpuEntry709 {
  _GpuEntry709(this.chunks,this.geometries,this.cost);
  final List<Float64List> chunks;
  final List<PuppetAffineGeometry659>? geometries;
  final int cost;
  bool matches(List<List<num>> other){
    if(chunks.length!=other.length)return false;
    for(var i=0;i<chunks.length;i++){
      final a=chunks[i],b=other[i];if(a.length!=b.length)return false;
      for(var j=0;j<a.length;j++){if(a[j]!=b[j]||a[j]==0&&a[j].isNegative!=b[j].isNegative)return false;}
    }
    return true;
  }
}
