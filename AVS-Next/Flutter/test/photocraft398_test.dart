import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/photocraft_smart_menu.dart';
void main(){
  test('only supported single raster smart object operations are enabled',(){
    final layer=<String,dynamic>{'kind':'image','path':'source.png','transform_keys':[]};
    expect(photoSmartAllowed(layer,'convert'),true);
    expect(photoSmartAllowed(layer,'replace'),false);
    expect(photoSmartAllowed({...layer,'photo_effect':{}},'convert'),false);
    final smart={...layer,'photo_smart':{'width':4,'height':3}};
    for(final op in ['copy','edit','replace','export','reset','to_layers'])expect(photoSmartAllowed(smart,op),true,reason:op);
    for(final op in ['convert','linked','relink','embed','update'])expect(photoSmartAllowed(smart,op),false,reason:op);
    expect(photoSmartAllowed({...smart,'transform_keys':[{}]},'reset'),false);
    expect(photoSmartAllowed({...layer,'path':'source.jpg'},'convert'),false);
    expect(photoSmartAllowed(null,'copy'),false);
  });
}
