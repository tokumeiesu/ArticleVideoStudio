import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/niji_expression679.dart';
import 'package:avs_next/niji_session607.dart';
import 'niji678_test.dart' as fixture;
Map<String,dynamic> event()=>{'bindingType':'EventBinding','param':5,'axis':0,'dampenLevel':0,'value_map':[{'type':'KeyPress','id':'','value':.25},{'type':'KeyPress','id':'B','value':.8},{'type':'KeyPress','id':'A','value':.6}]};
Map<String,dynamic> expression(String text)=>{'bindingType':'ExpressionBinding','param':5,'axis':0,'dampenLevel':0,'expression':text};
void main(){
  test('event default, priority and release',(){final s=fixture.session([event()]);expect(s.eventKeys,['A','B']);expect(s.evaluate({},.03)[0]!.$1,.25);expect(s.evaluate({},.03,events:{'A','B'})[0]!.$1,closeTo(.8,1e-10));expect(s.evaluate({},.03,events:{'A'})[0]!.$1,closeTo(.6,1e-10));expect(s.evaluate({},.03)[0]!.$1,.25);});
  test('expression VMC dependency, parameter mapping and missing signal',(){final s=fixture.session([expression('clamp(BLEND("smile")*2,0,1)')]);expect(s.sources,['Blendshape:smile']);expect(s.evaluate({'Blendshape:smile':.2},.03)[0]!.$1,closeTo(.4,1e-10));expect(s.evaluate({},.03)[0]!.$1,.75);});
  test('expression grammar and rejected scripts',(){double? run(String text)=>NijiExpression679.parse(text)?.evaluate({},1.25);expect(run('-2^2+2^3^2'),508);expect(run('lerp(0,1,time()/2)'),.625);expect(run('(-3)%2'),1);expect(run('1/0'),isNull);for(final s in ['os.execute("x")','(function() while true do end end)()','1;2','unknown(1)','1--2','clamp(1,2)','${List.filled(40,"(").join()}1${List.filled(40,")").join()}']){expect(NijiExpression679.parse(s),isNull,reason:s);}});
  test('mixed compound operates in parameter units',(){final e=event()..remove('bindingType')..['type']='EventBinding'..['weight']=1;final x=expression('0.75')..remove('bindingType')..['type']='ExpressionBinding'..['weight']=1;final s=fixture.session([fixture.compound('WeightedSum',[e,x])]);expect(s.unsupportedBindings,0);expect(s.evaluate({},.03)[0]!.$1,.5);});
  test('event validation and damping state',(){final invalid=event();(invalid['value_map'] as List)[1]['id']='b';expect(NijiSession607.supported(invalid),false);final s=fixture.session([event()..['dampenLevel']=5]);final first=s.evaluate({},.03,events:{'A'})[0]!.$1;expect(first,greaterThan(0));expect(first,lessThan(.6));s.reset();expect(s.evaluate({},.03,events:{'A'})[0]!.$1,first);});
}
