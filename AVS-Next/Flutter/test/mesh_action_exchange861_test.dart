import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';

void main() {
  final cube=MeshDocument.initial();
  final rig=MeshArmature.empty().add(null,'Root',[0,0,0]).add(1,'Arm',[0,0,1]);
  final model=cube.withArmature(rig);
  final base=MeshSkin.bind(model);
  final animated=base.putBoneKey857(2,0,[0,0,0],ease:ShapeEase853.linear)
    .putBoneKey857(2,1000000,[0,0,80],trs:const BoneTrs858([.5,0,0],[1,1,1]));
  final entry=BoneLayer860(BoneStrip859('Wave',0,1000000,220000,2,100,false),animated.animation857,100000,200000,85);
  final text=BoneActionExchange861.encode(entry,rig);
  test('same rig accepts shuffled joint listing; similar but different rigs reject',(){
    final target=MeshArmature.parse(rig.toJson().reversed.toList());
    final decoded=BoneActionExchange861.decode(text,target);
    expect(decoded.toJson(),entry.toJson());
    final attached=MeshDocument.parse(model.withSkin(base.withLayers860([decoded])).toJson());
    expect(attached.skin!.animation857,isEmpty);
    expect(attached.skin!.at857(720000).pose[2]![2],closeTo(34,0.001));
    expect(()=>BoneActionExchange861.decode(text,rig.move(2,[0,0,2])),throwsFormatException);
    expect(()=>BoneActionExchange861.decode(text,rig.rename(2,'Leg')),throwsFormatException);
    expect(()=>BoneActionExchange861.decode(text,rig.reparent(2,null)),throwsFormatException);
    expect(()=>BoneActionExchange861.decode(text.replaceFirst('"version":1','"version":99'),rig),throwsFormatException);
    expect(()=>BoneActionExchange861.decode('x'*(BoneActionExchange861.maxBytes+1),rig),throwsFormatException);
  });
  testWidgets('copy from the source action menu and assign to an independent compatible clip',(t)async{
    String? clipboard;
    final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform,(m)async{
      if(m.method=='Clipboard.setData')clipboard=(m.arguments as Map)['text'] as String;
      if(m.method=='Clipboard.getData'&&clipboard!=null)return {'text':clipboard};
      return null;
    });
    addTearDown(()=>messenger.setMockMethodCallHandler(SystemChannels.platform,null));
    final source=model.withSkin(animated.withLayers860([entry]));
    var dest=model.withSkin(base);
    await t.pumpWidget(MaterialApp(home:Builder(builder:(c)=>Column(children:[
      TextButton(onPressed:()=>openMeshSkin(c,source,const MeshView()),child:const Text('source')),
      TextButton(onPressed:()async{
        dest=await openMeshSkin(c,dest,const MeshView(),clock857:ShapeClock853(1500000,0,4500,1500,1000,(_){}))??dest;
      },child:const Text('destination')),
    ]))));
    Finder k(String s)=>find.byKey(ValueKey(s));
    Future<void> tap(Finder f)async{await t.ensureVisible(f);await t.tap(f);await t.pumpAndSettle();}
    await tap(find.text('source'));await tap(k('stack-open860'));await tap(k('action-share861-0'));
    await tap(find.text('アクションをコピー'));expect(clipboard,text);
    await tap(find.text('キャンセル').last);await tap(find.text('キャンセル').last);
    await tap(find.text('destination'));await tap(k('stack-open860'));await tap(k('action-paste861'));
    await tap(k('layer-save860')); await tap(k('layer-apply860'));await tap(find.text('確定'));
    expect(dest.skin!.animation857,isEmpty);
    expect(dest.skin!.layers860.single.strip.name,'Wave');
    expect(dest.skin!.layers860.single.strip.offsetUs,1500000);
    expect(dest.skin!.layers860.single.tracks[2]!.length,2);
    expect(source.skin!.layers860.single.strip.offsetUs,220000);
    expect(t.takeException(),isNull);
  });
}
