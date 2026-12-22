import 'package:avs_next/bundled_aivis_frontend.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
void main(){
 for(final mobile in [false,true]){
  testWidgets('catalogue and consent precede provisioning (mobile=$mobile)',(tester)async{
   int results=0,preparation=0;
   final row={'id':'01234567-0123-4321-0123-012345678901','name':'テスト音源','license':'公開条件','description':'一覧のみ'};
   await tester.pumpWidget(MaterialApp(home:Builder(builder:(context)=>Scaffold(body:TextButton(
    onPressed:()async{
     final selected=await chooseAivisHubModel818(context,mobile:mobile,search:(q,p)async{expect(q,'音源');expect(p,1);results++;return [row];});
     if(selected!=null){expect(selected,row);preparation++;}
    },child:const Text('開く'))))));
   Future<void> show()async{
    await tester.tap(find.text('開く'));await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField),'音源');
    await tester.tap(find.text('検索'));await tester.pumpAndSettle();
    await tester.tap(find.text('テスト音源'));await tester.pumpAndSettle();
    expect(find.textContaining('公開条件'),findsOneWidget);
    expect(preparation,0);
   }
   await show();await tester.tap(find.text('取消'));await tester.pumpAndSettle();
   expect(preparation,0);
   await show();await tester.tap(find.text('承認して取得'));await tester.pumpAndSettle();
   expect(results,2);expect(preparation,1);
  });
 }
}
