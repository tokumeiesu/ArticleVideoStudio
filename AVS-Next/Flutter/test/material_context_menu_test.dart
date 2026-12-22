import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:avs_next/material_context_menu.dart';
import 'package:avs_next/material_pool_dock.dart';
import 'package:avs_next/workspace_shortcuts.dart';
import 'package:avs_next/mesh_editor.dart';
void main(){
 test('context target preserves selection only if the hit is inside it',(){
   expect(contextTargets(['a','b'],'b'),['a','b']);
   expect(contextTargets(['a','b'],'c'),['c']);
   expect(contextTargets([], 'a'),['a']);
 });
 test('delete rename duplicate modifiers do not overlap with text editing keys',(){
   expect(workspaceShortcut(LogicalKeyboardKey.delete),'delete');
   expect(workspaceShortcut(LogicalKeyboardKey.f2),'rename');
   expect(workspaceShortcut(LogicalKeyboardKey.keyD,shift:true),'duplicate');
   expect(workspaceShortcut(LogicalKeyboardKey.keyD,shift:true,control:true),isNull);
   expect(workspaceShortcut(LogicalKeyboardKey.delete,control:true),isNull);
 });
 test('pool removal hides only the registration',(){
   expect(poolAssetVisible({'legacy':{'PoolRemoved':true}}),isFalse);
   expect(poolAssetVisible({'legacy':{'PoolRemoved':false}}),isTrue);
 });
 test('mesh vertex and edge deletion use adjacent faces, not a project placement',(){
   final d=MeshDocument.initial();
   expect(d.deleteElements(MeshMode.vertex,{0}).faces.length,d.faces.where((f)=>!f.contains(0)).length);
   final edge=d.edges.first;
   expect(d.deleteElements(MeshMode.edge,{0}).faces.length,d.faces.where((f)=>!(f.contains(edge[0])&&f.contains(edge[1]))).length);
   expect(()=>d.deleteElements(MeshMode.vertex,{}),throwsFormatException);
 });
}
