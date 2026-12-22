import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/ai_production.dart';
import 'package:avs_next/production_jobs.dart';

void main(){
 test('endpoint boundaries, public address check, article extraction',(){
   expect(llmEndpoint('http://127.0.0.1:8080/v1').path,'/v1/chat/completions');
   for(final u in ['http://example.com:8080','http://127.0.0.1:8080/x','http://127.0.0.1:8080/?x=1']){expect(()=>llmEndpoint(u),throwsFormatException);}
   for(final ip in ['127.0.0.1','10.0.0.1','172.31.0.1','192.168.1.1','169.254.169.254','100.64.0.1','192.0.2.1','198.51.100.1','203.0.113.1','::1']){expect(publicArticleAddress(InternetAddress(ip)),false);}
   expect(publicArticleAddress(InternetAddress('8.8.8.8')),true);
   final a=parseArticle(articleUri('https://example.org/page'),'<title>題名</title><nav>除外</nav><article>本文 &amp; 例<img src="/a.png"><img src="http://example.org/b.png"></article>');
   expect(a.title,'題名');expect(a.body,'本文 & 例');expect(a.images,['https://example.org/a.png']);
 });
 test('draft and transform validation refuse invalid, incomplete, arbitrary commands',(){
   expect(parseDraft('<think>思考</think>Ａ：説明\nB: 質問',2).length,2);
   for(final t in ['C: 発話','<think>未完了','説明だけ','A:   ']){expect(()=>parseDraft(t,2),throwsFormatException);}
   expect(()=>completionText({'choices':[{'finish_reason':'length','message':{'content':'A: 説明'}}]}),throwsFormatException);
   expect(parseTransformPatch('{"x":0.2,"opacity":0.5}'),{'x':.2,'opacity':.5});
   for(final t in ['{}','{"op":"delete"}','{"x":5}','{"opacity":-1}','{"scale_x":0}']){expect(()=>parseTransformPatch(t),throwsFormatException);}
 });
 test('external LLM is not contacted even at loopback',()async{
   final server=await HttpServer.bind(InternetAddress.loopbackIPv4,0);int calls=0;
   final listener=server.listen((r)async{calls++;await r.response.close();});var localChecks=0;final a=AiProduction(localModelName:()async{localChecks++;return null;}),jobs=ProductionJobs();
   try{a.setEndpoint('http://127.0.0.1:${server.port}');await a.probe(jobs);expect(calls,0);expect(a.models,isEmpty);expect(a.error,isEmpty);expect(a.status,'未導入');expect(localChecks,1);}
   finally{jobs.close();a.dispose();await server.close(force:true);await listener.cancel();}
 });
}
