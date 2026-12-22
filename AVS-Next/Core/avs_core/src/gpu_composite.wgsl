// AVS raster compositor. One pass per layer, ordered back to front.
struct Params {
    sizes: vec4<u32>, // output width/height, source width/height
    placement: vec4<f32>, // normalized x/y, local x/y scales
    rotation_fit: vec4<f32>, // cos, sin, contain fit, opacity
    blend_flags: vec4<u32>, // mode, last layer, reserved, reserved
};
@group(0) @binding(0) var<storage, read> src: array<u32>;
@group(0) @binding(1) var<storage, read_write> dst: array<u32>;
@group(0) @binding(2) var<uniform> p: Params;
@group(0) @binding(3) var<storage, read> paint_src: array<u32>;
// Interpolate premultiplied channels to avoid dark/colored transparent edges.
fn sample_premul(at: vec2<i32>) -> vec4<f32> {
    let coord = vec2<u32>(clamp(at, vec2<i32>(0), vec2<i32>(p.sizes.zw)-vec2<i32>(1)));
    let rgba = unpack4x8unorm(src[coord.y*p.sizes.z+coord.x]);
    if (p.blend_flags.w != 0u) { return rgba; } // isolated canvas is already premultiplied
    let base = vec4<f32>(rgba.rgb*rgba.a, rgba.a);
    if (p.blend_flags.z == 1u) {
        let ink = unpack4x8unorm(paint_src[coord.y*p.sizes.z+coord.x]);
        return vec4<f32>(ink.rgb*ink.a,ink.a) + base*(1.0-ink.a);
    }
    return base;
}
// Blend straight encoded RGB; intermediate canvas stores premultiplied RGBA.
fn blend_rgb(b: vec3<f32>, s: vec3<f32>, mode: u32) -> vec3<f32> {
    switch mode {
        case 1u: { return b*s; }
        case 2u: { return b+s-b*s; }
        case 3u: { return select(2.0*b*s, vec3<f32>(1.0)-2.0*(vec3<f32>(1.0)-b)*(vec3<f32>(1.0)-s), b>vec3<f32>(0.5)); }
        case 4u: { return min(b,s); }
        case 5u: { return max(b,s); }
        default: { return s; }
    }
}
// Composite RGB Levels and natural cubic Curves, 8-bit input/output.
fn whole_level(v:f32)->f32 {return floor(clamp(v,0.0,1.0)*255.0+0.5)/255.0;}
fn levels_gamma402(u:f32,g:f32)->f32 {
    let c=1.0/g;let q=2.2;
    if g<=1.0 || u<=0.0 {return pow(u,c);}
    let a=pow(2.0,g);let join=pow((1.0-c/q)/(a*(1.0-1.0/q)),1.0/(1.0-c));
    if join<=0.0 || u>=join {return pow(u,c);}
    return a*u-(a*join-pow(join,c))*pow(u/join,q);
}
fn levels_params410(v:f32,a:u32,b:u32)->f32 {
    let black=f32(a&255u);let white=f32(b/1000u);
    let gamma=f32(b%1000u)/100.0;
    let u=whole_level((whole_level(v)*255.0-black)/(white-black));
    let t=whole_level(levels_gamma402(u,gamma));
    return whole_level(mix(f32((a>>8u)&255u),f32(a>>16u),t)/255.0);
}
fn levels402(v:f32)->f32 {return levels_params410(v,u32(p.placement.x),u32(p.placement.y));}
fn curves_params410(v:f32,a:u32,b:u32)->f32 {
    let x1=f32(a/256u)/255.0;let y1=f32(a%256u)/255.0;
    let x2=f32(b/256u)/255.0;let y2=f32(b%256u)/255.0;
    let h0=x1;let h1=x2-x1;let h2=1.0-x2;
    let r1=6.0*((y2-y1)/h1-y1/h0);let r2=6.0*((1.0-y2)/h2-(y2-y1)/h1);
    let d1=2.0*(h0+h1);let d2=2.0*(h1+h2);let det=d1*d2-h1*h1;
    let m1=(r1*d2-h1*r2)/det;let m2=(d1*r2-h1*r1)/det;
    let x=whole_level(v);
    var lo=0.0;var hi=x1;var yl=0.0;var yh=y1;var ml=0.0;var mh=m1;
    if x>x2 {lo=x2;hi=1.0;yl=y2;yh=1.0;ml=m2;mh=0.0;}
    else if x>x1 {lo=x1;hi=x2;yl=y1;yh=y2;ml=m1;mh=m2;}
    let h=hi-lo;let t=(x-lo)/h;let s=1.0-t;
    return whole_level(s*yl+t*yh+((s*s*s-s)*ml+(t*t*t-t)*mh)*h*h/6.0);
}
fn curves402(v:f32)->f32 {return curves_params410(v,u32(p.placement.x),u32(p.placement.y));}
// RGB8 master Hue/Saturation (PhotoCraft lightness-first HSL), exposure,
// six-sector monochrome, posterize and threshold. Recipe numbers are exact f32 integers.
fn hsl403(rgb:vec3<f32>,a:f32,b:f32)->vec3<f32>{
    let code=u32(b);let sat=f32(code/201u)/100.0-1.0;let light=f32(code%201u)/100.0-1.0;
    let c=select(rgb*(1.0+light),rgb+(vec3<f32>(1.0)-rgb)*light,light>0.0);
    let hi=max(c.r,max(c.g,c.b));let lo=min(c.r,min(c.g,c.b));let l=(hi+lo)*0.5;let d=hi-lo;
    if d<0.0000001 {return vec3<f32>(l);}
    var h=0.0;
    if hi==c.r {h=(c.g-c.b)/d;} else if hi==c.g {h=(c.b-c.r)/d+2.0;} else {h=(c.r-c.g)/d+4.0;}
    h=fract(h/6.0+a/360.0);
    let s0=d/max(1.0-abs(2.0*l-1.0),0.0000001);
    let s=clamp(select(s0*(1.0+sat),s0/max(1.0-sat,1.0/512.0),sat>0.0),0.0,1.0);
    let chroma=(1.0-abs(2.0*l-1.0))*s;
    let hue=clamp(abs(fract(vec3<f32>(h)+vec3<f32>(0.0,2.0/3.0,1.0/3.0))*6.0-vec3<f32>(3.0))-vec3<f32>(1.0),vec3<f32>(0.0),vec3<f32>(1.0));
    return vec3<f32>(l-chroma*0.5)+chroma*hue;
}
fn exposure403(v:f32,a:f32,b:f32)->f32{
    let q=u32(b);let offset=(f32(q/1000u)-1000.0)/1000.0;let gamma=f32(q%1000u)/100.0;
    return clamp(pow(max(pow(v,2.2)*exp2(a/100.0)+offset,0.0),1.0/(2.2*gamma)),0.0,1.0);
}
fn weight403(a:u32,b:u32,i:u32)->f32{
    let q=select(a,b,i>=3u);return (f32((q>>((i%3u)*8u))&255u)-100.0)/100.0;
}
fn gray403(c:vec3<f32>,a:u32,b:u32)->f32{
    let hi=max(c.r,max(c.g,c.b));let lo=min(c.r,min(c.g,c.b));let mid=c.r+c.g+c.b-hi-lo;
    var primary=4u;var secondary=5u;
    if c.r>=c.g&&c.r>=c.b {primary=0u;} else if c.g>=c.b {primary=2u;}
    if c.b<=c.r&&c.b<=c.g {secondary=1u;} else if c.r<=c.g {secondary=3u;}
    return clamp(lo+(mid-lo)*weight403(a,b,secondary)+(hi-mid)*weight403(a,b,primary),0.0,1.0);
}
fn poster403(v:f32,n:f32)->f32{
    let x=floor(clamp(v,0.0,1.0)*255.0+0.5);return floor(min(floor(x*n/256.0),n-1.0)*255.0/(n-1.0))/255.0;
}
fn threshold403(c:vec3<f32>,a:f32)->f32{
    return select(0.0,1.0,dot(floor(c*255.0+vec3<f32>(0.5)),vec3<f32>(30.0,59.0,11.0))>100.0*a-50.0);
}
// PhotoCraft legacy Vibrance: sRGB transfer, hue-dependent boost in linear light.
fn srgb_decode412(x:f32)->f32{return select(pow((x+0.055)/1.055,2.4),x/12.92,x<=0.04045);}
fn srgb_encode412(x:f32)->f32{return select(1.055*pow(x,1.0/2.4)-0.055,12.92*x,x<=0.0031308);}
fn vibrance412(rgb:vec3<f32>,a:f32,b:f32)->vec3<f32>{
 if a==0.0&&b==0.0{return rgb;}
 var c=vec3<f32>(srgb_decode412(rgb.r),srgb_decode412(rgb.g),srgb_decode412(rgb.b));
 let hi=max(c.r,max(c.g,c.b));let lo=min(c.r,min(c.g,c.b));let d=hi-lo;let v=a/100.0;
 if hi>0.0&&d>1e-9&&v!=0.0{
  let t=clamp(1.0-lo/hi,0.0,1.0);let shape=t*(1.0-t)*(2.0-t+t*t)*hi*max(0.0,1.0-hi);
  var ts=t;var vs=hi;
  if v<0.0{let q=-v;ts=t*(1.0-q/4.0)*(1.0-q+q*t*(1.0+t)/2.0);vs=hi-q*shape;}
  else{var h=0.0;if hi==c.r{h=(c.g-c.b)/d;}else if hi==c.g{h=(c.b-c.r)/d+2.0;}else{h=(c.r-c.g)/d+4.0;}h=fract(h/6.0)*360.0;
   var skin=0.0;if h<=30.0{skin=1.0;}else if h<45.0{skin=(45.0-h)/15.0;}else if h>=300.0{skin=(h-300.0)/60.0;}
   let q=v*(1.0-skin)+0.64*pow(v,1.6)*skin;
   let boost=(0.5001*q+0.0887*q*q)*pow(t,0.4374)*pow(1.0-t,0.7573)*exp((-0.8113+0.5154*q+2.8026*(1.0-t))*max(0.0,1.0-hi));
   ts=min(1.0,t*(1.0+boost));vs=hi+v*shape/4.0;
  }
  let m=vs*(1.0-ts);c=vec3<f32>(m)+(c-vec3<f32>(lo))*((vs-m)/d);
 }
 let gray=0.288*c.r+0.712*c.g;c=clamp(vec3<f32>(gray)+(1.0+b/100.0)*(c-vec3<f32>(gray)),vec3<f32>(0.0),vec3<f32>(1.0));
 return vec3<f32>(srgb_encode412(c.r),srgb_encode412(c.g),srgb_encode412(c.b));
}
fn mask_gray404(at:vec2<i32>)->f32{
    let q=vec2<u32>(clamp(at,vec2<i32>(0),vec2<i32>(p.sizes.zw)-vec2<i32>(1)));
    return f32(paint_src[q.y*p.sizes.z+q.x]&255u)/255.0;
}
fn adjustment_mask404(pixel:vec2<f32>,viewport:vec2<f32>)->f32{
    let origin=vec2<f32>(bitcast<f32>(p.blend_flags.y),bitcast<f32>(p.blend_flags.z));
    let d=pixel-viewport*(vec2<f32>(0.5)+origin);
    let c=p.rotation_fit.x;let s=p.rotation_fit.y;
    let local=vec2<f32>(c*d.x+s*d.y,-s*d.x+c*d.y)/(p.placement.zw*p.rotation_fit.z)+vec2<f32>(p.sizes.zw)*0.5;
    let density=f32(p.blend_flags.w-3u)/100.0;
    if(any(local<vec2<f32>(0.0))||any(local>=vec2<f32>(p.sizes.zw))){return 1.0-density;}
    let center=local-vec2<f32>(0.5);let base=vec2<i32>(floor(center));let f=fract(center);
    let coverage=mix(mix(mask_gray404(base),mask_gray404(base+vec2<i32>(1,0)),f.x),mix(mask_gray404(base+vec2<i32>(0,1)),mask_gray404(base+vec2<i32>(1,1)),f.x),f.y);
    return mix(1.0,coverage,density);
}
fn rgb24_413(v:u32)->vec3<f32>{return vec3<f32>(f32((v>>16u)&255u),f32((v>>8u)&255u),f32(v&255u))/255.0;}
fn gradient_map413(rgb:vec3<f32>,first:u32,last:u32)->vec3<f32>{
    let t=clamp(dot(rgb,vec3<f32>(0.3,0.59,0.11)),0.0,1.0);var lo=0.0;var color=rgb24_413(first);
    for(var j=0u;j<3u;j++){let pos=src[j*2u+1u];if(pos==0u){break;}let hi=f32(pos)/255.0;let next=rgb24_413(src[j*2u]);if(t<=hi){return mix(color,next,clamp((t-lo)/(hi-lo),0.0,1.0));}lo=hi;color=next;}
    return mix(color,rgb24_413(last),clamp((t-lo)/(1.0-lo),0.0,1.0));
}
fn mixer_row413(rgb:vec3<f32>,a:u32,b:u32)->f32{
    let w=vec3<f32>(f32(a%401u)-200.0,f32(a/401u)-200.0,f32(b%401u)-200.0)/100.0;
    return clamp(dot(rgb,w)+(f32(b/401u)-200.0)/100.0,0.0,1.0);
}
// RGB8 Photo Filter: D50 XYZ transmission and encoded luminosity restoration.
fn xyz414(c:vec3<f32>)->vec3<f32>{return vec3<f32>(dot(c,vec3<f32>(0.436074,0.385064,0.143080)),dot(c,vec3<f32>(0.222504,0.716878,0.060618)),dot(c,vec3<f32>(0.013932,0.097104,0.714173)));}
fn rgb414(c:vec3<f32>)->vec3<f32>{return vec3<f32>(dot(c,vec3<f32>(3.133856,-1.616867,-0.490615)),dot(c,vec3<f32>(-0.978768,1.916142,0.033454)),dot(c,vec3<f32>(0.071945,-0.228991,1.405243)));}
fn linear414(c:vec3<f32>)->vec3<f32>{return vec3<f32>(srgb_decode412(c.r),srgb_decode412(c.g),srgb_decode412(c.b));}
fn encoded414(v:f32)->f32{if v<=0.0031308{return 12.92*v;}return 1.055*pow(v,1.0/2.4)-0.055;}
fn filter414(rgb:vec3<f32>,color:u32,settings:u32)->vec3<f32>{
 let density=f32(settings%101u)/100.0;if density==0.0{return rgb;}
 let trans=mix(vec3<f32>(1.0),xyz414(linear414(rgb24_413(color)))/vec3<f32>(0.96422,1.0,0.82521),density);
 let f=rgb414(xyz414(linear414(rgb))*trans);var c=vec3<f32>(encoded414(f.r),encoded414(f.g),encoded414(f.b));
 if settings>=101u{let w=vec3<f32>(0.3,0.59,0.11);let l=dot(rgb,w);c+=vec3<f32>(l-dot(c,w));let n=min(c.r,min(c.g,c.b));let x=max(c.r,max(c.g,c.b));if n<0.0{c=vec3<f32>(l)+(c-vec3<f32>(l))*l/max(l-n,0.0000001);}if x>1.0{c=vec3<f32>(l)+(c-vec3<f32>(l))*(1.0-l)/max(x-l,0.0000001);}}
 return clamp(c,vec3<f32>(0.0),vec3<f32>(1.0));
}
// Selective Color: 9 ranges, signed CMYK percentages in the existing read-only table.
// .cube red-fastest RGB8 table. Tetrahedral (default) or trilinear.
fn lookup_node415(q:vec3<u32>,n:u32)->vec3<f32>{return unpack4x8unorm(src[q.x+n*(q.y+n*q.z)]).rgb;}
fn lookup415(rgb:vec3<f32>,n:u32,trilinear:bool)->vec3<f32>{
 let x=clamp(rgb,vec3<f32>(0.0),vec3<f32>(1.0))*f32(n-1u);
 let q=min(vec3<u32>(floor(x)),vec3<u32>(n-2u));let f=x-vec3<f32>(q);
 let r=vec3<u32>(1u,0u,0u);let g=vec3<u32>(0u,1u,0u);let b=vec3<u32>(0u,0u,1u);
 let lo=lookup_node415(q,n);let hi=lookup_node415(q+r+g+b,n);
 if trilinear{return mix(mix(mix(lo,lookup_node415(q+r,n),f.x),mix(lookup_node415(q+g,n),lookup_node415(q+r+g,n),f.x),f.y),mix(mix(lookup_node415(q+b,n),lookup_node415(q+b+r,n),f.x),mix(lookup_node415(q+b+g,n),hi,f.x),f.y),f.z);}
 var a=r;var d=g;var u=f.x;var v=f.y;var w=f.z;
 if f.x>=f.y {if f.y<f.z {if f.x>=f.z {d=b;v=f.z;w=f.y;}else{a=b;d=r;u=f.z;v=f.x;w=f.y;}}}
 else {if f.x>=f.z {a=g;d=r;u=f.y;v=f.x;w=f.z;}else if f.y>=f.z {a=g;d=b;u=f.y;v=f.z;w=f.x;}else{a=b;d=g;u=f.z;v=f.y;w=f.x;}}
 return lo*(1.0-u)+lookup_node415(q+a,n)*(u-v)+lookup_node415(q+a+d,n)*(v-w)+hi*w;
}
fn selective414(c:vec3<f32>,relative:bool)->vec3<f32>{
 let hi=max(c.r,max(c.g,c.b));let lo=min(c.r,min(c.g,c.b));let mid=c.r+c.g+c.b-hi-lo;
 var weights=array<f32,9>(select(0.0,hi-mid,c.r>=hi),select(0.0,mid-lo,c.b<=lo),select(0.0,hi-mid,c.g>=hi),select(0.0,mid-lo,c.r<=lo),select(0.0,hi-mid,c.b>=hi),select(0.0,mid-lo,c.g<=lo),max(0.0,2.0*(lo-0.5)),clamp(1.0-abs(hi-0.5)-abs(lo-0.5),0.0,1.0),max(0.0,2.0*(0.5-hi)));
 let ink=vec3<f32>(1.0)-c;var delta=vec3<f32>(0.0);
 for(var i=0u;i<9u;i++){let k=f32(src[i+9u])-100.0;let d=(vec3<f32>(f32(src[i]),f32(src[256u+i]),f32(src[512u+i]))-vec3<f32>(100.0)+vec3<f32>(k))/100.0;let factor=select(min(vec3<f32>(1.0),2.0*ink),min(vec3<f32>(1.0),2.0*c),d>vec3<f32>(0.0));delta+=d*select(factor,ink,relative)*weights[i];}
 return clamp(c-delta,vec3<f32>(0.0),vec3<f32>(1.0));
}
@compute @workgroup_size(8, 8)
fn main(@builtin(global_invocation_id) gid: vec3<u32>) {
    if (gid.x >= p.sizes.x || gid.y >= p.sizes.y) { return; }
    let viewport = vec2<f32>(p.sizes.xy);
    let source = vec2<f32>(p.sizes.zw);
    let d = vec2<f32>(gid.xy) + vec2<f32>(0.5) - viewport * (vec2<f32>(0.5) + p.placement.xy);
    let c = p.rotation_fit.x;
    let s = p.rotation_fit.y;
    let local = vec2<f32>(c*d.x+s*d.y, -s*d.x+c*d.y) / (p.placement.zw*p.rotation_fit.z) + source*0.5;
    let i = gid.y*p.sizes.x+gid.x;
    let bg = unpack4x8unorm(dst[i]);
    // Adjust the accumulated lower layers in this isolated group, in straight RGB.
    // The affine transform is mixed with identity before final clamping, as in the canvas matrix.
    if (p.blend_flags.w == 2u || p.blend_flags.w >= 3u) {
        if (bg.a > 0.0) {
            let rgb = clamp(bg.rgb/bg.a,vec3<f32>(0.0),vec3<f32>(1.0));
            var corrected = rgb;
            switch p.blend_flags.x {
                case 1u: { corrected = (rgb-vec3<f32>(0.5))*(1.0+p.placement.y/100.0)+vec3<f32>(0.5+p.placement.x/255.0); }
                case 2u: { let y = dot(rgb,vec3<f32>(0.2126,0.7152,0.0722)); corrected = vec3<f32>(y)+(rgb-vec3<f32>(y))*(1.0+p.placement.x/100.0); }
                case 3u: { corrected = vec3<f32>(1.0)-rgb; }
                case 4u: { corrected = vec3<f32>(levels402(rgb.r),levels402(rgb.g),levels402(rgb.b)); }
                case 5u: { corrected = vec3<f32>(curves402(rgb.r),curves402(rgb.g),curves402(rgb.b)); }
                case 6u: { corrected = hsl403(rgb,p.placement.x,p.placement.y); }
                case 7u: { corrected = vec3<f32>(exposure403(rgb.r,p.placement.x,p.placement.y),exposure403(rgb.g,p.placement.x,p.placement.y),exposure403(rgb.b,p.placement.x,p.placement.y)); }
                case 8u: { corrected = vec3<f32>(gray403(rgb,u32(p.placement.x),u32(p.placement.y))); }
                case 9u: { corrected = vec3<f32>(poster403(rgb.r,p.placement.x),poster403(rgb.g,p.placement.x),poster403(rgb.b,p.placement.x)); }
                case 10u: { corrected = vec3<f32>(threshold403(rgb,p.placement.x)); }
                case 11u: { corrected = vec3<f32>(levels402(levels_params410(rgb.r,src[0],src[1])),levels402(levels_params410(rgb.g,src[2],src[3])),levels402(levels_params410(rgb.b,src[4],src[5]))); }
                case 12u: { corrected = vec3<f32>(curves402(curves_params410(rgb.r,src[0],src[1])),curves402(curves_params410(rgb.g,src[2],src[3])),curves402(curves_params410(rgb.b,src[4],src[5]))); }
                case 13u: { corrected = vec3<f32>(f32(src[u32(floor(rgb.r*255.0+0.5))]),f32(src[256u+u32(floor(rgb.g*255.0+0.5))]),f32(src[512u+u32(floor(rgb.b*255.0+0.5))]))/255.0; }
                case 14u: { corrected = vibrance412(rgb,p.placement.x,p.placement.y); }
                case 15u: { corrected = gradient_map413(rgb,u32(p.placement.x),u32(p.placement.y)); }
                case 16u: { let red=mixer_row413(rgb,src[0],src[1]); corrected=select(vec3<f32>(red,mixer_row413(rgb,src[2],src[3]),mixer_row413(rgb,src[4],src[5])),vec3<f32>(red),p.placement.x==1.0); }
                case 17u: { corrected=filter414(rgb,u32(p.placement.x),u32(p.placement.y)); }
                case 18u: { corrected=selective414(rgb,p.placement.x==1.0); }
                case 19u: { corrected=lookup415(rgb,u32(p.placement.x),p.placement.y==1.0); }
                default: {}
            }
            if(p.blend_flags.w==2u){dst[i] = pack4x8unorm(vec4<f32>(clamp(mix(rgb,corrected,p.rotation_fit.w),vec3<f32>(0.0),vec3<f32>(1.0))*bg.a,bg.a));}
            else{let weight=p.rotation_fit.w*adjustment_mask404(vec2<f32>(gid.xy)+vec2<f32>(0.5),viewport);if(weight>0.0){dst[i]=pack4x8unorm(vec4<f32>(clamp(mix(rgb,corrected,weight),vec3<f32>(0.0),vec3<f32>(1.0))*bg.a,bg.a));}}
        }
        return;
    }
    let last = p.blend_flags.y != 0u;
    if (any(local < vec2<f32>(0.0)) || any(local >= source)) {
        if (last) { dst[i] = pack4x8unorm(vec4<f32>(bg.rgb,1.0)); }
        return;
    }
    let center = local-vec2<f32>(0.5);
    let base = vec2<i32>(floor(center));
    let f = fract(center);
    let fg = mix(mix(sample_premul(base),sample_premul(base+vec2<i32>(1,0)),f.x),
                 mix(sample_premul(base+vec2<i32>(0,1)),sample_premul(base+vec2<i32>(1,1)),f.x),f.y);
    // Wipe is a screen-space mask on the already composited incoming slide.
    // Keep final flattening even on the unrevealed side of the boundary.
    var gain = p.rotation_fit.w;
    if (p.blend_flags.w == 1u) {
        let direction = p.blend_flags.z & 255u;
        let progress = f32(p.blend_flags.z >> 8u)/65535.0;
        let uv = (vec2<f32>(gid.xy)+vec2<f32>(0.5))/viewport;
        var coordinate = uv.x;
        if (direction == 4u) { coordinate = 1.0-uv.x; }
        if (direction == 5u) { coordinate = uv.y; }
        if (direction == 6u) { coordinate = 1.0-uv.y; }
        if (direction >= 3u && direction <= 6u) { gain *= select(0.0,1.0,coordinate < progress); }
    }
    let a = fg.a*gain;
    let source_premul = fg.rgb*gain;
    // Clipped normal raster: source-atop the base accumulator, alpha invariant.
    if (p.blend_flags.w == 0u && p.blend_flags.z == 2u) {
        dst[i] = pack4x8unorm(vec4<f32>(bg.rgb*(1.0-a)+source_premul*bg.a,bg.a));
        return;
    }
    var rgb = bg.rgb*(1.0-a)+source_premul;
    if (p.blend_flags.x != 0u && bg.a > 0.0 && a > 0.0) {
        let b = clamp(bg.rgb/bg.a,vec3<f32>(0.0),vec3<f32>(1.0));
        let s = clamp(fg.rgb/fg.a,vec3<f32>(0.0),vec3<f32>(1.0));
        rgb = bg.rgb*(1.0-a)+source_premul*(1.0-bg.a)+a*bg.a*blend_rgb(b,s,p.blend_flags.x);
    }
    let alpha = a+bg.a*(1.0-a);
    // Flatten against black only after all layers, including uncovered pixels.
    dst[i] = pack4x8unorm(vec4<f32>(rgb,select(alpha,1.0,last)));
}
