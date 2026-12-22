import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_path614.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_mesh609.dart';
import 'package:avs_next/puppet_grid_edit613.dart';
PuppetDocument fixture()=>PuppetDocument.empty('path').appendImage(0,'Part',Uint8List.fromList([137,80,78,71,13,10,26,10]),10,20).wrapGrid613(1,1).changed(1,(r){r['type']='PathDeformer';r.remove('grid_axis_x');r.remove('grid_axis_y');r.remove('formation');r.remove('dynamic');r['vertices']=[-10.0,0.0,10.0,0.0];r['curve_type']=0;r['dynamic_deformation']=false;}).addParameter608(xy:false,signed:true);
void main(){
 test('static Path translation writes INP binding and preserves base',(){final a=fixture(),k=const PuppetKey609(0,1,0);final b=k.write(a,1,[3,4,3,4]);final decoded=PuppetDocument.parse(b.encode());expect(k.offsets(decoded,1),[3,4,3,4]);final p=PuppetPose606.evaluate(decoded,{0:(.5,0.0)});expect(p.unsupported,0);final old=a.parts[2].vertices,next=p.document.parts[2].vertices;for(var i=0;i<old.length;i+=2){expect(next[i],closeTo(old[i]+3,1e-7));expect(next[i+1],closeTo(old[i+1]+4,1e-7));}expect(decoded.parts[2].vertices,old);expect(decoded.tail,a.tail);});
 test('Bezier midpoint and tangent',(){final pts=[const Offset(0,0),const Offset(2,4),const Offset(4,0)];expect(PuppetPath614.evaluate(pts,.5),const Offset(2,2));expect(PuppetPath614.tangent(pts,.5,Offset.zero),const Offset(1,0));});
 test('accept driverless dynamic path and reject native physics',(){final a=fixture();expect(PuppetPath614.read(a.changed(1,(r)=>r['dynamic_deformation']=true).parts[1]).coordinateCount,4);for(final key in ['physics_only','physics']){final b=a.changed(1,(r)=>r[key]=true);expect(()=>PuppetPath614.read(b.parts[1]),throwsFormatException);}});
 test('whole model frame and grid frame agree',(){final a=fixture(),size=const Size(600,400),world=PuppetGridFrame613.world(a);final mesh=PuppetMeshFrame609(a.parts[2],size,sceneWorld:world),grid=PuppetGridFrame613(a.parts[2],size,world);expect(mesh.screen(1,2),grid.screen(1,2));expect(mesh.localDelta(mesh.screen(3,4)-mesh.screen(1,2)),const Offset(2,2));});
 test('normal supports numeric and legacy',(){expect(puppetNormalBlend614({'blend_mode':0}),true);expect(puppetNormalBlend614({'blend_mode':'Normal'}),true);expect(puppetNormalBlend614({'blend_mode':1}),false);expect(puppetNormalBlend614({'blend_mode':0,'avs_blend':'multiply'}),false);});
}
