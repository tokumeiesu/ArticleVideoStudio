import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/daw_overdub.dart';
void main(){
 test('MIDI ready origin uses reported elapsed clock, clamps to backing start',(){
  expect(dawMidiOverdubOrigin(1250,1000,1000,200000),1050);
  expect(dawMidiOverdubOrigin(1100,1000,1000,200000),1000);
  expect(dawMidiOverdubOrigin(720,480,480,125000),660);
  expect(dawMidiOverdubOrigin(700,480,480,0),700);
  expect(()=>dawMidiOverdubOrigin(479,480,480,0),throwsArgumentError);
  expect(()=>dawMidiOverdubOrigin(500,480,480,-1),throwsArgumentError);
  expect(()=>dawMidiOverdubOrigin(500,480,0,0),throwsArgumentError);
 });
 test('signed manual correction, arbitrary tick rate and start clamp',(){
  expect(dawOverdubPlacement(400,1000,-100),300);
  expect(dawOverdubPlacement(400,1000,125),525);
  expect(dawOverdubPlacement(100,480,-500),0);
  expect(dawOverdubPlacement(100,480,125),160);
  expect(dawOverdubPlacement(3600000000,1000,500),3600000000);
  expect(()=>dawOverdubPlacement(0,0,0),throwsArgumentError);
  expect(()=>dawOverdubPlacement(0,1000,double.nan),throwsArgumentError);
  expect(()=>dawOverdubPlacement(0,1000,501),throwsArgumentError);
 });
}
