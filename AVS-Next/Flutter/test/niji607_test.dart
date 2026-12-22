import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/niji_session607.dart';

List<int> word(int n)=>(ByteData(4)..setUint32(0,n)).buffer.asUint8List();
void main(){
  test('nijiexpose tracking extension is preserved across root edits; ratio maps UUID, clamps and inverts',(){
    final d=PuppetDocument.empty('niji').editRoot((r){r['param']=[{'uuid':5,'name':'x','min':[-2,0],'max':[2,1],'defaults':[0,0],'axis_points':[[0,1],[0]],'is_vec2':false}];});
    final binding=utf8.encode(jsonEncode([{'name':'test','bindingType':'RatioBinding','param':5,'axis':0,'sourceType':'Blendshape','sourceName':'EyeBlink','inverse':true,'inRange':[0,1],'outRange':[-2,2],'dampenLevel':0}]));
    final name=utf8.encode(NijiSession607.bindingKey),unknown=utf8.encode('vendor.extension');
    final raw=Uint8List.fromList([...d.encode(),...ascii.encode('EXT_SECT'),...word(2),...word(name.length),...name,...word(binding.length),...binding,...word(unknown.length),...unknown,...word(3),1,2,3]);
    final doc=PuppetDocument.parse(raw),session=NijiSession607(doc);
    expect(session.evaluate({'Blendshape:EyeBlink':.25},.033)[0]!.$1,.75);
    expect(session.evaluate({'Blendshape:EyeBlink':3},.033)[0]!.$1,0);
    expect(session.evaluate({},.033)[0]!.$1,.5);
    final changed=doc.changed(0,(r)=>r['name']='new');expect(changed.extensions[NijiSession607.bindingKey],binding);expect(changed.extensions['vendor.extension'],[1,2,3]);expect(changed.tail,doc.tail);
  });
  test('scalar translation and scale combine with different identity values; source model remains intact',(){
    final doc=PuppetDocument.empty('niji').addNode(0,'child');final id=doc.parts[1].raw['uuid'];
    final d=doc.editRoot((r){r['param']=[{'uuid':5,'name':'x','min':[-1,0],'max':[1,1],'defaults':[0,0],'axis_points':[[0,1],[0]],'is_vec2':false,'bindings':[for(final item in [('transform.t.x',0,10),('transform.s.x',1,3),('zSort',0,4)]){'node':id,'param_name':item.$1,'interpolate_mode':'Linear','isSet':[[true],[true]],'values':[[item.$2],[item.$3]]}]}];});
    final pose=PuppetPose606.evaluate(d,{0:(.5,0.0)});expect(pose.unsupported,0);expect(pose.document.parts[1].matrix[4],5);expect(pose.document.parts[1].matrix[0],2);expect(pose.document.parts[1].z,2);expect(d.parts[1].matrix[4],0);
  });
}
