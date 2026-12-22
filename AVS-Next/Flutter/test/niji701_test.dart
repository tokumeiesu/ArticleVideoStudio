import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/niji_live607.dart';

void main(){
  test('camera lifecycle stops on detach and mobile background; desktop minimize remains usable',(){
    for(final state in AppLifecycleState.values){
      expect(NijiLive607.cameraLifecycleAllows701(state,mobile:false),state!=AppLifecycleState.detached);
      expect(NijiLive607.cameraLifecycleAllows701(state,mobile:true),!const {AppLifecycleState.detached,AppLifecycleState.hidden,AppLifecycleState.paused}.contains(state));
    }
    expect(NijiLive607.cameraLifecycleAllows701(null,mobile:false),true);
  });
}
