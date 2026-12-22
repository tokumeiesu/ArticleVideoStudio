@group(0) @binding(0) var source: texture_2d<f32>;
@group(0) @binding(1) var<storage, read_write> output: array<u32>;
@compute @workgroup_size(8,8)
fn main(@builtin(global_invocation_id) id: vec3<u32>) {
    let size=textureDimensions(source);
    if(id.x>=size.x || id.y>=size.y){return;}
    let color=textureLoad(source,vec2<i32>(id.xy),0);
    output[id.y*size.x+id.x]=pack4x8unorm(vec4<f32>(color.rgb,1.0));
}
