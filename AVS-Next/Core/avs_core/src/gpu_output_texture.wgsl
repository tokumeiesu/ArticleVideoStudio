// RGBA8 packed canvas -> same-device, sampleable, non-sRGB texture.
// No row-pitch padding, CPU mapping or readback. The dispatch covers odd sizes.
@group(0) @binding(0) var<storage, read> source: array<u32>;
@group(0) @binding(1) var output_tex: texture_storage_2d<rgba8unorm, write>;
@compute @workgroup_size(8, 8)
fn main(@builtin(global_invocation_id) gid: vec3<u32>) {
    let size = textureDimensions(output_tex);
    if (gid.x >= size.x || gid.y >= size.y) { return; }
    textureStore(output_tex, vec2<i32>(gid.xy), unpack4x8unorm(source[gid.y * size.x + gid.x]));
}
