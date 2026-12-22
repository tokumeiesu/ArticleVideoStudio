import 'dart:typed_data';

/// Inochi INP texture format 1, TGA true-colour (uncompressed or RLE).
/// Decode into top-left RGBA; bounds are checked before allocation or each packet.
class PuppetTga606 {
  PuppetTga606(this.width,this.height,this.rgba);
  final int width,height;
  final Uint8List rgba;
  static (int,int) dimensions(Uint8List b){
    if(b.length<18||b[1]!=0||!const [2,10].contains(b[2])||!const [24,32].contains(b[16])||(b[17]&0xc0)!=0)throw const FormatException('未対応TGA形式');
    final w=b[12]|(b[13]<<8),h=b[14]|(b[15]<<8);
    if(w<1||h<1||w>4096||h>4096)throw const FormatException('TGA寸法上限');return (w,h);
  }
  static PuppetTga606 decode(Uint8List b){
    final (w,h)=dimensions(b);final out=Uint8List(w*h*4),stride=b[16]~/8;var pos=18+b[0],i=0;
    if(pos>b.length)throw const FormatException('TGAヘッダー不足');
    void pixel(int p){if(p+stride>b.length||i>=w*h)throw const FormatException('TGAピクセル不足');final row=i~/w,col=i%w,y=(b[17]&32)!=0?row:h-1-row,x=(b[17]&16)!=0?w-1-col:col,o=(y*w+x)*4;final alpha=stride==4?b[p+3]:255;out[o]=(b[p+2]*alpha+127)~/255;out[o+1]=(b[p+1]*alpha+127)~/255;out[o+2]=(b[p]*alpha+127)~/255;out[o+3]=alpha;i++;}
    while(i<w*h){if(b[2]==2){pixel(pos);pos+=stride;continue;}if(pos>=b.length)throw const FormatException('TGA RLE不足');final packet=b[pos++],count=(packet&127)+1;if(count>w*h-i)throw const FormatException('TGA RLE超過');if((packet&128)!=0){for(var j=0;j<count;j++){pixel(pos);}pos+=stride;}else{for(var j=0;j<count;j++){pixel(pos);pos+=stride;}}}
    return PuppetTga606(w,h,out);
  }
}
