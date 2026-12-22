import 'package:flutter_test/flutter_test.dart';
import '../lib/platform/macos_capture_adapter.dart';

void main(){
 test('macOS app, window and display have separate ABI options',(){
  expect(['system','monitor','window','application'].map(macCaptureScopeCode761),[0,1,2,3]);
 });
 test('unknown capture target cannot become display or unrestricted system picker',(){
  for(final invalid in ['', 'all', 'desktop', 'WINDOW']){
   expect(()=>macCaptureScopeCode761(invalid),throwsArgumentError);
  }
 });
}

