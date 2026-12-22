// Input positions are posed local coordinates; legacy frames use identity.
struct Affine659 { row_x:vec4<f32>, row_y:vec4<f32>, grid_u:vec4<f32>, grid_v:vec4<f32>, grid_01:vec4<f32>, grid_23:vec4<f32>, lattice:array<vec4<f32>,10>, wide_lattice:array<vec4<f32>,36>, large695:array<vec4<f32>,160> };
struct WeldTerms733 { data:array<vec4<f32>> };
struct WeldTermsUniform733 { data:array<vec4<f32>,1> };
@group(0) @binding(5) var<uniform> affine659:Affine659;
@group(0) @binding(7) var<storage,read> weld_terms733:WeldTerms733;
@group(0) @binding(8) var<storage,read> skin_offsets737:array<vec2<f32>>;
fn skin_point737(i:u32)->vec2<f32>{return skin_offsets737[u32(affine659.grid_v.y)+i];}
@group(0) @binding(0) var source: texture_2d<f32>;
@group(0) @binding(1) var<storage,read_write> packed_pixels: array<u32>;
struct VertexOut { @builtin(position) position:vec4<f32>, @location(0) uv:vec2<f32>, @location(1) opacity:f32 };
fn snap_grid661(t:f32)->f32 { if t<=0.0001{return 0.0;} if t>=0.9999{return 1.0;} return t; }
// Two normalized axes (four slots each), followed by packed XY offsets.
fn lattice_cell662(axis:vec4<f32>,n:u32,p:f32)->vec2<f32>{
 let t=clamp(p,0.0,1.0);var i=0u;
 for(var j=1u;j<n-1u;j+=1u){if t>=axis[j]{i=j;}}
 return vec2<f32>(f32(i),snap_grid661((t-axis[i])/(axis[i+1u]-axis[i])));
}
fn lattice_point662(i:u32)->vec2<f32>{if affine659.grid_u.w==14.0{return skin_point737(i);}let a=affine659.lattice[2u+i/2u];if i%2u==0u{return a.xy;}return a.zw;}
// PMD7: two 8-slot axes, followed by up to 64 packed XY offsets.
fn lattice_axis663(start:u32,i:u32)->f32{return affine659.wide_lattice[start+i/4u][i%4u];}
fn lattice_cell663(start:u32,n:u32,p:f32)->vec2<f32>{
 let t=clamp(p,0.0,1.0);var lo=0u;var hi=n-1u;
 // Binary search uses at most three iterations for eight control points.
 while hi-lo>1u{let mid=(lo+hi)/2u;if t<lattice_axis663(start,mid){hi=mid;}else{lo=mid;}}
 let a=lattice_axis663(start,lo);let b=lattice_axis663(start,hi);
 return vec2<f32>(f32(lo),snap_grid661((t-a)/(b-a)));
}
fn lattice_point663(i:u32)->vec2<f32>{if affine659.grid_u.w==14.0{return skin_point737(i);}let a=affine659.wide_lattice[4u+i/2u];if i%2u==0u{return a.xy;}return a.zw;}
// PMD8: normalized posed controls, t/along/normal in dynamic vertex.
fn path_control668(i:u32)->vec2<f32>{let a=affine659.wide_lattice[i/2u];var p=a.xy;if i%2u!=0u{p=a.zw;}if affine659.grid_u.w==15.0{p+=skin_point737(i);}return p;}
fn path_curve668(t:f32)->mat2x2<f32>{
 let n=u32(affine659.grid_01.x);
 if affine659.grid_01.y==1.0 && n>2u {
  let seg=t*f32(n-1u);let i=min(n-2u,u32(seg));let u=seg-f32(i);
  let a=path_control668(max(1u,i)-1u);let b=path_control668(i);let c=path_control668(i+1u);let d=path_control668(min(n-1u,i+2u));
  let q=2.0*a-5.0*b+4.0*c-d;let w=-a+3.0*b-3.0*c+d;
  return mat2x2<f32>((2.0*b+(c-a)*u+q*u*u+w*u*u*u)*0.5,((c-a)+2.0*q*u+3.0*w*u*u)*0.5);
 }
 var p:array<vec2<f32>,8>;var d:array<vec2<f32>,8>;
 for(var i=0u;i<n;i+=1u){p[i]=path_control668(i);}
 for(var i=0u;i<n-1u;i+=1u){d[i]=(p[i+1u]-p[i])*f32(n-1u);}
 for(var j=n-1u;j>0u;j-=1u){for(var i=0u;i<j;i+=1u){p[i]=mix(p[i],p[i+1u],t);if i+1u<j{d[i]=mix(d[i],d[i+1u],t);}}}
 return mat2x2<f32>(p[0],d[0]);
}
// PMDB: normalized parent control polygon, child tangent frames and affine
// mapping to normalized child space. No intermediate readback.
fn curve_array688(input_points:array<vec2<f32>,8>,n:u32,spline:bool,t:f32)->mat2x2<f32>{
 var p=input_points;
 if spline && n>2u {
  let seg=t*f32(n-1u);let i=min(n-2u,u32(seg));let u=seg-f32(i);
  let a=p[max(1u,i)-1u];let b=p[i];let c=p[i+1u];let d=p[min(n-1u,i+2u)];
  let q=2.0*a-5.0*b+4.0*c-d;let w=-a+3.0*b-3.0*c+d;
  return mat2x2<f32>((2.0*b+(c-a)*u+q*u*u+w*u*u*u)*0.5,((c-a)+2.0*q*u+3.0*w*u*u)*0.5);
 }
 var d:array<vec2<f32>,8>;
 for(var i=0u;i<n-1u;i+=1u){d[i]=(p[i+1u]-p[i])*f32(n-1u);}
 for(var j=n-1u;j>0u;j-=1u){for(var i=0u;i<j;i+=1u){p[i]=mix(p[i],p[i+1u],t);if i+1u<j{d[i]=mix(d[i],d[i+1u],t);}}}
 return mat2x2<f32>(p[0],d[0]);
}
fn path_transport688(frame:mat2x2<f32>,a:f32,b:f32)->vec2<f32>{
 var u=vec2<f32>(1.0,0.0);if dot(frame[1],frame[1])>1e-12{u=normalize(frame[1]);}
 return frame[0]+u*a+vec2<f32>(-u.y,u.x)*b;
}
fn path_nested688(t:f32)->mat2x2<f32>{
 let pn=u32(affine659.grid_01.w);let cn=u32(affine659.grid_01.x);
 var parent:array<vec2<f32>,8>;var child:array<vec2<f32>,8>;
 let gn=u32(affine659.grid_23.y);
 if gn>=2u {
  var grand:array<vec2<f32>,8>;
  for(var i=0u;i<gn;i+=1u){let j=48u+2u*i;grand[i]=vec2<f32>(lattice_axis663(0u,j),lattice_axis663(0u,j+1u));}
  for(var i=0u;i<pn;i+=1u){
   let j=64u+3u*i;let f=curve_array688(grand,gn,affine659.grid_23.z==1.0,lattice_axis663(0u,j));
   let q=vec3<f32>(path_transport688(f,lattice_axis663(0u,j+1u),lattice_axis663(0u,j+2u)),1.0);
   parent[i]=vec2<f32>(dot(affine659.wide_lattice[22].xyz,q),dot(affine659.wide_lattice[23].xyz,q));
  }
 }else{for(var i=0u;i<pn;i+=1u){parent[i]=path_control668(i);}}
 for(var i=0u;i<cn;i+=1u){
  let j=16u+3u*i;let f=curve_array688(parent,pn,affine659.grid_23.x==1.0,lattice_axis663(0u,j));
  let q=vec3<f32>(path_transport688(f,lattice_axis663(0u,j+1u),lattice_axis663(0u,j+2u)),1.0);
  child[i]=vec2<f32>(dot(affine659.wide_lattice[10].xyz,q),dot(affine659.wide_lattice[11].xyz,q));
 }
 return curve_array688(child,cn,affine659.grid_01.y==1.0,t);
}
// PMD9: two compact cages (parent and child), followed by normalized
// parent sampling coordinates for each child control. Parent interpolation
// is performed here, not folded into the uploaded child offsets.
fn nested_point674(start:u32,i:u32)->vec2<f32>{
 let v=affine659.wide_lattice[start+i/2u];if i%2u==0u{return v.xy;}return v.zw;
}
fn nested_control674(i:u32)->vec2<f32>{
 let sample_uv=nested_point674(20u,i);let nx=u32(affine659.grid_01.z);let ny=u32(affine659.grid_01.w);
 let u=lattice_cell662(affine659.wide_lattice[0],nx,sample_uv.x);
 let v=lattice_cell662(affine659.wide_lattice[1],ny,sample_uv.y);
 let j=u32(v.x)*nx+u32(u.x);
 let inherited=mix(mix(nested_point674(2u,j),nested_point674(2u,j+1u),u.y),mix(nested_point674(2u,j+nx),nested_point674(2u,j+nx+1u),u.y),v.y);
 return nested_point674(12u,i)+inherited;
}
// PMDA: three cages (28 floats each), two sample tables (20 floats each).
// Compose each cage once per vertex, using the preceding cage's clip offsets.
fn nested_sample686(points:array<vec2<f32>,9>,start:u32,nx:u32,ny:u32,uv:vec2<f32>)->vec2<f32>{
 let u=lattice_cell662(affine659.wide_lattice[start],nx,uv.x);
 let v=lattice_cell662(affine659.wide_lattice[start+1u],ny,uv.y);
 let j=u32(v.x)*nx+u32(u.x);
 var work_points=points;
 return mix(mix(work_points[j],work_points[j+1u],u.y),mix(work_points[j+nx],work_points[j+nx+1u],u.y),v.y);
}
fn nested_three686(p:vec3<f32>)->vec2<f32>{
 let ax=u32(affine659.grid_01.z);let ay=u32(affine659.grid_01.w);
 let bx=u32(affine659.grid_23.x);let by=u32(affine659.grid_23.y);
 let cx=u32(affine659.grid_01.x);let cy=u32(affine659.grid_01.y);
 var a:array<vec2<f32>,9>;var b:array<vec2<f32>,9>;var c:array<vec2<f32>,9>;
 for(var i=0u;i<ax*ay;i+=1u){a[i]=nested_point674(2u,i);}
 for(var i=0u;i<bx*by;i+=1u){b[i]=nested_point674(9u,i)+nested_sample686(a,0u,ax,ay,nested_point674(21u,i));}
 for(var i=0u;i<cx*cy;i+=1u){c[i]=nested_point674(16u,i)+nested_sample686(b,7u,bx,by,nested_point674(26u,i));}
 return nested_sample686(c,14u,cx,cy,vec2<f32>(dot(affine659.grid_u.xyz,p),dot(affine659.grid_v.xyz,p)));
}
// PMDD: 20 slots per axis, 17x17 active offsets. Keep old modes unchanged.
fn large_axis695(start:u32,i:u32)->f32{return affine659.large695[start+i/4u][i%4u];}
fn large_cell695(start:u32,n:u32,p:f32)->vec2<f32>{
 let t=clamp(p,0.0,1.0);var lo=0u;var hi=n-1u;
 while hi-lo>1u{let mid=(lo+hi)/2u;if t<large_axis695(start,mid){hi=mid;}else{lo=mid;}}
 let a=large_axis695(start,lo);let b=large_axis695(start,hi);
 return vec2<f32>(f32(lo),snap_grid661((t-a)/(b-a)));
}
fn large_point695(i:u32)->vec2<f32>{if affine659.grid_u.w==14.0{return skin_point737(i);}let a=affine659.large695[10u+i/2u];if i%2u==0u{return a.xy;}return a.zw;}
// PMDD mode 11: independent authored correspondence for the second leaf
// filter. Re-evaluate its along/normal from the first GPU result.
fn pair_word725(id:u32,k:u32)->f32{
 if id<120u{return large_axis695(0u,24u+5u*id+k);}
 if id<145u{return lattice_axis663(4u,5u*(id-120u)+k);}
 let j=5u*(id-145u)+k;return affine659.lattice[j/4u][j%4u];
}
fn path_pair724(id:u32,position:vec2<f32>,alpha:f32)->vec2<f32>{
 let q=vec3<f32>(path_transport688(path_curve668(position.x),position.y,2.0*alpha-1.0),1.0);
 let mapped=vec2<f32>(dot(affine659.large695[4].xyz,q),dot(affine659.large695[5].xyz,q));
 let t=pair_word725(id,0u);
 let r=mapped-vec2<f32>(pair_word725(id,1u),pair_word725(id,2u));
 let u=vec2<f32>(pair_word725(id,3u),pair_word725(id,4u));
 var controls:array<vec2<f32>,8>;
 let n=u32(affine659.grid_01.w);
 for(var i=0u;i<n;i+=1u){controls[i]=vec2<f32>(large_axis695(0u,2u*i),large_axis695(0u,2u*i+1u));}
 let f=curve_array688(controls,n,affine659.grid_23.x==1.0,t);
 return path_transport688(f,dot(r,u),dot(r,vec2<f32>(-u.y,u.x)));
}
// Mode 12 uses two independent rest frames per compact indexed vertex.
fn triple_word726(id:u32,k:u32)->f32{
 if id<64u{return large_axis695(0u,10u*id+k);}
 if id<72u{return lattice_axis663(16u,10u*(id-64u)+k);}
 let j=10u*(id-72u)+k;return affine659.lattice[j/4u][j%4u];
}
fn path_triple726(id:u32,position:vec2<f32>,alpha:f32)->vec2<f32>{
 var q=path_transport688(path_curve668(position.x),position.y,2.0*alpha-1.0);
 for(var j=0u;j<2u;j+=1u){
  let p=vec3<f32>(q,1.0);let h=12u+j*2u;
  let mapped=vec2<f32>(dot(affine659.wide_lattice[h].xyz,p),dot(affine659.wide_lattice[h+1u].xyz,p));
  let k=j*5u;let t=triple_word726(id,k);
  let r=mapped-vec2<f32>(triple_word726(id,k+1u),triple_word726(id,k+2u));
  let u=vec2<f32>(triple_word726(id,k+3u),triple_word726(id,k+4u));
  var c:array<vec2<f32>,8>;var n=u32(affine659.grid_01.w);var spline=affine659.grid_23.x==1.0;
  if j==1u{n=u32(affine659.grid_23.y);spline=affine659.grid_23.z==1.0;}
  for(var i=0u;i<n;i+=1u){let a=16u*(j+1u)+2u*i;c[i]=vec2<f32>(lattice_axis663(0u,a),lattice_axis663(0u,a+1u));}
  q=path_transport688(curve_array688(c,n,spline,t),dot(r,u),dot(r,vec2<f32>(-u.y,u.x)));
 }
 return q;
}
@vertex fn vs(@builtin(vertex_index) vertex_index:u32, @location(0) position:vec2<f32>, @location(1) uv:vec2<f32>, @location(2) opacity:f32)->VertexOut {
 var v:VertexOut;let p=vec3<f32>(position,1.0);var clip=vec2<f32>(dot(affine659.row_x.xyz,p),dot(affine659.row_y.xyz,p));
 if affine659.grid_u.w==1.0 {
  let u=snap_grid661(dot(affine659.grid_u.xyz,p));let w=snap_grid661(dot(affine659.grid_v.xyz,p));
  clip+=mix(mix(affine659.grid_01.xy,affine659.grid_01.zw,u),mix(affine659.grid_23.xy,affine659.grid_23.zw,u),w);
 }
 if affine659.grid_u.w==2.0 {
  let nx=u32(affine659.grid_01.x);let ny=u32(affine659.grid_01.y);
  let u=lattice_cell662(affine659.lattice[0],nx,dot(affine659.grid_u.xyz,p));
  let w=lattice_cell662(affine659.lattice[1],ny,dot(affine659.grid_v.xyz,p));
  let i=u32(w.x)*nx+u32(u.x);
  clip+=mix(mix(lattice_point662(i),lattice_point662(i+1u),u.y),mix(lattice_point662(i+nx),lattice_point662(i+nx+1u),u.y),w.y);
 }
 if affine659.grid_u.w==3.0 {
  let nx=u32(affine659.grid_01.x);let ny=u32(affine659.grid_01.y);
  let u=lattice_cell663(0u,nx,dot(affine659.grid_u.xyz,p));
  let w=lattice_cell663(2u,ny,dot(affine659.grid_v.xyz,p));
  let i=u32(w.x)*nx+u32(u.x);
  clip+=mix(mix(lattice_point663(i),lattice_point663(i+1u),u.y),mix(lattice_point663(i+nx),lattice_point663(i+nx+1u),u.y),w.y);
 }
 // PMDF: DepthBone offsets are computed into a same-device storage buffer.
 // The grid still uses the exact existing nonuniform-axis interpolation.
 if affine659.grid_u.w==14.0 {
  let nx=u32(affine659.grid_01.x);let ny=u32(affine659.grid_01.y);let mode=affine659.grid_01.z;
  var u:vec2<f32>;var w:vec2<f32>;var i:u32;
  if mode==2.0 {
   u=lattice_cell662(affine659.lattice[0],nx,dot(affine659.grid_u.xyz,p));
   w=lattice_cell662(affine659.lattice[1],ny,dot(affine659.grid_v.xyz,p));
   i=u32(w.x)*nx+u32(u.x);
   clip+=mix(mix(lattice_point662(i),lattice_point662(i+1u),u.y),mix(lattice_point662(i+nx),lattice_point662(i+nx+1u),u.y),w.y);
  }else if mode==3.0 {
   u=lattice_cell663(0u,nx,dot(affine659.grid_u.xyz,p));
   w=lattice_cell663(8u,ny,dot(affine659.grid_v.xyz,p));
   i=u32(w.x)*nx+u32(u.x);
   clip+=mix(mix(lattice_point663(i),lattice_point663(i+1u),u.y),mix(lattice_point663(i+nx),lattice_point663(i+nx+1u),u.y),w.y);
  }else if mode==9.0 {
   u=large_cell695(0u,nx,dot(affine659.grid_u.xyz,p));
   w=large_cell695(20u,ny,dot(affine659.grid_v.xyz,p));
   i=u32(w.x)*nx+u32(u.x);
   clip+=mix(mix(large_point695(i),large_point695(i+1u),u.y),mix(large_point695(i+nx),large_point695(i+nx+1u),u.y),w.y);
  }
 }
 if affine659.grid_u.w==5.0 {
  let nx=u32(affine659.grid_01.x);let ny=u32(affine659.grid_01.y);
  let u=lattice_cell662(affine659.wide_lattice[10],nx,dot(affine659.grid_u.xyz,p));
  let w=lattice_cell662(affine659.wide_lattice[11],ny,dot(affine659.grid_v.xyz,p));
  let i=u32(w.x)*nx+u32(u.x);
  clip+=mix(mix(nested_control674(i),nested_control674(i+1u),u.y),mix(nested_control674(i+nx),nested_control674(i+nx+1u),u.y),w.y);
 }
 if affine659.grid_u.w==6.0 {clip+=nested_three686(p);}
 if affine659.grid_u.w==9.0 {
  let nx=u32(affine659.grid_01.x);let ny=u32(affine659.grid_01.y);
  let u=large_cell695(0u,nx,dot(affine659.grid_u.xyz,p));
  let w=large_cell695(5u,ny,dot(affine659.grid_v.xyz,p));
  let i=u32(w.x)*nx+u32(u.x);
  clip+=mix(mix(large_point695(i),large_point695(i+1u),u.y),mix(large_point695(i+nx),large_point695(i+nx+1u),u.y),w.y);
 }
 var alpha=opacity;
 if affine659.grid_u.w==4.0 || affine659.grid_u.w==15.0 {
  let frame=path_curve668(position.x);var tangent=vec2<f32>(1.0,0.0);if dot(frame[1],frame[1])>1e-12{tangent=normalize(frame[1]);}
  let q=frame[0]+tangent*position.y+vec2<f32>(-tangent.y,tangent.x)*(2.0*opacity-1.0);
  let h=vec3<f32>(q,1.0);clip=vec2<f32>(dot(affine659.row_x.xyz,h),dot(affine659.row_y.xyz,h));alpha=select(affine659.grid_01.z,affine659.grid_01.w,affine659.grid_u.w==15.0);
 }
 if affine659.grid_u.w==7.0 {let q=vec3<f32>(path_transport688(path_nested688(position.x),position.y,2.0*opacity-1.0),1.0);clip=vec2<f32>(dot(affine659.row_x.xyz,q),dot(affine659.row_y.xyz,q));alpha=affine659.grid_01.z;}
 if affine659.grid_u.w==11.0 {
  let q=vec3<f32>(path_pair724(vertex_index,position,opacity),1.0);
  clip=vec2<f32>(dot(affine659.row_x.xyz,q),dot(affine659.row_y.xyz,q));alpha=affine659.grid_01.z;
 }
 if affine659.grid_u.w==12.0 {
  let q=vec3<f32>(path_triple726(vertex_index,position,opacity),1.0);
  clip=vec2<f32>(dot(affine659.row_x.xyz,q),dot(affine659.row_y.xyz,q));alpha=affine659.grid_01.z;
 }
 // PMDC: per-vertex gather, including repeated coarse seam anchors.
 if affine659.grid_u.w==8.0 {
  let original=clip;let id=f32(vertex_index)/8192.0;
  for(var i=0u;i<u32(affine659.grid_u.x);i+=1u){
   let term=affine659.wide_lattice[i];
   if term.w==id {clip+=(term.xy-original)*term.z;}
  }
 }
 if affine659.grid_u.w==10.0 {
  let original=clip;let id=f32(vertex_index)/8192.0;
  for(var i=0u;i<u32(affine659.grid_u.x);i+=1u){
   let term=affine659.large695[i];if term.w==id {clip+=(term.xy-original)*term.z;}
  }
 }
 // PMDE: variable-length seam gather. Terms are sorted by compact vertex
 // index; binary search avoids O(vertices * all-seams) work on dense rigs.
 if affine659.grid_u.w==13.0 {
  let original=clip;let id=f32(vertex_index)/8192.0;let count=u32(affine659.grid_u.x);
  var lo=0u;var hi=count;
  while lo<hi {let mid=(lo+hi)/2u;if weld_terms733.data[mid].w<id {lo=mid+1u;}else{hi=mid;}}
  for(var i=lo;i<count;i+=1u){let term=weld_terms733.data[i];if term.w>id{break;}clip+=(term.xy-original)*term.z;}
 }
 v.position=vec4<f32>(clip,0.0,1.0);v.uv=uv;v.opacity=alpha;return v;
}
@fragment fn fs(v:VertexOut)->@location(0) vec4<f32>{
 let edge=vec2<i32>(textureDimensions(source))-vec2<i32>(1);
 let pixel=clamp(vec2<i32>(floor(v.uv*vec2<f32>(edge))),vec2<i32>(0),edge);
 let q=textureLoad(source,pixel,0);let a=q.a*v.opacity;return vec4<f32>(q.rgb*a,a);
}
// Same-device packing for the existing compositor, no mapped/readback buffer.
@compute @workgroup_size(8,8) fn straight(@builtin(global_invocation_id) gid:vec3<u32>){
 let size=textureDimensions(source);if gid.x>=size.x||gid.y>=size.y{return;}
 let q=textureLoad(source,vec2<i32>(gid.xy),0);
 var rgb=vec3<f32>(0.0);if q.a>0.0{rgb=clamp(q.rgb/q.a,vec3<f32>(0.0),vec3<f32>(1.0));}
 packed_pixels[gid.y*size.x+gid.x]=pack4x8unorm(vec4<f32>(rgb,q.a));
}

// Mask geometry uses -1 in the opacity attribute; textured masks use the
// integer alpha cutoff (0..255). Source opacity is intentionally ignored.
@fragment fn fs_mask654(v:VertexOut)->@location(0) vec4<f32>{
 if v.opacity>=0.0{
  let edge=vec2<i32>(textureDimensions(source))-vec2<i32>(1);
  let pixel=clamp(vec2<i32>(floor(v.uv*vec2<f32>(edge))),vec2<i32>(0),edge);
  if round(textureLoad(source,pixel,0).a*255.0)<=v.opacity{discard;}
 }
 return vec4<f32>(1.0);
}
@group(0) @binding(2) var coverage654:texture_2d<f32>;
@vertex fn fullscreen654(@builtin(vertex_index) i:u32)->@builtin(position) vec4<f32>{
 let x=f32((i<<1u)&2u);let y=f32(i&2u);return vec4<f32>(x*2.0-1.0,1.0-y*2.0,0.0,1.0);
}
@fragment fn masked654(@builtin(position) pos:vec4<f32>)->@location(0) vec4<f32>{
 let pixel=vec2<i32>(pos.xy);return textureLoad(source,pixel,0)*textureLoad(coverage654,pixel,0).a;
}

// Standard separable RGBA blend modes, in the same ID space as the editor.
// Input textures contain premultiplied color. Blend functions use straight
// color, then source-over coverage is reconstructed in premultiplied space.
@group(0) @binding(3) var backdrop655:texture_2d<f32>;
@group(0) @binding(4) var<uniform> blend_mode655:vec4<u32>;
fn overlay655(b:f32,s:f32)->f32{
 if b<=0.5{return 2.0*b*s;}return 1.0-2.0*(1.0-b)*(1.0-s);
}
fn channel655(b:f32,s:f32,mode:u32)->f32{
 switch mode {
  case 1u:{return b*s;}
  case 2u:{return b+s-b*s;}
  case 3u:{return overlay655(b,s);}
  case 4u:{return min(b,s);}
  case 5u:{return max(b,s);}
  case 6u:{if b<=0.0{return 0.0;}if s>=1.0{return 1.0;}return min(1.0,b/(1.0-s));}
  case 9u:{if b>=1.0{return 1.0;}if s<=0.0{return 0.0;}return 1.0-min(1.0,(1.0-b)/s);}
  case 10u:{return overlay655(s,b);}
  case 11u:{
   if s<=0.5{return b-(1.0-2.0*s)*b*(1.0-b);}
   var d=sqrt(b);if b<=0.25{d=((16.0*b-12.0)*b+4.0)*b;}
   return b+(2.0*s-1.0)*(d-b);
  }
  case 12u:{return abs(b-s);}
  case 13u:{return b+s-2.0*b*s;}
  default:{return s;}
 }
}
@fragment fn blend655(@builtin(position) pos:vec4<f32>)->@location(0) vec4<f32>{
 let pixel=vec2<i32>(pos.xy);
 let s=textureLoad(source,pixel,0)*textureLoad(coverage654,pixel,0).a;
 let b=textureLoad(backdrop655,pixel,0);
 if s.a<=0.0{return b;}if b.a<=0.0{return s;}
 let sc=clamp(s.rgb/s.a,vec3<f32>(0.0),vec3<f32>(1.0));
 let bc=clamp(b.rgb/b.a,vec3<f32>(0.0),vec3<f32>(1.0));
 let m=blend_mode655.x;
 let mixed=vec3<f32>(channel655(bc.r,sc.r,m),channel655(bc.g,sc.g,m),channel655(bc.b,sc.b,m));
 let a=s.a+b.a*(1.0-s.a);
 let rgb=s.rgb*(1.0-b.a)+b.rgb*(1.0-s.a)+s.a*b.a*mixed;
 return vec4<f32>(clamp(rgb,vec3<f32>(0.0),vec3<f32>(a)),a);
}
