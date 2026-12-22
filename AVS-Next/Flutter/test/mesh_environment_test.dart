import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/mesh_environment.dart';
import '../lib/mesh_editor.dart';
import '../lib/mesh_gltf.dart';
import '../lib/mesh_obj.dart';

Uint8List fixture({bool broken=false})=>Uint8List.fromList([
  ...ascii.encode('#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n-Y 2 +X 8\n'),
  for(var y=0;y<2;y++)...[2,2,0,8,136,128,136,64,136,32,136,132],
  if(broken)0,
]);
void main(){
  test('HDR RLE decoding retains radiance above 1, all mip levels',(){
    final e=MeshEnvironment.parse({'rgbe_hex':MeshEnvironment.importRadiance(fixture())});
    expect(e.rgbeHex.length,128*64*8);
    for(var lod=0;lod<8;lod++){final rgb=e.sample([0,0,1],lod.toDouble(),yaw:30,pitch:15,environmentYaw:80);expect(rgb[0],closeTo(8,.08));expect(rgb[1],closeTo(4,.08));expect(rgb[2],closeTo(2,.08));}
    expect(()=>MeshEnvironment.importRadiance(fixture(broken:true)),throwsFormatException);
    expect(()=>MeshEnvironment.importRadiance(Uint8List.fromList(fixture().sublist(0,fixture().length-1))),throwsFormatException);
    expect(()=>MeshEnvironment.parse({'rgbe_hex':'x'}),throwsFormatException);
  });
  test('GGX split-sum constant radiance and BRDF coefficients',(){
    final e=MeshEnvironment.parse({'rgbe_hex':MeshEnvironment.importRadiance(fixture())});
    for(final rough in [0.0,.17,.5,.8,1.0]){for(final rgb in [e.diffuse([0,1,0]),e.specular([0,0,1],rough)]){for(var i=0;i<3;i++)expect(rgb[i],closeTo([8,4,2][i],.12));}final ab=e.brdf(.5,rough);expect(ab[0]+ab[1],lessThanOrEqualTo(1.01));}
    final mirror=e.brdf(1,0);expect(mirror[0],greaterThan(.99));expect(mirror[1],lessThan(.0001));
  });
  test('AVSM preserves environment across geometry and rejects unsupported interchange',(){
    final e=MeshEnvironment.parse({'rgbe_hex':MeshEnvironment.importRadiance(fixture())});
    final r=const MeshRenderSettings(pbr:true,ambient:1,metallic:1,environmentStrength:2,environmentYaw:90);
    final d=MeshDocument.initial().withEnvironment(e).withRender(r);
    final copy=MeshDocument.parse(jsonDecode(jsonEncode(d.toJson())));
    expect(copy.environment!.rgbeHex,e.rgbeHex);expect(copy.renderSettings.environmentYaw,90);
    expect(copy.edit(rotation:[0,0,0]).environment!.rgbeHex,e.rgbeHex);
    expect(copy.withEnvironment(null).environment,isNull);
    expect(()=>MeshRenderSettings.parse({...r.toJson(),'environmentStrength':4.1}),throwsFormatException);
    expect(()=>MeshObj.encode(copy),throwsFormatException);expect(()=>MeshGltf.encode(copy),throwsFormatException);
    expect(r.shade([0,0,1],1,[128,128,128]),[0,0,0]);
    expect(r.shade([0,0,1],1,[128,128,128],environment:e),isNot([0,0,0]));
    expect(r.edit(environmentStrength:0).shade([0,0,1],1,[128,128,128],environment:e),[0,0,0]);
  });
}
