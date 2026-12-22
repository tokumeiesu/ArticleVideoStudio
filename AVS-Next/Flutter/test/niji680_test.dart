import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/niji_tracking_editor680.dart';
import 'package:avs_next/niji_session607.dart';
import 'package:avs_next/puppet_document.dart';
import 'niji678_test.dart' as fixture;
void main(){
  test('new ratio untracked, edit, save and evaluate by uuid',(){
    final doc=fixture.session([]).document;
    final draft=NijiTrackingDraft680(doc);draft.add(5,0);draft.add(5,0);
    expect(draft.rows.length,1);expect(NijiSession607(draft.save()).sources,isEmpty);
    draft.rows.single['sourceName']='smile';
    final next=draft.save();final session=NijiSession607(next);
    expect(session.sources,['Blendshape:smile']);expect(session.evaluate({'Blendshape:smile':.8},.03)[0]!.$1,closeTo(.8,1e-9));
    expect(NijiSession607(doc).bindings,isEmpty);
  });
  test('switch types and nested compound roundtrip',(){
    final draft=NijiTrackingDraft680(fixture.session([]).document);draft.add(5,0);
    final b=draft.rows.single,ax=draft.range(5,0);
    draft.changeType(b,'CompoundBinding',ax);final child=(b['binding_map'] as List).single as Map<String,dynamic>;
    draft.changeType(child,'ExpressionBinding',ax,child:true);child['expression']='0.8';
    final saved=NijiSession607(draft.save());expect(saved.unsupportedBindings,0);expect(saved.compoundCount,1);expect(saved.evaluate({},.03)[0]!.$1,closeTo(.8,1e-9));
    expect(child['weight'],1.0);expect(b['param'],5);
  });
  test('unknown payload and unrelated extension unchanged; bad edit blocked',(){
    final doc=fixture.session([{'bindingType':'External','param':5,'axis':0,'vendor':[1,2,3]}]).document;
    final draft=NijiTrackingDraft680(doc);expect(draft.protected.length,1);
    expect(NijiSession607(draft.save()).bindings.single['vendor'],[1,2,3]);
    final clean=fixture.session([]).document;
    final fresh=NijiTrackingDraft680(clean);fresh.add(5,0);fresh.rows.single['inRange']=[1,1];expect(fresh.save,throwsFormatException);
    final raw=clean.encode(),key=utf8.encode('other.vendor'),payload=[0,255,17];
    // append an unrelated extension to a model with an existing binding section
    final tail=clean.tail;final extOffset=raw.length-tail.length+12;
    final bytes=Uint8List.fromList([...raw.sublist(0,extOffset+8),...fixture.word(2),...raw.sublist(extOffset+12),...fixture.word(key.length),...key,...fixture.word(payload.length),...payload]);
    final withOther=PuppetDocument.parse(bytes);final edit=NijiTrackingDraft680(withOther);edit.add(5,0);
    expect(edit.save().extensions['other.vendor'],payload);
    expect(edit.save().root,withOther.root);
  });
  test('invalid extension cannot be overwritten',(){
    final doc=fixture.session([]).document.replaceTrackingExtension680(NijiSession607.bindingKey,Uint8List.fromList([255]));
    expect(()=>NijiTrackingDraft680(doc),throwsFormatException);
  });
}
