// Render blending produces premultiplied RGBA; the compositor expects straight RGBA.
@group(0) @binding(0) var<storage,read_write> pixels:array<u32>;
@compute @workgroup_size(64)
fn main(@builtin(global_invocation_id) id:vec3<u32>){
    if id.x>=arrayLength(&pixels){return;}
    let q=unpack4x8unorm(pixels[id.x]);
    if q.a>0.0 && q.a<1.0 {pixels[id.x]=pack4x8unorm(vec4<f32>(clamp(q.rgb/q.a,vec3<f32>(0.0),vec3<f32>(1.0)),q.a));}
}
