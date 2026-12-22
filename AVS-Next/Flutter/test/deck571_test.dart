import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/deck_ai561.dart';
void main(){
 test('exact duration budgets with integer cumulative rounding',(){expect(deckAllocate571([1000,1000],1200,100),[600,600]);expect(deckAllocate571([1,2,3],10,1),[2,3,5]);expect(deckAllocate571([1000000000,2000000000],7200000000,1).reduce((a,b)=>a+b),7200000000);});
 test('impossible or invalid duration rejected',(){expect(()=>deckAllocate571([1,1],1,1),throwsFormatException);expect(()=>deckAllocate571([0,1],10,1),throwsFormatException);});
}
