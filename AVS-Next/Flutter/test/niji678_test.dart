import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/niji_session607.dart';

List<int> word(int n)=>(ByteData(4)..setUint32(0,n)).buffer.asUint8List();
Map<String,dynamic> leaf(String name,double weight,{double level=0})=>{'type':'RatioBinding','weight':weight,'sourceType':'Blendshape','sourceName':name,'inRange':[0,1],'outRange':[-2,2],'dampenLevel':level};
Map<String,dynamic> compound(String method,List<Map<String,dynamic>> children)=>{'bindingType':'CompoundBinding','param':5,'axis':0,'method':method,'binding_map':children};
NijiSession607 session(List<Map<String,dynamic>> bindings){
  final d=PuppetDocument.empty('niji').editRoot((r){r['param']=[{'uuid':5,'name':'x','min':[-2,0],'max':[2,1],'defaults':[1,0],'axis_points':[[0,1],[0]],'is_vec2':false}];});
  final name=utf8.encode(NijiSession607.bindingKey),data=utf8.encode(jsonEncode(bindings));
  return NijiSession607(PuppetDocument.parse(Uint8List.fromList([...d.encode(),...ascii.encode('EXT_SECT'),...word(1),...word(name.length),...name,...word(data.length),...data])));
}
void main(){
  const input={'Blendshape:A':0.0,'Blendshape:B':1.0};
  test('compound in parameter units, upstream method semantics and stale input',(){
    for(final method in ['WeightedSum','Ordered','WeightedMul']){
      final s=session([compound(method,[leaf('A',1),leaf('B',3)])]);
      expect(s.sources,['Blendshape:A','Blendshape:B']);expect(s.compoundCount,1);expect(s.unsupportedBindings,0);
      expect(s.evaluate(input,.033)[0]!.$1,{'WeightedSum':.75,'Ordered':1.0,'WeightedMul':.5}[method]);
      expect(s.evaluate({},.033)[0]!.$1,.75);
    }
  });
  test('nested children and independent signal smoothing',(){
    final nested={'type':'CompoundBinding','weight':2.0,'method':'Ordered','binding_map':[leaf('A',1),leaf('B',2)]};
    final s=session([compound('WeightedSum',[nested,leaf('A',2)])]);
    expect(s.evaluate(input,.033)[0]!.$1,.5);
    final sm=session([compound('WeightedSum',[leaf('A',1,level:5),leaf('B',1,level:5)])]);
    final first=sm.evaluate(input,.033)[0]!.$1;
    expect(first,greaterThan(0));expect(first,lessThan(.5));sm.reset();expect(sm.evaluate(input,.033)[0]!.$1,first);
  });
  test('unsupported nested expression is not executed and all children rejected',(){
    final s=session([compound('WeightedSum',[leaf('A',1),{'type':'ExpressionBinding','weight':1,'expression':'os.execute("bad")'}])]);
    expect(s.unsupportedBindings,1);expect(s.sources,isEmpty);expect(s.evaluate(input,.033)[0]!.$1,.75);
    final bad=leaf('A',1)..['inRange']=[0,0];expect(NijiSession607.supported(compound('Ordered',[bad])),false);
    Map<String,dynamic> deep=leaf('A',1);for(var i=0;i<9;i++){deep={'type':'CompoundBinding','weight':1,'method':'Ordered','binding_map':[deep]};}
    expect(NijiSession607.supported(compound('Ordered',[deep])),false);
  });
}
