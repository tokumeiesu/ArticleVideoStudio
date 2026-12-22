import 'dart:math' as math;
import 'dart:typed_data';
import 'mesh_ibl_lut.dart';

/// Bounded Radiance RGBE lat-long map. Stores linear HDR, not display RGB.
class MeshEnvironment {
  static const width=128,height=64,atlasHeight=416,maxInputBytes=32*1024*1024;
  final String rgbeHex;
  MeshEnvironment._(this.rgbeHex);
  factory MeshEnvironment.parse(Object? raw){
    if(raw is! Map||raw.length!=1||raw['rgbe_hex'] is! String)throw const FormatException('HDR環境画像形式不正');
    final s=raw['rgbe_hex'] as String;
    if(s.length!=width*height*8||!RegExp(r'^[0-9a-f]+$').hasMatch(s))throw const FormatException('HDR環境画像データ不正');
    return MeshEnvironment._(s);
  }
  Map<String,Object> toJson()=>{'rgbe_hex':rgbeHex};
  static List<double> _decode(List<int> p){if(p[3]==0)return [0,0,0];final s=math.pow(2,p[3]-136).toDouble();return List.generate(3,(i)=>math.min(65504.0,p[i]*s));}
  static List<int> _encode(List<double> p){final q=p.map((x)=>x.clamp(0.0,65504.0).toDouble()).toList(),m=q.reduce(math.max);if(m<math.pow(2,-120))return [0,0,0,0];final e=(math.log(m)/math.ln2).floor()+1,s=math.pow(2,8-e);return [...q.map((x)=>(x*s).floor().clamp(0,255).toInt()),e+128];}
  static String importRadiance(Uint8List bytes){
    if(bytes.length>maxInputBytes)throw const FormatException('HDRは32 MiB以下');
    var cursor=0;
    int read(){if(cursor>=bytes.length)throw const FormatException('HDRデータが途中で終了');return bytes[cursor++];}
    String line(){final s=<int>[];for(var i=0;i<4096;i++){final b=read();if(b==10)return String.fromCharCodes(s).trimRight();s.add(b);}throw const FormatException('HDRヘッダーが長すぎます');}
    final magic=line();if(magic!='#?RADIANCE'&&magic!='#?RGBE')throw const FormatException('Radiance HDRのみ対応');
    var format=false,ended=false;for(var i=0;i<256;i++){final s=line();if(s.isEmpty){ended=true;break;}if(s=='FORMAT=32-bit_rle_rgbe')format=true;}
    final size=line().split(RegExp(r'\s+'));if(!format||!ended||size.length!=4||size[0]!='-Y'||size[2]!='+X')throw const FormatException('HDRは -Y +X RGBE RLEのみ対応');
    final h=int.tryParse(size[1]),w=int.tryParse(size[3]);if(w==null||h==null||w<8||w>4096||h<1||h>2048||w*h>4194304)throw const FormatException('HDR画像サイズ上限');
    // Average input cells in linear radiance, not encoded RGBE. Small inputs are upsampled below.
    final ow=math.min(width,w),oh=math.min(height,h),sum=Float64List(ow*oh*3),counts=Uint32List(ow*oh),row=Uint8List(w*4);
    for(var y=0;y<h;y++){
      if(read()!=2||read()!=2||((read()<<8)|read())!=w)throw const FormatException('HDR RLE行ヘッダー不正（旧式RLE非対応）');
      for(var c=0;c<4;c++){var x=0;while(x<w){final token=read(),count=token>128?token-128:token;if(count==0||count>w-x)throw const FormatException('HDR RLE長不正');if(token>128){final value=read();for(var j=0;j<count;j++)row[c*w+x++]=value;}else{for(var j=0;j<count;j++)row[c*w+x++]=read();}}}
      for(var x=0;x<w;x++){final i=(y*oh~/h)*ow+x*ow~/w;final e=row[3*w+x];if(e!=0){final s=math.pow(2,e-136).toDouble();for(var c=0;c<3;c++)sum[i*3+c]+=math.min(65504.0,row[c*w+x]*s);}counts[i]++;}
    }
    if(cursor!=bytes.length)throw const FormatException('HDR末尾データ不正');
    final out=StringBuffer();for(var y=0;y<height;y++){for(var x=0;x<width;x++){final i=(y*oh~/height)*ow+x*ow~/width;for(final b in _encode(List.generate(3,(c)=>sum[i*3+c]/counts[i]))){out.write(b.toRadixString(16).padLeft(2,'0'));}}}return out.toString();
  }
  // The renderer uses the same eight linear box mip levels; weight polar rows by solid angle.
  static String? _cachedKey;
  static Uint8List? _cached;
  late final Uint8List _atlas=_cachedAtlas();
  Uint8List _cachedAtlas(){if(_cachedKey==rgbeHex&&_cached!=null)return _cached!;final atlas=_buildAtlas();_cachedKey=rgbeHex;_cached=atlas;return atlas;}
  Uint8List _buildAtlas(){
    var level=List.generate(width*height,(i)=>_decode(List.generate(4,(j)=>int.parse(rgbeHex.substring(i*8+j*2,i*8+j*2+2),radix:16))));
    final atlas=Uint8List(width*atlasHeight*4);var w=width,h=height,offset=0;
    while(true){for(var y=0;y<h;y++){for(var x=0;x<w;x++){final i=((offset+y)*width+x)*4;atlas.setRange(i,i+4,_encode(level[y*w+x]));}}if(w==1&&h==1)break;
      final nw=math.max(1,w~/2),nh=math.max(1,h~/2);final next=List.generate(nw*nh,(_)=>[0.0,0.0,0.0]);
      for(var y=0;y<nh;y++){for(var x=0;x<nw;x++){var total=0.0;final sum=next[y*nw+x];for(var dy=0;dy<h~/nh;dy++){final sy=y*(h~/nh)+dy,weight=math.sin(math.pi*(sy+.5)/h);for(var dx=0;dx<w~/nw;dx++){final p=level[sy*w+x*(w~/nw)+dx];for(var c=0;c<3;c++)sum[c]+=p[c]*weight;total+=weight;}}for(var c=0;c<3;c++)sum[c]/=total;}}
      offset+=h;w=nw;h=nh;level=next;
    }_buildIbl(atlas);return atlas;
  }
  List<double> _sampleLevel(double u,double v,int l){
    final w=math.max(1,width>>l),h=math.max(1,height>>l);var offset=0;for(var i=0;i<l;i++)offset+=math.max(1,height>>i);
    return _sampleRegion(_atlas,u,v,w,h,offset);
  }
  static List<double> _sampleRegion(Uint8List atlas,double u,double v,int w,int h,int offset){
    final x=u*w-.5,y=(v*h-.5).clamp(0.0,(h-1).toDouble()).toDouble(),ix=x.floor(),iy=y.floor(),tx=x-ix,ty=y-iy;
    List<double> p(int x,int y){final i=((offset+y)*width+x%w)*4;return _decode(atlas.sublist(i,i+4));}
    final a=p(ix,iy),b=p(ix+1,iy),c=p(ix,math.min(iy+1,h-1)),d=p(ix+1,math.min(iy+1,h-1));return List.generate(3,(i)=>(a[i]*(1-tx)+b[i]*tx)*(1-ty)+(c[i]*(1-tx)+d[i]*tx)*ty);
  }
  static List<double> _lookupUv(List<double> direction,double yaw,double pitch,double environmentYaw){
    final p=-pitch*math.pi/180,sy=math.sin(p),cy=math.cos(p),q=[direction[0],cy*direction[1]-sy*direction[2],sy*direction[1]+cy*direction[2]];
    final a=(environmentYaw-yaw)*math.pi/180,s=math.sin(a),c=math.cos(a),d=[c*q[0]+s*q[2],q[1],-s*q[0]+c*q[2]];
    final u=d[0].abs()+d[2].abs()>1e-8 ? .5+math.atan2(d[0],d[2])/(2*math.pi) : .5,v=math.acos(d[1].clamp(-1.0,1.0))/math.pi;return [u,v];
  }
  List<double> sample(List<double> direction,double lod,{double yaw=0,double pitch=0,double environmentYaw=0}){
    final uv=_lookupUv(direction,yaw,pitch,environmentYaw),u=uv[0],v=uv[1],l=lod.clamp(0.0,7.0),i=l.floor(),t=l-i;
    final x=_sampleLevel(u,v,i),y=_sampleLevel(u,v,math.min(i+1,7));return List.generate(3,(j)=>x[j]*(1-t)+y[j]*t);
  }
  // Match Rust atlas layout; roughness bands use GGX importance sampled half vectors.
  static const _specY=128,_diffY=320,_lutY=352;
  static List<double> _cross(List<double>a,List<double>b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]];
  static double _radical(int i){var x=0.0,f=.5;while(i>0){x+=(i&1)*f;i>>=1;f*=.5;}return x;}
  static void _buildIbl(Uint8List atlas){
    for(var band=0;band<=6;band++){
      final diffuse=band==6,rough=(band+1)/6,a2=math.pow(rough,4).toDouble(),samples=diffuse?128:64,w=diffuse?32:64,h=w~/2,offset=diffuse?_diffY:_specY+band*32;
      final directions=<List<double>>[];
      for(var i=0;i<samples;i++){final u=(i+.5)/samples,phi=2*math.pi*_radical(i),s=math.sin(phi),c=math.cos(phi);if(diffuse){final r=math.sqrt(u);directions.add([r*c,r*s,math.sqrt(1-u),1]);}else{final hz=math.sqrt((1-u)/(1+(a2-1)*u)),z=2*hz*hz-1;if(z<=0)continue;final r=2*hz*math.sqrt(1-hz*hz);directions.add([r*c,r*s,z,z]);}}
      final lod=diffuse?1:(rough*2).floor(),sw=width>>lod,sh=height>>lod;var so=0;for(var i=0;i<lod;i++)so+=height>>i;
      for(var y=0;y<h;y++){final theta=math.pi*(y+.5)/h,st=math.sin(theta),ct=math.cos(theta);for(var x=0;x<w;x++){
        final phi=2*math.pi*((x+.5)/w-.5),n=[st*math.sin(phi),ct,st*math.cos(phi)],t=_cross(n[1].abs()>.99?[1.0,0,0]:[0.0,1,0],n),len=math.sqrt(t.fold<double>(0,(a,b)=>a+b*b)),tx=t.map((v)=>v/len).toList(),ty=_cross(n,tx),sum=[0.0,0.0,0.0];var weight=0.0;
        for(final d in directions){final ray=List<double>.generate(3,(j)=>tx[j]*d[0]+ty[j]*d[1]+n[j]*d[2]),uv=_lookupUv(ray,0,0,0),q=_sampleRegion(atlas,uv[0],uv[1],sw,sh,so);for(var j=0;j<3;j++)sum[j]+=q[j]*d[3];weight+=d[3];}
        final pos=((offset+y)*width+x)*4;atlas.setRange(pos,pos+4,_encode(sum.map((v)=>v/weight).toList()));
      }}
    }
    for(var y=0;y<64;y++){for(var x=0;x<64;x++){final i=(y*64+x)*8,p=((_lutY+y)*width+x)*4;for(var k=0;k<4;k++)atlas[p+k]=int.parse(meshIblLutHex.substring(i+2*k,i+2*k+2),radix:16);}}
  }
  List<double> diffuse(List<double> direction,{double yaw=0,double pitch=0,double environmentYaw=0}){final uv=_lookupUv(direction,yaw,pitch,environmentYaw);return _sampleRegion(_atlas,uv[0],uv[1],32,16,_diffY);}
  List<double> specular(List<double> direction,double rough,{double yaw=0,double pitch=0,double environmentYaw=0}){
    final uv=_lookupUv(direction,yaw,pitch,environmentYaw),l=rough.clamp(0.0,1.0)*6,i=l.floor(),t=l-i;
    List<double> lookup(int j)=>j==0?_sampleLevel(uv[0],uv[1],0):_sampleRegion(_atlas,uv[0],uv[1],64,32,_specY+(j-1)*32);
    final a=lookup(i),b=lookup(math.min(i+1,6));return List.generate(3,(j)=>a[j]*(1-t)+b[j]*t);
  }
  List<double> brdf(double nv,double rough){
    final x=(nv*64-.5).clamp(0.0,63.0),y=(rough*64-.5).clamp(0.0,63.0),ix=x.floor(),iy=y.floor(),tx=x-ix,ty=y-iy;
    double p(int x,int y,int k){final i=((_lutY+y)*width+x)*4+2*k;return (_atlas[i]*256+_atlas[i+1])/65535;}
    return List.generate(2,(k){final a=p(ix,iy,k)*(1-tx)+p(math.min(ix+1,63),iy,k)*tx,b=p(ix,math.min(iy+1,63),k)*(1-tx)+p(math.min(ix+1,63),math.min(iy+1,63),k)*tx;return a*(1-ty)+b*ty;});
  }
}
