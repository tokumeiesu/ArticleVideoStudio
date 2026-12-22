import 'dart:typed_data';
import 'puppet_document.dart';
import 'puppet_grid_deformer612.dart';
import 'puppet_affine659.dart';

/// PMDA mode 6: three compact cages, separate authored offsets in clip
/// coordinates. Parent sampling positions are prepared on CPU; composition
/// and leaf interpolation take place in the vertex shader.
class PuppetNestedGpu686 {
  static PuppetAffineGeometry659? build(List<PuppetPart> cages,PuppetPart leaf,List<double> sample,List<double> finalXY,List<double> uv,List<int> idx,Map<int,List<double>> own,List<double> composed,double cx,double cy,double scale,double opacity,{bool solid=false}){
    try{
      if(cages.length!=3)return null;
      final specs=cages.map(PuppetGridDeformer612.read).toList();
      for(var level=0;level<3;level++){
        final s=specs[level];if(s.x.length<2||s.x.length>3||s.y.length<2||s.y.length>3||own[cages[level].index]?.length!=s.coordinateCount)return null;
      }
      final last=specs.last;
      final geo=PuppetAffineGeometry659.gridLattice662(sample,finalXY,uv,idx,leaf.matrix,cages.last.matrix,last.x,last.y,composed,cx,cy,scale,opacity,solid:solid);
      if(geo==null)return null;
      final block=Float32List(144);
      (int,double) cell(int start,int n,double value){
        final t=value.clamp(0.0,1.0).toDouble();var i=0;
        while(i<n-2&&t>=block[start+i+1]){i++;}
        final f=(t-block[start+i])/(block[start+i+1]-block[start+i]);
        if((f-.0001).abs()<3e-5||(f-.9999).abs()<3e-5)throw const FormatException('Grid snap precision');
        return (i,f<=.0001?0.0:f>=.9999?1.0:f);
      }
      var previous=Float32List(18);
      for(var level=0;level<3;level++){
        final cage=cages[level],s=specs[level],start=level*28;
        final delta=own[cage.index]!,m=cage.matrix,rest=s.restPoints631;
        for(final (axis,at) in [(s.x,start),(s.y,start+4)]){
          for(var i=0;i<axis.length;i++){
            block[at+i]=(axis[i]-axis.first)/(axis.last-axis.first);
            if(i>0&&block[at+i]-block[at+i-1]<.05)return null;
          }
        }
        final next=Float32List(18);
        for(var i=0;i<delta.length;i+=2){
          block[start+8+i]=(m[0]*delta[i]+m[2]*delta[i+1])*scale/384;
          block[start+9+i]=-(m[1]*delta[i]+m[3]*delta[i+1])*scale/216;
          next[i]=block[start+8+i];next[i+1]=block[start+9+i];
          if(level==0)continue;
          final parent=cages[level-1],p=specs[level-1],g=parent.matrix,at=84+(level-1)*20+i;
          final x=rest[i]+(parent.raw['dynamic']==true?delta[i]:0.0),y=rest[i+1]+(parent.raw['dynamic']==true?delta[i+1]:0.0);
          final (gx,gy)=PuppetGridDeformer612.inverse(g,m[0]*x+m[2]*y+m[4],m[1]*x+m[3]*y+m[5]);
          block[at]=((gx-p.x.first)/(p.x.last-p.x.first)).clamp(0.0,1.0).toDouble();
          block[at+1]=((gy-p.y.first)/(p.y.last-p.y.first)).clamp(0.0,1.0).toDouble();
          final (ix,u)=cell(start-28,p.x.length,block[at]);
          final (iy,v)=cell(start-24,p.y.length,block[at+1]);
          final j=2*(iy*p.x.length+ix),stride=2*p.x.length;
          for(var k=0;k<2;k++){
            final d=previous[j+k]*(1-u)*(1-v)+previous[j+2+k]*u*(1-v)+previous[j+stride+k]*(1-u)*v+previous[j+stride+2+k]*u*v;
            next[i+k]=next[i+k]+d;
          }
        }
        if(next.any((v)=>!v.isFinite||v.abs()>4))return null;
        previous=next;
      }
      if(block.any((v)=>!v.isFinite||v.abs()>4))return null;
      for(var i=0;i<last.coordinateCount;i++){if((previous[i]-geo.lattice662![8+i]).abs()>1e-6)return null;}
      final meta=List<double>.of(geo.grid661!);meta[3]=6;
      meta[10]=specs[0].x.length.toDouble();meta[11]=specs[0].y.length.toDouble();
      meta[12]=specs[1].x.length.toDouble();meta[13]=specs[1].y.length.toDouble();
      return PuppetAffineGeometry659(geo.vertices,geo.indices,geo.rows,grid661:meta,lattice663:block);
    }catch(_){return null;}
  }
}
