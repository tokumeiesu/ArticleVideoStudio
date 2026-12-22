import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/niji_mobile703.dart';

void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  test('mobile poll sends the selected mode and revision',()async{
    final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(NijiMobile703.channel,(MethodCall call)async{
      expect(call.method,'poll');expect(call.arguments,{'mode':2,'revision':5});
      return {'active':true,'mode':2,'revision':5};
    });
    try{
      final packet=await NijiMobile703.poll(mode:2,revision:5);
      expect(NijiMobile703.matchesPreview704(packet,2,5),isTrue);
      expect(NijiMobile703.matchesPreview704(packet,3,5),isFalse);
      expect(NijiMobile703.matchesPreview704(packet,2,6),isFalse);
      expect(NijiMobile703.matchesPreview704({'active':true},2,5),isFalse);
      await expectLater(NijiMobile703.poll(mode:4),throwsFormatException);
      await expectLater(NijiMobile703.poll(revision:-1),throwsFormatException);
    }finally{messenger.setMockMethodCallHandler(NijiMobile703.channel,null);}
  });
}
