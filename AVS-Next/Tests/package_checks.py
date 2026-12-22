import pathlib,sys,tempfile,json,hashlib,subprocess,shutil,tomllib
ROOT=pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'Tools'))
from export_legacy import capture,NAMES
assert tomllib.loads((ROOT/'Core/Cargo.toml').read_text())['workspace']['members']==['avs_core','avs_ffi']
release=json.loads((ROOT/'NEXT-RELEASE.json').read_text());assert release['coreAbi']==1 and release['runtimeVerified'] is False
fixture=json.loads((ROOT/'Tests/foundation-fixture.json').read_text())
with tempfile.TemporaryDirectory() as t:
 p=pathlib.Path(t)/'legacy';p.mkdir()
 for n in NAMES:(p/n).write_text(json.dumps(fixture[n],ensure_ascii=False),encoding='utf-8')
 hashes=lambda: {n:hashlib.sha256((p/n).read_bytes()).hexdigest() for n in NAMES}
 before=hashes();assert capture(p)==fixture and hashes()==before
 out=pathlib.Path(t)/'snapshot.json';subprocess.run([sys.executable,str(ROOT/'Tools/export_legacy.py'),str(p),str(out)],check=True);assert json.loads(out.read_text())==fixture and hashes()==before
 tempo={'schema':1,'points':[{'tick':0,'bpm':120,'n':4,'d':4}]}
 (p/'daw-tempo-map.json').write_text(json.dumps(tempo))
 assert capture(p)=={**fixture,'daw-tempo-map.json':tempo}
 (p/'pending-save-v12458.json').write_text('{}')
 try:capture(p)
 except ValueError:pass
 else:raise AssertionError('pending save was accepted')
print('[PASS] Foundation fixture read-only export and pending-save rejection')
for symbol in ('avs_next_abi_version','avs_next_open','avs_next_call','avs_next_free','avs_next_close','avs_next_pcm_open','avs_next_pcm_open_repeat','avs_next_pcm_pull','avs_next_pcm_close','avs_next_pcm_mix','avs_next_pcm_meters','avs_next_gpu_frame','avs_next_gpu_release'):
 assert symbol in (ROOT/'Core/avs_ffi/src/lib.rs').read_text() and symbol in (ROOT/'Flutter/lib/core.dart').read_text() and symbol in (ROOT/'Adapters/Apple/avs_native/include/avs_ffi.h').read_text()
print('[PASS] ABI symbol names consistent (static check)')
if shutil.which('cc'):
 subprocess.run(['cc','-x','c','-fsyntax-only',str(ROOT/'Adapters/Apple/avs_native/include/avs_ffi.h')],check=True);print('[PASS] C header syntax')
assert release['versionCode']>=288 and release['version']==f"0.1.0-next.0.{release['versionCode']}" and release['revision'].startswith(f"Next00.{release['versionCode']:03d}-")
assert (ROOT/'Core/avs_core/src/raster.rs').is_file()
core=(ROOT/'Core/avs_core/src/lib.rs').read_text(encoding='utf8')
assert 'default_visible' in core and 'AddImageLayer' in core and 'ReplaceImage' in core and 'SetNodeVisibility' in core
preview=(ROOT/'Core/avs_core/src/preview.rs').read_text(encoding='utf8')
assert 'n.visible' in preview
canvas=(ROOT/'Flutter/lib/image_canvas.dart').read_text(encoding='utf8')
assert 'widget.enabled' in canvas and 'BlendMode.dstOut' in canvas and 'transparentPng' in canvas
main=(ROOT/'Flutter/lib/main.dart').read_text(encoding='utf8')
pool=(ROOT/'Flutter/lib/material_pool_dock.dart').read_text(encoding='utf8')
assert '画像キャンバス' in main and 'add_image_layer' in main and 'replace_image' in main
assert (ROOT/'Flutter/test/image_canvas_test.dart').is_file()
print('[PASS] folder-scoped image canvas, visibility contract and bounded PNG layer validation (static)')
assert 'canvasPressure' in canvas and 'onPointerCancel' in canvas and 'drawCanvasStroke' in canvas
raster_docks=(ROOT/'Flutter/lib/raster_docks.dart').read_text(encoding='utf8')
assert 'canvasRevision' in raster_docks and 'canvasFolderId' in raster_docks and 'sourcePath' in main
print('[PASS] shared brush and captured save-target contract (static)')
picker=(ROOT/'Flutter/lib/color_circle.dart').read_text(encoding='utf8')
assert 'colorCircleHue' in picker and 'colorCircleSV' in picker and 'SweepGradient' in picker
assert 'showColorCircle' in canvas and 'showColorCircle' in (ROOT/'Flutter/lib/vector_editor.dart').read_text(encoding='utf8')
assert 'layer.id == activeId' in canvas and 'ReplaceImageLayer' in core and 'SwapImageLayers' in core
assert 'replace_image_layer' in main and 'swap_image_layers' in raster_docks and 'set_transform' in (ROOT/'Flutter/lib/project_edits.dart').read_text()
assert (ROOT/'Flutter/test/color_circle_test.dart').is_file()
print('[PASS] shared HSV picker, placement identity and layer commands (static)')
print('[NOT RUN] Rust, Flutter, FFI execution, native builds, GPU/audio device')

assert "pub blend:Blend" in (ROOT/"Core/avs_core/src/visual.rs").read_text()
assert "blend_flags" in (ROOT/"Core/avs_core/src/gpu_composite.wgsl").read_text()
assert "layerBlendMode(layer.blend)" in canvas and "imageLayerBlend" in raster_docks
assert "requiresBlend:hasPuppet||hasBlend||hasLive||hasGroup||shown.any((v)=>v['kind']=='scene')" in (ROOT/"Flutter/lib/raster_preview.dart").read_text()
print("[PASS] placement blend shared canvas/preview/GPU contract (static)")

assert 'sampleCanvasColor' in canvas and 'rawStraightRgba' in canvas and 'CanvasPickSource.activeLayer' in canvas
assert canvas.count('drawCanvasArtwork(canvas, images, layers, activeId, strokes,toneProgram:program);') == 1
assert canvas.count('drawCanvasArtwork(canvas, images, layers, activeId, strokes,pixelMovePath:pixelMovePath,pixelMoveDelta:pixelMoveDelta,liftedPixels:liftedPixels,liftedPath:liftedPath,pixelPose:pixelPose,toneProgram:toneProgram);') == 1
assert 'token != _pickToken' in canvas and 'stroke.color.alpha' in canvas
print('[PASS] shared artwork/eyedropper, stale result guard and soft erase contract (static)')

assert 'ReplaceMesh' in core and 'mesh::metadata' in core and 'mesh::dimensions' in preview
assert 'crate::mesh::is_native(path)' in (ROOT/'Core/avs_core/src/gpu.rs').read_text()
assert 'mesh::is_native' in (ROOT/'Core/avs_core/src/frame_sequence.rs').read_text()
assert 'replace_mesh' in main and '3Dプリミティブ' in (ROOT/'Flutter/lib/dock_registry.dart').read_text(encoding='utf8') and (ROOT/'Flutter/test/mesh_editor_test.dart').is_file()
print('[PASS] native AVSM import, replace, preview and export connection (static)')
mesh=(ROOT/'Core/avs_core/src/mesh.rs').read_text()
editor=(ROOT/'Flutter/lib/mesh_editor.dart').read_text()
assert 'MAX_VERTICES:usize=4096' in mesh and 'MAX_FACES:usize=8192' in mesh and '2,Some(v),Some(f)' in mesh
assert 'MeshMode { object,vertex,edge,face,part }' in editor and 'MeshDocument extrude' in editor and 'meshPick' in editor
assert 'MeshDocument.maxBytes' in main and '1024*1024' in mesh
print('[PASS] indexed mesh schema and editor integration (static)')

assert 'round_preset' in mesh and 'roundPreset' in editor and 'subdivideFaces' in editor and 'selectionVertices' in editor
print('[PASS] multi-select and round-preset integration (static)')

assert 'class MeshView' in editor and 'meshAxisDelta' in editor and 'view:view' in editor and 'finishDrag(cancel:true)' in editor
print('[PASS] independent editor view and local-axis drag connection (static)')

obj=(ROOT/'Flutter/lib/mesh_obj.dart').read_text()
assert 'class MeshObj' in obj and 'MeshDocument.maxFaces' in obj and 'MeshDocument.maxVertices' in obj
assert 'MeshObj.decode' in main and 'MeshObj.encode' in main and 'importObjFile(file)' in main
assert (ROOT/'Flutter/test/mesh_obj_test.dart').is_file()
print('[PASS] OBJ import/export and existing AVSM registration connection (static)')

gltf=(ROOT/'Flutter/lib/mesh_gltf.dart').read_text()
assert 'MeshGltf.decode' in main and 'MeshGltf.encode' in main and 'importGltfFile(file)' in main
assert 'MeshDocument.maxVertices' in gltf and 'MeshDocument.maxFaces' in gltf and 'byteStride' in gltf and '外部バッファ未対応' in gltf
assert (ROOT/'Flutter/test/mesh_gltf_test.dart').is_file()
print('[PASS] bounded glTF/GLB geometry import/export and shared AVSM registration (static)')
assert 'void walk(' in gltf and 'visited.add(index)' in gltf and 'parent(local)' in gltf and 'parentFlip!=' in gltf
assert 'points.length+pending.length>MeshDocument.maxVertices' in gltf and 'maxVertices=4096,maxFaces=8192' in editor
print('[PASS] bounded hierarchical TRS and shared expanded limits (static)')

assert all(x in editor for x in ("_computeComponents", "MeshMode.part", "transformParts", "duplicateParts", "deleteParts", "appendPrimitive", "独立形状"))
print("[PASS] connected mesh part selection and edit routing (static)")

assert all(x in mesh for x in ('struct RenderSettings','read_render','settings.camera','settings.project','CAMERA_DISTANCE','settings.ambient'))
assert all(x in editor for x in ('class MeshRenderSettings','withRender(doc.render==null&&previous.render==null?null:restored)','renderControls()','renderPreview:true','distance/(distance-p[2])'))
print('[PASS] persisted render camera/light and perspective path (static)')

mesh_gpu=(ROOT/'Core/avs_core/src/gpu_mesh.rs').read_text()
gpu=(ROOT/'Core/avs_core/src/gpu.rs').read_text()
assert all(x in mesh_gpu for x in ('Depth32Float','CompareFunction::Greater','copy_texture_to_buffer','Rgba8Unorm','Color::TRANSPARENT','hardware_depth_and_transparency'))
assert 'mesh::decode' not in gpu and 'raster.raster(device,queue,path)' in gpu and 'mesh_rasters' in gpu
assert 'gpu_geometry' in mesh and 'projected_triangles' in mesh and 'f.len()*INSTANCE_BYTES' in mesh
shader=(ROOT/'Core/avs_core/src/gpu_mesh.wgsl').read_text()
assert all(x in shader for x in ('@builtin(vertex_index)', 'var<uniform> settings', 'rotate_to_camera', 'cross(', 'dot(n,settings.light.xyz)', 'depth = reciprocal'))
assert 'VertexStepMode::Instance' in mesh_gpu and 'pass.draw(0..3,range.clone())' in mesh_gpu and 'array_stride:INSTANCE_BYTES as u64' in mesh_gpu
print('[PASS] GPU geometry instance, uniform and transform/lighting connection (static)')
assert 'mod gpu_mesh;' in core and (ROOT/'Core/avs_core/src/gpu_mesh.wgsl').is_file()
assert 'mesh_rasters' in (ROOT/'Core/avs_ffi/src/lib.rs').read_text() and 'mesh_rasters' in (ROOT/'Flutter/lib/gpu_frame.dart').read_text()
print('[PASS] hardware raster, depth, GPU-only copy, cache and FFI diagnostics routing (static)')

assert all(x in mesh for x in ("fn shade(","settings.specular","settings.roughness","settings.emission","settings.unlit"))
assert all(x in shader for x in ("material.x", "material.y", "material.z", "material.w", "half_vector"))
assert all(x in editor for x in ("マテリアル効果を初期化", "List<int> shade", "specular:raw.containsKey"))
print("[PASS] persisted optional material fields and CPU/Flutter/GPU routing (static)")

assert all(x in editor for x in ("class MeshMaterial", "assignMaterial", "removeMaterial", "assignments:indices.map(slotAt)", "materialControls()", "materialAt(index)"))
assert all(x in mesh for x in ("struct Palette", "read_palette", "face_material(d,i)", "INSTANCE_BYTES:usize=148"))
assert "@location(3) rgb" in shader and "@location(4) material" in shader
print("[PASS] per-face palette, topology mapping and GPU instance attributes (static)")

assert all(x in mesh for x in ('fn corner_normals','fn normal_to_camera','smooth_angle','triangle_shaded'))
assert all(x in editor for x in ('_cornerNormals','recalculateNormals','flipNormals','normalControls()','smooth_angle','drawVertices'))
assert all(x in shader for x in ('@location(5) na','@location(6) nb','@location(7) nc','corner/settings.scale.xyz','out.normal *= reciprocal','normalize(in_vertex.normal)'))
print('[PASS] persisted angle, shared-edge normal fan, winding controls and fragment lighting routing (static)')

uv=(ROOT/'Flutter/lib/mesh_uv.dart').read_text()
assert all(x in uv for x in ('class MeshUv','groups(', 'islands(', 'welded(', 'unwrap(', 'packGroups(', 'transform(', 'class UvPainter'))
assert all(x in editor for x in ('withUv(', 'uvControls()', 'uvMapping:coords','uvMapping:uv==null','MeshUv.parse','uvDragFactor','uvPicked={}', 'UvPainter('))
assert all(x in mesh for x in ('read_uv','uv.len()!=count*3','AVSM UV coordinates invalid'))
assert all(x in obj for x in ('polygonUv','allCorners','doc.withUv(uv)','vt ${p.dx','i*3+j+1'))
assert (ROOT/'Flutter/test/mesh_uv_test.dart').is_file()
print('[PASS] per-corner UV validation, editor routing, topology mapping and OBJ interchange (static)')

texture=(ROOT/'Flutter/lib/mesh_texture.dart').read_text()
assert all(x in texture for x in ('class MeshTexture','rgb_hex','ImageDescriptor.encoded','rawStraightRgba','maxDimension=1024','class MeshTextureImage'))
assert all(x in editor for x in ('withTexture(', 'textureControls()', 'MeshTexture.fromEncoded','MeshTextureImage(', 'textureCoordinates:coords','ui.ImageShader','!doc.hasTextures'))
assert all(x in mesh for x in ('struct Texture','read_texture','sample_tint','texture_maps','texture_slot','MAX_TEXTURE_PIXELS','1024*1024'))
assert all(x in shader for x in ('@binding(1)','textureLoad(base_map','out.uv_weight *= reciprocal','in_vertex.uv_weight.xy / in_vertex.uv_weight.z','1.0-uv.y'))
assert all(x in mesh_gpu for x in ('queue.write_texture','TextureUsages::TEXTURE_BINDING','binding:1','10=>Float32x2'))
assert 'canvas.drawImageRect(im' in uv and "'glTF'" in (ROOT/'Flutter/lib/modeling_docks.dart').read_text() and 'テクスチャ付きOBJ出力は未対応' in main
assert (ROOT/'Flutter/test/mesh_texture_test.dart').is_file()
print('[PASS] embedded texture validation, Flutter editor, UV background and native GPU binding (static)')

paint=(ROOT/'Flutter/lib/mesh_texture_paint.dart').read_text()
assert all(x in paint for x in ('MeshTexturePaintDialog','onPointerCancel','paintStroke','showColorCircle','redo','Navigator.pop(context,image'))
assert all(x in editor for x in ('textureSlotAt','textureMaps','withTexture(result,slot:slot)','pushHistory','MeshTextureImages'))
assert 'payload.draws' in mesh_gpu and 'binds[*slot]' in mesh_gpu and 'MAX_TEXTURE_PIXELS' in mesh
print('[PASS] material maps, bounded texture history, per-stroke paint and ordered GPU bindings (static)')

assert all(x in gltf for x in ('TEXCOORD_0','baseColorTexture','image/png','image/jpeg','KHR_materials_unlit','MeshTexture.fromEncoded','_srgbByte','_linear','wrapped[material]','shared[(positionId,i)]','zlib.encode','bufferView','binary=true'))
assert 'await MeshGltf.decode' in main and 'MeshGltf.encode(doc,binary:binary)' in main
assert (ROOT/'Flutter/test/fixtures/mesh_material.gltf').is_file()
print('[PASS] textured glTF/GLB UI and AVSM conversion connection (static)')

assert all(x in editor for x in ('normalMapControls()', 'withNormalMap(', 'normal_strength', 'mappedNormal(', 'dataMap:true'))
assert all(x in texture for x in ('toNormalMap()', 'heightAt(', 'dataMap&&a!=255'))
assert all(x in mesh for x in ('tangent_frame(', 'mapped_normal(', 'normal_map.iter()', 'pub uniforms:[u8;MESH_UNIFORM_BYTES]'))
assert all(x in shader for x in ('@binding(2)', 'normal_settings', 'textureLoad(normal_map', 'cross(n,tangent)', 'out.tangent'))
assert 'binding:2' in mesh_gpu and 'payload.normal_map' in mesh_gpu and 'normalTexture' in gltf and 'metallicRoughnessTexture' in gltf and 'occlusionTexture' in gltf
assert (ROOT/'Flutter/test/mesh_normal_map_test.dart').is_file()
print('[PASS] normal map validation, bump conversion, UI, tangent-space GPU and export guard (static)')

assert all(x in mesh for x in ('fn pbr_shade','r.metallic,r.occlusion','default_occlusion'))
assert all(x in shader for x in ('@location(11) pbr','pbr_color','srgb_to_linear','in_vertex.pbr.z'))
assert all(x in editor for x in ('shadePbr','メタリック','occlusion:','PBR（金属・粗さ）'))
print('[PASS] scalar PBR parameters, legacy branch, shader routing and shared controls (static)')

assert all(x in editor for x in ('withOrmMap(', 'ownNormalStrength(', 'ormControls()', 'packOrmChannel(', 'normalStrengthAt(index)', 'hasDataMaps'))
assert all(x in mesh_gpu for x in ('binding:3', 'payload.orm_maps', 'payload.normal_overrides', 'payload.normal_strengths'))
assert all(x in mesh for x in ('orm_factors', 'd.orm_map.iter()', 'm.normal_map.iter()', 'normal_overrides'))
vertex_stage=shader.split('@vertex',1)[1].split('// Direct GGX',1)[0]
assert 'in_vertex' not in vertex_stage and 'pbr_color(' not in vertex_stage
assert (ROOT/'Flutter/test/mesh_pbr_maps_test.dart').is_file()
print('[PASS] ORM channel controls, material normal overrides, shader stage regression guard and export protection (static)')

hdr=(ROOT/'Flutter/lib/mesh_environment.dart').read_text()
assert all(x in hdr for x in ('FORMAT=32-bit_rle_rgbe','_buildAtlas','_sampleLevel','maxInputBytes'))
assert all(x in editor for x in ('chooseEnvironment','withEnvironment','environmentControls','environment:doc.environment','environmentStrength','environmentYaw'))
assert all(x in mesh for x in ('read_environment','Environment::atlas','environment_strength','pbr_shade_environment'))
assert 'binding:4' in mesh_gpu and 'payload.environment' in mesh_gpu and 'env_specular(reflect(-v,n)' in shader
assert 'doc.environment!=null' in gltf and (ROOT/'Flutter/test/mesh_environment_test.dart').is_file()
print('[PASS] HDR import, AVSM preservation, GPU atlas binding, controls and export guard (static)')

assert all(x in mesh for x in ('transparent_draws','source_over','range.end==i as u32','default_ior','draw_order','optics_alpha_and_draw_order'))
assert all(x in mesh_gpu for x in ('depth_write_enabled:false','BlendState::ALPHA_BLENDING','payload.transparent_draws','gpu_mesh_straight.wgsl','dispatch_workgroups((width*height+63)/64'))
assert all(x in shader for x in ('@location(12) optics','in_vertex.optics.x','refract(-v,normal,eta)'))
assert 'q.rgb/q.a' in (ROOT/'Core/avs_core/src/gpu_mesh_straight.wgsl').read_text()
assert all(x in editor for x in ('不透明度','IOR（屈折率）','環境透過','hasOptics','opacity:m.opacity','Color.fromARGB(alpha'))
assert 'doc.hasOptics' in gltf and 'doc.hasOptics' in (ROOT/'Flutter/lib/mesh_obj.dart').read_text()
print('[PASS] optical settings, transparent GPU draw separation, straight RGBA conversion and export guard (static)')

# Constant graph data is validated on both sides; actual graph evaluation is Flutter-side.
graph=(ROOT/'Flutter/lib/mesh_shader_graph.dart').read_text(encoding='utf8')
rust_graph=(ROOT/'Core/avs_core/src/mesh_shader_graph.rs').read_text(encoding='utf8')
assert all(x in graph for x in ('MeshShaderGraph','order({bool complete=true,bool draft=false})','循環接続','ShaderKind.colorRamp','InteractiveViewer','_ShaderWires','showColorCircle','Navigator.pop(context,graph.withLive(live))'))
assert all(x in editor for x in ('withShaderGraph','graphAtSlot','shaderGraphControls','shader_graph','graph.evaluate()','geometryEdit(()=>doc.withShaderGraph'))
assert all(x in rust_graph for x in ('pub(crate) struct Graph','deny_unknown_fields','1..=32','marks[id]','fn check','fn visit'))
assert 'shader_graph:Option<crate::mesh_shader_graph::Graph>' in mesh and 'shader_graph_metadata_keeps_baked_gpu_material' in mesh
assert (ROOT/'Flutter/test/mesh_shader_graph_test.dart').is_file()
assert 'doc.hasShaderGraph' in gltf and 'doc.hasShaderGraph' in (ROOT/'Flutter/lib/mesh_obj.dart').read_text()
print('[PASS] constant shader graph editor, AVSM metadata and baked material connection (static)')

assert all(x in graph for x in ('ShaderKind.uvU','ShaderKind.uvV','ShaderKind.noise','ShaderKind.checker','bakeBaseColor','spatialColor','_spatial(ordered)'))
assert "target['texture']=graph.bakeBaseColor().toJson()" in editor and 'MeshUv.unwrap(vertices,faces)' in editor
assert 'fn spatial' in rust_graph and 'self.outputs[3..]' in rust_graph
print('[PASS] spatial shader bake, versioned graph and emission/opacity guard (static)')

assert all(x in graph for x in ('ShaderKind.imageTexture','ShaderKind.imageValue','bakeOrm','maxImageNodes=4','dimensionLimit:MeshShaderGraph.maxImageDimension','imagePixels','outputs.skip(3)'))
assert all(x in editor for x in ('graph.bakeOrm(ownOrm(slot))','graph.spatialMetallic?1.0','graph.spatialRoughness?1.0','graphPixels+maps.fold','compute(bakeShaderGraphWorker','!identical(doc,before)'))
assert all(x in rust_graph for x in ('ImageTexture','ImageValue','image_pixels','self.outputs[1..3]','self.outputs[3..]','crate::mesh::read_texture'))
assert 'AVSM aggregate graph image pixel budget' in mesh
print('[PASS] image nodes, source image budget, linear ORM bake and guarded async apply (static)')

assert all(x in graph for x in ('withLive(bool enabled)','GPUライブ評価','if(live)return outputs.length==6','!live&&spatialOutputs'))
assert all(x in rust_graph for x in ('PROGRAM_BYTES:usize=32+32*32','pub(crate) fn program','matches!(self.version,4|5|6)','pub(crate) fn evaluate'))
assert all(x in shader for x in ('@binding(5)','graph_eval(uv,base','min(graph.header.x,32u)','graph.header.w<32u'))
assert all(x in mesh_gpu for x in ('binding:5','payload.graphs[slot].bytes()'))
assert all(x in mesh for x in ('graph_programs(d)','AVSM live graph requires UV','live_graph_slot_isolation_and_uv_requirement'))
assert 'GPUライブ：空間出力' in editor and 'if(!graph.live&&graph.spatialColor)' in editor
print('[PASS] opt-in live procedural graph, fixed GPU interpreter, material binding and non-destructive apply (static)')

assert all(x in editor for x in ('class MeshDisplacement','displacedVertices','withDisplacement','displacementPixels','MeshPainter(doc.evaluated','MeshMode.object?doc.evaluated:doc'))
assert all(x in mesh for x in ('fn displaced(', 'displaced(&doc)?','doc.displacement=None','AVSM displacement image budget','displacement_height_and_validation'))
assert all('doc.hasModifiers' in (ROOT/'Flutter/lib'/name).read_text() for name in ('mesh_obj.dart','mesh_gltf.dart'))
assert (ROOT/'Flutter/test/mesh_displacement_test.dart').is_file()
print('[PASS] non-destructive displacement, shared preview/render and export guard (static)')

assert all(x in editor for x in ('class MeshModifier','withModifiers','applyFirstModifier','modifierStackControls','applyDisplacement','MeshDocument evaluated=_evaluate()','stack.length<8'))
assert all(x in mesh for x in ('struct EvaluatedGeometry','evaluate_modifiers(d,displaced(d)?)','ModifierKind::Mirror','ModifierKind::Array','ModifierKind::Subdivide','topology_stack_order_and_uv','doc.modifiers.clear()'))
assert (ROOT/'Flutter/test/mesh_modifier_stack_test.dart').is_file()
print('[PASS] ordered topology stack, UV/material provenance and transient render evaluation (static)')

assert all(x in editor for x in ("'loop','smooth','solidify'",'checkMove','boundary[i]','Loop サブディビジョン','ソリッド化'))
assert all(x in mesh for x in ('ModifierKind::Loop','ModifierKind::Smooth','ModifierKind::Solidify','check_move','surface_modifiers_loop_smooth_solidify'))
assert (ROOT/'Tests/surface_modifiers_reference.py').is_file()
print('[PASS] surface modifier stage, GUI controls, shared UV/material and native test source (static)')
assert all(x in mesh for x in ('ModifierKind::BevelBox','fn bevel_box','dense_mesh_and_box_bevel'))
assert all(x in editor for x in ('MeshDocument bevelBox','bevel_box','final depths=','262144'))
assert 'maxAux = MeshDocument.maxFaces * 3' in obj and 'maxBytes = 4 * 1024 * 1024' in obj
assert 'used_slots' in mesh_gpu and (ROOT/'Tests/dense_mesh_bevel_reference.py').is_file()
print('[PASS] dense mesh shared bounds, box bevel and bounded history wiring (static)')

assert all(x in mesh for x in ('fn boolean_box','BooleanUnion','BooleanDifference','BooleanIntersection','side_uv','non-manifold boolean vertex','box_boolean_and_bevel_provenance'))
assert all(x in editor for x in ('MeshDocument booleanBox','boolean_union','boolean_difference','boolean_intersection','sideUv','uvMapping:coords'))
assert (ROOT/'Tests/box_boolean_bevel_uv_reference.py').is_file()
print('[PASS] box boolean / bevel side UV and material provenance wiring (static)')
assert all(x in mesh for x in ('BevelRoundBox','fn bevel_round_box','u_axis','rounded_box_bevel_segments'))
assert all(x in editor for x in ('bevel_round_box','segments:count','axisVertex','セグメント'))
assert (ROOT/'Tests/rounded_box_bevel_reference.py').is_file()
print('[PASS] rounded box bevel dispatch, controls, UV axes and native test source (static)')

assert all(x in mesh for x in ('ModifierKind::WeldDistance','ModifierKind::Decimate','fn remap_topology','fn weld_distance','fn decimate','weld_and_decimate_topology'))
assert all(x in editor for x in ('weld_distance','decimate','_remapTopology','weldDistance(selectedVertices','短辺ポリゴン削減'))
assert (ROOT/'Tests/topology_reduction_reference.py').is_file()
print('[PASS] weld and conservative decimation stage, selection controls and native test source (static)')
mesh_cut=(ROOT/'Flutter/lib/mesh_editor.dart').read_text()
assert all(x in mesh_cut for x in ('MeshDocument bisect(', 'MeshDocument fillBoundary(', 'MeshDocument deleteFaces(', 'boundaryEdges()', 'cuts.putIfAbsent(key', '_boundaries(f,closed:true)', 'base.bisect(a,v,side', 'doc.fillBoundary(picked', 'doc.deleteFaces(picked)', 'MeshDocument extrudeBoundary(', 'base.extrudeBoundary(ids', 'coords?.addAll(tri.map'))
assert (ROOT/'Flutter/test/mesh_plane_cut_test.dart').is_file()
print('[PASS] Plane cut, selected boundary fill, face deletion and GUI transaction connection (static)')
assert all(x in mesh_cut for x in ('MeshDocument insetFaces(', 'MeshDocument rotateEdge(', 'MeshDocument splitEdges(', 'MeshDocument bridgeBoundaries(', '_planarPatch(selected)', 'base.insetFaces(ids,v)', 'doc.rotateEdge(picked.single)', 'doc.splitEdges(picked)', 'doc.bridgeBoundaries(picked', 'coords?.addAll(t.map((j)=>chart[j]!))'))
assert (ROOT/'Flutter/test/mesh_patch_edit_test.dart').is_file()
print('[PASS] inset, diagonal rotate, conforming edge split and matching boundary bridge editor wiring (static)')
logical=(ROOT/'Flutter/lib/mesh_logical_topology.dart').read_text()
assert all(x in logical for x in ('class MeshLogicalTopology','counts[i]==1','_planarPatch','boundaryLoop(int index)','edgeRing(int index)','loopCut(int index','extrudeRegion(Set<int>','doc._boundaries(f)','uvMapping:coords'))
assert all(x in editor for x in ("part 'mesh_logical_topology.dart'",'doc.logicalTopology.expand(hit)','logicalTopology.isHidden','doc.logicalTopology.edgeRing','before.logicalTopology.loopCut','doc.logicalTopology.boundaryLoop','base.logicalTopology.extrudeRegion'))
assert (ROOT/'Flutter/test/mesh_logical_topology_test.dart').is_file()
print('[PASS] logical face recovery, boundary loop/ring selection, multi-cut and region extrude (static)')

assert all(x in logical for x in ('readPartition','joinFaces','triangulate','slideEdges','slideVertex','logicalMapping:partition','remap.containsKey','doc.logicalFaces'))
assert all(x in editor for x in ("'logical_faces'",'logicalMapping','base.logicalTopology.slideEdges','base.logicalTopology.slideVertex','doc.logicalTopology.freeze'))
assert all(x in mesh for x in ('read_logical_faces','validate_logical_faces','logical_face_partition_validation','doc.logical_faces=None'))
assert all('doc.logicalFaces!=null' in (ROOT/'Flutter/lib'/name).read_text() for name in ('mesh_obj.dart','mesh_gltf.dart'))
assert (ROOT/'Flutter/test/mesh_persistent_faces_slide_test.dart').is_file()
print('[PASS] explicit face partition, repeated cut provenance, rails and export guard (static)')

cc=(ROOT/'Flutter/lib/mesh_catmull_clark.dart').read_text();native_cc=(ROOT/'Core/avs_core/src/mesh_catmull_clark.rs').read_text()
assert all(x in editor for x in ("part 'mesh_catmull_clark.dart'",'MeshCatmullClark.evaluate','catmull_clark','全体形状保持'))
assert all(x in cc for x in ('logicalMapping:partition','facePoints','incidence','UV','d.logicalFaces'))
assert all(x in mesh for x in ('ModifierKind::CatmullClark','g.catmull_clark','groups=Some(partition)','catmull_clark_logical_cube'))
assert all(x in native_cc for x in ('validate_logical_faces','partition.push','incidence','uv_center'))
assert (ROOT/'Flutter/test/mesh_catmull_clark_test.dart').is_file()
print('[PASS] Catmull-Clark explicit partition, repeated levels, UV/material, controls and native dispatch (static)')

weights=(ROOT/'Flutter/lib/mesh_weights.dart').read_text();native_weights=(ROOT/'Core/avs_core/src/mesh_weights.rs').read_text()
assert all(x in editor for x in ("part 'mesh_weights.dart'","'mesh_weights'",'weights:weights','weightMapping','doc.weights.edit','doc.weights.similar'))
assert all(x in weights for x in ('logicalEdges','edge_crease','vertex_crease','edge_bevel','vertex_bevel','splitEdges','similar'))
assert all(x in native_weights for x in ('struct MeshWeights','fn validate','fn split','deny_unknown_fields'))
assert all(x in cc for x in ('d.weights.edgeCrease','d.weights.vertexCrease','weightMapping:d.weights.split(ids)'))
assert all(x in native_cc for x in ('weights.edge_crease','weights.vertex_crease','weights.split(&ids)'))
assert all(x in mesh for x in ('read_mesh_weights','weights=next_weights','individual_creases_and_weight_provenance','doc.mesh_weights=None'))
assert all('!doc.weights.isEmpty' in (ROOT/'Flutter/lib'/name).read_text() for name in ('mesh_obj.dart','mesh_gltf.dart'))
assert (ROOT/'Flutter/test/mesh_weights_test.dart').is_file()
print('[PASS] sparse crease/bevel attributes, selected editing, CC inheritance and export guards (static)')
bevel=(ROOT/'Flutter/lib/mesh_convex_bevel.dart').read_text()
assert all(x in editor for x in ("part 'mesh_convex_bevel.dart'",'MeshConvexBevel.angleEdges','MeshConvexBevel.apply','weighted:weighted'))
assert all(x in bevel for x in ('_planarPatch','_capLoop','width*weight','closed:true','logicalMapping:partition','weightMapping:marks','selectedEdges','selectedVertices'))
assert (ROOT/'Flutter/test/mesh_convex_bevel_test.dart').is_file()
print('[PASS] selected convex bevel, angle selection, weight consumption and geometry commit (static)')

assert all(x in bevel for x in ("segments>8", "sinTheta", "dot(direction,n)-half", "rim.remove(k)", "paired.add(k)", "applied++"))
assert "segments=edge?bevelSegments:1" in editor
print("[PASS] connected convex bevel, tangent planes, shared on-plane rim and segment control (static)")

native_bevel=(ROOT/'Core/avs_core/src/mesh_convex_bevel.rs').read_text()
assert all(x in editor for x in ("'convex_bevel'",'MeshConvexBevel.modifier','全鋭角辺','30°超'))
assert all(x in native_bevel for x in ('fn convex_bevel','weights.edge_bevel','planes.is_empty()','validate_logical_faces','boundary(&out.f,true)','marks.validate'))
assert all(x in mesh for x in ('ModifierKind::ConvexBevel','g.convex_bevel','convex_bevel_modifier_modes_and_base_provenance'))
print('[PASS] non-destructive convex bevel selectors, native dispatch, attribute provenance and stack controls (static)')

curve=(ROOT/'Flutter/lib/mesh_curve.dart').read_text()
assert all(x in editor for x in ("part 'mesh_curve.dart'", "'curve_bend'", 'MeshCurveTube.bend', '_CurveTubeDialog(before', 'カーブから3D形状'))
assert all(x in curve for x in ('MeshCurveTube.generate','rational','transport(normal','weightMapping:append','uvMapping:uv','logicalMapping:groups','factor<=.05','source.hasModifiers'))
assert all(x in mesh for x in ('ModifierKind::CurveBend','circular_bend_preserves_topology_and_uv','m.count!=1','factor<=0.05','ModifierKind::Smooth|ModifierKind::CurveBend'))
assert (ROOT/'Flutter/test/mesh_curve_test.dart').is_file()
print('[PASS] curve tube authoring, bounded topology/UV provenance, circular bend stack and native dispatch (static)')

assert all(x in editor for x in ('curveRecipe?.validate(result)', "'curve_recipe'", 'withoutCurveRecipe', 'カーブ再編集'))
assert all(x in curve for x in ('class MeshCurveRecipe','class MeshCurveSpec','splines.length>=4','rotateFrame(normals[i]','correction=math.atan2','profile(radii','profile(tilts','closed?n:n-1','全スプラインの合計メッシュ上限'))
assert all(x in mesh for x in ('fn validate_curve_recipe','read_curve_recipe','persistent_curve_recipe_validates_baked_counts_and_materials','doc.curve_recipe=None'))
assert all('doc.curveRecipe!=null' in (ROOT/'Flutter/lib'/name).read_text() for name in ('mesh_obj.dart','mesh_gltf.dart'))
print('[PASS] persistent spline recipe, closed-loop frame/UV, per-point profiles, native validation and conversion/export guard (static)')

assert all(x in curve for x in ('validateSection','sectionU','trim_start','trim_end','_CurveSectionPainter','p=p.reversed.toList()','length[i]>lo+eps&&length[i]<hi-eps'))
assert all(x in mesh for x in ('curve_ring_count','curve_section_valid','curve_profile_trim_counts_and_old_defaults','read_curve_section'))
print('[PASS] arc-length trim/reverse, custom convex profile, backward-compatible recipe and native count guard (static)')

assert all(x in curve for x in ('capTriangles','sectionHit','sectionOpen?sides-1:sides','taperAt(taperProfile','_CurveTaperPainter','section_open','taper_profile','if(!open)path.close()'))
assert all(x in mesh for x in ('curve_taper_valid','curve_section_hit','section_open','taper_profile','concave_open_profile_and_taper_validation'))
print('[PASS] concave ear caps, open profiles, arc-length taper and native recipe checks (static)')

assert all(x in curve for x in ('validateHole','hole_scale','holeScale','stride=sides','a+sides,c+sides,b+sides','caps&&hollow','PathFillType.evenOdd','中空断面（内外2輪郭）'))
assert all(x in mesh for x in ('curve_hole_valid','hole_scale:f64','rings*s.sides*contours','hollow_profile_recipe_counts'))
print('[PASS] hollow curve profile, inner winding, annular caps, UV partition and native recipe counts (static)')

assert all(x in curve for x in ('validateHoles','multiHoleCap','section_holes','ringStride','独立内周（最大3穴）','内周点数'))
assert all(x in mesh for x in ('curve_explicit_holes_valid','read_curve_holes','explicit_hole_recipe_validation','stride+2*holes.len()-2'))
print('[PASS] independent hole contours, bounded constrained caps and native validation (static)')

assert all(x in curve for x in ('sectionDepths','hierarchyCap','hierarchyCapCount','section_hierarchy','depths[l].isEven','断面階層（複数外周・入れ子）','島の穴追加'))
assert all(x in mesh for x in ('curve_section_depths','curve_hierarchy_depths','section_hierarchy:bool','curve_hierarchy_parity_and_baked_counts','stride+2*voids-2*(depths.len()-voids)'))
print('[PASS] hierarchical contour parity, independent cap regions, GUI and Rust recipe counts (static)')

assert all(x in curve for x in ('uniformKnots','validateKnots','deBoor','nurbsSamples','制御点追加','均等ノットに戻す','degree:degree,knots:knots'))
assert all(x in mesh for x in ('CurveKind::Nurbs','curve_controls_valid','curve_nurbs_point','nurbs_multispan_controls_knots_and_trim'))
print('[PASS] multi-span NURBS editor, knot validation, rational profile evaluation and native count path (static)')

assert all(x in curve for x in ('periodicKnots','insertKnot','形状保持ノット挿入','周期NURBS（閉曲線）','closed?controls.length*resolution'))
assert all(x in mesh for x in ('periodic_nurbs_seam_and_counts','n+2*p+1','s.controls.len()*s.resolution'))
print('[PASS] periodic NURBS and homogeneous knot insertion (static)')

path=(ROOT/'Flutter/lib/mesh_path_deform.dart').read_text()
assert all(x in editor for x in ("part 'mesh_path_deform.dart'","'curve_path'","MeshPathDeform.evaluate","widget.pathSources"))
assert all(x in path for x in ('MeshCurveTube.path','MeshCurveTube.transport','素材プールから経路取得','AVSMから経路取得','frame.segments','d.geometry(out,d.faces)'))
assert all(x in mesh for x in ('ModifierKind::CurvePath','path_modifier_valid(m)?','self.curve_path(m)','curve_path_stack_preserves_topology_and_source'))
assert 'pathSources:' in main and (ROOT/'Flutter/test/mesh_path_deform_test.dart').is_file() and (ROOT/'Tests/curve_path_reference.py').is_file()
print('[PASS] sampled curve-path modifier, shared GUI asset snapshot, native dispatch and regression test source (static)')

profile_capture=(ROOT/'Flutter/lib/mesh_curve_capture.dart').read_text()
assert all(x in profile_capture for x in ('MeshCurveProfileCapture','MeshCurveTube.path','MeshCurveTube.validateSection','MeshCurveTube.validateTaper','MeshCurveTube.hierarchyCap','素材プールから取得','MeshDocument.parse','section_holes'))
assert all(x in curve for x in ('captureProfile(false)','captureProfile(true)','_CurveCaptureDialog','generate(widget.source,append:append)'))
assert "part 'mesh_curve_capture.dart'" in editor and 'widget.pathSources)' in editor
assert (ROOT/'Flutter/test/mesh_curve_capture_test.dart').is_file() and (ROOT/'Tests/curve_capture_reference.py').is_file()
print('[PASS] source profile/taper capture, shared picker, existing recipe validation and atomic regeneration (static)')

knife=(ROOT/'Flutter/lib/mesh_knife.dart').read_text()
assert "part 'mesh_knife.dart'" in editor and '_KnifeDialog(knife)' in editor and 'geometryEdit(()=>result,clear:true)' in editor
assert all(x in knife for x in ('source._planarPatch(selected)','triangles(poly,local)','Offset.lerp(ua,ub','logicalMapping:groups','weightMapping:weights','source._boundaries(faces)','ナイフ経路が自己交差しています','onTapUp:'))
assert (ROOT/'Flutter/test/mesh_knife_test.dart').is_file() and (ROOT/'Tests/knife_reference.py').is_file()
print('[PASS] planar polyline knife, shared splits, UV/material/weights, atomic GUI commit (static)')

chain=(ROOT/'Flutter/lib/mesh_chain_knife.dart').read_text()
assert "part 'mesh_chain_knife.dart'" in editor and '_ChainKnifeDialog(chain)' in editor and '連続面ナイフ' in editor
assert all(x in chain for x in ('class MeshChainKnife','owners','adj','order.length!=knives.length','local(k,a,fractions[i])','MeshKnife._cutMany(source,plans)','共有辺'))
assert all(x in knife for x in ('static MeshDocument _cutMany','old.$2-f','patches.add','selected.addAll','余分な切断点'))
assert 'allowConcave:explicit' in logical and 'explicit:true' in logical and 'if(!allowConcave){_convexLoop(loop,n);}' in editor
assert (ROOT/'Flutter/test/mesh_chain_knife_test.dart').is_file() and (ROOT/'Tests/chain_knife_reference.py').is_file()
print('[PASS] connected planar face knife, shared canonical splits, saved concave display, atomic GUI commit (static)')

viewport_knife=(ROOT/'Flutter/lib/mesh_viewport_knife.dart').read_text()
assert "part 'mesh_viewport_knife.dart'" in editor and '_ViewportKnifeDialog(before,selection,view' in editor
assert all(x in viewport_knife for x in ('class MeshKnifeViewport','view.transform(source.transform(p))','MeshKnife.cross(point,b,c)','hit.$2>c.$4+1e-6','chain.cut(ordered.first.$1','k.cut(a,local','onTapUp:','foregroundPainter:','辺の中点スナップ'))
assert (ROOT/'Flutter/test/mesh_viewport_knife_test.dart').is_file() and (ROOT/'Tests/viewport_knife_reference.py').is_file()
print('[PASS] orthographic viewport knife picking, canonical edge snap, shared cut dispatch and atomic commit (static)')

csg=(ROOT/'Flutter/lib/mesh_convex_boolean.dart').read_text()
assert "part 'mesh_convex_boolean.dart'" in editor and '_ConvexBooleanDialog(before' in editor
assert all(x in csg for x in ('class MeshConvexBoolean','collect(a,a.vertices,bp','collect(b,bv,ap','MeshKnife.triangles(ring,project)','a._boundaries(f,closed:true)','uvMapping:uv','logicalMapping:groups','Offset.lerp','同一平面','素材プールから演算素材'))
assert (ROOT/'Flutter/test/mesh_convex_boolean_test.dart').is_file() and (ROOT/'Tests/convex_boolean_reference.py').is_file()
print('[PASS] convex CSG, shared edge repair, UV provenance, material and GUI atomic commit (static)')

csg_core=(ROOT/'Core/avs_core/src/mesh_convex_boolean.rs').read_text()
assert all(x in editor for x in ('MeshBooleanOperand.parse','operand!.evaluate(d,axis)','nonDestructive:true',"stack[i].kind=='mesh_boolean'",'m.operand!.material>slots.length'))
assert all(x in csg for x in ('class MeshBooleanOperand','MeshBooleanOperand.capture','operandUv:mesh.uv','widget.nonDestructive?pending:result'))
assert all(x in mesh for x in ('ModifierKind::MeshBoolean','boolean_operand_valid(m,','g.mesh_boolean(m)?','groups=Some(partition)'))
assert all(x in csg_core for x in ('csg_planes','csg_closed','csg_collect','csg_triangles','validate_logical_faces(&groups','convex_boolean_snapshot_stack'))
assert (ROOT/'Flutter/test/mesh_boolean_modifier_test.dart').is_file()
print('[PASS] snapshot CSG serialization, stack dispatch, shared topology and native source connection (static)')

assert all(x in mesh for x in ('struct ShadowMap','shadow_strength','shadow_bias','shadow.as_ref().map_or','pbr_shade_visible','shadow:[settings.shadow_strength'))
assert all(x in mesh_gpu for x in ('shadow_pipeline','AVS shadow depth pass','TextureSampleType::Depth','shadow_transform','payload.shadow[0]>0.'))
assert all(x in shader for x in ('fn shadow_vs','texture_depth_2d','fn shadow_visibility','direct*visibility*strength+indirect','out.light_position *= reciprocal','textureLoad(shadow_map,p,layer,0)'))
assert all(x in editor for x in ('shadowStrength','shadowBias','方向光の影','MeshShadowPreview.build','visibility:visibility'))
assert (ROOT/'Flutter/test/mesh_shadow_test.dart').is_file()
print('[PASS] directional depth pass, PCF, perspective-correct receiver, direct-light attenuation and render controls (static)')

ibl=(ROOT/'Core/avs_core/src/mesh_environment.rs').read_text()
assert all(x in ibl for x in ('ATLAS_H:usize=416','build_ibl','reverse_bits','sample_region','pub(crate) fn diffuse','pub(crate) fn specular','pub(crate) fn brdf','mesh_ibl_lut.hex'))
assert all(x in shader for x in ('fn env_diffuse','fn env_specular','fn env_brdf','brdf_texel','env_specular(reflect(-v,n)','env_sample(ray','direct*visibility*strength+indirect'))
assert all(x in mesh for x in ('mesh_environment::diffuse','mesh_environment::specular','mesh_environment::brdf'))
assert all(x in hdr for x in ('_buildIbl','_cachedAtlas','meshIblLutHex','List<double> brdf'))
assert all(x in editor for x in ('environment?.diffuse','environment?.specular','environment?.brdf','GGX IBL'))
assert (ROOT/'Tests/ibl_reference.py').is_file()
print('[PASS] shared split-sum IBL, packed BRDF, cached atlas, preserved transmission and direct shadow (static)')
assert all(x in mesh for x in ('fn tone_display','fn background_ray','fn background_color','environment_background','tone_display(mix+c*r.emission,r)'))
assert all(x in shader for x in ('fn tone_display','exp2(shadow_settings.z)','fn background_vs','fn background_fs','tone_display(surface+base*material.z)'))
assert all(x in mesh_gpu for x in ('AVS HDR background','background_bind','pass.set_pipeline(&self.background)'))
assert all(x in editor for x in ('toneDisplay','environmentBackground','露出 EV','ACES近似','backgroundColor'))
assert (ROOT/'Tests/tone_mapping_reference.py').is_file()
assert (ROOT/'Flutter/test/mesh_tone_mapping_test.dart').is_file()
print('[PASS] per-mesh exposure/tone mapping and opt-in HDR background, GPU/CPU/GUI source connections (static)')

assert all(x in gltf for x in ("combineOrm(","convertNormal(","_exportOrm(","dataMap:dataMap","normal_strength","normalStrength","imageId("))
assert (ROOT/"Flutter/test/fixtures/mesh_pbr_maps.gltf").is_file()
print("[PASS] glTF normal/ORM channels and shared AVSM material path (static)")

assert all(x in uv for x in ('parseSeams','seamJson','_cornerRoots','unwrapSeams','directed.length','step<1024','seams:seams'))
assert all(x in editor for x in ('uv_seams','markUvSeams','シームでUV展開','シーム辺を選択','seams:doc.uvSeams','UVシームを解除してから形状の接続を変更'))
assert all(x in mesh for x in ('read_uv_seams','UV seams invalid','uv_seam_metadata_validation'))
assert (ROOT/'Tests/uv_seams_reference.py').is_file() and (ROOT/'Flutter/test/mesh_uv_seams_test.dart').is_file()
print('[PASS] manual UV seam storage, harmonic disk unwrap, selection, packing, topology guard (static)')
paint3d=(ROOT/'Flutter/lib/mesh_surface_paint.dart').read_text();editor=(ROOT/'Flutter/lib/mesh_editor.dart').read_text();texture=(ROOT/'Flutter/lib/mesh_texture.dart').read_text()
assert all(x in paint3d for x in ('MeshSurfacePaint','_front(s,tick)','t.uvArea','coverage[i]','pressureMax','PointerDeviceKind.stylus','onPointerCancel','MeshTexture.fromRgba','MeshPainter(preview','Navigator.pop(context,image','8000000'))
assert all(x in editor for x in ("part 'mesh_surface_paint.dart'",'paintSurface(slot)','_MeshSurfacePaintDialog(working,slot,view)','doc.withTexture(result,slot:slot)')) and 'copyRgba()' in texture
assert (ROOT/'Flutter/test/mesh_surface_paint_test.dart').is_file()
print('[PASS] projected surface paint, pressure and immutable material commit (static)')
sculpt=(ROOT/'Flutter/lib/mesh_sculpt.dart').read_text()
assert all(x in sculpt for x in ('MeshSculptMode','MeshSculptMode.flatten','MeshSculptMode.pinch','neighbors','reflect(center,mask)','weights[i]','_pick(p,view,size,at)','source.geometry(p,source.faces)','onPointerCancel','pressureMax','dabs>128','dot(a,b)<=0','Navigator.pop(context,preview)'))
assert "part 'mesh_sculpt.dart'" in editor and '_MeshSculptDialog(before,view)' in editor
assert (ROOT/'Flutter/test/mesh_sculpt_test.dart').is_file() and (ROOT/'Tests/sculpt_reference.py').is_file()
print('[PASS] fixed topology sculpt, five brushes, symmetry, pressure, transactional edit (static)')
rig=(ROOT/'Flutter/lib/mesh_armature.dart').read_text()
assert all(x in rig for x in ('class MeshArmature','maxDepth=32','visiting.add(id)','reparent(int id','deleteLeaf','mirror(int id','_ArmatureOverlay','rig.rename(id,name).move(id,v)','Navigator.pop(context,widget.source.withArmature(rig))'))
assert all(x in editor for x in ("part 'mesh_armature.dart'",'armature:armature','_MeshArmatureDialog(before,view)',"'armature':armature!.toJson()"))
assert all(x in mesh for x in ('read_armature','validate_armature','rest_armature_metadata_validation'))
assert (ROOT/'Flutter/test/mesh_armature_test.dart').is_file()
print('[PASS] persistent rest armature, hierarchy editor, overlay and Rust validation (static)')
skin=(ROOT/'Flutter/lib/mesh_skin.dart').read_text()
assert all(x in skin for x in ('class MeshSkin','near.take(4)','setWeight','frames(MeshArmature','deform(MeshDocument','_MeshSkinDialog','_PoseOverlay'))
assert all(x in editor for x in ("part 'mesh_skin.dart'",'MeshSkin.parse','skin!.deform(this)','skin:skin','自動ウェイト・バインド','スキン解除（レスト形状）'))
assert all(x in mesh for x in ('read_skin','evaluate_skin','skin_binding_pose_validation','doc.skin=None'))
assert (ROOT/'Flutter/test/mesh_skin_test.dart').is_file()
print('[PASS] persistent skin, normalized weights, hierarchical local rotation, render evaluation (static)')

ik=(ROOT/'Flutter/lib/mesh_ik.dart').read_text()
assert all(x in ik for x in ('class MeshIk','_swing','_localAngles','MeshSkin._rotate','minFlex','maxFlex','actualFlex','doc.withSkin(next)','class _IkOverlay','ポールターゲット','IK計算・プレビュー','ポーズ確定'))
assert "part 'mesh_ik.dart'" in editor and '_MeshIkDialog(doc,view,joint)' in skin
assert (ROOT/'Flutter/test/mesh_ik_test.dart').is_file() and (ROOT/'Tests/ik_reference.py').is_file()
print('[PASS] two-bone IK, pole, flexion bounds, FK pose commit and shared rendering (static)')
paint=(ROOT/'Flutter/lib/mesh_weight_paint.dart').read_text()
assert all(x in paint for x in ('class MeshWeightPaint','mirrorPairs','MeshWeightBrush.smooth','strokeCoverage','vp.front(q)','onPointerCancel','pressureMax','doc.withSkin(next)','_WeightHeatPainter','Navigator.pop(context,doc)'))
assert "part 'mesh_weight_paint.dart'" in editor and '_MeshWeightPaintDialog(doc,view,joint)' in skin
assert (ROOT/'Flutter/test/mesh_weight_paint_test.dart').is_file()
print('[PASS] weight paint, normalized brush editing, symmetry, heat map and skin commit (static)')

assert all(x in gltf for x in ("'JOINTS_0':jointAccessor","'WEIGHTS_0':weightAccessor","'inverseBindMatrices':inverseAccessor","sourceIds[i]","'MAT4'","'skeleton':1","_quaternion(doc.rotation,[2,1,0])","_quaternion(skin.pose[j.id]??MeshSkin.zero,[1,0,2])"))
assert (ROOT/'Flutter/test/mesh_gltf_skin_test.dart').is_file()
print('[PASS] glTF skin export attributes, rest matrix, separate object/pose rotations and seam source mapping (static)')

contract=(ROOT/'Flutter/lib/workspace_contract.dart').read_text(encoding='utf8')
assert all("'"+x+"':" in contract for x in ('素材','編集','書き出し','画像編集','2Dモデリング','3Dモデリング','アニメーション','DAW'))
assert "s.snapshot['preview']" in (ROOT/'Flutter/lib/play_view_dock.dart').read_text(encoding='utf8') and 'scopedVisuals(plan,sceneFolder)' in main and 'folderImageLayers(imageFolder!)' in main
assert "preset='画像編集'" not in main and 'Card.filled' in (ROOT/'Flutter/lib/floating_docks.dart').read_text(encoding='utf8') and 'ReplaceMeshPlacement' in core and 'SetFolderKind' in core
assert 'folderTile(f,s,snapshot:false)' in pool and "onDoubleTap:n['asset']==null" in main
print('[PASS] workspace scope, typed folder, placement-local edit and Material 3 integration (static)')

expressive=(ROOT/'Flutter/lib/expressive_theme.dart').read_text(encoding='utf8')
assert all(x in expressive for x in ('DynamicSchemeVariant.expressive','MediaQuery.disableAnimationsOf','TweenAnimationBuilder','CardThemeData','MainAxisAlignment.center','Semantics(selected:'))
assert 'ExpressiveWorkspaceTabs(names:presets' in main and 'avsExpressiveTheme(Brightness.dark,seed:' in main and 'projectActions(context)' in main
assert (main+(ROOT/'Flutter/lib/project_transfer.dart').read_text()).count("'op':'duplicate_folder'")==2 and 'DuplicateFolder' in core and 'subtree_copy_preserves_relative_time_type_and_asset_and_undo' in core
print('[PASS] expressive theme, shared tabs and subtree duplication wiring (static)')

loop=(ROOT/'Core/avs_core/src/lane_loop.rs').read_text()
wave=(ROOT/'Core/avs_core/src/wave.rs').read_text()
sequence=(ROOT/'Core/avs_core/src/frame_sequence.rs').read_text()
timeline_controls=(ROOT/'Flutter/lib/timeline_dock_controls.dart').read_text()
assert 'pub loop_enabled: bool' in core and 'SetLaneLoop' in core and "send('set_lane_loop'" in timeline_controls
assert 'lane_loop::local_tick' in preview and 'lane_loop::audio_source_frame' in wave and 'lane_loop::effective_end' in sequence
assert 'audioPlacementEnd(n)' in (ROOT/'Flutter/lib/project_transport.dart').read_text() and "active:lane['loop_enabled']==true" in timeline_controls and 'avi_pcm_repeats_across_pulls_and_seek' in wave
assert 'persisted_undo_and_folder_bound' in loop
print('[PASS] ordinary lane repeat UI, shared visual/PCM phase, export preflight and test wiring (static)')

import re
# Known Rust lexer failure from Windows cargo test: negative comparisons need whitespace.
for src in (ROOT/'Core').rglob('*.rs'):
 assert not re.search(r'<-[0-9.]',src.read_text(encoding='utf8')),str(src)
assert 'image::io::Limits' not in (ROOT/'Core/avs_core/src/gpu.rs').read_text()
print('[PASS] reported Rust negative comparison syntax and deprecated image Limits sites (static)')
hierarchy=(ROOT/'Flutter/lib/hierarchy_dock.dart').read_text()+ (ROOT/'Flutter/lib/hierarchy_drag.dart').read_text() + (ROOT/'Flutter/lib/project_transfer.dart').read_text()
assert all(x in main+hierarchy for x in ('HierarchyDragHandle','HierarchyDropTarget','canDropHierarchy','dropHierarchy','canReparent','reparentCommand'))
assert 'cannot move into own subtree' in core and 'outliner_reparent_transaction' in core
assert (ROOT/'Flutter/test/hierarchy_drag_test.dart').is_file()
print('[PASS] common hierarchy drag/revision/transaction and regression wiring (static)')

folder_asset=(ROOT/'Core/avs_core/src/folder_asset.rs').read_text(encoding='utf8')
assert all(x in core for x in ('CaptureFolderAsset','ImportFolderAsset','PlaceFolderAsset','DeleteFolderAsset','folder_asset::validate_library(self)'))
assert all(x in main+pool+(ROOT/'Flutter/lib/project_transfer.dart').read_text() for x in ('capture_folder_asset','import_folder_asset','place_folder_asset','delete_folder_asset','data is FolderAssetDrag','avs-folder-asset'))
assert all(x in folder_asset for x in ('snapshot_survives_original_delete_save_load_and_undo','import_remaps_and_invalid_commands_are_atomic','MAX_LIBRARY_BYTES','p.id("asset")'))
print('[PASS] folder asset snapshot, import/export, timeline drop and native test wiring (static)')

assert 'expected.next_id=copied.next_id' in core and 'retired.contains' in core and 'e.redo.is_empty()' in core
assert 'RenameFolderAsset' in core and "'op':'rename_folder_asset'" in main and 'filterFolderAssetsByKind(folders,query,view.kind,sort:view.sort)' in pool
assert (ROOT/'Flutter/test/folder_asset_catalog_test.dart').is_file()
print('[PASS] undo high-water mark regression and folder catalog rename/search wiring (static)')

media=(ROOT/'Core/avs_core/src/media_source.rs').read_text(encoding='utf8')
media_gui=(ROOT/'Flutter/lib/media_source_dock.dart').read_text(encoding='utf8')
assert all(x in core for x in ('AddMediaSource','ReorderLane','media_source::add','media_source::reorder_lane'))
assert all(x in media for x in ('wave::media_info','AviSource::open','p.lanes.insert(0','next_media_source','media_source_atomic_loop_preview_history'))
assert all(x in media_gui for x in ('mediaSourceRows','set_node_visibility','set_lane_loop','set_mix','reorder_lane','配信セッション実行中'))
assert "DockRole.live:(_)=>liveDock()" in main and "'ライブ配信'" in (ROOT/'Flutter/lib/dock_registry.dart').read_text(encoding='utf8') and "'op':'add_media_source'" in main
assert (ROOT/'Flutter/test/media_source_dock_test.dart').is_file()
print('[PASS] file media source atomic command, ordinary lane/dock controls and test wiring (static)')

transport=(ROOT/'Flutter/lib/transport.dart').read_text();audio_preview=(ROOT/'Flutter/lib/audio_preview.dart').read_text();wave=(ROOT/'Core/avs_core/src/wave.rs').read_text()
assert all(x in wave for x in ('pub fn open_repeat','repeat:true','self.cursor=0','repeat_stream_crosses_boundary_without_reopen_and_keeps_mix'))
assert 'pcmRepeatTick' in transport and 'active.consumedFrames' in (ROOT/'Flutter/lib/project_transport.dart').read_text() and 'repeat:repeat' in (ROOT/'Flutter/lib/project_transport.dart').read_text() and 'repeat:args[4] as bool' in audio_preview
assert '全体リピート' in (ROOT/'Flutter/lib/play_view_dock.dart').read_text(encoding='utf8') and '全体リピート' in media_gui and (ROOT/'Flutter/test/transport_repeat_test.dart').is_file()
for target in ('ios','macos'):assert '-Wl,-u,_avs_next_pcm_open_repeat' in (ROOT/f'Adapters/Apple/avs_native/{target}/avs_native.podspec').read_text()
print('[PASS] repeating preview clock, PCM wrap and all-target ABI wiring (static)')

setup=(ROOT/'Flutter/lib/youtube_setup.dart').read_text();guide=(ROOT/'Flutter/lib/youtube_studio_guide.dart').read_text();encoder=(ROOT/'Flutter/lib/platform/encoder_probe.dart').read_text()
assert 'youtubeSetup:youtubeSetup' in main and 'youtubeSetup.reset()' in main and 'youtubeSetup.dispose()' in main
assert 'YouTubeSetupPanel(session:youtubeSetup!,onStart:' in media_gui and 'url_launcher:' in (ROOT/'Flutter/pubspec.yaml').read_text()
assert all(x in setup for x in ('normalizeYouTubeKey','looksLikeCopiedYouTubeKey','LaunchMode.externalApplication','Clipboard.kTextPlain','AppLifecycleState.resumed','_launchRevision!=session.revision','obscureText:true','session.confirm(false)','配信を開始'))
assert 'Timer.periodic' not in setup and 'jsonEncode' not in setup and 'debugPrint' not in setup
assert guide.count('    rect(')+guide.count('    text(')+guide.count('    arrow(')==53 and 'arrow(477, 95, 349, 53)' in guide and 'arrow(477, 288, 440, 286)' in guide
assert 'localFlvProbeArgs' in encoder and "'pipe:1'" in encoder and 'process.kill()' in encoder and 'youtubeDestination' not in encoder
assert (ROOT/'Flutter/test/youtube_setup_test.dart').is_file()
print('[PASS] Foundation vector port, explicit key workflow, local encoder probe, workspace-only session and test wiring (static)')

floating=(ROOT/'Flutter/lib/floating_docks.dart').read_text(encoding='utf8')
assert all(x in floating for x in ('fitFloatingRect','resizeFloatingRect','static List<FloatingDock> parse','onPointerDown','MediaQuery.disableAnimationsOf','TweenAnimationBuilder','onPanEnd:widget.onMoveEnd','ExpressiveDockCard'))
assert all(x in main for x in ('floatingLayouts','DockNode.remove(tree,name)','tree!.insert(name,dest,side)','FloatingDockLayer','dockContent','onFloatingDock:redock','dockedFor(e.key)'))
assert (ROOT/'Flutter/test/floating_docks_test.dart').is_file()
print('[PASS] shared floating dock geometry, z-order, persistence and redocking wiring (static)')

profile=(ROOT/'Flutter/lib/workspace_profile.dart').read_text(encoding='utf8')
assert all(x in profile for x in ('WorkspaceProfileStore','WorkspaceBundle','validateRelayManifest','TimelineViewSettings','showTempo','showChord','await temp.rename(file.path)'))
assert all(x in main for x in ('restoreProfile()','layoutChange','scheduleLayout','flushLayout','resetWorkspaceProfile','importWorkspace','exportWorkspace','checkRelayBatch','externalRelayDock','timelineView.captureLane','timelineView.zoom','layoutData()'))
assert (ROOT/'Flutter/test/workspace_profile_test.dart').is_file()
print('[PASS] user profile autosave/restore, layout bundle and limited relay dock, placement-local view settings (static)')

registry=(ROOT/'Core/avs_core/src/docks.rs').read_text(encoding='utf8')
assert all(x in registry for x in ('replace_external','*self=candidate','registry_replacement_is_atomic_and_keeps_only_unchanged_inboxes','engine_registry_replacement_does_not_change_project_history_or_tick'))
assert all(x in main for x in ('replace_external_docks','recoverWorkspaceProfile','editWorkspaceProfile','manageWorkspace'))
assert 'checkRelayBatch(imported.values);for' not in main
assert (ROOT/'Flutter/test/workspace_transactions_test.dart').is_file()
print('[PASS] atomic external registry replacement, workspace lifecycle and snapshot recovery wiring (static)')

# Regression sentinels for the exact reported source errors and build policy.
# These do not replace actual Flutter analysis/tests.
shader=(ROOT/'Flutter/lib/mesh_shader_graph.dart').read_text(encoding='utf8')
editor=(ROOT/'Flutter/lib/mesh_editor.dart').read_text(encoding='utf8')
curve_test=(ROOT/'Flutter/test/mesh_curve_test.dart').read_text(encoding='utf8')
assert ')).toInt()-pixels(old)' in editor
assert "surface.occlusion.toStringAsFixed(2)}':''}'))])]))," in shader
assert "import 'package:avs_next/mesh_uv.dart';" in curve_test
builder=(ROOT/'Tools/build.py').read_text(encoding='utf8')
assert "gate('Flutter analyzer',lambda:run(flutter,'analyze','--no-fatal-infos',cwd=app))" in builder and "gate('Flutter tests',lambda:run(flutter,'test',cwd=app))" in builder and "if failures:" in builder
assert 'no-fatal-warnings' not in builder and 'subprocess.run(args,cwd=cwd,check=True)' in builder
print('[PASS] reported Flutter repair source sentinels and strict error/warning build policy (static)')

# Regression repair source sentinels, not Flutter execution.
assert 'child:SizedBox(width:560,height:math.min(760.0' in editor
assert 'Expanded(child:meshControls(includeViewport:true))' in editor and 'Widget meshControls({bool includeViewport=false})=>SingleChildScrollView(child:Column' in editor and 'if(includeViewport)AspectRatio' in editor
assert "testWidgets('mesh editor remains bounded on a narrow screen'" in (ROOT/'Flutter/test/mesh_editor_test.dart').read_text(encoding='utf8')
assert 'return jsonDecode(jsonEncode(' in (ROOT/'Flutter/test/mesh_gltf_test.dart').read_text(encoding='utf8')
for name in ('mesh_normal_map_test.dart','mesh_pbr_maps_test.dart'):
 assert 'await MeshGltf.decode(MeshGltf.encode(' in (ROOT/'Flutter/test'/name).read_text(encoding='utf8')
assert 'expect(a[0],0);expect(a[3],1);expect(b[0],1);expect(b[3],1)' in (ROOT/'Flutter/test/mesh_weight_paint_test.dart').read_text(encoding='utf8')
print('[PASS] Flutter regression repairs and narrow-screen dialog test wiring (static)')

assert 'class DockThemeStrip' in floating and "ValueKey('dock-tab-$name')" in floating and 'onActivate(name)' in floating
assert 'ChoiceChip' not in (ROOT/'Flutter/lib/dock_tree.dart').read_text(encoding='utf8')
layout=(ROOT/'Flutter/lib/workspace_layout.dart').read_text(encoding='utf8')
assert '標準高さ' not in layout and 'Icons.drag_handle' not in layout and 'bottom:0,height:16' in layout
assert 'addAction:workspaceMenu()' in main and 'leading:projectActions(context)' in main
print('[PASS] theme dock strip, invisible edge grips and single row workspace toolbar (static)')

assert all(x in floating for x in ('displayedTabs=floating?[name]:(widget.tabs??[name])','class _FixedDockScope','card.localToGlobal(Offset.zero)','intersect(viewport)','onRelease:(point)=>releaseAt','return SizedBox(height:12'))
assert 'floatingOverlapGroups' not in floating and '_MixedDockScope' not in floating
assert 'floating and fixed overlaps never add theme strip tabs' in (ROOT/'Flutter/test/floating_docks_test.dart').read_text(encoding='utf8')
print('[PASS] only fixed stacks expose divided theme strips; floating geometry remains independent (static)')
strip=floating.split('class DockThemeStrip',1)[1].split('class ExpressiveDockCard',1)[0]
assert 'SingleChildScrollView' not in strip and 'dockTabCapacity(c.maxWidth,names.length)' in strip and 'PopupMenuButton<String>' in strip
assert 'narrow theme strip exposes every hidden dock without horizontal scroll' in (ROOT/'Flutter/test/floating_docks_test.dart').read_text(encoding='utf8')
print('[PASS] adaptive theme strip overflow and touch target wiring (static)')
assert 'dockDropZone' in floating and 'dockDropPreview' in floating and 'dockDropZone' in (ROOT/'Flutter/lib/dock_tree.dart').read_text()
assert 'floating header drag redocks on fixed title zone' in (ROOT/'Flutter/test/floating_docks_test.dart').read_text(encoding='utf8')
print('[PASS] shared header/side/bottom drop zones and floating release routing (static)')

assert all(x in profile for x in ('_stamp(b).compareTo(_stamp(a))','_writes.then','readAsString()==contents','_writes=result.then<void>'))
assert 'timelineDockViews.remove((preset,placement))' in main and '_profileStore??=' in main
print('[PASS] numeric profile ordering, serialized saves, duplicate suppression, local timeline reset (static)')

assert all(x in main for x in ("previewViews.addAll(previewPrefs)","previews:previewViews[preset]", "previewViews[b.name]=Map.of(b.previews)","previewOptions(placement)","previewOptions('3Dフォルダー確認')"))
assert "class PreviewViewSettings" in profile and "'previewViews'" in profile
print('[PASS] per-workspace preview settings and import/export wiring (static)')

assert all(x in main for x in ("poolViews.addAll(poolPrefs)","view:poolView","poolViews[b.name]=b.pool","importFiles:addAsset"))
assert "view.visibleAssets(assets)" in pool
assert "class PoolViewSettings" in profile and "'poolViews'" in profile
print("[PASS] pool presentation preferences and filtering (static)")

assert "matchingHierarchyIds(nodes,assets,view.kind,query:query)" in pool and "filterFolderAssetsByKind(folders,query,view.kind,sort:view.sort)" in pool
print("[PASS] hierarchy pool filter wiring (static)")

assert "hierarchyChildren(nodes,assets,'original')" in main
print("[PASS] presentation-only hierarchy sibling ordering (static)")

assert all(x in pool for x in ("名前・内容・ムード・用途・タグ","semanticPoolMatch(a,query)","keep.contains(n['id'])"))
print("[PASS] semantic pool search and matching live folder roots (static)")

assert all(x in main for x in ("moveWorkspaceTab(layouts,preset,delta)","タブを左へ移動","タブを右へ移動","layouts.addAll(ordered)"))
print("[PASS] workspace tab order connected to profile (static)")

assert "onReorder:reorderWorkspace" in main and "dropWorkspaceTab(layouts,source,target)" in main
assert "LongPressDraggable<String>" in (ROOT/"Flutter/lib/expressive_theme.dart").read_text(encoding="utf8")
print("[PASS] workspace direct drag wiring (static)")

assert "DockPlacementCache<GlobalKey>()" in main and "dockContentKeys.retainPlacements(layouts)" in main and "dockContentKeys.obtain(preset,name," in main
print("[PASS] structured dock identity and removed placement cache cleanup (static)")

assert all(x in main for x in ("registeredDockNames(externalManifests.keys)","registeredDockNames(imported.keys)","dockContentKeys.obtain(preset,name,","DockRole.preview:preview","previewOptions(placement)","previewView(placement)"))
print("[PASS] second preview placement and independent presentation settings wiring (static)")

assert "プレイビュー 8" in (ROOT/"Flutter/lib/dock_identity.dart").read_text(encoding="utf8")
print("[PASS] bounded eight preview placements (static)")

frame=(ROOT/'Flutter/lib/gpu_frame.dart').read_text()
assert all(x in frame for x in ('_frames.run((request,w,h)','whenComplete((){_pending.remove(key);})','_retainRenderer();_schedule();','_dropRenderer();super.dispose();','if(_rendererUsers==0){_puppetFrames647.clear();_readbackWorker.close();await Isolate.run(releaseGpuRenderer)'))
print('[PASS] shared in-flight GPU requests and renderer lifetime routing (static)')

assert all(x in frame for x in ('SharedDecodedFrames<(ui.Image,Json)>','value.$1.clone()','value.$1.dispose()',"..remove('rgba')",'_renderDecoded(sized.request,sized.width,sized.height)','_renderDecoded(request,w,h)'))
print('[PASS] shared decoded backing and independent image handles (static)')

assert all(x in main for x in ("DockRole.timeline:timeline", "timelineSettings(placement)", "timelineDockViews.addAll({for(final e in prefs.entries)", "PageStorageKey((preset,placement))", "gesturePlacement!=placement"))
print("[PASS] dual timeline settings, placement and gesture isolation wiring (static)")

assert all(x in main for x in ("resetTimelineSettings(placement)", "if(gesturePlacement==placement){gesture=null;gesturePlacement=null;}"))
print("[PASS] dock-local timeline reset and gesture isolation wiring (static)")

assert all(x in main for x in ("timelineFolderScopes[(preset,placement)]", "final scope=timelineFolder('タイムライン'),parent=node(scope)", "toggleTimelineFolder(placement,n['id'] as String)", "physics:(gesture!=null&&gesturePlacement==placement)||marqueeOwner584==key?", "timelineFolderScopes.clear()"))
print("[PASS] separate timeline folder scope, placement-aware drops and scroll lock (static)")

assert all(x in main for x in ("editDockFolderScopes(timelineFolderScopes", "retainedFolderScopes:scopes", "timelineFolderScopes.addAll(retainedFolderScopes", "dockContentKeys.clear();timelineFolderScopes.clear()"))
print("[PASS] transient secondary scope lifecycle wiring (static)")

assert all(x in main for x in ("timelineFolderScopes[(preset,placement)]", "final key=(preset,placement)", "editDockFolderScopes(timelineFolderScopes", "timelineFolderScopes.removeWhere", "timelineFolderScopes.clear();timelineExpandedFolders.clear()"))
print("[PASS] primary timeline workspace-local scope wiring (static)")

assert all(x in main for x in ("選択素材をこのタイムラインに配置", "()=>placeInto(timelineFolder(placement))", "if(a==null||!writable)return", "projectTransfer.autoPlaceCommand(PoolAssetDrag"))
print("[PASS] timeline-local asset placement and stale asset guard (static)")

assert all(x in main for x in ("poolPlacementTargets", "poolPlacementLabel(placement)", "()=>placeInto(timelineFolder(placement))"))
assert "s.poolActions!.place(data)" in pool and "projectTransfer.autoPlaceCommand(data,timelineFolder('タイムライン'),tick)" in main
print("[PASS] pool placement routing through shared ProjectTransfer (static)")

assert all(x in main for x in ("MaterialCreationDock(createVector:createVectorPlacement",))
assert "void place()=>placeInto(boundFolder)" not in main
print("[PASS] shared editor placement targets and type-specific eligibility (static)")

assert all(x in main for x in ("value:'timeline:$placement'", "value:'duplicate:$placement'", "openTimelineFolder(id,placement:placement)", "parent==id||(parent!=null&&insideFolder(nodes,parent,id))"))
assert "'parent':boundFolder,'tick':tick" not in main
print("[PASS] hierarchy folder open and duplicate target routing (static)")

assert "scope??boundFolder" not in main
assert "setTimelineFolder(placement,node(scope)?['parent'] as String?)" in main
assert "if(parent!=null&&!hierarchyEditable(parent['id'] as String))return;" in main
print("[PASS] hierarchy explicit child scope and timeline root selection (static)")

assert all(x in main for x in ("showDockCatalog", "DockRole.hierarchy:(_)=>focusedHierarchy()", "dropPoolFolder", "projectTransfer.dropCommand"))
assert "preset=='DAW'" not in main and "visible.length>=64" not in main
assert "target_lane" in core and "target_lane" in (ROOT/'Core/avs_core/src/folder_asset.rs').read_text()
print('[PASS] global dock catalog, focused hierarchy, bidirectional folder transfer and root lane routing (static)')

assert "registeredDockNames(externalManifests.keys)" in main and "registeredDockNames(imported.keys)" in main
assert "Draggable<PoolAssetDrag>" in pool and "FolderTransferDrag" in (ROOT/"Flutter/lib/dock_transfer.dart").read_text() and "dropped_folder_uses_target_lane_and_preserves_child_lanes" in (ROOT/"Core/avs_core/src/folder_asset.rs").read_text()
print("[PASS] shared asset drag routing and global catalog validation (static)")

assert all(x in main for x in ("timelineScopeRows(nodes,lanes,scope)","placement,row.scope,rows,keys,channelRowUnits)","toggleTimelineFolder(placement,n['id'] as String)","timelineExpandedFolders.clear()","timelineView.captureLane,placement,row.scope,rows"))
assert (ROOT/'Flutter/test/timeline_folder_rows_test.dart').is_file()
print('[PASS] overlay timeline folder projection and scoped lane routing (static)')

assert all(x in main for x in ("timelineLaneTargets(rows,lanes,n,roots,afterRowUnits:afterRowUnits)","visibleLaneTargets:targets","placement:placement,rows:rows"))
assert "targets[offset]??0" in (ROOT/'Flutter/lib/timeline_gesture.dart').read_text(encoding='utf-8')
print('[PASS] scoped visible lane drag routing (static)')

core=(ROOT/'Core/avs_core/src/lib.rs').read_text(encoding='utf-8')
assert all(x in core for x in ('pub time_locked: bool','Command::SetFolderTimeLock','p.expand_move_parents(id,&mut expanded)?','p.time_movable(&id)?'))
assert 'set_folder_time_lock' in main and 'toggleFolderTimeLock(scope)' in main
print('[PASS] independent folder time lock routing (static)')

core=(ROOT/'Core/avs_core/src/lib.rs').read_text(encoding='utf-8')
# 00.325 added the automatic modeling scene placement; 00.386 added document creation.
assert 'fn placement_range(&mut self' in core and core.count('p.placement_range(')==21
assert 'p.placement_range(&None,&lane,start,duration)?' in core.split('Command::CreatePhotoDocument{',1)[1].split('Command::',1)[0]
assert 'p.placement_range(&parent,&lane,start,duration)?' in core.split('Command::PublishTetoScore{',1)[1].split('Command::PublishDawMidiRecording{',1)[0]
assert 'p.validate_expanded_roots(&expanded)?' in core and 'Both edges clip non-destructively' in core
assert 'p.placement_range(' in (ROOT/'Core/avs_core/src/folder_asset.rs').read_text(encoding='utf-8')
assert "allowExtend:n['asset']==null" in main and "'duration':length" in (ROOT/'Flutter/lib/project_transfer.dart').read_text()
print('[PASS] folder placement expansion and resize wiring (static)')

assert 'timelineClippedTail(clipping,n)' in main and "nodes.where((n)=>n['parent']==null).fold<int>" in (ROOT/'Flutter/lib/project_transport.dart').read_text()
assert 'if repeating(p,n){MAX_TIME}else' in (ROOT/'Core/avs_core/src/lane_loop.rs').read_text(encoding='utf-8')
print('[PASS] non-destructive folder right clipping wiring (static)')

assert 'timelineClippedHead(clipping,n)' in main and 'timelineEffectiveStart(nodes,n)<end' in (ROOT/'Flutter/lib/project_transport.dart').read_text()
assert 'lane_loop::effective_start(p,n)' in (ROOT/'Core/avs_core/src/wave.rs').read_text(encoding='utf-8')
assert 'effective_start(p,n)' in (ROOT/'Core/avs_core/src/frame_sequence.rs').read_text(encoding='utf-8')
assert 'left_clip_signed_snapshot_reuse_at_zero' in core
print('[PASS] bidirectional clipping and signed nested snapshot wiring (static)')

assert 'transform_keys' in core and 'Command::SetTransformKey' in core and 'Command::DeleteTransformKey' in core
assert 'folder_pose::evaluate(n,pose,local)' in (ROOT/'Core/avs_core/src/preview.rs').read_text(encoding='utf-8') and 'visual::sample(node.transform,&node.transform_keys' in (ROOT/'Core/avs_core/src/folder_pose.rs').read_text(encoding='utf-8')
assert 'timelineTransformKeys(nodes)' in main and 'visibleTransformKeyMarkers(keys' in main and 'set_transform_key' in main
print('[PASS] source-clock transform key command, preview and timeline wiring (static)')

assert all(x in core for x in ('Command::SetTransformChannel','Command::DeleteTransformChannel','sparse_channel_transaction_and_undo'))
assert all(x in main for x in ('timelineChannelKeys(nodes,channelNode)','transformChannelRow(channelNode','set_transform_channel','delete_transform_channel'))
print('[PASS] sparse transform channel command and inline timeline wiring (static)')

assert "timelineFolderOverlays(projected,lanes,scope,expanded" in main and "folderClipDrop(n,lane,laneContext" in main and "compareTimelineStackPaths(timelineStackPath(a" in raster_docks
assert "isFolderNode(Json? node)=>node!=null&&node['asset']==null;" in (ROOT/'Flutter/lib/workspace_contract.dart').read_text(encoding='utf-8')
assert "mixed_material_and_multiple_folders_share_one_lane" in core and "folder_root_layer_dominates_internal_layers_and_reorder" in (ROOT/'Core/avs_core/src/preview.rs').read_text(encoding='utf-8')
print('[PASS] universal layer grouping, mixed folders and hierarchical stack wiring (static)')

# Legacy parity: no unimplemented UI, no retired unscoped tree path, no typed folder filter.
assert '音楽レーン表示設定（レーン実装準備）' not in main
assert all(x not in main for x in ('if(!scoped)', 'writable&&!scoped','画像フォルダー作成','3Dフォルダー作成','chooseHierarchyFolder','folderMatches(','folderLabel('))
assert 'nodes.where(isFolderNode)' in main and "state['revision']!=rev||!isFolderNode(node(id))" in main
assert 'Widget tree({required String? scope,required String kind,' in main and 'children:scope==null?' in main
assert 'showTempo' in profile and 'showChord' in profile # existing stored profile compatibility
print('[PASS] legacy folder chooser and scoped tree cleanup; unfinished chord controls hidden (static)')

registry=(ROOT/'Flutter/lib/dock_registry.dart').read_text(encoding='utf8')
assert 'builtinDockRegistry' in registry and 'primaryDockCatalog' in registry and 'compatibilityDockCatalog' in registry
assert 'dockHost.build(name,externalManifests.keys)' in main and 'primaryDockCatalog(externalManifests.keys)' in main
assert 'DockNode.sync(splitLayouts[workspace],docked)?.activate(name)' in main and 'dockLayerKey.currentState?.activateDock(name)' in main
assert 'folderAssetDrop(' not in main and '右端を0.1秒短縮' not in main
assert 'channelRowUnits.containsKey(row.key)' in main and 'afterRowUnits:afterRowUnits' in main
print('[PASS] central dock catalog, focus routing, redundant UI removal and inline channel geometry (static)')

assert 'timelinePlacementTargets(layouts[preset]' in main and "{'タイムライン',...placements.where" in registry
assert 'final Map<(String,String),TimelineViewSettings> timelineDockViews' in main and 'final Map<(String,String),String> timelineFolderScopes' in main
assert 'primaryFolderScopes' not in main and 'secondaryFolderScopes' not in main
assert 'editDockFolderScopes' in profile and 'editTimelineFolderScopes' not in profile
print('[PASS] placement-independent project routing and common timeline identity state (static)')

assert 'DockNode.fromGrid(docked,columns,c.maxWidth' in main and 'fitDockTree(original,Size(c.maxWidth,c.maxHeight)' in main and 'Scrollable.ensureVisible(target' not in main and 'controller:gridScroll' not in main
assert 'workspaceColumnCount(columns,c.maxWidth)' in (ROOT/'Flutter/lib/workspace_layout.dart').read_text(encoding='utf8')
print('[PASS] catalog reveal uses fitted split layout without outer scrolling (static)')

session=(ROOT/'Flutter/lib/project_session.dart').read_text(encoding='utf8')
services=(ROOT/'Flutter/lib/dock_services.dart').read_text(encoding='utf8')
assert 'ProjectSession.native()' in main and 'core!.call' not in main and 'Json get state=>session?.state' in main
assert 'final next=_invoke(request);' in session and '_state=_freeze(next) as Json;' in session
assert 'Json execute(Json cmd)' in main and 'registerExternalDock:loadDock,jobs:productionJobs' in main
assert 'DockServices.of(context)' in (ROOT/'Flutter/lib/external_relay_dock.dart').read_text(encoding='utf8')
assert 'Workspace' not in services and 'DynamicLibrary' not in services
print('[PASS] single project session, shared command port and existing dock consumer (static)')
transfer=(ROOT/'Flutter/lib/dock_transfer.dart').read_text(encoding='utf8')
assert all(x in transfer for x in ('TransferReferenceKind.asset','TransferReferenceKind.folderAsset','TransferReferenceKind.placement','validIn(Json state)','hasRange||hasClips||hasNode||hasPlacement'))
assert 'validIn(_session.state)' in (ROOT/'Flutter/lib/project_transfer.dart').read_text()
assert 'class PoolAssetDrag' not in main and 'class HierarchyDrag {' not in (ROOT/'Flutter/lib/hierarchy_drag.dart').read_text(encoding='utf8')
print('[PASS] shared transfer references and whole-asset capability preflight (static)')
jobs=(ROOT/'Flutter/lib/production_jobs.dart').read_text(encoding='utf8')
assert all(x in jobs for x in ('ProductionStatus.cancelling','ProductionStatus.cancelled','ProductionStatus.succeeded','request();'))
assert all(x in main for x in ("productionJobs.run<Json>('audio.import'","productionJobs.run<Json>('export.audio'","productionJobs.run<Json>('export.video'","productionJobs.cancel('export.video')"))
assert 'widget.onProgress?.call(a*100~/b)' in (ROOT/'Flutter/lib/export_progress.dart').read_text(encoding='utf8')
print('[PASS] shared worker lifecycle connected to real audio and video workers (static)')
inventory=json.loads((ROOT/'Docs/legacy-dock-inventory-00.156.json').read_text(encoding='utf8'))
assert len(inventory['docks'])==55 and [d['pane'] for d in inventory['docks']]==list(range(55))
assert [d['pane'] for d in inventory['docks'] if d['status']=='retired']==[0,4,8,12]
print('[PASS] original pane-index inventory includes retired entries without creating UI placeholders (static)')

shared_transport=(ROOT/'Flutter/lib/project_transport.dart').read_text(encoding='utf8')
assert main.count('ProjectTransport(')==1 and main.count('registerExternalDock:loadDock,jobs:productionJobs')==1
assert 'registerExternalDock:loadDock,jobs:productionJobs,transport:transport' in main and 'child:_dockBody(name)' in main
assert 'Timer.periodic(const Duration(milliseconds:16)' not in main and 'AudioPreviewSession implements TransportAudio' in audio_preview
assert 'transport.canUpdateMix' in (ROOT/'Flutter/lib/project_edits.dart').read_text() and 'transport.resetRepeat()' in main and 'transport.close()' in main
assert all(x in shared_transport for x in ('await _drain','epoch==_epoch','seekCore(next)','_audio?.updateMix','_closed=true'))
print('[PASS] one project transport and one inherited service scope; no dock-owned playback timers (static)')

edit_gateway=(ROOT/'Flutter/lib/project_edits.dart').read_text(encoding='utf8')
transfer_gateway=(ROOT/'Flutter/lib/project_transfer.dart').read_text(encoding='utf8')
host=(ROOT/'Flutter/lib/dock_host.dart').read_text(encoding='utf8')
assert main.count('session!.dispatch(')==1 and 'return edits.execute(cmd,onCommitted:' in main
assert 'selectedAssetId=>_selectedAssetId' in session and 'session?.selectAsset(id)' in main
assert 'session.dispatch(cmd)' in edit_gateway and 'onRefreshError(e)' in edit_gateway
assert all(x in transfer_gateway for x in ('subtree.contains(parent)','validIn(_session.state)','dropCommand','captureCommand','reparentCommand'))
assert 'projectTransfer.dropCommand' in main and 'transfers.captureCommand' in services
assert 'DockRole.values.where' in host and 'dockRegistration(placement,external)' in host
assert 'final ProjectTransfer transfers' in services and 'commitTransform' in services
print('[PASS] common command, selection, transfer and dock factory gateways connected (static)')

pose=(ROOT/'Core/avs_core/src/folder_pose.rs').read_text(encoding='utf8')
focus=(ROOT/'Flutter/lib/project_focus.dart').read_text(encoding='utf8')
assert all(x in pose for x in ('fn compose','fn inverse','fn evaluate','visual::sample','ASPECT'))
assert 'folder_pose::evaluate(n,pose,local)' in (ROOT/'Core/avs_core/src/preview.rs').read_text()
assert 'folder_pose::ancestors(&p,n)' in (ROOT/'Core/avs_core/src/lib.rs').read_text()
assert 'valid_evaluated()' in (ROOT/'Core/avs_core/src/gpu.rs').read_text()
assert 'focus.clear()' in session and 'focus.prune()' in session and 'focusGeneration' in services
assert 'DockPlacementCache<GlobalKey>()' in main and 'worldSpace:true' in (ROOT/'Flutter/lib/play_view_dock.dart').read_text(encoding='utf8') and "s.openDock!('素材・姿勢編集')" in (ROOT/'Flutter/lib/hierarchy_dock.dart').read_text(encoding='utf8')
assert 'Platform.is' not in encoder and 'platform.encoderCandidates()' in encoder
for os in ('Windows','Linux','Android','macOS','iOS'):
 adapter=(ROOT/f'Adapters/{os}/native_library.dart').read_text();assert 'encoderCandidates()' in adapter and 'desktopEncoderProbeSupported' in adapter
print('[PASS] shared parent pose evaluation, session focus, opaque placement keys and OS adapter capability wiring (static)')

module=(ROOT/'Flutter/lib/external_manager_dock.dart').read_text(encoding='utf8')
registry=(ROOT/'Flutter/lib/dock_registry.dart').read_text(encoding='utf8')
assert 'DockRegistration.module' in registry and 'registration.builder??_builders[registration.role]' in host
assert 'DockServices.of(context)' in module and 'Widget transfer(){' not in main and 'DockRole.externalManager' not in main
assert 'Map<String,dynamic>.unmodifiable' in session and 'List<dynamic>.unmodifiable' in session and 'expected!=session.revision' in edit_gateway
legacy=(ROOT/'Core/avs_core/src/legacy.rs').read_text(encoding='utf8')
assert all(x in legacy for x in ('OrderedLanes533','index(b).cmp(&index(a))','Pan362','Solo362','LoopLaneR141f2b','read_only:true'))
print('[PASS] independent compiled dock factory, immutable project snapshot, stale edit guard, legacy lane metadata (static)')

assert "DockRegistration.module('素材プール',buildMaterialPoolDock)" in registry and "DockRegistration.module('汎用素材プール',buildGeneralPoolDock)" in registry
assert 'GridView(gridDelegate:' in pool and 'Image.file' in pool and 'poolIsGeneral' in pool and 's.captureFolder(d.data)' in pool
assert all(x in core for x in ('SetAssetLabel','SetAssetGeneric','ClearAssetLabel','preserve_asset_label','semantic_label_and_membership_are_atomic'))
assert 'Widget poolBody' not in main and 'folderAssetSearch' not in main and 'final files=await pickFiles590(' in main
print('[PASS] original pool module registration, semantic metadata, shared drag, image thumbnails, multi-file import and general membership (static)')

assert 'TimelineRuler(origin:origin,span:maxTick,total:totalTick,rate:rate,tick:tick,onSeek:seek,showTempo:timelineView.showTempo' in main and 'TimelineLaneHeader(lane:row.lane,compact:timelineView.compact)' in main
assert all(x in timeline_controls for x in ('DockServices.of(context)','insert_lane','set_lane_lock','remove_lane_contents','rulerTick','canRemoveTimelineLane'))
assert all(x in core for x in ('InsertLane','SetLaneLock','RemoveLaneContents','removal_preserves_assets_and_rejects_folder'))
print('[PASS] legacy timeline pinned ruler, relative layer insertion, lock, guarded removal and shared mix controls (static)')

play=(ROOT/'Flutter/lib/play_view_dock.dart').read_text(encoding='utf8')
assert all(x in play for x in ('DockServices.of(context)','fitPreviewCanvas','zoomPreviewPan','reset_preview_position_scale','s.commitTransform','showDebugControls:false','s.transport.toggle'))
assert 'class PlayViewDock' in play and 'Widget preview([String placement' in main and '=>PlayViewDock(' in main and 'moveImageMode' not in main
assert 'ResetPreviewPositionScale' in core and 'reset_position_scale' in (ROOT/'Core/avs_core/src/visual.rs').read_text()
print('[PASS] legacy play view fit, inspection navigation, shared transport and atomic position/scale reset (static)')

hierarchy=(ROOT/'Flutter/lib/hierarchy_dock.dart').read_text(encoding='utf8')+(ROOT/'Flutter/lib/project_transfer.dart').read_text(encoding='utf8')+(ROOT/'Flutter/lib/hierarchy_drag.dart').read_text(encoding='utf8')
assert all(x in hierarchy for x in ('class HierarchyDock','DockServices.of(context)','hierarchyDropCommand','HierarchyDragHandle','timelineClippedHead','timelineClippedTail','onFocusTimeline','s.openDock'))
assert '=>HierarchyDock(' in main and 'tick:Option<i64>' in core and 'hierarchy_timeline_drop_changes_scope_lane_time_atomically' in core
assert "'lane':laneId,'tick':at,'expand':true" in transfer_gateway
print('[PASS] focused independent hierarchy, mixed tree drop and atomic timeline relocation (static)')

props=(ROOT/'Flutter/lib/property_docks.dart').read_text(encoding='utf8')
creation=(ROOT/'Flutter/lib/material_creation_dock.dart').read_text(encoding='utf8')
assert all(x in props for x in ('class PropertiesDock','class PoseDock','DockServices.of(context)','selection_properties','set_transform_channel','delete_transform_channel','expected_tick'))
assert 'class MaterialCreationDock' in creation and 'CreateVectorPlacement' in core and 'create_vector_placement' in main
assert '素材・姿勢編集' in play and 'VisualControls' not in play
print('[PASS] legacy material creation, read-only inspector and separate shared pose editor (static)')

registry=(ROOT/'Flutter/lib/dock_registry.dart').read_text(encoding='utf8')
assert all('DockRegistration.module' in next(line for line in registry.splitlines() if f"'{n}':" in line) for n in ['画像キャンバス','画像ツール','サブツール','ツールプロパティ','カラーサークル','画像レイヤー','ナビゲーター','画像コマンド'])
assert "s.folderFocus('image')" in raster_docks and 'rasterFolderLayers' in main and 'effective_visible' in raster_docks and 'RasterControls' in canvas and 'RasterDockBindings' in main
assert 'Widget imageCanvas()' not in main and "tree(scope:imageFolder" not in main and '画像キャンバスで開く' in main
print('[PASS] independent raster docks, focused source projection and shared tool controls (static)')

puppet=(ROOT/'Flutter/lib/puppet_docks.dart').read_text(encoding='utf8')
assert all('DockRegistration.module' in next(line for line in registry.splitlines() if f"'{n}':" in line) for n in ['2Dモデルキャンバス','2Dパーツ階層','2D属性','2Dパラメータ','2Dメッシュ','2D素材管理'])
assert "s.folderFocus('puppet')" in puppet and 'insideFolder(nodes' in puppet and 'replace_puppet_placement' in main and 'ReplacePuppetPlacement' in core and 'PuppetTextureCanvas' in puppet
assert (ROOT/'Flutter/test/puppet_document_test.dart').exists()
assert "'2Dモデリング':DockRegistration.module" in registry and 'PuppetModeling606' in puppet and 'create_puppet_placement606' in main and 'validate_append' in core
assert (ROOT/'Flutter/test/inp2_codec733_test.dart').is_file() and (ROOT/'Flutter/test/puppet_weld_gpu733_test.dart').is_file()
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/niji733_reference.py')],check=True)
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/niji734_reference.py')],check=True)
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/niji735_reference.py')],check=True)
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/niji736_reference.py')],check=True)
print('[PASS] integrated 2D dock, INP2 import/export, PMDE dynamic weld and folder focus (static/reference)')

modeling=''.join((ROOT/'Flutter/lib'/name).read_text(encoding='utf8') for name in ('modeling_docks.dart','modeling_scene.dart','mesh_editor.dart','mesh_gltf.dart','puppet_docks.dart','project_transfer.dart'))
assert all(x in modeling for x in ("s.folderFocus('scene')","insideFolder(nodes",'enabled:enabled,key:ValueKey','doc.withRender','doc.withUv','MeshTexture.fromEncoded','openMeshSculpt','openMeshArmature','MeshSkin.bind','hierarchyDropCommand'))
assert all(x in main for x in ('saveModelingPlacement','sceneFolder==folder',"meshForPlacement(id)?['path']==path",'replace_mesh_placement'))
assert all(x in (ROOT/'Flutter/lib/dock_registry.dart').read_text() for x in ('buildModelingViewport','buildModelingMaterial','buildModelingUv','buildModelingSculpt','buildModelingRig'))
assert (ROOT/'Flutter/test/modeling_docks_test.dart').is_file()
print('[PASS] independent modeling dock registration, mixed folder focus, placement copy-on-write and existing mesh tools (static)')

key_editor=(ROOT/'Flutter/lib/timeline_key_editor.dart').read_text(encoding='utf8')
action_dock=(ROOT/'Flutter/lib/asset_action_dock.dart').read_text(encoding='utf8')
assert all(x in key_editor for x in ('TimelineChannelMarker','onHorizontalDragEnd','onLongPress','KeyCurvePainter','keyProgress'))
assert all(x in main for x in ('move_transform_channel','set_transform_ease','selection_properties','KeyCurvePainter'))
assert all(x in core for x in ('MoveTransformChannel','SetTransformEase','SetAssetActions','retime_channel'))
assert 'buildAssetActionDock' in registry and all(x in action_dock for x in ('set_asset_actions','sampleActionTrack','DockServices.of(context)'))
print('[PASS] legacy key retime/ease, local pose capture and asset action dock (static)')

# DAW mixer and transport are independent modules; tempo changes never edit placements.
music=(ROOT/'Flutter/lib/music_docks.dart').read_text(encoding='utf8')
assert all(x in music for x in ('buildMusicMixer','buildMusicTransport','set_mix','set_lane_balance','meterSnapshot','set_tempo_point','remove_tempo_point','t.toggle()','t.seek(0)'))
assert 'Widget mixer()' not in main and 'buildMusicMixer' in registry and 'buildMusicTransport' in registry
assert 'TempoMap.fromProject(project)' in main and 'widget.tempo!.grid' in timeline_controls
assert all(x in core for x in ('tempo_points','SetTempoPoint','RemoveTempoPoint','tempo_edit_undo_and_invalid'))
assert (ROOT/'Flutter/test/daw_tempo_test.dart').is_file()
print('[PASS] independent mixer/transport and shared musical ruler with transactional tempo map (static)')

midi=(ROOT/'Core/avs_core/src/midi.rs').read_text()
midi_ui=(ROOT/'Flutter/lib/midi_docks.dart').read_text(encoding='utf8')
assert all(x in midi for x in ('SMF format 0/1 PPQ only','nested same-pitch notes','ambiguous MIDI lyric','write_new','create_edit_mix_undo','fn pcm','fn drum'))
assert all(x in core for x in ('CreateMidiPlacement','EditMidiPlacement','midi::metadata','score.write_new'))
assert 'crate::midi::pcm_for_placement(p,n,asset,chord_regions.as_ref(),limit)' in (ROOT/'Core/avs_core/src/wave.rs').read_text()
assert all(x in midi_ui for x in ('edit_midi_placement','midiSourceTick','buildUst','_NoteHit','s.transport.toggle','latest.execute','applicationDataRoot'))
assert all(x in registry for x in ('buildPianoRoll','buildInstrumentBrowser')) and 'create_midi_placement' in main
assert (ROOT/'Flutter/test/midi_docks_test.dart').is_file()
print('[PASS] SMF codec, placement edit, common PCM and independent piano/instrument dock connections (static)')

speech=(ROOT/'Flutter/lib/speech_production.dart').read_text(encoding='utf8')
speech_ui=(ROOT/'Flutter/lib/speech_docks.dart').read_text(encoding='utf8')
assert all(x in speech for x in ("uri.host!='127.0.0.1'",'外部音声サーバー接続は廃止',"_voicevox.execute('voices')","_aivis.execute('voices')","_aivis.execute('synthesize'",'convert_opus','publish(clips,gap)','onCancel:client.cancel','committed=true','stage.delete(recursive:true)'))
assert all(x in core for x in ('PublishSpeech','wave::media_duration(file,p.tick_rate)','speech_publish_tests','speech placement target changed'))
assert all(x in main for x in ('generateSpeech','publish_speech','speech:speech','speech.resetDraft()'))
assert all(x in registry for x in ('buildAiCenter','buildSpeechDock')) and 'Listenable.merge([p,s.jobs,environmentTasks,if(s.ai!=null)s.ai!])' in speech_ui
assert (ROOT/'Flutter/test/speech_production_test.dart').is_file()
print('[PASS] shared speech provider contract, external transport disabled, Opus conversion, atomic placement and AI center registration (static)')

ai=(ROOT/'Flutter/lib/ai_production.dart').read_text(encoding='utf8')
aiui=(ROOT/'Flutter/lib/ai_docks.dart').read_text(encoding='utf8')
assert all(x in ai for x in ('Socket.startConnect(address,443)','followRedirects=false','publicArticleAddress','parseArticle','parseDraft','completionText','onCancel:_cancel','speech.replaceTurns','parseTransformPatch','expected_revision','expected_tick','expected_selected'))
assert all(x in aiui for x in ('確認した台本を会話編集へ反映','identical(candidate,a.draft)','current.execute(p.command)','identical(a.proposal,p)'))
assert 'ai.resetProject()' in main and 'ai:ai' in main and 'buildAiEditDock' in registry and '記事から作成' in speech_ui
assert (ROOT/'Flutter/test/ai_production_test.dart').is_file()
print('[PASS] article/LLM retained contract, staged draft, pinned public HTTPS and approved bounded edit (static)')

ref=(ROOT/'Flutter/lib/reference_media.dart').read_text(encoding='utf8')
refui=(ROOT/'Flutter/lib/reference_dock.dart').read_text(encoding='utf8')
assert all(x in ref for x in ('parseReferenceResults','ReferencePreview','ImageDescriptor.encoded','16000000','frameCount!=1','VisionProposal','materialContext'))
assert all(x in ai for x in ('_publicClient','imageBytes','referencePreview=image','browseResearchPage','useResearchPage')) and '内蔵LLM未接続' in aiui and 'parseReferenceResults' in ref
assert all(x in core for x in ('AddReferenceImage','SetVisionDescription','ReferenceProvenance','VisionDescription','raster::validate_png(&path)'))
assert all(x in main for x in ('registerReference:registerReference','acceptVision:acceptVision','add_reference_image','identical(ai.referencePreview,preview)','identical(ai.visionProposal,proposal)'))
assert 'buildReferenceDock' in registry and '確認した画像を素材プールへ登録' in refui and '確認して説明文を保存' in refui
assert 'materialContext(selected)' in aiui and 'materialContext(asset)' in aiui
assert (ROOT/'Flutter/test/reference_media_test.dart').is_file()
print('[PASS] reference provenance, bounded PNG, shared vision metadata and article/AI handoff (static)')

assert all(x in registry for x in ('buildImageGenerationDock','buildMediaAnalysisDock'))
assert all(x in ai for x in ('validateInternalWorkflow','compileInternalWorkflow','prepare_media_analysis','外部ASR接続廃止','generatedImages=const []','mediaProposal=null'))
assert all(x in main for x in ('registerGenerated:registerGenerated','acceptMedia:acceptMedia','add_generated_image'))
assert all(x in core for x in ('PrepareMediaAnalysis','SetMediaAnalysis','AddGeneratedImage'))
print('[PASS] generation and media analysis common project connections (static)')

# Shared dock gesture source wiring; Flutter execution is a separate gate.
tree=(ROOT/'Flutter/lib/dock_tree.dart').read_text(encoding='utf8')
assert all(x in tree for x in ('resizeDockEdge','math.min(48.0,span*.08)','dockLeafRects','class _LocalEdgeGrip','onFreeDrop','fromGrid'))
assert 'onDetachAt?.call(details.offset)' not in floating and 'placementAt(String name,Offset point)' in floating
assert 'WorkspaceLayout(controller:' not in main and 'placeDockAt(name,point,tree)' in main
print('[PASS] single active dock tree, four-edge local resizing and immediate fixed-title drag wiring (static)')

assert 'class _DockStripTab' in floating and 'dock-hover-' in floating and 'onTap:(){final id=hovered' in floating
assert 'if(widget.tabs.contains(d.data))' in (ROOT/'Flutter/lib/dock_tree.dart').read_text()
assert 'RenameProject' in core and 'getSaveLocation' in main and 'appearance.json' in main
assert 'EditMidiAsset' in core and 'if fork' in core and 'shared_midi_forks_once_and_pool_edit_keeps_id' in midi
assert 'class MidiKeyAudition' in midi_ui and 'idleRoll' in midi_ui and 'Draggable<InstrumentDrag>' in midi_ui and "createVector('midi')" not in creation
print('[PASS] fixed-height hover strip, project and MIDI shared identity/selection wiring (static)')

contract=(ROOT/'Flutter/lib/workspace_contract.dart').read_text(encoding='utf8')
assert 'defaultWorkspaceTree' in contract and 'freshDefaultTrees()' in main and 'resetCurrentWorkspace' in main
assert 'isUntouchedWorkspaceDefault' in main and 'four reference defaults' in (ROOT/'Flutter/test/workspace_contract_test.dart').read_text(encoding='utf8')
print('[PASS] four reference layouts, preservation of custom layouts and per-workspace reset (static)')

# 00.183 integration sentinels only; Rust/Flutter tests require their SDKs.
shortcuts=(ROOT/'Flutter/lib/workspace_shortcuts.dart').read_text(encoding='utf8')
assert all(x in shortcuts for x in ('workspaceShortcut','shortcutInputFocused','KeyEvent')) and 'onKeyEvent:handleWorkspaceKey' in main
assert all(x in core for x in ('CopySelection','CutSelection','PasteSelection','CreateMeshPlacement','workspace_clipboard_nested_transaction','create_mesh_folder_and_replace_single_asset'))
assert all(x in modeling for x in ('buildModelingProperties','enabled:enabled,key:ValueKey','onObjectCommand','onApply:'))
assert all(x in editor for x in ('meshNumericTransform','meshViewport()','onKeyEvent:meshKey','confirmEdit','meshControls(includeViewport:true)'))
assert all((ROOT/'Flutter/test'/n).exists() for n in ('workspace_shortcuts_test.dart','mesh_numeric_transform_test.dart'))
print('[PASS] shared shortcuts, clipboard, inline 3D workspace and test wiring (static)')

modal=(ROOT/'Flutter/lib/mesh_modal_transform.dart').read_text(encoding='utf8')
assert all(x in modal for x in ('meshScreenMove','meshModalTransform','meshBoxSelection','meshInfluenceWeights','meshWeightedEdit','base.geometry(v,base.faces)'))
assert all(x in editor for x in ('onPointerHover','modalKey(e)','shadeKey(e)','endModal(cancel:true)','finishDrag(cancel:cancel)','influence:modalInfluence','solidPreview:viewportShade==1'))
assert (ROOT/'Flutter/test/mesh_modal_transform_test.dart').is_file()
print('[PASS] shared modal 3D edit, box selection, proportional falloff and shading input wiring (static)')

scene=(ROOT/'Core/avs_core/src/scene_pose.rs').read_text(encoding='utf8')
scene_ui=(ROOT/'Flutter/lib/modeling_scene.dart').read_text(encoding='utf8')
assert all(x in scene for x in ('scene_pose_v1','p.editable(&e.id)','batch_scene_pose_keeps_asset_and_undo_atomic'))
assert 'SetScenePoses' in core and 'scene_pose::validate(self,n)' in core and 'scene_pose::edit(&mut p' in core
assert 'scene_geometry(scene)?' in (ROOT/'Core/avs_core/src/gpu.rs').read_text() and 'shared_scene_payload_contains_both_objects' in mesh
assert 'ScenePosePanel(folder:folder,models:models)' in modeling and 'SceneFolderViews(composite:RasterPreview' in main and 'GpuLivePreview(spec:spec' in scene_ui
assert (ROOT/'Flutter/test/modeling_scene_test.dart').is_file()
print('[PASS] placement-owned 3D pose, shared transaction and solid GPU scene route (static)')

assert all(x in scene for x in ('scene_parent_v1','validate_links','inherited_pose','parent_chain_atomic_and_copy_remaps','matrix_roundtrip_and_all_axes','Pivot::Cursor','world transform requires shear'))
assert 'SetSceneParent' in core and 'scene_pose::detach_invalid(&mut p)' in core and 'scene_pose::remap_parent(&mut n,&remap)' in core
assert 'SceneParentControls(folder:scope)' in main and 'sceneParentCommand' in scene_ui and 'material:material' in scene_ui
assert 'scene_material_slots_do_not_leak_and_transparency_is_global' in mesh and 'scene material map budget exceeded' in mesh
print('[PASS] scene hierarchy, matrix transform and material preview wiring (static)')

assert 'scene_render_v1' in scene and 'SceneRender' in scene and 'camera_legacy_projection_and_transaction' in scene
assert 'SetSceneRender' in core and 'scene_pose::validate_render(n)' in core
assert 'SceneRenderPanel(folder:folder)' in modeling and 'cameraSceneSpec' in scene_ui and 'LogicalKeyboardKey.f12' in main
assert 'req.camera.as_ref().map_or(p,|c|c.point(p))' in mesh and 'c.projection_aspect(aspect)' in mesh
assert 'near*(far-d)/(far-near)' in (ROOT/'Core/avs_core/src/gpu_mesh.wgsl').read_text()
assert 'saved_camera_projection_clip_and_light' in (ROOT/'Core/avs_core/src/gpu.rs').read_text()
subprocess.run([sys.executable,str(ROOT/'Tests/scene_camera_reference.py')],check=True)
print('[PASS] scene camera settings, homogeneous projection, lighting and F12 route (static)')

assert 'scene_objects(req)?' in mesh and 'scene_pick' in mesh and 'nearest_surface_pick_uses_same_fit_as_gpu' in mesh
assert 'PickScene' in core and 'SetSceneCursor' in core and 'scene_pose::validate_cursor(n)' in core
assert 'pick_scene' in scene_ui and 'onFrameReady' in scene_ui and 'folderSceneCursor' in scene_ui and 'double wrap(double v)' in modeling
assert 'SceneGlb.encode' in (ROOT/'Flutter/lib/scene_glb.dart').read_text() and (ROOT/'Flutter/test/scene_glb_test.dart').is_file()
subprocess.run([sys.executable,str(ROOT/'Tests/scene_pick_reference.py')],check=True)
print('[PASS] scene surface picking, cursor transaction, integrated viewport and GLB merge wiring (static)')
assert all(x in (ROOT/'Core/avs_core/src/scene_pose.rs').read_text() for x in ('scene_pose_keys_v1','set_pose_key','scene_camera_composite_v1','fn sample('))
assert '"composite_preview":preview::composite_plan' in core and 'SetScenePoseKey' in core and 'SetSceneComposite' in core
assert 'preview::render_composite_plan(p,tick)' in (ROOT/'Core/avs_core/src/frame_sequence.rs').read_text() and 'scene:v.scene' in (ROOT/'Core/avs_core/src/frame_sequence.rs').read_text()
assert 'scene:Option<crate::scene_pose::SceneRequest>' in (ROOT/'Core/avs_core/src/gpu.rs').read_text() and 'camera_layer_opt_in_and_animation_share_source_clock' in (ROOT/'Core/avs_core/src/preview.rs').read_text()
assert 'composite_preview' in (ROOT/'Flutter/lib/play_view_dock.dart').read_text() and 'set_scene_pose_key' in scene_ui and 'set_scene_composite' in scene_ui
print('[PASS] shared camera composition, placement pose keys, playback/export route (static)')

assert all(x in core for x in ('ReplaceMeshPlacements','ImportSceneMeshes','SetSceneSnap','SetScenePoseEase','SetSceneMemberships','EditSceneRenderPreset','SetSceneParentAnimation'))
assert 'scene_pose::collection_visible' in preview and 'scene_pick_mode' in mesh and 'hdr_strength' in mesh and 'environment,transparent_draws' in mesh
assert all(x in scene_ui for x in ('BatchMeshPanel','SceneSnapCollectionPanel','SceneRenderPresetPanel','SceneEaseControl','importAvs','snap_mode'))
assert 'decodeAvsSnapshot' in (ROOT/'Flutter/lib/scene_glb.dart').read_text() and 'adjustLastModal' in (ROOT/'Flutter/lib/mesh_editor.dart').read_text()
print('[PASS] scene batch editing, collection masks, snap, F9, HDR/scene shadow, AVS snapshot import and pose easing (static wiring)')

assert 'sceneMeshNode' in (ROOT/'Flutter/lib/mesh_gltf.dart').read_text() and 'onSceneBounds?.call(center,radius)' in (ROOT/'Flutter/lib/mesh_gltf.dart').read_text()
assert 'await SceneGlb.decodeScene' in scene_ui and 'batchMeshElements' in scene_ui and 'sceneWorldBatchTransform' in scene_ui
assert all(x in (ROOT/'Flutter/lib/mesh_editor.dart').read_text() for x in ('adjustableExtrude','adjustableInset','adjustableBevel','adjustableLoopCut','lastAdjustmentLabel'))
print('[PASS] standard static scene import, per-mesh element batch and topology F9 replay (static wiring)')

assert 'extra_lights:[SceneLight;EXTRA_LIGHTS]' in scene and 'extra_light_direction' in scene and 'world_point' in scene
assert 'MESH_UNIFORM_BYTES' in mesh and 'camera.world_point(p)' in mesh
scene_shader=(ROOT/'Core/avs_core/src/gpu_mesh.wgsl').read_text();assert 'texture_depth_2d_array' in scene_shader and 'extra.direction.w*vis' in scene_shader
assert 'self.shadow_layers[i+1]' in (ROOT/'Core/avs_core/src/gpu_mesh.rs').read_text()
assert 'defaultExtraLights' in scene_ui and "'camera':camera,if(!camera&&currentFit!=null)'view_fit':currentFit,'multi':false" in scene_ui and "'mode':'add'" in scene_ui
assert 'importedLights[extraCount++]' in (ROOT/'Flutter/lib/scene_glb.dart').read_text()
assert 'EditScenePoseKey' in core and 'ScenePoseCurveEditor' in scene_ui and 'lastCountReplay' in editor
print('[PASS] multi-light depth layers, camera picking, additive collection membership, GLB light interchange, key editor and F9 counts (static wiring)')

assert all(x in core for x in ('PickSceneElement','EditSceneViewLayer','SetSceneLayerMask','SetSceneRelativeKeySpace'))
assert all(x in scene for x in ('scene_view_layers_v1','scene_relative_bind_v1','bezier_progress','compose_pose','relative_pose','view_layer_masks_are_independent_and_undoable'))
assert 'scene_pick_element' in mesh and 'load_base' in mesh and 'scene_element_hit' in core
assert all(x in scene_ui for x in ('SceneCollectionDrag','DragTarget<SceneCollectionDrag>','pick_scene_element','directSelection','SceneBezierPainter','SceneRelativeKeyControl'))
assert 'preview::render_composite_plan(p,tick)' in (ROOT/'Core/avs_core/src/frame_sequence.rs').read_text()
print('[PASS] scene element pick, atomic batch wiring, separate view/render layer masks, local pose keys and Bezier control (static)')
assert 'interchange_tick' in scene and 'pose_keys:Vec<PoseKey>' in scene and 'avs_snapshot_pose' in scene_ui and "'pose_keys':n['legacy']['scene_pose_keys_v1']" in (ROOT/'Flutter/lib/scene_glb.dart').read_text()
print('[PASS] AVS GLB pose key metadata and source-clock import wiring (static)')

assert all(x in core for x in ('EditSceneCollection','SetSceneObjectVisibility')) and all(x in scene for x in ('fn all_collections','fn edit_collection','fn set_object_visibility','fn object_visible','closure194_tests'))
assert 'sceneVertexWorld' in scene_ui and 'sceneVertexLocal' in scene_ui and 'sceneWorldBatchTransform' in scene_ui
assert 'scene_cursor_plane' in mesh and 'area_sample' in scene_shader and 'EXTRA_LIGHT_BYTES' in mesh and 'avsLightType' in (ROOT/'Flutter/lib/scene_glb.dart').read_text()
print('[PASS] legacy collection registry, world group edit, cursor plane, light types and camera interchange (static wiring)')

# Next00.195: static wiring checks, not SDK/runtime verification.
assert all(x in core for x in ('SetMidiDawSettings','InspectDawSoundFont','AuditionDawNote','PublishDawRecording','midi_default_channel'))
assert all(x in midi for x in ('rustysynth::SoundFont','soundfont_sha256','soundfont_pcm','pcm_channels','daw195_tests'))
assert 'midi::pcm_channels(asset)' in (ROOT/'Core/avs_core/src/wave.rs').read_text()
print('[PASS] DAW settings, verified SF2 and separate stereo PCM path (static wiring)')
assert 'record: 6.1.2' in (ROOT/'Flutter/pubspec.yaml').read_text()
assert 'RECORD_AUDIO' in (ROOT/'Adapters/Android/build_adapter.py').read_text()
assert 'NSMicrophoneUsageDescription' in (ROOT/'Tools/adapter_support.py').read_text()
assert all(x in (ROOT/'Flutter/lib/daw_recording.dart').read_text() for x in ('AudioRecorder','convert_opus','publish_daw_recording'))
assert 'chordRegions(project,scope)' in main and 'showChord:timelineView.showChord' in main
print('[PASS] microphone permissions, Opus recording transaction and tempo/chord rows (static wiring)')

# Next00.196: no DSP or network execution is claimed by these checks.
assert all(x in midi for x in ('tone_fx','decay_ms','lfo_depth','daw196_tests','ring_frames=4514'))
setup=(ROOT/'Flutter/lib/daw_soundfont_setup.dart').read_text()
assert all(x in setup for x in ('commits/main','sha1.bind','_verifyBlob','LICENSE.txt','inspect_daw_sound_font','利用条件に同意して導入'))
assert 'installGeneralUser' in (ROOT/'Flutter/lib/midi_docks.dart').read_text()
assert 'defaultRoots()' in (ROOT/'Flutter/lib/daw_instruments.dart').read_text()
subprocess.run([sys.executable,str(ROOT/'Tests/daw196_reference.py')],check=True)
print('[PASS] DAW tone DSP, bounded official SoundFont admission, and standard plugin discovery (static wiring)')

subprocess.run([sys.executable,'-B',str(ROOT/'Tests/flutter_lifecycle_guard.py')],check=True)
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/dart_source_gate582.py')],check=True)

bus=(ROOT/'Core/avs_core/src/daw_bus.rs').read_text()
wave=(ROOT/'Core/avs_core/src/wave.rs').read_text()
assert all(x in bus for x in ('cyclic bus routing','path_gain','g*0.45','g*0.30','MAX_DELAY+max_block+1','journal_tests'))
assert all(x in wave for x in ('p.daw_bus.resolve','delay.add(offset,frames,gain,wet)','delay.drain(out)','daw_bus_mix_tests'))
assert 'SetDawBus' in core and 'SetDawLaneRoute' in core and 'p.daw_bus.routes.remove(&id)' in core
assert 'editDawBuses' in (ROOT/'Flutter/lib/music_docks.dart').read_text() and 'set_daw_lane_route' in (ROOT/'Flutter/lib/daw_bus.dart').read_text()
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/daw_bus_reference.py')],check=True)
print('[PASS] DAW Bus379 graph, shared PCM wet return and project command wiring (static)')
assert 'chords:Option<Vec<Option<midi::Chord>>>' in core and 'pub fn chord_score' in midi and 'chord_port_tests' in midi and 'midi::chord_score(c,bpm)' in core
assert 'createDawChordProgression' in (ROOT/'Flutter/lib/music_docks.dart').read_text() and "'chords':result" in (ROOT/'Flutter/lib/daw_chord_editor.dart').read_text()
print('[PASS] legacy chord voicing and progression MIDI placement wiring (static)')

# Native fixture execution is separate: python -B Tests/daw_worker_reference.py --native (Linux + NumPy + C compiler).
worker=(ROOT/'Flutter/lib/daw_runtime.dart').read_text()
assert all(x in worker for x in ('runInShell:false','numpy==2.2.6','pedalboard==0.9.17','_privatePython','_probe','--instrument','--editor-effect','openutau-list','openutau-render','convert_opus','add_media_source','expected_revision','daw/diagnostics'))
assert 'renderDawPlugin' in worker and 'renderDawVocal' in worker
for name in ('score_bridge.py','Daw367/plugin.py','MidiR121/worker.py','MidiR128/worker.py','MidiR129a/openutau.py','MidiR129a/expression.py'):
 assert 'assets/daw_runtime/'+name in (ROOT/'Flutter/pubspec.yaml').read_text() and (ROOT/'Flutter/assets/daw_runtime'/name).is_file()
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/daw_worker_reference.py')],check=True)
print('[PASS] private DAW worker assets, score/USTX conversion, explicit execution and publication wiring')

# Legacy StudioLivePlugin369 block protocol (desktop MAIN preview only).
live=(ROOT/'Flutter/lib/daw_live_plugin.dart').read_text();runtime=(ROOT/'Flutter/lib/daw_runtime.dart').read_text();mixer=(ROOT/'Flutter/lib/music_docks.dart').read_text();transport=(ROOT/'Flutter/lib/project_transport.dart').read_text()
assert all(x in live for x in ('--live-params390','AVS389OK','latency!=0','dawLiveEffectPacket','2052+16*events.length','setFloat64','_process?.kill()','_applied.addAll(changes)'))
assert all(x in audio_preview for x in ('DawLiveEffectSession(selected,startFrame:','await fx.process(bytes)','addAudioDataStream(_source!,output)','await _effect?.close()'))
assert 'chooseDawMainInsert' in runtime and 'editDawMainInsert' in mixer and 'mainPreviewInsert=null' in transport and 'readVocalLive605:()=>transport.vocalLive599,insert:transport.mainPreviewInsert,laneInserts:transport.lanePreviewInserts,busInserts:transport.busPreviewInserts,instruments:transport.timelineInstruments' in main
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/daw_live_effect_reference.py')],check=True)
print('[PASS] persistent legacy MAIN preview effect packet, opt-in UI and cleanup wiring (static)')

# State/preset and bounded automation are a GUI-side translation of the legacy protocol.
assert all(x in live for x in ('captureState()', 'supportsState=stateFlag==1', 'config.savedState', 'dawStateLimit', 'DawFxCurve', 'dawLiveEventPacket', 'cycle:cycleFrames'))
assert all(x in runtime for x in ('--params-state201','--editor-state395','_capturePresetState','_restorePresetState','_editFxCurve','doc[\'plugin\']!=config.plugin','base64Encode(state)','s.transport.setMainPreviewInsert(restored)'))
assert 'cycleFrames:repeat?frameAt(start+duration):null' in audio_preview
print('[PASS] explicit native FX state preset, native editor admission and timeline-clock automation (static)')

# Live instrument audition: exact legacy 399 handshake and exclusive device lease.
inst=(ROOT/'Flutter/lib/daw_instrument_preview.dart').read_text()
assert all(x in live for x in ('--live-instrument399','AVS399OK','processNotes','dawLiveNotePacket','DawInstrumentPlan','Non-sequential instrument plan'))
assert all(x in inst for x in ('worker.processNotes(events)','4096','getStreamTimeConsumed','onPointerCancel','releaseAll','await worker.close()','setDataIsEnded'))
assert 'acquireInstrumentPreview' in transport and 'if(_closed||_instrumentPreview)return' in transport and 'await _drain' in transport
assert 'auditionDawPlugin' in runtime and 'auditionDawPlugin(context,p,widget.score)' in (ROOT/'Flutter/lib/daw_instruments.dart').read_text()
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/daw_live_instrument_reference.py')],check=True)
print('[PASS] native instrument 399 protocol, score scheduler and exclusive preview device admission wiring (static)')

# Placement-local plugin render: same mixer for playback and export, no automatic native execution.
freeze=(ROOT/'Core/avs_core/src/daw_freeze.rs').read_text();wave=(ROOT/'Core/avs_core/src/wave.rs').read_text();browser=(ROOT/'Flutter/lib/daw_instruments.dart').read_text();roll=(ROOT/'Flutter/lib/midi_docks.dart').read_text()
assert all(x in freeze for x in ('p.editable(id)?','verify_source(&a,&r)?','audio_sha256','validate_plugin_render','a.legacy["GeneralPurpose"]','render_placement_cow_undo_and_mixer'))
assert 'SetMidiPluginRender' in core and 'asset_meta(a).remove(daw_freeze::KEY)' in core and 'daw_freeze::binding(asset)?' in wave and 'plugin_render_wave' in wave
assert all(x in runtime for x in ('freezeDawPlugin','sourceHash','set_midi_plugin_render','latest.snapshot[\'revision\']!=revision'))
assert 'freezeDawPlugin' in browser and 'set_midi_plugin_render' in roll and 'midi_plugin_render_v1' in roll
print('[PASS] placement-local instrument render, source integrity, common mixer and reversible UI wiring (static)')

# Legacy EQ and linked compressor/reverb: lane summed source before fader/send, opt-in only.
fx=(ROOT/'Core/avs_core/src/daw_lane_fx.rs').read_text();fxui=(ROOT/'Flutter/lib/daw_lane_fx.dart').read_text()
assert all(x in fx for x in ('AudioDspFix33.Equalizer','StudioDawDsp362.Process','1427,2111,3163,4513','journal_lock_revision','identity_and_blocks','impulse_and_linked_compressor'))
assert 'SetDawLaneFx' in core and 'daw_lane_fx::read(l)?' in core and 'fx.process(block)' in wave and wave.index('fx.process(block)')<wave.index('let g=lane.advance()')
assert 'set_daw_lane_fx' in fxui and 'editDawLaneFx' in mixer and 'expected_revision' in fxui
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/daw_lane_fx_reference.py')],check=True)
print('[PASS] legacy lane EQ/compressor/reverb, journal and common pre-fader insert (static + reference)')

# Legacy pitch analysis and R3 rendering: source-only PCM, verified placement-local replacement.
pitch=(ROOT/'Flutter/assets/daw_runtime/Daw364/pitch.py').read_text();analysis=(ROOT/'Flutter/assets/daw_runtime/Daw364/analysis.py').read_text()
assert all(x in pitch for x in ('self.engine(state)!=3','self.formant(state,formant)','invalid segment','unexpected native duration'))
assert all(x in analysis for x in ('StudioMusicPitch354','peak<.72','peak*.92','PitchScore'))
assert all(x in core for x in ('ReplaceDawPitch','PrepareDawPitch','validate_pitch_replacement','pitch edit selection or revision changed','daw_pitch_parent'))
assert all(x in wave for x in ('prepare_pitch','pitch_source','pitch result duration or channel count changed'))
assert all(x in runtime for x in ('editDawPitch','_DawPitchPainter','replace_daw_pitch','prepare_daw_pitch','Daw364/pitch.py'))
assert 'editDawPitch(context)' in (ROOT/'Flutter/lib/music_docks.dart').read_text()
print('[PASS] legacy pitch/formant worker, analysis, source hash and placement-local replacement (static)')

# Placement-local chord follow, port of AlignChords362.
follow=(ROOT/'Core/avs_core/src/daw_chord_follow.rs').read_text()
assert all(x in follow for x in ('AlignChords362','ToggleChordFollow364','fn masks','p.abs_diff(old)','placement_undo_and_pcm','active_half_open_and_overlap'))
assert all(x in wave for x in ('let cache_key=if follows{n.id.clone()}else{asset.id.clone()}','Regions::build(p)','pcm_for_placement','clips.push(Clip{asset:cache_key'))
assert 'SetDawChordFollow' in core and 'daw_chord_follow::validate(n)?' in core and 'disable chord follow before rendering plugin' in freeze
assert 'set_daw_chord_follow' in midi_ui and 'コード自動追従' in midi_ui
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/daw_chord_follow_reference.py')],check=True)
print('[PASS] legacy chord follow, placement PCM isolation, command and GUI wiring (static + independent reference)')

# Legacy MIDI stream and native desktop input capture, single journal publication.
record=(ROOT/'Flutter/assets/daw_runtime/DawMidi/record.py').read_text();midi_record_ui=(ROOT/'Flutter/lib/daw_midi_recording.dart').read_text();media=(ROOT/'Core/avs_core/src/media_source.rs').read_text()
assert all(x in record for x in ('StudioMidiStream375','midiInOpen','os.O_NONBLOCK','4096','take.finish'))
assert 'PublishDawMidiRecording' in core and 'media_source::add_midi_recording' in core and 'recorded_midi_atomic_undo' in media
assert 'publish_daw_midi_recording' in midi_record_ui and 'expected_revision' in midi_record_ui and 'recordDawMidi(context,s)' in mixer
assert 'assets/daw_runtime/DawMidi/record.py' in (ROOT/'Flutter/pubspec.yaml').read_text()
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/daw_midi_recording_worker.py')],check=True)
print('[PASS] legacy MIDI stream, desktop capture worker and atomic publication (worker execution + static)')

# CoreMIDI and AndroidDawMidi375 adapters: common recording dialog, bounded native queues.
mobile=(ROOT/'Flutter/lib/daw_native_midi.dart').read_text();android=(ROOT/'Adapters/Android/AvsMidiInput.kt').read_text();apple=(ROOT/'Core/avs_ffi/src/apple_midi.rs').read_text()
assert all(x in mobile for x in ('DawMidiTake','NativeMidiCapture','avs_next_apple_midi','avs.daw.midi','4096','take.finish','_lastUs'))
assert all(x in android for x in ('openOutputPort','copyOfRange','65536','serial != token','output.connect(read)','close()'))
assert all(x in apple for x in ('MIDIInputPortCreate','MIDIPortConnectSource','read_unaligned','65536','MIDIPortDispose','avs_next_apple_midi'))
assert 'NativeMidiPort.supported' in midi_record_ui and 'DawMidiCapture' in midi_record_ui and 'AppLifecycleState.paused' in midi_record_ui
for t in ('ios','macos'):
 pod=(ROOT/f'Adapters/Apple/avs_native/{t}/avs_native.podspec').read_text();assert "'CoreMIDI'" in pod and '-Wl,-u,_avs_next_apple_midi' in pod
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/daw_mobile_midi_adapter.py')],check=True)
print('[PASS] native Android/CoreMIDI adapter contracts, runner staging and common recording dialog (static + staging)')

# Foundation PreviewStretch377 / MixSource415 offline waveform warp.
warp=(ROOT/'Core/avs_core/src/daw_stretch.rs').read_text();warp_ui=(ROOT/'Flutter/lib/daw_stretch.dart').read_text();wave=(ROOT/'Core/avs_core/src/wave.rs').read_text()
assert all(x in warp for x in ('HOP:usize=480','SEARCH:usize=240','similarity','map.source','legacy_stereo_and_pitch'))
assert all(x in core for x in ('InspectDawStretch','RenderDawStretch','ReplaceDawStretch','wave::validate_stretch','daw_stretch_parent'))
assert all(x in warp_ui for x in ('inspect_daw_stretch','render_daw_stretch','replace_daw_stretch','onHorizontalDragUpdate','expected_revision','preserve_pitch'))
assert 'editDawStretch(context)' in mixer and 'stretch_opus_and_atomic_placement' in wave
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/daw_stretch_reference.py')],check=True)
print('[PASS] legacy WSOLA warp, native Opus publication and common waveform editor (static + independent reference)')

# StudioDawVoices367 shared monitoring, independent of saved take.
monitor=(ROOT/'Flutter/lib/daw_midi_monitor.dart').read_text()
assert all(x in monitor for x in ('StudioDawVoices367','filled(32,null)','1/960','1/96','_submitted-_consumed+256<=2048','getStreamTimeConsumed','Endian.little','disposeSource'))
assert all(x in midi_record_ui for x in ('acquireInstrumentPreview','monitor?.close','release?.call','widget.monitor?.accept','--monitor','内蔵音源で入力モニター'))
assert 'onNote?.call(ch,key,vel)' in mobile and "'monitor': pending" in record
assert (ROOT/'Flutter/test/daw_midi_monitor_test.dart').is_file()
print('[PASS] legacy 32-voice MIDI monitor, exclusive device lease and both capture event paths (static + desktop worker test above)')

# Tone settings: optional source delay from StudioDawBus379, new chorus and last-note-priority glide.
assert all(x in midi for x in ('mono_schedule','glide_ms','d.delay_a_ms','d.delay_b_ms','d.chorus','daw211_tests','backward_settings_and_impulse','instantaneous_hz'))
tone_ui=(ROOT/'Flutter/lib/daw_instruments.dart').read_text()
assert all(x in tone_ui for x in ("'mono':false","'chorus':0.0","'delay':0.0","'delay_a_ms':41","'glide_ms':0.0","panel('グライド","control('chorus'","control('delay'"))
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/daw_tone211_reference.py')],check=True)
print('[PASS] optional voice modes and bounded tone effects (static + independent math)')

# StudioDawRouting375 two-phase lane insert: additive ABI, pre-fader route, no double DSP.
for symbol in ('avs_next_pcm_prepare_lane','avs_next_pcm_finish_lane'):
 assert all(symbol in (ROOT/x).read_text() for x in ('Core/avs_ffi/src/lib.rs','Flutter/lib/core.dart','Adapters/Apple/avs_native/include/avs_ffi.h','Adapters/Apple/avs_native/ios/avs_native.podspec','Adapters/Apple/avs_native/macos/avs_native.podspec'))
assert all(x in wave for x in ('InsertBlock385','pending_lane','external lane block pending','fill_external','external_lane_transaction_and_routing','external_identity_matches_normal_dsp'))
assert all(x in audio_preview for x in ('pcm.prepareLane(lane,samples)','pcm.finishLane(wet)','await fx.process(bytes)',"[last?'finishLane':'stageLane',TransferableTypedData.fromList([bytes])]",'for(final chain in [..._laneEffects.values,..._busEffects.values])for(final fx in chain)fx.close()'))
assert 'chooseDawLaneInsert' in runtime and 'editDawLaneInsert' in mixer and 'lanePreviewInserts=const []' in transport and 'laneInsertIdentity' in (ROOT/'Flutter/lib/dock_services.dart').read_text()
print('[PASS] pre-fader lane plugin preview, guarded two-phase PCM/ABI and opt-in session UI (static; Rust tests added)')

# Multi-lane transaction and ordered plugin chains, additive ABI.
for x in ('Core/avs_ffi/src/lib.rs','Flutter/lib/core.dart','Adapters/Apple/avs_native/include/avs_ffi.h','Adapters/Apple/avs_native/ios/avs_native.podspec','Adapters/Apple/avs_native/macos/avs_native.podspec'):
 assert 'avs_next_pcm_stage_lane' in (ROOT/x).read_text()
assert all(x in wave for x in ('external_multiple_lanes_single_route','staged_lanes.clear()','external lane duplicate or frame count changed','self.staged_lanes.is_empty()'))
assert all(x in transport for x in ('validateDawLaneChain(next)','changeLanePreviewInsert','List.unmodifiable(next)'))
assert 'for(final fx in lane.value)' in audio_preview and 'lanePreviewInserts.contains(lane)' in runtime
print('[PASS] multi-lane staged transaction and ordered FX chains (static; Rust tests added)')

# Saved FX are inert descriptors; only explicit restore runs a worker. WAV reuses the staged PCM producer.
saved_fx=(ROOT/'Core/avs_core/src/daw_saved_fx.rs').read_text()
assert all(x in saved_fx for x in ('inert_saved_fx_roundtrip_and_undo','locked lane FX','saved FX routing/state limit','saved FX missing lane','saved FX parameters'))
assert all(x in core for x in ('pub daw_saved_fx:Vec<daw_saved_fx::Insert>','daw_saved_fx::validate','SetDawSavedFx','p.daw_saved_fx.retain'))
assert all(x in runtime for x in ('storeDawFxChain','restoreDawFxChain','if(!approved||!current())return','--params-state201','s.transport.restorePreviewChain(main,lanes,buses:buses)','set_daw_saved_fx'))
assert all(x in audio_preview for x in ('renderDawFxWave','dawFxWaveHeader','producer.pull(null,effects:chains,buses:busChains,transform:streams.isEmpty?null:instrumentAndFx)','await temp.rename(dest.path)','header.length+frames*8'))
assert all(x in main for x in ('confirmDryFxExport','renderDawFxWave','else if(movie()&&!await confirmDryFxExport())return'))
assert (ROOT/'Flutter/test/daw_fx_wave_test.dart').is_file()
print('[PASS] explicit inert project FX snapshot/restore and staged Float32 WAV export (static; Rust/Dart tests added)')

# One post-FX PCM snapshot supplies WAV, Opus and AVI, without a second mix.
movie=(ROOT/'Core/avs_core/src/movie.rs').read_text()
assert all(x in wave for x in ('FxExportPcm','FX WAV exact byte count','FX WAV header mismatch','invalid FX WAV sample','fx_export_exact_pcm_and_padding','render_fx_opus','pcm.fill(offset,out)'))
assert all(x in movie for x in ('fx_wave:Option<&str>','invalid staged FX WAV path','wet.fill(index*spf,&mut samples)','if wet.is_none(){Some(PcmStream::open_export','"external_fx":wet.is_some()'))
assert all(x in main for x in ('confirmWetFxExport','snapshotLaneFx()','render_fx_opus','fx_wave','check:checkCancel','await encoded.rename(path)','int outputDuration()=>end-start'))
assert 'check?.call();await temp.rename(dest.path)' in audio_preview
assert 'DawLiveInsert exportSnapshot()' in (ROOT/'Flutter/lib/daw_live_plugin.dart').read_text()
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/daw_fx_media_reference.py')],check=True)
print('[PASS] explicit FX Opus/AVI path, strict PCM length, snapshot and cancellation wiring (static; native Rust/Dart tests added)')

# Offline per-stage PDC and unchanged zero-latency live gate.
pdc=(ROOT/'Flutter/lib/daw_export_pdc.dart').read_text()
assert all(x in pdc for x in ('dawPdcSlice','offset<frames+latency','written!=frames','fx.process(block)','source.read(n*8)'))
assert all(x in audio_preview for x in ('allowExportLatency:true','pdc-lane-','renderDawCompensatedStage','producer=_PcmProducer();await producer.open','return Uint8List(pcm.length)','PDC wet lane length'))
assert 'latency!=0&&(cycleFrames!=null||(instrument?!(allowTimelineInstrumentLatency||allowInstrumentPreviewLatency):!(allowExportLatency||allowMainPreviewLatency||allowLanePreviewLatency)))' in live
assert (ROOT/'Flutter/test/daw_export_pdc_test.dart').is_file()
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/daw_pdc_reference.py')],check=True)
print('[PASS] per-stage offline PDC, fresh mixer replay, retained loop and interactive instrument live gate (static; Dart tests added)')

# MAIN streaming lookahead; repeat and interactive instrument fixed latency still rejected.
stream_pdc=(ROOT/'Flutter/lib/daw_stream_pdc.dart').read_text()
assert all(x in stream_pdc for x in ('nextInputFrames','_offset+=256','lo-latency!=_output','_output==frames','i<4&&!ended','MAIN PDC incomplete output'))
assert all(x in audio_preview for x in ('allowMainPreviewLatency:!repeat','_mainPdc=DawMainStreamPdc','await _fillPdc(pdc)','pdc.nextInputFrames','if(pdc.ended)','_budget.submit(n);_engine.addAudioDataStream'))
assert 'DawLiveEffectSession(lane.config,startFrame:frameAt(start),allowLanePreviewLatency:true)' in audio_preview
assert (ROOT/'Flutter/test/daw_stream_pdc_test.dart').is_file()
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/daw_stream_pdc_reference.py')],check=True)
print('[PASS] MAIN streaming PDC, bounded playback queue, retained loop latency rejection (static; Dart tests added)')

# Lane lookahead uses a second read-only PCM clock; the aligned mixer owns controls.
lane_pdc=(ROOT/'Flutter/lib/daw_lane_stream_pdc.dart').read_text()
assert all(x in lane_pdc for x in ('DawAlignedStage','DawLaneStreamPdc','_Frames(200000)','_Frames(1280)','lo-latency!=_produced','seen.length!=_raw.length','read=stage.read','_offset+=256'))
assert all(x in audio_preview for x in ('captureProject','await capture.open(captureProject,start,duration,false,instrumentSources:expectedSources,allowMissing601:true)',"'muted':!_laneEffects.containsKey(l['id'])",'await _captureProducer?.close()','_pullAligned(mix)','pdc.read(lane,pcm.length~/8)'))
assert (ROOT/'Flutter/test/daw_lane_stream_pdc_test.dart').is_file()
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/daw_lane_stream_pdc_reference.py')],check=True)
print('[PASS] bounded multi-lane streaming PDC, independent pre-fader capture and aligned routing (static + reference; Dart tests added)')

# Session-only timeline instruments replace only approved placements, not the project.
timeline_instrument=(ROOT/'Flutter/lib/daw_timeline_instrument.dart').read_text()
assert all(x in timeline_instrument for x in ('audioSnapshot','verifySource','freshPlan','DawTimelineInstrumentStream','plan.nextBlock(_rendered)','lo-begin!=_local','source_in','midi_plugin_render_v1','daw_chord_follow_v1'))
assert all(x in audio_preview for x in ('instrumentSources','dawInstrumentAudioSnapshot(project,instruments)','worker.processNotes','mixDawInstrumentLane(pcm,streams)','worker.close()','_laneEffects.putIfAbsent(instrument.lane'))
assert 'timelineInstruments=const []' in transport and 'instrument.window(project,start,repeat)' in transport
assert 'chooseDawTimelineInstrument' in runtime and 'ライブ楽器解除' in mixer and main.count('instruments:instruments,busInserts:buses,progress:')==3
assert (ROOT/'Flutter/test/daw_timeline_instrument_test.dart').is_file()
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/daw_timeline_instrument_reference.py')],check=True)
print('[PASS] authorized placement live instrument, bounded sample scheduler, no duplicate built-in PCM and explicit export connection (static + reference; Dart tests added)')

assert all(x in timeline_instrument for x in ('validateDawTimelineInstruments','instruments.length>8','ids.contains','Float64List','sum[i]+=v','sum[i].clamp'))
assert 'removeTimelineInstrument(instrument.placement)' in mixer and 'for(final instrument in s.transport.timelineInstruments)' in mixer
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/daw_multi_instrument_reference.py')],check=True)
print('[PASS] multi-placement instruments, mixed lane dry preservation, per-instance release and admission bounds (static + reference; Dart tests added)')

# Live instruments use the same approved scheduling for WAV, Opus and AVI.
assert 'DawTimelineInstrument exportSnapshot(Json project)' in timeline_instrument
assert all(x in audio_preview for x in ('await instrument.verifySource(project)','audioProject=dawInstrumentAudioSnapshot(project,instruments)','await writers[lane]!.writeFrom(await instrumentPcm(lane,pcm))','transform:streams.isEmpty?null:instrumentAndFx','instrumentWorkers.clear()','producer.open(audioProject,start,duration,false,instrumentSources:expectedSources)'))
assert main.count('i.exportSnapshot(snapshot)')==3 and main.count('instruments:instruments,busInserts:buses,progress:')==3
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/daw_instrument_export_reference.py')],check=True)
print('[PASS] live instrument export snapshot, dry preservation, capture-once and shared media routing (static + reference)')

# Inert live instrument metadata, explicit all-or-nothing restoration and no silent dry fallback.
saved_instruments=(ROOT/'Core/avs_core/src/daw_saved_instruments.rs').read_text()
assert all(x in saved_instruments for x in ('entries.len()<=8','saved instrument hash','saved instrument missing MIDI','locked instrument','inert_binding_bounds'))
assert all(x in core for x in ('SetDawSavedInstruments','daw_saved_instruments::prune','daw_saved_instruments::validate'))
assert all(x in runtime for x in ('storeDawTimelineInstruments','restoreDawTimelineInstruments','await binding.verifySource(s.project)','s.transport.restoreTimelineInstruments(restored)','requireSavedDawInstruments(s.project,restored)'))
assert 'requireSavedDawInstruments(project,timelineInstruments)' in transport and main.count('requireSavedDawInstruments(snapshot,')==3
assert '保存済みライブ楽器を承認して復元' in mixer
print('[PASS] inert instrument metadata, explicit restore and playback/export admission (static; Rust/Dart tests added)')

# Native instrument opaque state: optional for old project JSON, bounded and inert.
assert all(x in saved_instruments for x in ('pub state:Option<String>','saved instrument state budget','saved instrument state encoding','instrument_state_bounds_and_legacy'))
assert all(x in timeline_instrument for x in ('withState(Json project','base64Encode(state)','decodeDawInstrumentState','base64Encode(state)!=raw'))
assert all(x in runtime for x in ('--editor-instrument-state399','_probeInstrumentState','savedState:decodeDawInstrumentState(e)','await session.captureState()','await _probeInstrumentState(candidate.config','identical(item,binding)?candidate:item'))
assert 'editDawTimelineInstrument(context,instrument)' in mixer
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/daw_instrument_state_reference.py')],check=True)
print('[PASS] bounded inert instrument state, legacy compatibility, editor validation and export snapshot (static; Rust/Dart tests added)')

# Stateful group/return insert graph, with the original fast route retained.
assert all(x in bus for x in ('pub struct Graph','std::cmp::Reverse(depth)','graph_return_nested_and_block_state','group_compression_after_sum','return_insert_after_taps_and_journal','r.delay.drain(pcm)','fx.process(pcm)','r.fx.as_ref().map_or(true,|fx|fx.valid())'))
assert all(x in wave for x in ('daw_bus::Graph::new(p,MAX_PULL_FRAMES)','bus_graph.is_none()','graph.add_lane(li,offset,wet,out)','graph.finish(out)','bus_graph_external_identity_matches_normal'))
assert all(x in (ROOT/'Flutter/lib/daw_bus.dart').read_text() for x in ('_busFx(groups[i] as Map,refresh)','_busFx(returns[i] as Map,refresh)',"List<num>.from(fx['eq'] as List)","latest.snapshot['revision']!=revision"))
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/daw_bus_graph_reference.py')],check=True)
print('[PASS] stateful group/return DSP graph, legacy fast path, shared mix and independent editor drafts (static + reference; Rust/Dart tests added)')

# Explicit microphone monitor, independent PCM capture and playback lease.
mic=(ROOT/'Flutter/lib/daw_mic_monitor.dart').read_text()
recording=(ROOT/'Flutter/lib/daw_recording.dart').read_text()
assert all(x in mic for x in ('48000*120','_carry','_samples.add(accepted)','maxAhead=4096','frames-count','/32768*.25','getStreamTimeConsumed','header.setUint32(40,size'))
assert all(x in recording for x in ('acquireInstrumentPreview','AudioEncoder.pcm16bits','AudioEncoder.wav','await ended!.future.timeout','capture!.finish()','await monitor?.close()','latest.focusGeneration!=s.focusGeneration','AppLifecycleState.paused','_inputFailed'))
assert (ROOT/'Flutter/test/daw_mic_monitor_test.dart').is_file()
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/daw_mic_monitor_reference.py')],check=True)
print('[PASS] opt-in microphone monitor, unmodified capture, cancellation and exclusive device lease (static + reference; Dart tests added)')

# Overdub keeps ordinary capture and transport independent; distinct guarded publication cursor.
assert all(x in recording for x in ('bool overdub=false','await t.toggle()','await widget.transport!.capturePosition(widget.origin)','dawOverdubPlacement(capturedAt!','await _stopBacking()',"if(overdub)'expected_tick':stoppedAt",'!widget.transport!.running&&widget.transport!.tick<widget.transport!.timelineEnd'))
assert all(x in transport for x in ('Future<int> capturePosition','await active.position()','epoch!=_epoch','Future<void> stopAndDrain()'))
assert 'expected_tick.unwrap_or(start)==self.tick,"recording target changed"' in core
assert 'overdub_recording_distinct_cursor_and_start' in (ROOT/'Core/avs_core/src/media_source.rs').read_text()
assert (ROOT/'Flutter/test/daw_overdub_test.dart').is_file()
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/daw_overdub_reference.py')],check=True)
print('[PASS] microphone overdub, capture clock, guarded distinct placement and explicit correction (static + reference; Rust/Dart tests added)')

# Both recording commands must destructure the optional cursor guard (00.226
# omitted the field in the microphone match arm; static guard catches recurrence).
for cmd,label in [('PublishDawMidiRecording','MIDI recording target changed'),('PublishDawRecording','recording target changed')]:
 assert f'Command::{cmd}{{name,path,start,expected_revision,expected_tick}}=>' in core
 assert f'expected_tick.unwrap_or(start)==self.tick,"{label}"' in core
assert all(x in midi_record_ui for x in ('bool overdub=false','await s.transport.toggle()','await s.transport.capturePosition(start)','dawMidiOverdubOrigin(clock,start','dawOverdubPlacement(capturedAt!',"if(overdub)'expected_tick':stoppedAt",'await s.transport.stopAndDrain()','_backingFailed()','!ready||_backingFailed()'))
assert 'recordDawMidi(context,s,overdub:true)' in mixer
assert "'elapsed_us':now" in mobile and "'elapsed_us': min(120_000_000" in record
assert 'overdub_midi_distinct_cursor_and_start' in media
print('[PASS] MIDI overdub shared capture, ready-origin, guarded publication, and both Rust cursor bindings (static + reference; Rust/Dart tests added)')

# Opt-in bus-stage ABI: return before upstream groups, commit cursor only after all stages.
for suffix in ('begin','prepare','commit','finish'):
 symbol='avs_next_pcm_'+suffix+'_bus'
 assert all(symbol in (ROOT/x).read_text() for x in ('Core/avs_ffi/src/lib.rs','Flutter/lib/core.dart','Adapters/Apple/avs_native/include/avs_ffi.h','Adapters/Apple/avs_native/ios/avs_native.podspec','Adapters/Apple/avs_native/macos/avs_native.podspec'))
assert all(x in wave for x in ('staged_bus_parent_receives_wet_and_cursor_commits_once','external bus block incomplete','tx.prepared==Some(id)','!self.mix.normal_started','self.cursor+=tx.frames as i64','external bus mode requires staged pull'))
bridge=(ROOT/'Flutter/lib/daw_bus_stages.dart').read_text()
assert all(x in bridge for x in ('reader.beginBusBlock','reader.prepareBusStage','await fx.process(bytes)','reader.commitBusStage','reader.finishBusBlock','reader.close()','fx.latencyFrames!=0'))
print('[PASS] opt-in staged BUS/RETURN PCM ABI and worker bridge (static; Rust regression added)')

# Production bus-stage IPC, graph guard, session-only GUI and three export paths.
assert all(x in audio_preview for x in ("['beginBus',effects.isEmpty?mix:null]","['prepareBus']","['commitBus',id,TransferableTypedData.fromList([bytes])]","['finishBus']",'pcm.beginBusBlock','pcm.prepareBusStage','pcm.commitBusStage','pcm.finishBusBlock','&&buses.isEmpty','seen.containsAll(buses.keys)','await processDawBusBytes(bytes,chain)','buses:_busEffects','buses:busChains'))
assert all(x in bridge for x in ('dawBusGraphIdentity','fx.graph!=identity','entries.length>16','counts.length>8','fx.latencyFrames!=0','Bus plugin input exceeds normalized PCM range'))
assert all(x in transport for x in ('setBusPreviewInsert','removeBusPreviewInsert','busPreviewInserts=const []','validateDawBusChain(project,busPreviewInserts)'))
assert all(x in runtime for x in ('chooseDawBusInsert','editDawBusInsert','allowExportLatency:true','setBusPreviewInsert'))
assert 'busInsertIdentity' in (ROOT/'Flutter/lib/dock_services.dart').read_text()
assert main.count('busInserts:buses,progress:')==3
assert 'busInserts:transport.busPreviewInserts' in main and 'buses.isNotEmpty' in main
assert (ROOT/'Flutter/test/daw_bus_live_test.dart').is_file()
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/daw_bus_stages_reference.py')],check=True)
print('[PASS] authorized BUS FX production IPC, parameter controls, graph guard and all three media exports (static + actual native reference; Dart tests added)')

# Saved BUS routing, shared editor, and regression for 00.229 unbound bus in restore.
assert all(x in saved_fx for x in ('pub bus:Option<usize>','pub bus_graph:Option<String>','saved_bus_fx_identity_and_stale_graph','ambiguous saved FX target','saved BUS graph changed','bus_counts.values().sum::<usize>()<=16'))
restore=runtime.split('Future<void> restoreDawFxChain(',1)[1].split('Future<Uint8List> _capturePresetState',1)[0]
assert restore.index("final bus=e['bus'] as int?;")<restore.index('allowExportLatency:true',restore.index("final bus=e['bus'] as int?;"))
assert all(x in restore for x in ('previousBuses','if(!approved||!current())return','bus_graph','restorePreviewChain(main,lanes,buses:buses)'))
assert all(x in runtime for x in ('_savedFxEntry(fx.config,null,bus:fx)','editDawMainInsert(context,entry.config,bus:entry)','allowLatency:true','changeBusPreviewInsert(bus,','_editFxCurve(context,config,lane:lane,bus:bus)'))
assert 'requireSavedDawBusFx(project,busPreviewInserts)' in transport and main.count('requireSavedDawBusFx(snapshot,buses)')==3
assert 'saved BUS routes require matching authorized connection and order' in (ROOT/'Flutter/test/daw_bus_live_test.dart').read_text()
print('[PASS] inert BUS FX save/restore, shared parameter/curve/preset editor, playback/export guard and restore variable binding (static; Rust/Dart tests added)')

# Longer FX audio, bounded staged media read and zero-delay BUS with aligned PDC.
assert 'dawFxExportSeconds' not in pdc and 'dawFxExportMaxFrames' in pdc
assert all(x in wave for x in ('FX RF64 ds64 mismatch','reader:T,frames:usize','reader.read_exact(bytes)','let mut block=[0u8;8192]','fx_export_long_sparse_stream_and_truncated_read'))
assert 'Self::parse(&read_input(path)?,frames)' not in wave
assert 'wet.fill(index*spf,&mut samples)?' in movie and 'pcm.fill(offset,out)' in wave
assert 'dawFxExportSeconds' not in audio_preview and 'dawFxExportSeconds' not in main
assert 'effects:chains,buses:busChains,transform:(lane,pcm)async{final wet=await readers' in audio_preview
assert 'delayed&&busChains.isNotEmpty' not in audio_preview and 'BUS FXと遅延付きレーンFXの併用は未対応' not in audio_preview
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/daw_long_fx_reference.py')],check=True)
print('[PASS] bounded long FX export, explicit range rejection, aligned zero-delay bus routing (static + independent reference; Rust/Dart tests added)')

# Legacy fixed instrument delay compensation and single pre-fader capture.
assert all(x in timeline_instrument for x in ('_discard=latencyFrames','latencyFrames>48000','plan.nextBlock(_rendered)','_rendered+=256','_offset+=skip','_discard-=skip'))
assert audio_preview.count('allowTimelineInstrumentLatency:true')==2 and audio_preview.count('latencyFrames:worker.latencyFrames')==2
assert 'allowTimelineInstrumentLatency:true' in runtime and 'instrument:true,allowInstrumentPreviewLatency:true);' in (ROOT/'Flutter/lib/daw_instrument_preview.dart').read_text()
assert "{...audioProject,'lanes':[" in audio_preview and 'emit(lane,streams==null?pcm:await mixDawInstrumentLane(pcm,streams))' in audio_preview
aligned=audio_preview.split('Future<(int,Uint8List,Json)> _pullAligned',1)[1].split('Future<void> _fillPdc',1)[0]
assert aligned.index('if(pdc!=null)')<aligned.index('if(_instrumentStreams.isNotEmpty)')
assert 'ライブ楽器と遅延付きレーンFXの併用は未対応' not in audio_preview
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/daw_instrument_pdc_reference.py')],check=True)
print('[PASS] fixed instrument PDC and shared capture-once ordering (static + reference; Dart regression added)')

# 233: native staged bus PDC, one processing pass per external chain, common dock close.
assert all(x in audio_preview for x in ('dawBusProcessingOrder(project).where(busChains.containsKey)','_captureBusPass','await reader.setPosition(0)','await renderDawCompensatedStage(input,output,frames,fx,check:check)','BUS compensated stage missing','await renderDawFxWave(project,start,duration,file.path','_preparedBusPcm'))
assert 'onHide:hideDock' in main and main.count('onHide:hideDock')==2
assert 'dock-hide-$name' in floating and 'onHide:widget.onHide' in floating
assert 'onHide:widget.onHide' in (ROOT/'Flutter/lib/dock_tree.dart').read_text()
assert '&&!preparedBus' in transport
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/daw_bus_pdc_reference.py')],check=True)
print('[PASS] fixed BUS/RETURN PDC, native graph replay, prepared preview and shared dock hide (static + native reference; Flutter tests added)')

# 234: shared viewport, wide header, status and causal audition.
wide=(ROOT/'Flutter/lib/wide_dock_toolbar.dart').read_text()
tree234=(ROOT/'Flutter/lib/dock_tree.dart').read_text()
assert 'fitDockTree' in tree234 and 'final height=c.maxHeight;' in tree234 and 'SingleChildScrollView(controller:controller' not in tree234
assert all(x in main for x in ('buildHeader:dockHeader','workspaceStatus(context)','revealedDock=name','timelineToolbar(String placement)'))
assert 'class MusicTransportToolbar' in (ROOT/'Flutter/lib/music_docks.dart').read_text()
assert 'WideDockToolbar' in wide and 'Alignment.center' in wide and 'その他の操作' in wide
assert 'allowInstrumentPreviewLatency:true' in inst and '_scoreStream!.pull(count)' in inst and 'worker.processNotes(events)' in inst
print('[PASS] viewport fit, shared wide dock headers, bottom status and causal keyboard/compensated score routing (static)')

subprocess.run([sys.executable,'-B',str(ROOT/'Tests/daw_keyboard_latency_reference.py')],check=True,timeout=30)

# 236: actual normalized media decoder path, shared import and repair.
media_import=(ROOT/'Flutter/lib/media_import.dart').read_text()
assert all(x in media_import for x in ('inspect_playable_media','mediaFfmpegCandidates','-protocol_whitelist','0:a:0?','pcm_s16le','mjpeg'))
assert all(x in core for x in ('InspectPlayableMedia','AddPlayableMedia','RepairPlayableMedia','media_original_path'))
assert all(x in main for x in ('preparePlayableMedia','repairMediaFile','repairAllMedia','add_playable_media','repair_playable_media'))
print('[PASS] media import/repair source wiring (static; native tests added)')

# 237: file-size independent import and bounded PCM pages. SDK-free source checks.
assert "'-fps_mode','cfr'" in media_import and 'min(1024,iw)' not in media_import and '_videoLimit' not in media_import and '_audioLimit' not in media_import
video237=(ROOT/'Core/avs_core/src/video.rs').read_text()
assert all(x in video237 for x in ('AVIX','pcm_page','fps_denominator','avix_sparse_over_512_mib_and_pcm_page'))
assert all(x in wave for x in ('Wave::open_avi','Wave::open_wav','PCM_PAGE','sparse_rf64_over_four_gib','mix.check_io'))
assert 'mediaNativeAudioTransport' in media_import and 'avs_next_apple_audio_normalize' in media_import
print('[PASS] long media source wiring (static; Rust/mobile execution pending)')

# 238: common full-range export and native mobile video compatibility wiring.
assert 'mux_mobile_video' in media_import and 'mediaNativeVideoTransport' in media_import
assert 'MuxMobileVideo' in core and 'mux_mobile_video' in wave
assert 'AVIX' in (ROOT/'Core/avs_core/src/avi.rs').read_text()
assert 'int outputDuration()=>end-start' in main
assert 'AvsMediaVideo.normalize' in (ROOT/'Adapters/Android/build_adapter.py').read_text()
assert 'avs_next_apple_video_normalize' in (ROOT/'Adapters/Apple/avs_native/ios/avs_native.podspec').read_text()
print('[PASS] full-range export and mobile video handoff source wiring (native builds pending)')

# 239: common MP4 and platform encoders; device execution remains separate.
mp4=(ROOT/'Flutter/lib/media_mp4_export.dart').read_text()
assert all(x in mp4 for x in ('render_raw_queue','render_wave','preview_pcm16','avs_next_apple_mp4_export',"invokeMethod<bool>('mp4'",'await output.rename(path)','ProductionCancelled','-movflags'))
assert 'AvsMp4Export.encode' in (ROOT/'Adapters/Android/build_adapter.py').read_text()
assert 'AvsMp4Export239.m' in (ROOT/'Tools/adapter_support.py').read_text()
for apple in ('ios','macos'):
 assert 'avs_next_apple_mp4_export' in (ROOT/f'Adapters/Apple/avs_native/{apple}/avs_native.podspec').read_text()
assert (ROOT/'Flutter/test/media_mp4_export_test.dart').is_file()
print('[PASS] common MP4 export/native route source wiring (not native builds)')

# 240: desktop raw frame pipe and packet-by-packet Opus paging.
pipe=(ROOT/'Core/avs_core/src/mp4_pipe.rs').read_text()
assert all(x in pipe for x in ('frame_sequence::prepare','frame_sequence::walk','input.write_all(rgba)','try_wait','child.lock().unwrap().kill()','-pixel_format','rgba'))
assert 'render_mp4_pipe' in mp4 and 'RenderMp4Pipe' in core
assert 'OpusPages::open' in wave and 'Wave::open_opus(path)' in wave and 'OpusCache' not in wave
assert 'widget.playing?16:125' in (ROOT/'Flutter/lib/gpu_frame.dart').read_text()
print('[PASS] raw pipe and paged Opus source wiring (SDK execution pending)')

# 241: bounded raw RGBA handoff for native mobile encoders.
assert 'RenderRawQueue' in core and 'render_raw_queue' in mp4
assert all(x in sequence for x in ('export_raw_queue','frame.partial','fs::rename(&pending,&dest)','native encoder aborted','wait(&path.join'))
assert all(x in (ROOT/'Adapters/Android/AvsMp4Export.kt').read_text() for x in ('.raw-queue','RGBA queue acknowledgement failed','consumed'))
assert all(x in (ROOT/'Adapters/Apple/avs_native/ios/Classes/AvsMp4Export239.m').read_text() for x in ('.raw-queue','fread(data','unlink(file.fileSystemRepresentation)'))
print('[PASS] native mobile RGBA queue source wiring (SDK execution pending)')

# 242: timestamp cache connects to the common preview, transfer, audio and export paths.
assert all(x in video237 for x in ('AVSJ242','scan_vfr','pts.partition_point','duration_ticks','vfr_pcm_bytes'))
assert all(x in wave for x in ('mux_vfr_cache','video::scan_vfr','w.byte_len()','w.check_io()'))
assert 'vfr_profile' in (ROOT/'Flutter/lib/project_transfer.dart').read_text()
assert 'tryDesktopVfr' in media_import and 'AVSJ242' in (ROOT/'Flutter/lib/media_vfr_import.dart').read_text()
assert 'AVSJ242' in (ROOT/'Adapters/Android/AvsMediaVideo.kt').read_text() and 'AVSJ242' in (ROOT/'Adapters/Apple/avs_native/ios/Classes/AvsMediaVideo238.m').read_text()
print('[PASS] AVV source wiring (static; native SDK tests pending)')

# 243: on-demand Opus pages and long post-FX RIFF/RF64.
assert "serve_pages" in (ROOT/"Core/avs_core/src/opus_audio.rs").read_text()
assert "dawFxWaveHeaderLength" in audio_preview and "FX RF64 ds64 mismatch" in wave
subprocess.run([sys.executable,"-B",str(ROOT/"Tests/media_audio243_reference.py")],check=True)

# 244: direct desktop decoder and common playback/export wiring.
assert "AVSD244" in video237 and "source.rgba(path,index)?" in (ROOT/"Core/avs_core/src/gpu.rs").read_text()
assert "tryDesktopDirect" in media_import
subprocess.run([sys.executable,"-B",str(ROOT/"Tests/media_direct244_reference.py")],check=True)

# 245: Apple native direct index, same-decoder PTS checks, frame/session reuse.
subprocess.run([sys.executable,"-B",str(ROOT/"Tests/media_native245_reference.py")],check=True)

# 246: Android native indexed decoder and JNI bridge.
subprocess.run([sys.executable,"-B",str(ROOT/"Tests/media_native246_reference.py")],check=True)

# 247: actual FFmpeg fast seek with exact PTS/pixel parity.
subprocess.run([sys.executable,"-B",str(ROOT/"Tests/media_seek247_reference.py")],check=True)
# 248: desktop hardware mode fallback and bounded Opus cache reference.
subprocess.run([sys.executable,"-B",str(ROOT/"Tests/media_hw248_reference.py")],check=True)

# 249: direct surround WAV/RF64 downmix and valid bits.
subprocess.run([sys.executable,"-B",str(ROOT/"Tests/media_surround249_reference.py")],check=True)

# 250: HDR SDR mapping and media cache/analysis contract.
subprocess.run([sys.executable,"-B",str(ROOT/"Tests/media_final250_reference.py")],check=True)

# 251: Shared environment setup. Requires existing FFmpeg host test tools.
subprocess.run([sys.executable,"-B",str(ROOT/"Tests/environment251_reference.py")],check=True)

# 252: Settings-only entry, bootstrap and pinned runtime provisioning.
subprocess.run([sys.executable,"-B",str(ROOT/"Tests/environment252_reference.py")],check=True)

# 253: fixed speech runtime setup and actual legacy worker fixture.
subprocess.run([sys.executable,"-B",str(ROOT/"Tests/environment253_reference.py")],check=True)

# 254: verified runtime execution and OpenUtau/Teto provisioning.
subprocess.run([sys.executable,"-B",str(ROOT/"Tests/environment254_reference.py")],check=True)

# 255: Aivis split release and managed synthesis probe; build tools.
subprocess.run([sys.executable,"-B",str(ROOT/"Tests/environment255_reference.py")],check=True)

# 256: managed Aivis production and original Teto speech-like setup probe.
subprocess.run([sys.executable,"-B",str(ROOT/"Tests/environment256_reference.py")],check=True)
subprocess.run([sys.executable,"-B",str(ROOT/"Tests/environment256_teto_reference.py")],check=True)

# 257: production Teto and fixed multilingual Whisper model provisioning.
subprocess.run([sys.executable,"-B",str(ROOT/"Tests/environment257_reference.py")],check=True)

# 258: actual managed LLM model download, token budget and cancellation contract.
subprocess.run([sys.executable,"-B",str(ROOT/"Tests/environment258_reference.py")],check=True)

# 259: build and execute real private CPython when matching Linux SDK is present.
subprocess.run([sys.executable,"-B",str(ROOT/"Tests/environment259_reference.py")],check=True)

# 260: actual wheel acquisition and private CPython validation, mocked network.
subprocess.run([sys.executable,"-B",str(ROOT/"Tests/environment260_reference.py")],check=True)

# 261: actual isolated host, copied evaluator and approved wheel execution.
subprocess.run([sys.executable,"-B",str(ROOT/"Tests/environment261_reference.py")],check=True)

# 262: Windows isolated runtime staging, macOS relocation contracts and native local target.
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/environment262_reference.py')],check=True)

# 263: Android pinned CPython packaging, actual JVM extraction and local native graph execution.
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/environment263_reference.py')],check=True)

# 264: iOS device framework staging and actual local persistent CPython bridge.
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/environment264_reference.py')],check=True)

# 265: native diffusion bridge build / fixture runtime and model acquisition.
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/environment265_reference.py')],check=True)

# 266: official GPU package pins, selection, fixture inference.
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/environment266_reference.py')],check=True)

# 267: fixed desktop native NumPy and actual tensor lifecycle (local real NumPy fixture).
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/environment267_reference.py')],check=True)

# 268: NumPy-bound pure dependencies and real legacy IMAGE custom nodes.
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/environment268_reference.py')],check=True)

# 270 extends the 269 real CPU torch regression with legacy custom IMAGE execution.
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/environment270_reference.py')],check=True)
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/torch270_resume.py')],check=True)

# 280–282: mobile Hub, voicebank preparation, extraction and desktop GPU routing.
for test in ('environment280_aivis_hub.py','environment281_teto_preparation.py','environment282_extraction_gpu.py','environment283_memory.py','environment284_speech_memory.py','environment285_mobile_wheels.py','environment286_torch_profiles.py','environment287_windows_diffusion.py','environment288_windows_vulkan.py'):
 subprocess.run([sys.executable,'-B',str(ROOT/'Tests'/test)],check=True)

# 289–294: mobile diffusion, host prerequisites, score export and DAW publication.
for test in ('environment289_android_diffusion.py','environment290_ios_diffusion.py','environment291_android_vulkan.py','environment292_setup_preflight.py','environment293_teto_score_export.py','environment294_teto_daw.py','environment295_voice_score.py'):
 subprocess.run([sys.executable,'-B',str(ROOT/'Tests'/test)],check=True)

# 298: legacy solid DAG and bounded multi-output diffusion planning.
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/environment298_graph_batch.py')],check=True)

# 299: real CPU tensor DAG parity and explicit MPS device admission.
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/environment299_torch_metal.py')],check=True)
# 300: bounded AIVMX acoustic session reuse and failure cleanup.
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/environment300_aivis_batch.py')],check=True)

# 301: bounded BERT reuse, legacy ABI and Android bridge symbol gate.
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/environment301_bert_batch.py')],check=True)

# 311–318: mobile OpenUtau source/ABI, candidate routing, verified local reuse and managed compiler gate.
for test in ('environment311_mobile_openutau.py','environment312_openutau_host.py','environment313_android_openutau.py','environment313_bank_recovery.py','environment314_mobile_teto_speech.py','environment315_mobile_openutau_build.py','environment316_openutau_cache.py','environment317_aot_source.py','environment318_managed_gate.py','environment319_aot_models.py','environment320_openssl.py'):
 subprocess.run([sys.executable,'-B',str(ROOT/'Tests'/test)],check=True)

# 321: startup-blocking missing conditional callback branch in common GUI.
subprocess.run([sys.executable,'-B',str(ROOT/'Tests/generation321_callback.py')],check=True)


# Next 00.739 Connected Physics GPU batch and INP2 BC7 preview integration.
import subprocess as _sp
_sp.run([sys.executable,str(ROOT/'Tests/niji739_reference.py')],check=True)
_sp.run([sys.executable,str(ROOT/'Tests/niji740_reference.py')],check=True)
_sp.run([sys.executable,str(ROOT/'Tests/niji741_reference.py')],check=True)
_sp.run([sys.executable,str(ROOT/'Tests/niji742_reference.py')],check=True)
_sp.run([sys.executable,'-B',str(ROOT/'Tests/niji743_reference.py')],check=True)
print('[PASS] Next 00.743 shared Path/Connected physics state and Niji mesh transforms')

# Next 00.744: Niji mesh custom pivot, numeric axis scale and corrected drag vectors.
_sp.run([sys.executable, '-B', str(ROOT/'Tests/niji744_reference.py')], check=True)
print('[PASS] Next 00.744 Niji custom pivot and numeric mesh transform reference')

# Next 00.745: shared GPU deformation output ranges and safe Niji mesh duplication.
_sp.run([sys.executable, '-B', str(ROOT/'Tests/niji745_reference.py')], check=True)
print('[PASS] Next 00.745 shared GPU deformation stream and Niji mesh duplicate')

# Next 00.746: selected-vertex merge with UV/attribute seam protection.
_sp.run([sys.executable, '-B', str(ROOT/'Tests/niji746_reference.py')], check=True)
print('[PASS] Next 00.746 Niji mesh merge and topology safety')

# Next 00.747: winding-preserving Niji edge subdivision and interpolated vertex attributes.
_sp.run([sys.executable, '-B', str(ROOT/'Tests/niji747_reference.py')], check=True)
print('[PASS] Next 00.747 Niji edge subdivision and attribute interpolation')

# Next 00.748: multi-edge subdivision with shared midpoint identity.
_sp.run([sys.executable, '-B', str(ROOT/'Tests/niji748_reference.py')], check=True)
print('[PASS] Next 00.748 Niji multi-edge subdivision')

mesh748=(ROOT/'Flutter/lib/puppet_mesh_topology748.dart').read_text(encoding='utf8')
mesh_ui748=(ROOT/'Flutter/lib/puppet_mesh610.dart').read_text(encoding='utf8')
docks748=(ROOT/'Flutter/lib/puppet_docks.dart').read_text(encoding='utf8')
assert 'midpointByEdge' in mesh748 and 'splitEdges' in mesh748 and 'selectedEdges' in mesh748
assert 'onSplitEdges' in mesh_ui748 and 'selectedEdgeCount748' in mesh_ui748
assert 'onSplitEdges:splitEdges748' in docks748 and 'PuppetMeshTopology748.splitSelectedEdges' in docks748
assert (ROOT/'Flutter/test/mesh_topology748_test.dart').is_file()
print('[PASS] Next 00.748 mesh editor, save callback and multi-edge topology wiring (static)')
