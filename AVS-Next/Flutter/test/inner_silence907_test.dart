import 'package:avs_next/inner_silence906.dart';
import 'package:avs_next/ai_production.dart';
import 'package:avs_next/core.dart';
import 'package:avs_next/dock_services.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:avs_next/project_session.dart';
import 'package:avs_next/project_transfer.dart';
import 'package:avs_next/project_transport.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main(){
  for(final scenario in ['approve-audio','approve-video','empty','stale','locked','invalid_range','touching_ranges','native_refusal']){
    testWidgets('AI interior-silence multi-review: $scenario',(t)async{
      var modelLookups=0;
      final ai=AiProduction(localModelName:()async{modelLookups++;return null;});
      final clip=<String,dynamic>{'id':'clip','asset':'media','name':'Fixture clip','parent':null,
        'lane':'lane','start':1200,'duration':4000,'source_in':350};
      final project=<String,dynamic>{'tick_rate':1000,'lanes':[{'id':'lane','name':'Lane'}],
        'nodes':[clip],
        'assets':[{'id':'media','kind':scenario=='approve-video'?'video':'audio','name':'Fixture media'}],
      };
      Json state={'revision':31,'tick':2500,'project':project,'selection':['clip']};
      final session=ProjectSession((_)=>state,(){});session.dispatch({'op':'state'});
      final jobs=ProductionJobs(),transport=ProjectTransport(readState:()=>state,canPlay:()=>false,
        seekCore:(_){},changed:(){},reportError:(_){},createAudio:()=>throw UnimplementedError());
      final plans=<String>[];
      final writes=<Json>[];
      late StateSetter refresh;
      await t.binding.setSurfaceSize(const Size(1020,1280));
      addTearDown(()=>t.binding.setSurfaceSize(null));
      await t.pumpWidget(MaterialApp(home:StatefulBuilder(builder:(context,update){
        refresh=update;
        return DockServices(ai:ai,jobs:jobs,transport:transport,
          planInnerSilence906:(id){
            plans.add(id);
            if(scenario=='empty')return {'ranges':[]};
            if(scenario=='native_refusal')throw StateError('no interior digital silence');
            if(scenario=='touching_ranges')return {'ranges':[{'start':1850,'duration':630},{'start':2480,'duration':900}]};
            if(scenario=='invalid_range')return {'ranges':[{'start':1200,'duration':200}]};
            return {'ranges':[{'start':1850,'duration':630},{'start':2900,'duration':900},{'start':4200,'duration':650}]};
          },transfers:ProjectTransfer(session),focus:session.focus,changeFolderFocus:(_,__)=>false,
          registerExternalDock:(){},snapshot:Map.of(state),selectedAssetId:null,busy:false,
          selectAsset:(_){},select:(_,__){},command:(_){throw StateError('Alternate write path');},
          execute:(op){writes.add(op);return {...state,'revision':32};},
          child:const Scaffold(body:InnerSilenceCard906()));
      })));
      await t.pumpAndSettle();
      final card=find.byKey(const ValueKey('inner-silence-906'));
      expect(card,findsOneWidget);
      await t.tap(find.text('途中の無音を詰める'));await t.pumpAndSettle();
      final limits=find.textContaining('0.76');
      expect(limits,findsOneWidget);
      expect(t.widget<Text>(limits).data,contains('80ms'));
      expect(t.widget<Text>(limits).data,contains('60秒'));
      final plan=find.widgetWithText(TextButton,'途中の無音を調べる');
      final apply=find.widgetWithText(FilledButton,'選んだ無音区間を詰める');
      expect(writes,isEmpty);
      expect(apply,findsNothing);
      await t.tap(plan);await t.pumpAndSettle();
      expect(plans,['clip']);
      expect(writes,isEmpty,reason:'analysis only prepares review');
      if(scenario=='empty'){
        expect(find.textContaining('安全に詰められる途中の無音はありません'),findsOneWidget);
        expect(apply,findsNothing);
      }else if(scenario=='native_refusal'){
        expect(find.byType(SnackBar),findsOneWidget);
        expect(find.textContaining('変更していません'),findsOneWidget);
        expect(apply,findsNothing);
      }else if(scenario=='invalid_range'||scenario=='touching_ranges'){
        expect(find.byType(SnackBar),findsOneWidget);
        expect(apply,findsNothing);
      }else{
        expect(find.descendant(of:card,matching:find.text('対象：Fixture clip')),findsOneWidget);
        final first=find.byKey(const ValueKey('inner-silence-906-choice-0'));
        final second=find.byKey(const ValueKey('inner-silence-906-choice-1'));
        final third=find.byKey(const ValueKey('inner-silence-906-choice-2'));
        final clear=find.byKey(const ValueKey('inner-silence-907-none'));
        final all=find.byKey(const ValueKey('inner-silence-907-all'));
        expect(t.widget<CheckboxListTile>(first).value,isTrue);
        expect(t.widget<CheckboxListTile>(second).value,isFalse);
        expect(t.widget<CheckboxListTile>(third).value,isFalse);
        expect(find.textContaining('3.370'),findsOneWidget);
        await t.tap(all);await t.pumpAndSettle();
        expect([for(final e in [first,second,third])t.widget<CheckboxListTile>(e).value],everyElement(isTrue));
        await t.tap(clear);await t.pumpAndSettle();
        expect(t.widget<FilledButton>(apply).onPressed,isNull);
        expect(writes,isEmpty);
        final multiple=scenario!='approve-video';
        if(multiple){
          await t.tap(third);await t.pumpAndSettle();
          await t.tap(first);await t.pumpAndSettle();
          expect([for(final e in [first,second,third])t.widget<CheckboxListTile>(e).value],[true,false,true]);
          final removed=find.byKey(const ValueKey('inner-silence-907-removed'));
          expect(t.widget<Text>(removed).data,allOf(contains('1.280'),contains('2区間')));
          expect(find.textContaining('2.720'),findsOneWidget);
          final kept=find.byKey(const ValueKey('inner-silence-907-kept-1'));
          expect(t.widget<Text>(kept).data,allOf(contains('2.480'),contains('4.200')));
          expect(find.byKey(const ValueKey('inner-silence-907-kept-2')),findsOneWidget);
          expect(find.byKey(const ValueKey('inner-silence-907-kept-3')),findsNothing);
        }else{
          await t.tap(second);await t.pumpAndSettle();
          expect([for(final e in [first,second,third])t.widget<CheckboxListTile>(e).value],[false,true,false]);
          expect(find.textContaining('3.100'),findsOneWidget);
        }
        expect(writes,isEmpty,reason:'choosing a different range is not approval');
        expect(t.widget<FilledButton>(apply).onPressed,isNotNull);
        if(scenario=='stale'||scenario=='locked'){
          refresh((){
            if(scenario=='stale'){
              state={...state,'tick':2510};
            }else{
              state={...state,'project':{...project,'nodes':[{...clip,'locked':true}]}};
            }
            session.dispatch({'op':'state'});
          });
          await t.pumpAndSettle();
          expect(t.widget<FilledButton>(apply).onPressed,isNull);
          expect(t.widget<CheckboxListTile>(second).onChanged,isNull);
          if(scenario=='locked')expect(t.widget<TextButton>(plan).onPressed,isNull);
          expect(writes,isEmpty);
        }else{
          await t.tap(apply);await t.pumpAndSettle();
          expect(writes,[{'op':'apply_inner_silence908','id':'clip',
            'ranges':multiple?[{'start':1850,'duration':630},{'start':4200,'duration':650}]:[{'start':2900,'duration':900}],
            'expected_ranges':[{'start':1850,'duration':630},{'start':2900,'duration':900},{'start':4200,'duration':650}],
            'expected_revision':31,'expected_tick':2500}]);
          expect(apply,findsNothing);
        }
      }
      expect(modelLookups,0);
      expect(t.takeException(),isNull);
      await t.pumpWidget(const SizedBox.shrink());
      ai.dispose();jobs.close();transport.close();session.close();
    });
  }
}
