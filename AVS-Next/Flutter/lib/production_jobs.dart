import 'package:flutter/foundation.dart';

enum ProductionStatus { running, cancelling, succeeded, failed, cancelled }
class ProductionSnapshot {
  const ProductionSnapshot(this.id,this.dock,this.status,this.percent,this.message);
  final int id;
  final String dock;
  final ProductionStatus status;
  final int percent;
  final String message;
  bool get active=>status==ProductionStatus.running||status==ProductionStatus.cancelling;
}
class ProductionCancelled implements Exception { const ProductionCancelled(); @override String toString()=>'処理を中止しました'; }
class ProductionReporter {
  ProductionReporter(this._report);
  final void Function(int) _report;
  void report(int percent)=>_report(percent.clamp(0,100).toInt());
}
/// Shared job ownership from legacy ProductionJobs. A cancellation request
/// is not terminal: only the worker determines whether output was committed.
class ProductionJobs extends ChangeNotifier {
  final Map<String,ProductionSnapshot> _jobs={};
  final _history558=<ProductionSnapshot>[];
  List<ProductionSnapshot> get history558=>List.unmodifiable(_history558);
  final Map<String,void Function()> _cancel={};
  int _serial=0;
  bool _closed=false;
  ProductionSnapshot? get(String dock)=>_jobs[dock];
  bool get hasActive=>_jobs.values.any((j)=>j.active);
  List<ProductionSnapshot> get snapshots=>List.unmodifiable(_jobs.values);
  void _publish(ProductionSnapshot value){_jobs[value.dock]=value;if(!value.active){_history558.add(value);if(_history558.length>100)_history558.removeAt(0);}if(!_closed)notifyListeners();}
  Future<T> run<T>(String dock,Future<T> Function(ProductionReporter) work,{void Function()? onCancel}) async {
    if(_closed||get(dock)?.active==true)throw StateError('Production job already active or closed');
    final id=++_serial;
    if(onCancel!=null)_cancel[dock]=onCancel;
    _publish(ProductionSnapshot(id,dock,ProductionStatus.running,0,'実行中'));
    void finish(ProductionStatus status,String message){final previous=_jobs[dock]!;if(previous.id!=id)return;_cancel.remove(dock);_publish(ProductionSnapshot(id,dock,status,status==ProductionStatus.succeeded?100:previous.percent,message));}
    try{
      final result=await work(ProductionReporter((percent){final previous=_jobs[dock];if(previous!=null&&previous.id==id&&previous.status==ProductionStatus.running&&percent>previous.percent){_publish(ProductionSnapshot(id,dock,previous.status,percent,previous.message));}}));
      finish(ProductionStatus.succeeded,'完了');return result;
    }on ProductionCancelled{finish(ProductionStatus.cancelled,'中断済み');rethrow;}
    catch(_){finish(ProductionStatus.failed,'処理に失敗しました');rethrow;}
    finally{if(_jobs[dock]?.id==id)_cancel.remove(dock);}
  }
  bool cancel(String dock){final previous=get(dock),request=_cancel[dock];if(previous==null||previous.status!=ProductionStatus.running||request==null)return false;request();final current=get(dock);if(current?.id==previous.id&&current?.status==ProductionStatus.running)_publish(ProductionSnapshot(previous.id,dock,ProductionStatus.cancelling,current!.percent,'中断要求中'));return true;}
  /// Request cancellation only for workers with real cancellation support.
  void close(){if(_closed)return;_closed=true;for(final dock in _cancel.keys.toList()){try{cancel(dock);}catch(_){/* Worker still owns cleanup. */}}super.dispose();}
}
