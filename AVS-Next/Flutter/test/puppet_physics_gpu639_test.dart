import 'package:flutter_test/flutter_test.dart';
import '../lib/puppet_physics_gpu639.dart';
void main(){
  test('admits bounded independent dependency-layer batches',(){
    final row=[0.0,0.0,0.0,100.0,0.0,0.0,0.0,0.0,10.0,20.0,1/60,9.8,100.0,1.0,.5,.5];
    expect(PuppetPhysicsGpu639.validBatch([row,row],[[0,0,0,0],[1,1,0,0]]),true);
    expect(PuppetPhysicsGpu639.validBatch([row],[[0,0,0,0]]),false);
  });
  test('rejects invalid flags, lengths and non-finite state',(){
    final row=List<double>.filled(16,0);row[10]=1/60;row[11]=9.8;row[12]=100;row[13]=1;row[14]=.5;row[15]=.5;
    expect(PuppetPhysicsGpu639.validBatch([row,row],[[2,0,0,0],[0,0,0,0]]),false);
    expect(PuppetPhysicsGpu639.validBatch([row,row],[[0,0,0,0]]),false);
    final bad=List<double>.of(row)..[4]=double.nan;
    expect(PuppetPhysicsGpu639.validBatch([bad,row],[[0,0,0,0],[0,0,0,0]]),false);
  });
}
