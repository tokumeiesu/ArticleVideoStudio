import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/quality_review446.dart';
void main(){
 final blank=ReviewFrame446({'layers':0},null);
 final a=ReviewFrame446({'layers':1},Uint8List.fromList([1]));
 final b=ReviewFrame446({'layers':1},Uint8List.fromList([2]));
 test('select two chronological nonempty pairs, preserve actual time and side',(){
   final rows=reviewVisionInputs459([ReviewPair446(0,blank,blank),ReviewPair446(1,a,b),ReviewPair446(2,a,a),ReviewPair446(3,blank,b)]);
   expect(rows.map((v)=>v.id),[0,1,2]);expect(rows.map((v)=>v.seconds),[1,1,3]);expect(rows.map((v)=>v.side),['before','after','after']);expect(rows.map((v)=>v.png.single),[1,2,2]);
 });
 test('up to four distinct ids and no invented blank image',(){
   final rows=reviewVisionInputs459([ReviewPair446(0,a,b),ReviewPair446(1,b,a)]);
   expect(rows.map((v)=>v.id),[0,1,2,3]);expect(rows.map((v)=>v.png.single),[1,2,2,1]);
   expect(()=>reviewVisionInputs459([ReviewPair446(0,blank,blank)]),throwsFormatException);
   expect(()=>reviewVisionInputs459([ReviewPair446(double.nan,a,b)]),throwsFormatException);
 });
}
