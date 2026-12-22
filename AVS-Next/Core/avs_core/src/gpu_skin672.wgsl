// Spatial FK is prepared on CPU. GPU evaluates distance-based influences,
// deterministic top-K normalization, and the weighted rig-space displacement.
struct Source { head:vec4<f32>, tail:vec4<f32>, xrow:vec4<f32>, yrow:vec4<f32>, settings:vec4<f32> };
struct Params { vertices:u32, sources:u32, influences:u32, falloff_linear:u32, clip_x:vec4<f32>, clip_y:vec4<f32> };
@group(0) @binding(0) var<storage,read> points:array<vec4<f32>>;
@group(0) @binding(1) var<storage,read> bones:array<Source>;
@group(0) @binding(2) var<storage,read_write> output:array<vec2<f32>>;
@group(0) @binding(3) var<uniform> params:Params;
@compute @workgroup_size(64) fn skin(@builtin(global_invocation_id) gid:vec3<u32>){
 let i=gid.x;if i>=params.vertices{return;}
 let p=points[i];var scores:array<f32,16>;var deltas:array<vec2<f32>,16>;
 for(var j=0u;j<params.influences;j+=1u){scores[j]=0.0;deltas[j]=vec2<f32>(0.0);}
 // Sources sorted by UUID; strict > preserves earlier source on equal score.
 for(var j=0u;j<params.sources;j+=1u){
  let b=bones[j];let v=vec3<f32>(p.xy,p.z*b.settings.y+b.settings.z);
  let axis=b.tail.xyz-b.head.xyz;let d=v-b.head.xyz;let ll=dot(axis,axis);
  var t=0.0;if ll>=1e-12{t=clamp(dot(d,axis)/ll,0.0,1.0);}
  let r=d-axis*t;let d2=dot(r,r);let radius=b.settings.w;
  var w=b.settings.x*exp(-d2/(radius*radius));
  if params.falloff_linear==1u{w=b.settings.x*max(0.0,1.0-sqrt(d2)/radius);}
  var shift=vec2<f32>(dot(b.xrow.xyz,d)+b.xrow.w,dot(b.yrow.xyz,d)+b.yrow.w);
  for(var k=0u;k<params.influences;k+=1u){if w>scores[k]{let old=scores[k];let old_delta=deltas[k];scores[k]=w;deltas[k]=shift;w=old;shift=old_delta;}}
 }
 var sum=0.0;var delta=vec2<f32>(0.0);
 for(var k=0u;k<params.influences;k+=1u){sum+=scores[k];}
 if sum>0.0{for(var k=0u;k<params.influences;k+=1u){delta+=deltas[k]*(scores[k]/sum);}}
 output[u32(params.clip_x.z)+i]=vec2<f32>(dot(params.clip_x.xy,delta),dot(params.clip_y.xy,delta));
}
