#version 460 core
#include <flutter/runtime_effect.glsl>
uniform vec2 uSize;
uniform float uMode;
uniform vec4 uTone; // black, white, outBlack, outWhite OR x1, y1, x2, y2
uniform float uGamma;
uniform float uOpacity;
uniform float uMaskEnabled;
uniform float uMaskDensity;
uniform vec2 uMaskSize;
uniform vec2 uRed;
uniform vec2 uGreen;
uniform vec2 uBlue;
uniform sampler2D uImage;
uniform sampler2D uMask;
uniform sampler2D uCurve411;
out vec4 fragColor;
float wholeLevel(float v) {return floor(clamp(v,0.0,1.0)*255.0+0.5)/255.0;}
float gammaTone(float u,float g) {
    float c=1.0/g,q=2.2;
    if(g<=1.0||u<=0.0)return pow(u,c);
    float a=pow(2.0,g),join=pow((1.0-c/q)/(a*(1.0-1.0/q)),1.0/(1.0-c));
    if(join<=0.0||u>=join)return pow(u,c);
    return a*u-(a*join-pow(join,c))*pow(u/join,q);
}
float levelsParams410(float v,vec4 tone,float gamma) {
    float black=tone.x,white=tone.y;
    float u=wholeLevel((wholeLevel(v)*255.0-black)/(white-black));
    float t=wholeLevel(gammaTone(u,gamma));
    return wholeLevel(mix(tone.z,tone.w,t)/255.0);
}
float levels(float v){return levelsParams410(v,uTone,uGamma);}
float curvesParams410(float v,vec4 tone) {
    float x1=tone.x,y1=tone.y;
    float x2=tone.z,y2=tone.w;
    float h0=x1,h1=x2-x1,h2=1.0-x2;
    float r1=6.0*((y2-y1)/h1-y1/h0),r2=6.0*((1.0-y2)/h2-(y2-y1)/h1);
    float d1=2.0*(h0+h1),d2=2.0*(h1+h2),det=d1*d2-h1*h1;
    float m1=(r1*d2-h1*r2)/det,m2=(d1*r2-h1*r1)/det;
    float x=wholeLevel(v);
    float lo=0.0,hi=x1,yl=0.0,yh=y1,ml=0.0,mh=m1;
    if(x>x2){lo=x2;hi=1.0;yl=y2;yh=1.0;ml=m2;mh=0.0;}
    else if(x>x1){lo=x1;hi=x2;yl=y1;yh=y2;ml=m1;mh=m2;}
    float h=hi-lo,t=(x-lo)/h,s=1.0-t;
    return wholeLevel(s*yl+t*yh+((s*s*s-s)*ml+(t*t*t-t)*mh)*h*h/6.0);
}
float curves(float v){return curvesParams410(v,uTone);}
float channelLevels410(float v,vec2 p){return levelsParams410(v,vec4(mod(p.x,256.0),floor(p.y/1000.0),mod(floor(p.x/256.0),256.0),floor(p.x/65536.0)),mod(p.y,1000.0)/100.0);}
float channelCurves410(float v,vec2 p){return curvesParams410(v,vec4(floor(p.x/256.0),mod(p.x,256.0),floor(p.y/256.0),mod(p.y,256.0))/255.0);}
vec3 hsl403(vec3 rgb,float a,float b){
    float sat=floor(b/201.0)/100.0-1.0,light=mod(b,201.0)/100.0-1.0;
    vec3 c=light>0.0?rgb+(vec3(1.0)-rgb)*light:rgb*(1.0+light);
    float hi=max(c.r,max(c.g,c.b)),lo=min(c.r,min(c.g,c.b)),l=(hi+lo)*0.5,d=hi-lo;
    if(d<0.0000001)return vec3(l);
    float h=hi==c.r?(c.g-c.b)/d:hi==c.g?(c.b-c.r)/d+2.0:(c.r-c.g)/d+4.0;
    h=fract(h/6.0+a/360.0);
    float s0=d/max(1.0-abs(2.0*l-1.0),0.0000001);
    float s=clamp(sat>0.0?s0/max(1.0-sat,1.0/512.0):s0*(1.0+sat),0.0,1.0);
    float chroma=(1.0-abs(2.0*l-1.0))*s;
    vec3 hue=clamp(abs(fract(vec3(h)+vec3(0.0,2.0/3.0,1.0/3.0))*6.0-3.0)-1.0,0.0,1.0);
    return vec3(l-chroma*0.5)+chroma*hue;
}
float exposure403(float v,float a,float b){
    float offset=(floor(b/1000.0)-1000.0)/1000.0,gamma=mod(b,1000.0)/100.0;
    return clamp(pow(max(pow(v,2.2)*exp2(a/100.0)+offset,0.0),1.0/(2.2*gamma)),0.0,1.0);
}
float weight403(float a,float b,float i){float q=i>=3.0?b:a;return (mod(floor(q/exp2(mod(i,3.0)*8.0)),256.0)-100.0)/100.0;}
float gray403(vec3 c,float a,float b){
    float hi=max(c.r,max(c.g,c.b)),lo=min(c.r,min(c.g,c.b)),mid=c.r+c.g+c.b-hi-lo;
    float primary=c.r>=c.g&&c.r>=c.b?0.0:c.g>=c.b?2.0:4.0;
    float secondary=c.b<=c.r&&c.b<=c.g?1.0:c.r<=c.g?3.0:5.0;
    return clamp(lo+(mid-lo)*weight403(a,b,secondary)+(hi-mid)*weight403(a,b,primary),0.0,1.0);
}
float poster403(float v,float n){float x=floor(clamp(v,0.0,1.0)*255.0+0.5);return floor(min(floor(x*n/256.0),n-1.0)*255.0/(n-1.0))/255.0;}
float threshold403(vec3 c,float a){return dot(floor(c*255.0+0.5),vec3(30.0,59.0,11.0))>100.0*a-50.0?1.0:0.0;}
// PhotoCraft legacy Vibrance in sRGB linear light.
float srgbDecode412(float x){return x<=0.04045?x/12.92:pow((x+0.055)/1.055,2.4);}
float srgbEncode412(float x){return x<=0.0031308?12.92*x:1.055*pow(x,1.0/2.4)-0.055;}
vec3 vibrance412(vec3 rgb,float a,float b){
 if(a==0.0&&b==0.0)return rgb;
 vec3 c=vec3(srgbDecode412(rgb.r),srgbDecode412(rgb.g),srgbDecode412(rgb.b));
 float hi=max(c.r,max(c.g,c.b)),lo=min(c.r,min(c.g,c.b)),d=hi-lo,v=a/100.0;
 if(hi>0.0&&d>1e-9&&v!=0.0){
  float t=clamp(1.0-lo/hi,0.0,1.0),shape=t*(1.0-t)*(2.0-t+t*t)*hi*max(0.0,1.0-hi),ts=t,vs=hi;
  if(v<0.0){float q=-v;ts=t*(1.0-q/4.0)*(1.0-q+q*t*(1.0+t)/2.0);vs=hi-q*shape;}
  else{float h=hi==c.r?(c.g-c.b)/d:hi==c.g?(c.b-c.r)/d+2.0:(c.r-c.g)/d+4.0;h=fract(h/6.0)*360.0;
   float skin=h<=30.0?1.0:h<45.0?(45.0-h)/15.0:h>=300.0?(h-300.0)/60.0:0.0;
   float q=v*(1.0-skin)+0.64*pow(v,1.6)*skin;
   float boost=(0.5001*q+0.0887*q*q)*pow(t,0.4374)*pow(1.0-t,0.7573)*exp((-0.8113+0.5154*q+2.8026*(1.0-t))*max(0.0,1.0-hi));
   ts=min(1.0,t*(1.0+boost));vs=hi+v*shape/4.0;
  }
  float m=vs*(1.0-ts);c=vec3(m)+(c-vec3(lo))*((vs-m)/d);
 }
 float gray=0.288*c.r+0.712*c.g;c=clamp(vec3(gray)+(1.0+b/100.0)*(c-vec3(gray)),0.0,1.0);
 return vec3(srgbEncode412(c.r),srgbEncode412(c.g),srgbEncode412(c.b));
}
float mask404(vec2 uv){
    vec2 size=uMaskSize,at=uv*size-vec2(0.5),base=floor(at),f=fract(at);
    vec2 a=(clamp(base,vec2(0.0),size-1.0)+0.5)/size;
    vec2 b=(clamp(base+vec2(1.0,0.0),vec2(0.0),size-1.0)+0.5)/size;
    vec2 c=(clamp(base+vec2(0.0,1.0),vec2(0.0),size-1.0)+0.5)/size;
    vec2 d=(clamp(base+vec2(1.0),vec2(0.0),size-1.0)+0.5)/size;
    return mix(1.0,mix(mix(texture(uMask,a).r,texture(uMask,b).r,f.x),mix(texture(uMask,c).r,texture(uMask,d).r,f.x),f.y),uMaskDensity);
}
vec3 rgb24_413(float v){return vec3(floor(v/65536.0),mod(floor(v/256.0),256.0),mod(v,256.0))/255.0;}
vec3 gradientMap413(vec3 rgb){
    float t=clamp(dot(rgb,vec3(0.3,0.59,0.11)),0.0,1.0),lo=0.0;vec3 color=rgb24_413(uTone.x);
    // Explicit constant stop branches: no dynamic loop exit in SkSL.
    if(uRed.y>0.0){
        float hi=uRed.y/255.0;vec3 next=rgb24_413(uRed.x);
        if(t<=hi)return mix(color,next,clamp((t-lo)/(hi-lo),0.0,1.0));
        lo=hi;color=next;
        if(uGreen.y>0.0){
            hi=uGreen.y/255.0;next=rgb24_413(uGreen.x);
            if(t<=hi)return mix(color,next,clamp((t-lo)/(hi-lo),0.0,1.0));
            lo=hi;color=next;
            if(uBlue.y>0.0){
                hi=uBlue.y/255.0;next=rgb24_413(uBlue.x);
                if(t<=hi)return mix(color,next,clamp((t-lo)/(hi-lo),0.0,1.0));
                lo=hi;color=next;
            }
        }
    }
    return mix(color,rgb24_413(uTone.y),clamp((t-lo)/(1.0-lo),0.0,1.0));
}
float mixerRow413(vec3 rgb,vec2 p){vec3 w=(vec3(mod(p.x,401.0),floor(p.x/401.0),mod(p.y,401.0))-200.0)/100.0;return clamp(dot(rgb,w)+(floor(p.y/401.0)-200.0)/100.0,0.0,1.0);}
// Same D50 transform and RGB8 luminosity preservation as GPU compositor.
vec3 xyz414(vec3 c){return vec3(dot(c,vec3(0.436074,0.385064,0.143080)),dot(c,vec3(0.222504,0.716878,0.060618)),dot(c,vec3(0.013932,0.097104,0.714173)));}
vec3 rgb414(vec3 c){return vec3(dot(c,vec3(3.133856,-1.616867,-0.490615)),dot(c,vec3(-0.978768,1.916142,0.033454)),dot(c,vec3(0.071945,-0.228991,1.405243)));}
vec3 linear414(vec3 c){return vec3(srgbDecode412(c.r),srgbDecode412(c.g),srgbDecode412(c.b));}
float encoded414(float v){return v<=0.0031308?12.92*v:1.055*pow(v,1.0/2.4)-0.055;}
vec3 filter414(vec3 rgb){
 float density=mod(uTone.y,101.0)/100.0;if(density==0.0)return rgb;
 vec3 trans=mix(vec3(1.0),xyz414(linear414(rgb24_413(uTone.x)))/vec3(0.96422,1.0,0.82521),density);
 vec3 f=rgb414(xyz414(linear414(rgb))*trans),c=vec3(encoded414(f.r),encoded414(f.g),encoded414(f.b));
 if(uTone.y>=101.0){vec3 w=vec3(0.3,0.59,0.11);float l=dot(rgb,w);c+=vec3(l-dot(c,w));float n=min(c.r,min(c.g,c.b)),x=max(c.r,max(c.g,c.b));if(n<0.0)c=vec3(l)+(c-vec3(l))*l/max(l-n,0.0000001);if(x>1.0)c=vec3(l)+(c-vec3(l))*(1.0-l)/max(x-l,0.0000001);}
 return clamp(c,0.0,1.0);
}
// Atlas x=r+n*g, y=b, texel-center sampling.
vec3 lookupNode415(vec3 q,float n){return texture(uCurve411,vec2((q.x+n*q.y+0.5)/(n*n),(q.z+0.5)/n)).rgb;}
vec3 lookup415(vec3 rgb){
 float n=uTone.x;vec3 x=clamp(rgb,0.0,1.0)*(n-1.0),q=min(floor(x),vec3(n-2.0)),f=x-q;
 vec3 r=vec3(1,0,0),g=vec3(0,1,0),b=vec3(0,0,1),lo=lookupNode415(q,n),hi=lookupNode415(q+r+g+b,n);
 if(uTone.y==1.0)return mix(mix(mix(lo,lookupNode415(q+r,n),f.x),mix(lookupNode415(q+g,n),lookupNode415(q+r+g,n),f.x),f.y),mix(mix(lookupNode415(q+b,n),lookupNode415(q+b+r,n),f.x),mix(lookupNode415(q+b+g,n),hi,f.x),f.y),f.z);
 vec3 a=r,d=g;float u=f.x,v=f.y,w=f.z;
 if(f.x>=f.y){if(f.y<f.z){if(f.x>=f.z){d=b;v=f.z;w=f.y;}else{a=b;d=r;u=f.z;v=f.x;w=f.y;}}}
 else {if(f.x>=f.z){a=g;d=r;u=f.y;v=f.x;w=f.z;}else if(f.y>=f.z){a=g;d=b;u=f.y;v=f.z;w=f.x;}else{a=b;d=g;u=f.z;v=f.y;w=f.x;}}
 return lo*(1.0-u)+lookupNode415(q+a,n)*(u-v)+lookupNode415(q+a+d,n)*(v-w)+hi*w;
}
// Constant atlas coordinates and scalar weights avoid local array constructors
// and dynamically indexed arrays in the Flutter runtime-effect SkSL backend.
vec3 selectiveTerm414(vec3 c,vec3 ink,float i,float weight){
 float k=floor(texture(uCurve411,vec2((i+9.5)/256.0,0.5)).r*255.0+0.5)-100.0;
 vec3 d=(floor(texture(uCurve411,vec2((i+0.5)/256.0,0.5)).rgb*255.0+0.5)-100.0+k)/100.0;
 vec3 factor=mix(min(vec3(1.0),2.0*ink),min(vec3(1.0),2.0*c),step(vec3(0.0),d));
 return d*(uTone.x==1.0?ink:factor)*weight;
}
vec3 selective414(vec3 c){
 float hi=max(c.r,max(c.g,c.b)),lo=min(c.r,min(c.g,c.b)),mid=c.r+c.g+c.b-hi-lo;
 vec3 ink=vec3(1.0)-c,delta=vec3(0.0);
 delta+=selectiveTerm414(c,ink,0.0,c.r>=hi?hi-mid:0.0);
 delta+=selectiveTerm414(c,ink,1.0,c.b<=lo?mid-lo:0.0);
 delta+=selectiveTerm414(c,ink,2.0,c.g>=hi?hi-mid:0.0);
 delta+=selectiveTerm414(c,ink,3.0,c.r<=lo?mid-lo:0.0);
 delta+=selectiveTerm414(c,ink,4.0,c.b>=hi?hi-mid:0.0);
 delta+=selectiveTerm414(c,ink,5.0,c.g<=lo?mid-lo:0.0);
 delta+=selectiveTerm414(c,ink,6.0,max(0.0,2.0*(lo-0.5)));
 delta+=selectiveTerm414(c,ink,7.0,clamp(1.0-abs(hi-0.5)-abs(lo-0.5),0.0,1.0));
 delta+=selectiveTerm414(c,ink,8.0,max(0.0,2.0*(0.5-hi)));
 return clamp(c-delta,0.0,1.0);
}
void main(){
    vec4 bg=texture(uImage,FlutterFragCoord().xy/uSize);
    if(bg.a<=0.0){fragColor=vec4(0.0);}else{
    vec3 rgb=clamp(bg.rgb/bg.a,0.0,1.0);
    vec3 c=rgb;
    if(uMode<1.5)c=(rgb-vec3(0.5))*(1.0+uTone.y/100.0)+vec3(0.5+uTone.x/255.0);
    else if(uMode<2.5){float y=dot(rgb,vec3(0.2126,0.7152,0.0722));c=vec3(y)+(rgb-vec3(y))*(1.0+uTone.x/100.0);}
    else if(uMode<3.5)c=vec3(1.0)-rgb;
    else if(uMode<4.5)c=vec3(levels(rgb.r),levels(rgb.g),levels(rgb.b));
    else if(uMode<5.5)c=vec3(curves(rgb.r),curves(rgb.g),curves(rgb.b));
    else if(uMode<6.5)c=hsl403(rgb,uTone.x,uTone.y);
    else if(uMode<7.5)c=vec3(exposure403(rgb.r,uTone.x,uTone.y),exposure403(rgb.g,uTone.x,uTone.y),exposure403(rgb.b,uTone.x,uTone.y));
    else if(uMode<8.5)c=vec3(gray403(rgb,uTone.x,uTone.y));
    else if(uMode<9.5)c=vec3(poster403(rgb.r,uTone.x),poster403(rgb.g,uTone.x),poster403(rgb.b,uTone.x));
    else if(uMode<10.5)c=vec3(threshold403(rgb,uTone.x));
    else if(uMode<11.5)c=vec3(levels(channelLevels410(rgb.r,uRed)),levels(channelLevels410(rgb.g,uGreen)),levels(channelLevels410(rgb.b,uBlue)));
    else if(uMode<12.5)c=vec3(curves(channelCurves410(rgb.r,uRed)),curves(channelCurves410(rgb.g,uGreen)),curves(channelCurves410(rgb.b,uBlue)));
    else if(uMode>18.5)c=lookup415(rgb);
    else if(uMode>17.5)c=selective414(rgb);
    else if(uMode>16.5)c=filter414(rgb);
    else if(uMode>15.5){float r=mixerRow413(rgb,uRed);c=uTone.x==1.0?vec3(r):vec3(r,mixerRow413(rgb,uGreen),mixerRow413(rgb,uBlue));}
    else if(uMode>14.5)c=gradientMap413(rgb);
    else if(uMode>13.5)c=vibrance412(rgb,uTone.x,uTone.y);
    else {vec3 x=(floor(rgb*255.0+0.5)+0.5)/256.0;c=vec3(texture(uCurve411,vec2(x.r,0.5)).r,texture(uCurve411,vec2(x.g,0.5)).g,texture(uCurve411,vec2(x.b,0.5)).b);}
    if(uMaskEnabled<0.5)fragColor=vec4(clamp(mix(rgb,c,uOpacity),0.0,1.0)*bg.a,bg.a);
    else fragColor=vec4(clamp(mix(rgb,c,uOpacity*mask404(FlutterFragCoord().xy/uSize)),0.0,1.0)*bg.a,bg.a);
    }
}
