import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/niji_vmc676.dart';

void main(){
  test('VMC port accepts only explicit UDP sender-compatible port numbers',(){
    for(final v in [1,1024,39540,65535]){expect(NijiVmc676.parsePort('$v'),v);}
    for(final v in ['', '0', '65536', '-1', '+1', '1.0', ' 39540', '39540 ', '１２３', '9999999999999', '39540\n']){expect(NijiVmc676.parsePort(v),isNull,reason:v);}
    expect(NijiVmc676.parsePort('00001'),1);
  });
}
