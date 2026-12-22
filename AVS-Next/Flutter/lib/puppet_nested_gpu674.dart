import 'dart:typed_data';
import 'puppet_document.dart';
import 'puppet_grid_deformer612.dart';
import 'puppet_affine659.dart';

/// PMD9 mode 5: two compact cages, uncomposed offsets and parent sample
/// coordinates. The GPU interpolates the parent for each of the four child
/// control points of the leaf's cell. CPU pose remains the reference/fallback.
class PuppetNestedGpu674 {
  static PuppetAffineGeometry659? build(PuppetPart outer,PuppetPart inner,PuppetPart leaf,List<double> sample,List<double> finalXY,List<double> uv,List<int> idx,List<double> parentOwn,List<double> childOwn,List<double> composed,double cx,double cy,double scale,double opacity,{bool solid=false}){
    try{
      final a=PuppetGridDeformer612.read(outer),b=PuppetGridDeformer612.read(inner);
      final nx=b.x.length,ny=b.y.length,px=a.x.length,py=a.y.length;
      if([nx,ny,px,py].any((n)=>n<2||n>4)||parentOwn.length!=a.coordinateCount||childOwn.length!=b.coordinateCount||composed.length!=b.coordinateCount)return null;
      // Reuse the existing compact leaf admission guard (including precision,
      // snap boundaries and CPU reference) even for 2x2 lattices.
      final geo=PuppetAffineGeometry659.gridLattice662(sample,finalXY,uv,idx,leaf.matrix,inner.matrix,b.x,b.y,composed,cx,cy,scale,opacity,solid:solid);
      if(geo==null)return null;
      final block=Float32List(144);
      void pack(int start,PuppetGridDeformer612 s,List<double> own,List<double> m){
        for(final (axis,at) in [(s.x,start),(s.y,start+4)]){
          for(var i=0;i<axis.length;i++){block[at+i]=(axis[i]-axis.first)/(axis.last-axis.first);if(i>0&&block[at+i]-block[at+i-1]<.05)throw const FormatException('Grid axis precision');}
        }
        for(var i=0;i<own.length;i+=2){block[start+8+i]=(m[0]*own[i]+m[2]*own[i+1])*scale/384;block[start+9+i]=-(m[1]*own[i]+m[3]*own[i+1])*scale/216;}
      }
      pack(0,a,parentOwn,outer.matrix);pack(40,b,childOwn,inner.matrix);
      final rest=b.restPoints631,m=inner.matrix,g=outer.matrix;
      (int,double) cell(int start,int n,double value){
        final t=value.clamp(0.0,1.0).toDouble();var i=0;while(i<n-2&&t>=block[start+i+1]){i++;}
        final f=(t-block[start+i])/(block[start+i+1]-block[start+i]);
        if((f-.0001).abs()<3e-5||(f-.9999).abs()<3e-5)throw const FormatException('Grid snap precision');
        return (i,f<=.0001?0.0:f>=.9999?1.0:f);
      }
      for(var i=0;i<rest.length;i+=2){
        final x=rest[i]+(outer.raw['dynamic']==true?childOwn[i]:0.0),y=rest[i+1]+(outer.raw['dynamic']==true?childOwn[i+1]:0.0);
        final (gx,gy)=PuppetGridDeformer612.inverse(g,m[0]*x+m[2]*y+m[4],m[1]*x+m[3]*y+m[5]);
        block[80+i]=((gx-a.x.first)/(a.x.last-a.x.first)).clamp(0.0,1.0).toDouble();block[81+i]=((gy-a.y.first)/(a.y.last-a.y.first)).clamp(0.0,1.0).toDouble();
        final (ix,u)=cell(0,px,block[80+i]);final (iy,v)=cell(4,py,block[81+i]);final j=8+2*(iy*px+ix);
        for(var k=0;k<2;k++){
          final d=block[j+k]*(1-u)*(1-v)+block[j+2+k]*u*(1-v)+block[j+2*px+k]*(1-u)*v+block[j+2*px+2+k]*u*v;
          // Check each control against the existing CPU-composed cage. The
          // nonnegative leaf weights cannot amplify this additional error.
          if((block[48+i+k]+d-geo.lattice662![8+i+k]).abs()>1e-6)return null;
        }
      }
      if(block.any((v)=>!v.isFinite||v.abs()>4))return null;
      final meta=List<double>.of(geo.grid661!);meta[3]=5;meta[10]=px.toDouble();meta[11]=py.toDouble();
      return PuppetAffineGeometry659(geo.vertices,geo.indices,geo.rows,grid661:meta,lattice663:block);
    }catch(_){return null;}
  }
}
