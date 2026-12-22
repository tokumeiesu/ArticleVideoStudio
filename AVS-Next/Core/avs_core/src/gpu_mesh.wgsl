// GPU geometry transformation and corner-normal lighting. Each instance is a triangle.
struct ExtraLight { direction:vec4<f32>, color:vec4<f32>, position:vec4<f32>, right:vec4<f32>, up:vec4<f32> };
struct Settings {
    scale: vec4<f32>, // xyz scale, w specular strength
    rotation: vec4<f32>, // xyz radians, w roughness
    camera: vec4<f32>, // yaw, pitch, ambient, perspective flag
    light: vec4<f32>, // xyz direction, w unlit flag
    rgb: vec4<f32>, // xyz 0..255, w self-emission strength
    normal_settings: vec4<f32>, // x normal strength, y HDR strength, z HDR yaw, w HDR present
    extra_lights: array<ExtraLight,7>,
};
@group(0) @binding(0) var<uniform> settings: Settings;
@group(0) @binding(1) var base_map: texture_2d<f32>;
@group(0) @binding(2) var normal_map: texture_2d<f32>;
@group(0) @binding(3) var orm_map: texture_2d<f32>;
@group(0) @binding(4) var environment_map: texture_2d<f32>;
struct GraphInstruction { op:vec4<u32>, data:vec4<f32> , extra:vec4<u32>, more:vec4<f32>, };
struct GraphProgram { header:vec4<u32>, optical:vec4<u32>, nodes:array<GraphInstruction,32> };
@group(0) @binding(5) var<uniform> graph:GraphProgram;
@group(0) @binding(6) var graph_images: texture_2d<f32>;
@group(0) @binding(7) var shadow_map: texture_depth_2d_array;
@group(0) @binding(8) var<uniform> shadow_settings: vec4<f32>; // strength, world bias, exposure EV, tone mode + 4 if background
struct VertexOut {
    @builtin(position) position: vec4<f32>,
    @location(8) light_position: vec3<f32>,
    @location(0) @interpolate(flat) rgb: vec3<f32>,
    @location(1) @interpolate(flat) material: vec4<f32>,
    @location(2) normal: vec3<f32>,
    @location(3) @interpolate(flat) face_normal: vec3<f32>,
    @location(4) uv_weight: vec3<f32>,
    @location(7) @interpolate(flat) optics: vec3<f32>,
    @location(6) @interpolate(flat) pbr: vec3<f32>, // metallic, AO, enabled
    @location(5) @interpolate(flat) tangent: vec4<f32>, // xyz tangent, w handedness (0 invalid)
};
fn rotate_x(p: vec3<f32>, a: f32) -> vec3<f32> {
    let s = sin(a); let c = cos(a);
    return vec3<f32>(p.x, c*p.y-s*p.z, s*p.y+c*p.z);
}
fn rotate_y(p: vec3<f32>, a: f32) -> vec3<f32> {
    let s = sin(a); let c = cos(a);
    return vec3<f32>(c*p.x+s*p.z, p.y, -s*p.x+c*p.z);
}
fn rotate_z(p: vec3<f32>, a: f32) -> vec3<f32> {
    let s = sin(a); let c = cos(a);
    return vec3<f32>(c*p.x-s*p.y, s*p.x+c*p.y, p.z);
}
fn rotate_to_camera(p: vec3<f32>) -> vec3<f32> {
    let q = rotate_z(rotate_y(rotate_x(p, settings.rotation.x), settings.rotation.y), settings.rotation.z);
    return rotate_x(rotate_y(q, settings.camera.x), settings.camera.y);
}
// Same light basis in the depth pass and fragment lookup. Larger depth is nearer light.
fn light_position(v:vec3<f32>,direction:vec3<f32>)->vec3<f32>{
    let l=normalize(direction);
    let up=select(vec3<f32>(0.0,1.0,0.0),vec3<f32>(1.0,0.0,0.0),abs(l.y)>0.99);
    let x=normalize(cross(up,l));let y=cross(l,x);
    return vec3<f32>(dot(x,v),dot(y,v),dot(l,v));
}
@vertex
fn shadow_vs(@builtin(vertex_index) index:u32,@location(0) a:vec3<f32>,@location(1) b:vec3<f32>,@location(2) c:vec3<f32>)->@builtin(position) vec4<f32>{
    var p=a;if index==1u{p=b;}if index==2u{p=c;}
    let q=light_position(rotate_to_camera(p*settings.scale.xyz),settings.light.xyz);
    return vec4<f32>(q.xy/12.0,0.5+q.z/24.0,1.0);
}
fn shadow_visibility(q:vec3<f32>,layer:i32)->f32{
    if shadow_settings.x<=0.0{return 1.0;}
    let dim=vec2<i32>(textureDimensions(shadow_map));
    let uv=vec2<f32>(0.5+q.x/24.0,0.5-q.y/24.0);
    let center=vec2<i32>(floor(uv*vec2<f32>(dim)));var blocked=0.0;
    let receiver=0.5+(q.z+shadow_settings.y)/24.0;
    for(var y=-1;y<=1;y++){for(var x=-1;x<=1;x++){
        let p=center+vec2<i32>(x,y);
        if all(p>=vec2<i32>(0))&&all(p<dim){if textureLoad(shadow_map,p,layer,0)>receiver{blocked+=1.0;}}
    }}
    return 1.0-shadow_settings.x*blocked/9.0;
}
@vertex
fn vs(@builtin(vertex_index) index: u32, @location(0) a: vec3<f32>, @location(1) b: vec3<f32>, @location(2) c: vec3<f32>, @location(3) rgb: vec3<f32>, @location(4) material: vec4<f32>, @location(5) na: vec3<f32>, @location(6) nb: vec3<f32>, @location(7) nc: vec3<f32>, @location(8) ua: vec2<f32>, @location(9) ub: vec2<f32>, @location(10) uc: vec2<f32>, @location(11) pbr: vec3<f32>, @location(12) optics: vec3<f32>) -> VertexOut {
    var p = a;
    var corner = na;
    var uv = ua;
    if index == 1u { p = b; corner = nb; uv = ub; }
    if index == 2u { p = c; corner = nc; uv = uc; }
    let v = rotate_to_camera(p * settings.scale.xyz);
    // Cross scaled local edges, then rotate the normal. This handles
    // nonuniform scales without subtracting transformed positions.
    let n = rotate_to_camera(cross((b-a)*settings.scale.xyz, (c-a)*settings.scale.xyz));
    let len = length(n);
    var out: VertexOut;
    out.uv_weight = vec3<f32>(uv,1.0);
    out.light_position = v;
    out.tangent = vec4<f32>(0.0);
    out.pbr = pbr; out.optics = optics;
    if len < 1e-9 {
        // Collapsed in float32: place all vertices outside the clip volume.
        out.position = vec4<f32>(2.0,2.0,0.0,1.0);
        out.rgb = rgb; out.material = material;
        out.normal = vec3<f32>(0.0,0.0,1.0); out.face_normal = out.normal;
        return out;
    }
    out.rgb = rgb; out.material = material;
    out.face_normal = n/len;
    let d1 = ub-ua; let d2 = uc-ua;
    let det = d1.x*d2.y-d2.x*d1.y;
    if abs(det) >= 1e-8 && settings.normal_settings.x > 0.0 {
        let e1 = rotate_to_camera((b-a)*settings.scale.xyz);
        let e2 = rotate_to_camera((c-a)*settings.scale.xyz);
        let t = (e1*d2.y-e2*d1.y)/det;
        let bt = (e2*d1.x-e1*d2.x)/det;
        if length(t) >= 1e-8 && length(bt) >= 1e-8 {
            let tangent = normalize(t);
            let hand = select(1.0,-1.0,dot(cross(out.face_normal,tangent),bt)<0.0);
            out.tangent = vec4<f32>(tangent,hand);
        }
    }
    out.normal = normalize(rotate_to_camera(corner/settings.scale.xyz));
    if settings.camera.w >= 2.0 {
        let d = -v.z;
        let near = settings.rgb.x;
        let far = settings.rgb.y;
        let xy = v.xy * vec2<f32>(settings.scale.w,settings.rotation.w);
        if settings.camera.w >= 3.0 {
            out.position = vec4<f32>(xy, near*(far-d)/(far-near), d);
        } else {
            out.position = vec4<f32>(xy, (far-d)/(far-near), 1.0);
        }
        return out;
    }
    let reciprocal = 1.0/(16.0-v.z);
    var factor = 1.0;
    var depth = 0.5+v.z/32.0;
    if settings.camera.w > 0.5 {
        factor = 16.0*reciprocal;
        depth = reciprocal;
        out.normal *= reciprocal;
        out.uv_weight *= reciprocal;
        out.light_position *= reciprocal;
    }
    // Keep w=1 so reciprocal depth remains affine in screen space.
    out.position = vec4<f32>(v.x*(184.0/960.0)*factor, v.y*(184.0/540.0)*factor, depth, 1.0);
    return out;
}
// Direct GGX, Schlick Fresnel and Smith-Schlick visibility. Linear light.
fn srgb_to_linear(c: vec3<f32>) -> vec3<f32> {
    return select(c/12.92,pow((c+vec3<f32>(0.055))/1.055,vec3<f32>(2.4)),c>vec3<f32>(0.04045));
}
fn linear_to_srgb(c: vec3<f32>) -> vec3<f32> {
    let x=clamp(c,vec3<f32>(0.0),vec3<f32>(1.0));
    return select(x*12.92,1.055*pow(x,vec3<f32>(1.0/2.4))-vec3<f32>(0.055),x>vec3<f32>(0.0031308));
}
// RGBE atlas: 128x64 base, eight levels in consecutive rows. Decode before filtering.
fn env_texel(x:i32,y:i32,w:i32,offset:i32)->vec3<f32>{
    let wrapped=((x%w)+w)%w;
    let q=textureLoad(environment_map,vec2<i32>(wrapped,offset+y),0)*255.0;
    let e=round(q.a);
    if e<0.5{return vec3<f32>(0.0);}
    return min(round(q.rgb)*exp2(e-136.0),vec3<f32>(65504.0));
}
fn env_level(uv:vec2<f32>,level:i32)->vec3<f32>{
    let w=max(1i,128i>>u32(level));let h=max(1i,64i>>u32(level));
    var offset=0;for(var i=0;i<level;i+=1){offset+=max(1i,64i>>u32(i));}
    return env_region(uv,w,h,offset);
}
fn env_region(uv:vec2<f32>,w:i32,h:i32,offset:i32)->vec3<f32>{
    let x=uv.x*f32(w)-0.5;let y=clamp(uv.y*f32(h)-0.5,0.0,f32(h-1));
    let ix=i32(floor(x));let iy=i32(floor(y));let jy=min(iy+1,h-1);
    return mix(mix(env_texel(ix,iy,w,offset),env_texel(ix+1,iy,w,offset),fract(x)),mix(env_texel(ix,jy,w,offset),env_texel(ix+1,jy,w,offset),fract(x)),fract(y));
}
fn env_uv(direction:vec3<f32>)->vec2<f32>{
    let d=rotate_y(rotate_x(direction,-settings.camera.y),settings.normal_settings.z-settings.camera.x);
    var u=0.5;if abs(d.x)+abs(d.z)>1e-8{u+=atan2(d.x,d.z)/6.2831853;}
    return vec2<f32>(u,acos(clamp(d.y,-1.0,1.0))/3.14159265);
}
fn env_sample(direction:vec3<f32>,lod:f32)->vec3<f32>{
    let uv=env_uv(direction);
    let level=clamp(lod,0.0,7.0);let i=i32(floor(level));
    return mix(env_level(uv,i),env_level(uv,min(i+1,7)),fract(level));
}
fn env_spec_level(uv:vec2<f32>,level:i32)->vec3<f32>{
    if level==0{return env_level(uv,0);}
    return env_region(uv,64,32,128+(level-1)*32);
}
fn env_specular(direction:vec3<f32>,rough:f32)->vec3<f32>{
    let uv=env_uv(direction);let level=clamp(rough,0.0,1.0)*6.0;let i=i32(floor(level));
    return mix(env_spec_level(uv,i),env_spec_level(uv,min(i+1,6)),fract(level));
}
fn env_diffuse(direction:vec3<f32>)->vec3<f32>{return env_region(env_uv(direction),32,16,320);}
fn brdf_texel(p:vec2<i32>)->vec2<f32>{
    let q=round(textureLoad(environment_map,p+vec2<i32>(0,352),0)*255.0);
    return vec2<f32>(q.r*256.0+q.g,q.b*256.0+q.a)/65535.0;
}
fn env_brdf(nv:f32,rough:f32)->vec2<f32>{
    let p=clamp(vec2<f32>(nv,rough)*64.0-0.5,vec2<f32>(0.0),vec2<f32>(63.0));
    let i=vec2<i32>(floor(p));let j=min(i+vec2<i32>(1),vec2<i32>(63));let t=fract(p);
    return mix(mix(brdf_texel(i),brdf_texel(vec2<i32>(j.x,i.y)),t.x),mix(brdf_texel(vec2<i32>(i.x,j.y)),brdf_texel(j),t.x),t.y);
}
fn tone_display(c:vec3<f32>)->vec3<f32>{
    let x=max(c,vec3<f32>(0.0))*exp2(shadow_settings.z);
    let mode=i32(shadow_settings.w)%4;
    var mapped=x;
    if mode==1 {mapped=x/(vec3<f32>(1.0)+x);}
    if mode==2 {mapped=x*(2.51*x+vec3<f32>(0.03))/(x*(2.43*x+vec3<f32>(0.59))+vec3<f32>(0.14));}
    return linear_to_srgb(mapped);
}
@vertex fn background_vs(@builtin(vertex_index) index:u32)->@builtin(position) vec4<f32>{
    var p=array<vec2<f32>,3>(vec2<f32>(-1.0,-1.0),vec2<f32>(3.0,-1.0),vec2<f32>(-1.0,3.0));
    return vec4<f32>(p[index],0.0,1.0);
}
@fragment fn background_fs(@builtin(position) p:vec4<f32>)->@location(0) vec4<f32>{
    let ray=normalize(vec3<f32>((p.x-480.0)/1472.0,(270.0-p.y)/1472.0,-1.0));
    return vec4<f32>(tone_display(env_sample(ray,0.0)),1.0);
}
fn direct_brdf(n:vec3<f32>,v:vec3<f32>,l:vec3<f32>,base:vec3<f32>,material:vec4<f32>,pbr:vec3<f32>,f0:vec3<f32>)->vec3<f32>{
    let nl=max(dot(n,l),0.0);let nv=max(dot(n,v),0.0);
    let hv=l+v;var h=v;if length(hv)>1e-6{h=normalize(hv);}
    let nh=clamp(dot(n,h),0.0,1.0);let vh=clamp(dot(v,h),0.0,1.0);
    let rough=max(material.y,0.045);let a=rough*rough;let a2=a*a;
    let denom=(1.0-nh*nh)+nh*nh*a2;let d=a2/max(3.14159265*denom*denom,1e-12);
    let k=(rough+1.0)*(rough+1.0)/8.0;
    let g=(nl/(nl*(1.0-k)+k))*(nv/(nv*(1.0-k)+k));
    let vis=g/max(4.0*nl*nv,1e-6);
    
    let f=f0+(vec3<f32>(1.0)-f0)*pow(1.0-vh,5.0);
    var direct=vec3<f32>(0.0);
    if nl>0.0 && nv>0.0 {direct=((vec3<f32>(1.0)-f)*(1.0-pbr.x)*base/3.14159265+d*vis*f)*nl*(1.0-settings.camera.z)*3.14159265;}
    return direct;
}
// StudioModelingRender452.Shade: four deterministic rectangular-emitter
// samples, inverse-square attenuation and one-sided emitter cosine.
// This raster preview deliberately does not claim the legacy ray visibility.
fn area_sample(extra:ExtraLight,position:vec3<f32>,j:u32)->vec4<f32>{
    let x=select(-0.25,0.25,(j%2u)==1u)*extra.right.w;
    let y=select(-0.25,0.25,j>=2u)*extra.right.w;
    var offset=extra.position.xyz-position;
    if extra.color.w<1.5 {offset+=extra.right.xyz*x+extra.up.xyz*y;}
    let dist=length(offset);if dist<0.001{return vec4<f32>(0.0);}
    let l=offset/dist;var facing=max(dot(extra.direction.xyz,l),0.0);
    if extra.color.w>=1.5 {facing=1.0;}
    let divisor=select(400.0,100.0,extra.color.w>=1.5);
    return vec4<f32>(l,extra.position.w*extra.direction.w*facing/(divisor*max(0.01,dist*dist)*3.14159265));
}
fn pbr_color(n:vec3<f32>,base:vec3<f32>,material:vec4<f32>,pbr:vec3<f32>,optics:vec3<f32>,visibility:f32,position:vec3<f32>)->vec3<f32>{
    let v=vec3<f32>(0.0,0.0,1.0);let nv=max(dot(n,v),0.0);
    let dielectric=(optics.y-1.0)/(optics.y+1.0);let f0=mix(vec3<f32>(dielectric*dielectric),base,pbr.x);
    let direct=direct_brdf(n,v,settings.light.xyz,base,material,pbr,f0);
    var indirect=settings.camera.z*pbr.y*base*(1.0-pbr.x);
    if settings.normal_settings.w>0.5 {
        let ab=env_brdf(nv,material.y);let fenv=clamp(f0*ab.x+vec3<f32>(ab.y),vec3<f32>(0.0),vec3<f32>(1.0));
        let diffuse=env_diffuse(n)*(vec3<f32>(1.0)-fenv)*base*(1.0-pbr.x);
        var spec=vec3<f32>(0.0);if nv>0.0{spec=env_specular(reflect(-v,n),material.y)*fenv;}
        indirect=settings.camera.z*pbr.y*settings.normal_settings.y*(diffuse+spec);
    }
    let strength=select(1.0,settings.light.w,settings.camera.w>=2.0 || settings.camera.w==0.25);
    var surface=direct*visibility*strength+indirect;
    for(var i=0u;i<7u;i++){
        let extra=settings.extra_lights[i];
        if extra.direction.w>0.0 {
            if extra.color.w<0.5 {let vis=shadow_visibility(light_position(position,extra.direction.xyz),i32(i)+1);surface+=direct_brdf(n,v,extra.direction.xyz,base,material,pbr,f0)*extra.color.xyz*extra.direction.w*vis;}
            else {let count=select(4u,1u,extra.color.w>=1.5);for(var j=0u;j<count;j++){let lamp_sample=area_sample(extra,position,j);if lamp_sample.w>0.0{surface+=direct_brdf(n,v,lamp_sample.xyz,base,material,pbr,f0)*extra.color.xyz*lamp_sample.w;}}}
        }
    }
    if settings.normal_settings.w>0.5 && settings.normal_settings.y>0.0 && optics.z>0.0 {
        let front=n.z>=0.0;let normal=select(-n,n,front);let eta=select(optics.y,1.0/optics.y,front);
        let ray=refract(-v,normal,eta);
        if dot(ray,ray)>1e-12 {let weight=optics.z*(1.0-pbr.x)*(vec3<f32>(1.0)-f0);surface=mix(surface,env_sample(ray,material.y*7.0)*base*settings.normal_settings.y,weight);}
    }
    return tone_display(surface+base*material.z);
}

// Fixed bounded interpreter. No user-provided shader code, recursion or unbounded loops.
fn graph_hash(x:u32,y:u32)->f32{var h=x*374761393u+y*668265263u;h=(h^(h>>13u))*1274126177u;return f32(h^(h>>16u))/4294967295.0;}
fn graph_noise(uv:vec2<f32>,scale:f32)->f32{let p=uv*(1.0+63.0*scale);let xy=vec2<u32>(floor(p));let f=fract(p);let t=f*f*(vec2<f32>(3.0)-2.0*f);return mix(mix(graph_hash(xy.x,xy.y),graph_hash(xy.x+1u,xy.y),t.x),mix(graph_hash(xy.x,xy.y+1u),graph_hash(xy.x+1u,xy.y+1u),t.x),t.y);}
struct GraphSurface { base:vec3<f32>, metallic:f32, roughness:f32, emission:f32, alpha:f32, ao:f32 };
fn graph_valid879(id:u32)->bool{return id<32u||(id>=64u&&id<160u);}
fn graph_pick879(v:vec3<f32>,id:u32)->vec3<f32>{
    if id>=64u&&id<160u{return vec3<f32>(v[(id>>5u)-2u]);}
    return v;
}
fn graph_eval(uv_in:vec2<f32>,base:vec3<f32>,metallic:f32,roughness:f32,emission:f32,alpha:f32,ao:f32)->GraphSurface{
    var out=GraphSurface(base,metallic,roughness,emission,alpha,ao);
    if graph.header.x==0u{return out;}
    let uv=clamp(uv_in,vec2<f32>(0.0),vec2<f32>(1.0));
    var regs:array<vec3<f32>,32>;
    for(var i=0u;i<min(graph.header.x,32u);i+=1u){
        let node=graph.nodes[i];let a=graph_pick879(regs[node.op.y&31u],node.op.y);let b=graph_pick879(regs[node.op.z&31u],node.op.z);let c=graph_pick879(regs[node.op.w&31u],node.op.w).x;
        let v=node.data.w;var value=vec3<f32>(0.0);
        switch node.op.x {
            case 0u:{value=node.data.xyz;}
            case 1u:{value=vec3<f32>(v);}
            case 2u:{value=mix(a,b,c);}
            case 3u:{value=mix(a,b,c*c*(3.0-2.0*c));}
            case 4u:{value=vec3<f32>(a.x*b.x);}
            case 5u:{value=vec3<f32>(min(a.x+b.x,1.0));}
            case 6u:{value=vec3<f32>(1.0-a.x);}
            case 7u:{value=vec3<f32>(uv.x);}
            case 8u:{value=vec3<f32>(uv.y);}
            case 9u:{value=vec3<f32>(graph_noise(uv,v));}
            case 10u:{let cell=vec2<u32>(floor(uv*(2.0+30.0*v)));value=vec3<f32>(f32((cell.x+cell.y)&1u));}
            case 11u,12u:{
                let dim=node.data.xy;
                let local=vec2<i32>(clamp(floor(vec2<f32>(uv.x,1.0-uv.y)*dim),vec2<f32>(0.0),dim-vec2<f32>(1.0)));
                let raw=textureLoad(graph_images,local+vec2<i32>(0,i32(node.data.z)),0).rgb;
                if node.op.x==11u {value=srgb_to_linear(raw);} else {value=vec3<f32>((raw.r+raw.g+raw.b)/3.0);}
            }
            case 13u:{
                let x=select(a.x,node.data.x,node.op.y==32u);
                let lo=select(b.x,node.data.y,node.op.z==32u);
                let hi=select(c,node.data.z,node.op.w==32u);
                if v==0.0 {value=vec3<f32>(min(max(x,lo),hi));}
                else {value=vec3<f32>(clamp(x,min(lo,hi),max(lo,hi)));}
            }
            case 14u:{
                let x=select(a.x,node.data.x,node.op.y==32u);
                let from_min=select(b.x,node.data.y,node.op.z==32u);
                let from_max=select(c,node.data.z,node.op.w==32u);
                let to_min=select(graph_pick879(regs[node.extra.x&31u],node.extra.x).x,node.more.x,node.extra.x==32u);
                let to_max=select(graph_pick879(regs[node.extra.y&31u],node.extra.y).x,node.more.y,node.extra.y==32u);
                let d=from_max-from_min;
                var t=0.0;
                if d!=0.0 {t=clamp((x-from_min)/d,-1e6,1e6);}
                if v!=1.0 {t=clamp(t,0.0,1.0);}
                if v==2.0 {t=t*t*(3.0-2.0*t);}
                if v==3.0 {t=t*t*t*(t*(t*6.0-15.0)+10.0);}
                value=vec3<f32>(clamp(to_min+t*(to_max-to_min),-1e6,1e6));
            }
            case 15u:{
                let x=select(a.x,node.data.x,node.op.y==32u);
                let y=select(b.x,node.data.y,node.op.z==32u);
                let z=select(c,node.data.z,node.op.w==32u);
                let mode=u32(v);
                var out_value=0.0;
                switch (mode&15u) {
                    case 0u:{out_value=x+y;}
                    case 1u:{out_value=x-y;}
                    case 2u:{out_value=x*y;}
                    case 3u:{if y!=0.0 {out_value=x/y;}}
                    case 4u:{out_value=x*y+z;}
                    case 5u:{out_value=min(x,y);}
                    case 6u:{out_value=max(x,y);}
                    case 7u:{out_value=abs(x);}
                    case 8u:{out_value=select(0.0,1.0,x<y);}
                    default:{out_value=select(0.0,1.0,x>y);}
                }
                if (mode&16u)!=0u {out_value=clamp(out_value,0.0,1.0);}
                value=vec3<f32>(out_value);
            }
            case 21u:{
                let rgb=select(a,node.data.xyz,node.op.y==32u);
                value=rgb;
                if v>0.0 {
                    let hi=max(rgb.r,max(rgb.g,rgb.b));
                    let lo=min(rgb.r,min(rgb.g,rgb.b));
                    let delta=hi-lo;
                    let sum=hi+lo;
                    let level=select(min(1.0,sum*0.5),hi,v==1.0);
                    value=vec3<f32>(0.0,0.0,level);
                    if delta!=0.0&&(v!=1.0||hi!=0.0){
                        let denominator=select(select(sum,2.0-sum,level>0.5),hi,v==1.0);
                        var saturation=0.0;
                        if denominator!=0.0 {saturation=delta/denominator;}
                        var sector=4.0+(rgb.r-rgb.g)/delta;
                        if hi==rgb.r {sector=(rgb.g-rgb.b)/delta;}
                        else if hi==rgb.g {sector=2.0+(rgb.b-rgb.r)/delta;}
                        value=vec3<f32>(fract(sector/6.0),saturation,level);
                    }
                }
            }
            case 19u:{
                let rgb=select(a,node.data.xyz,node.op.y==32u);
                // Blender default scene-linear Rec.709 luminance.
                value=vec3<f32>(dot(rgb,vec3<f32>(0.2126,0.7152,0.0722)));
            }
            case 20u:{
                let cv=vec3<f32>(select(a.x,node.data.x,node.op.y==32u),
                                 select(b.x,node.data.y,node.op.z==32u),
                                 select(c,node.data.z,node.op.w==32u));
                value=cv;
                if v>0.0 {
                    let h=fract(cv.x)*6.0;
                    let unit=clamp(vec3<f32>(abs(h-3.0)-1.0,2.0-abs(h-2.0),2.0-abs(h-4.0)),vec3<f32>(0.0),vec3<f32>(1.0));
                    let chroma=select((1.0-abs(2.0*cv.z-1.0))*cv.y,cv.z*cv.y,v==1.0);
                    let low=cv.z-select(chroma*0.5,chroma,v==1.0);
                    value=vec3<f32>(low)+unit*chroma;
                }
            }
            case 17u:{
                let rgb=select(a,node.more.xyz,node.op.y==32u);
                let gamma=select(b.x,node.data.y,node.op.z==32u);
                value=rgb;
                for(var channel=0u;channel<3u;channel++) {
                    if rgb[channel]>0.0 {value[channel]=pow(rgb[channel],gamma);}
                }
            }
            case 18u:{
                let rgb=select(a,node.more.xyz,node.op.y==32u);
                let bright=select(b.x,node.data.y,node.op.z==32u);
                let contrast=select(c,node.data.z,node.op.w==32u);
                value=max(vec3<f32>(0.0),vec3<f32>(bright-0.5*contrast)+rgb*(1.0+contrast));
            }
            case 16u:{
                let hue_shift=select(a.x,node.data.x,node.op.y==32u);
                let sat_factor=select(b.x,node.data.y,node.op.z==32u);
                let val_factor=select(c,node.data.z,node.op.w==32u);
                let fac=select(graph_pick879(regs[node.extra.x&31u],node.extra.x).x,node.data.w,node.extra.x==32u);
                let rgb=select(graph_pick879(regs[node.extra.y&31u],node.extra.y),node.more.xyz,node.extra.y==32u);
                let hi=max(max(rgb.r,rgb.g),rgb.b);
                let lo=min(min(rgb.r,rgb.g),rgb.b);
                let d=hi-lo;
                var h=0.0;
                if d!=0.0 {
                    if hi==rgb.r {h=(rgb.g-rgb.b)/d;}
                    else if hi==rgb.g {h=2.0+(rgb.b-rgb.r)/d;}
                    else {h=4.0+(rgb.r-rgb.g)/d;}
                }
                let hue=fract(h/6.0+hue_shift+0.5)*6.0;
                var saturation=0.0;
                if hi!=0.0 {saturation=clamp(d/hi*sat_factor,0.0,1.0);}
                let v=hi*val_factor;
                let phase=fract((vec3<f32>(hue)+vec3<f32>(5.0,3.0,1.0))/6.0)*6.0;
                let adjusted=v*(vec3<f32>(1.0)-saturation*clamp(min(phase,vec3<f32>(4.0)-phase),vec3<f32>(0.0),vec3<f32>(1.0)));
                value=max(vec3<f32>(0.0),mix(rgb,adjusted,fac));
            }
            default:{}
        }
        regs[i]=clamp(value,vec3<f32>(-1e6),vec3<f32>(1e6));
    }
    if graph_valid879(graph.header.y){out.base=clamp(graph_pick879(regs[graph.header.y&31u],graph.header.y),vec3<f32>(0.0),vec3<f32>(1.0));}
    if graph_valid879(graph.header.z){out.metallic=clamp(graph_pick879(regs[graph.header.z&31u],graph.header.z).x,0.0,1.0);}
    if graph_valid879(graph.header.w){out.roughness=clamp(graph_pick879(regs[graph.header.w&31u],graph.header.w).x,0.0,1.0);}
    if graph_valid879(graph.optical.x){out.emission=clamp(graph_pick879(regs[graph.optical.x&31u],graph.optical.x).x,0.0,1.0);}
    if graph_valid879(graph.optical.y){out.alpha=clamp(graph_pick879(regs[graph.optical.y&31u],graph.optical.y).x,0.0,1.0);}
    if graph_valid879(graph.optical.z){out.ao=clamp(graph_pick879(regs[graph.optical.z&31u],graph.optical.z).x,0.0,1.0);}
    return out;
}
@fragment
fn fs(in_vertex: VertexOut) -> @location(0) vec4<f32> {
    let uv = in_vertex.uv_weight.xy / in_vertex.uv_weight.z;
    let position=in_vertex.light_position/in_vertex.uv_weight.z;
    let visibility=shadow_visibility(light_position(position,settings.light.xyz),0);
    let dimensions = vec2<f32>(textureDimensions(base_map,0));
    let coord = vec2<i32>(clamp(floor(vec2<f32>(uv.x,1.0-uv.y)*dimensions),vec2<f32>(0.0),dimensions-vec2<f32>(1.0)));
    let texel = textureLoad(base_map,coord,0).rgb;
    let rgb = floor(in_vertex.rgb * texel + vec3<f32>(0.5)); let material = in_vertex.material;
    var n = in_vertex.face_normal;
    if length(in_vertex.normal) > 1e-9 { n = normalize(in_vertex.normal); }
    if in_vertex.tangent.w != 0.0 && settings.normal_settings.x > 0.0 && material.w < 0.5 {
        let t = in_vertex.tangent.xyz - n*dot(n,in_vertex.tangent.xyz);
        if length(t) > 1e-6 {
            let tangent = normalize(t);
            let bitangent = cross(n,tangent)*in_vertex.tangent.w;
            let dim = vec2<f32>(textureDimensions(normal_map,0));
            let nc = vec2<i32>(clamp(floor(vec2<f32>(uv.x,1.0-uv.y)*dim),vec2<f32>(0.0),dim-vec2<f32>(1.0)));
            let q = clamp((textureLoad(normal_map,nc,0).rgb*255.0-vec3<f32>(128.0))/127.0,vec3<f32>(-1.0),vec3<f32>(1.0));
            let mapped = (tangent*q.x+bitangent*q.y)*settings.normal_settings.x+n*q.z;
            if length(mapped)>1e-6 { n=normalize(mapped); }
        }
    }
    if in_vertex.pbr.z > 0.5 && material.w < 0.5 {
        let base = srgb_to_linear(in_vertex.rgb/255.0)*srgb_to_linear(texel);
        let od = vec2<f32>(textureDimensions(orm_map,0));
        let oc = vec2<i32>(clamp(floor(vec2<f32>(uv.x,1.0-uv.y)*od),vec2<f32>(0.0),od-vec2<f32>(1.0)));
        let orm = textureLoad(orm_map,oc,0).rgb;
        let live=graph_eval(uv,base,in_vertex.pbr.x*orm.b,material.y*orm.g,material.z,in_vertex.optics.x,in_vertex.pbr.y*orm.r);
        let mapped_material = vec4<f32>(material.x,live.roughness,live.emission,material.w);
        let mapped_pbr = vec3<f32>(live.metallic,live.ao,in_vertex.pbr.z);
        return vec4<f32>(pbr_color(n,live.base,mapped_material,mapped_pbr,in_vertex.optics,visibility,position),live.alpha);
    }
    let len = length(n);
    let diffuse = clamp(dot(n,settings.light.xyz)/len,0.0,1.0);
    let strength=select(1.0,settings.light.w,settings.camera.w>=2.0 || settings.camera.w==0.25);
    let intensity = settings.camera.z + (1.0-settings.camera.z)*diffuse*visibility*strength;
    var shine = 0.0;
    let half_vector = settings.light.xyz + vec3<f32>(0.0,0.0,1.0);
    let half_length = length(half_vector);
    if material.x > 0.0 && diffuse > 0.0 && half_length > 1e-6 {
        shine = material.x * pow(clamp(dot(n,half_vector)/(len*half_length),0.0,1.0),128.0-124.0*material.y);
    }
    var shaded = clamp(rgb*(intensity+material.z)+vec3<f32>(255.0*shine*visibility*strength),vec3<f32>(0.0),vec3<f32>(255.0));
    if material.w < 0.5 {
        for(var i=0u;i<7u;i++){
            let extra=settings.extra_lights[i];if extra.direction.w>0.0 {
                if extra.color.w<0.5 {
                    let d=max(dot(n,extra.direction.xyz)/len,0.0);let vis=shadow_visibility(light_position(position,extra.direction.xyz),i32(i)+1);
                    let hv=extra.direction.xyz+vec3<f32>(0.0,0.0,1.0);var specular=0.0;
                    if d>0.0 && length(hv)>1e-6 {specular=material.x*pow(clamp(dot(n,normalize(hv))/len,0.0,1.0),128.0-124.0*material.y);}
                    shaded+=extra.color.xyz*extra.direction.w*vis*(rgb*(1.0-settings.camera.z)*d+vec3<f32>(255.0*specular));
                } else {let count=select(4u,1u,extra.color.w>=1.5);for(var j=0u;j<count;j++){let lamp_sample=area_sample(extra,position,j);if lamp_sample.w>0.0 {let d=max(dot(n,lamp_sample.xyz)/len,0.0);let hv=lamp_sample.xyz+vec3<f32>(0.0,0.0,1.0);var specular=0.0;if d>0.0&&length(hv)>1e-6{specular=material.x*pow(clamp(dot(n,normalize(hv))/len,0.0,1.0),128.0-124.0*material.y);}shaded+=extra.color.xyz*lamp_sample.w*(rgb*(1.0-settings.camera.z)*d+vec3<f32>(255.0*specular));}}}
            }
        }
        shaded=clamp(shaded,vec3<f32>(0.0),vec3<f32>(255.0));
    }else{shaded=rgb;}
    return vec4<f32>(floor(shaded+vec3<f32>(0.5))/255.0,in_vertex.optics.x);

}
