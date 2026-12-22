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
  for(final scenario in ['approve','blocked_only','stale','overlap','unknown_reason','lane_collision']){
    testWidgets('AI linked-caption interior-silence review: $scenario',(t)async{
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
            const first={'start':1850,'duration':630},third={'start':4200,'duration':650};
            final blocked={'start':2900,'duration':900,
              'reason':scenario=='unknown_reason'?'unknown':'linked_caption_overlap'};
            return {'ranges':scenario=='blocked_only'?[]:scenario=='overlap'?
              [first,{'start':3200,'duration':900}]:[first,third],'blocked':[blocked]};
          },transfers:ProjectTransfer(session),focus:session.focus,changeFolderFocus:(_,__)=>false,
          registerExternalDock:(){},snapshot:Map.of(state),selectedAssetId:null,busy:false,
          selectAsset:(_){},select:(_,__){},command:(_){throw StateError('Alternate write path');},
          execute:(op){
            writes.add(op);
            if(scenario=='lane_collision')throw StateError('linked captions collide after removing silence; no edits applied');
            return {...state,'revision':32};
          },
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
      final blocked=find.byKey(const ValueKey('inner-silence-908-blocked-2900'));
      if(scenario=='overlap'||scenario=='unknown_reason'){
        expect(find.byType(SnackBar),findsOneWidget);
        expect(blocked,findsNothing);
        expect(apply,findsNothing);
        expect(writes,isEmpty);
      }else{
        expect(blocked,findsOneWidget);
        expect(t.widget<CheckboxListTile>(blocked).value,isFalse);
        expect(t.widget<CheckboxListTile>(blocked).onChanged,isNull);
        expect(find.descendant(of:blocked,matching:find.text('連動テロップに重なるため選べません')),findsOneWidget);
        expect(find.textContaining('文章と表示時間を保ったまま'),findsOneWidget);
        await t.tap(blocked,warnIfMissed:false);await t.pumpAndSettle();
        expect(t.widget<CheckboxListTile>(blocked).value,isFalse);
        if(scenario=='blocked_only'){
          expect(find.textContaining('連動テロップと重ならずに詰められる無音区間はありません'),findsOneWidget);
          expect(apply,findsNothing);
          expect(writes,isEmpty);
        }else{
          final first=find.byKey(const ValueKey('inner-silence-906-choice-0'));
          final second=find.byKey(const ValueKey('inner-silence-906-choice-1'));
          expect(t.widget<CheckboxListTile>(first).value,isTrue);
          expect(t.widget<CheckboxListTile>(second).value,isFalse);
          expect(t.getTopLeft(first).dy,lessThan(t.getTopLeft(blocked).dy));
          expect(t.getTopLeft(blocked).dy,lessThan(t.getTopLeft(second).dy));
          await t.tap(find.byKey(const ValueKey('inner-silence-907-all')));await t.pumpAndSettle();
          expect(t.widget<CheckboxListTile>(second).value,isTrue);
          expect(t.widget<CheckboxListTile>(blocked).value,isFalse);
          final kept=find.byKey(const ValueKey('inner-silence-907-kept-1'));
          expect(t.widget<Text>(kept).data,allOf(contains('2.480'),contains('4.200')));
          expect(find.textContaining('2.720'),findsOneWidget);
          expect(writes,isEmpty);
          if(scenario=='stale'){
            refresh((){
              state={...state,'tick':2510};session.dispatch({'op':'state'});
            });
            await t.pumpAndSettle();
            expect(t.widget<FilledButton>(apply).onPressed,isNull);
            expect(t.widget<CheckboxListTile>(second).onChanged,isNull);
            expect(writes,isEmpty);
          }else{
            await t.tap(apply);await t.pumpAndSettle();
            expect(writes,[{'op':'apply_inner_silence908','id':'clip',
              'ranges':[{'start':1850,'duration':630},{'start':4200,'duration':650}],
              'expected_ranges':[{'start':1850,'duration':630},{'start':2900,'duration':900},{'start':4200,'duration':650}],
              'expected_revision':31,'expected_tick':2500}]);
            if(scenario=='lane_collision'){
              expect(find.textContaining('連動テロップとの重なりを避けるため適用しませんでした'),findsOneWidget);
              expect(apply,findsOneWidget,reason:'the failed transaction retains the receipt');
            }else{
              expect(apply,findsNothing);
            }
          }
        }
      }
      expect(modelLookups,0);
      expect(t.takeException(),isNull);
      await t.pumpWidget(const SizedBox.shrink());
      ai.dispose();jobs.close();transport.close();session.close();
    });
  }
}
