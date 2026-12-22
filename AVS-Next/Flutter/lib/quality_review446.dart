import 'dart:typed_data';
import 'dart:ui' as ui;
import 'core.dart';
import 'gpu_frame.dart';
import 'live_capture.dart' show liveCapturePath;

/// Pixel-level measurements of the final black-background composite.
/// Empty render plans are identified separately by layer count, not darkness.
Json frameMetrics446(Uint8List rgba,int width,int height){
 if(width<1||height<1||rgba.length!=width*height*4)throw const FormatException('映像評価の画素数不正');
 int dark=0,bright=0;double luma=0;
 for(var i=0;i<rgba.length;i+=4){final y=(54*rgba[i]+183*rgba[i+1]+19*rgba[i+2])/256;luma+=y;if(y<16)dark++;if(y>239)bright++;}
 final count=width*height;double pct(int n)=>(1000*n/count).round()/10;
 return {'dark_pct':pct(dark),'bright_pct':pct(bright),'mean_luma':(luma/count*10).round()/10};
}
class ReviewFrame446 {
 const ReviewFrame446(this.metrics,this.png);final Json metrics;final Uint8List? png;
}
class ReviewPair446 {
 const ReviewPair446(this.seconds,this.before,this.after);final double seconds;final ReviewFrame446 before,after;
 Json get data=>{'seconds':seconds,'before':before.metrics,'after':after.metrics};
}
Future<ReviewFrame446> _frame(List<Json> layers,void Function() check)async{
 check();const w=320,h=180;
 if(layers.isEmpty)return ReviewFrame446({...frameMetrics446(Uint8List(w*h*4),w,h),'layers':0},null);
 if(layers.length>32||layers.any((v)=>liveCapturePath(v['path'])||!(v['kind']=='image'||v['kind']=='photo_adjustment'||v['source_time']!=null||(['vector','model3d','scene'].contains(v['kind'])&&v['source_size']!=null))))throw StateError('映像評価に未対応の素材が含まれます。部分描画は評価しません。');
 final spec=GpuFrameSpec.from(layers,const ui.Size(320,180));if(spec==null||spec.liveUpdating)throw StateError('映像評価の描画指定が不正です');
 final result=await reviewGpuFrame446(spec);check();final rgba=result['rgba'] as Uint8List,metrics={...frameMetrics446(rgba,w,h),'layers':layers.length};
 final buffer=await ui.ImmutableBuffer.fromUint8List(rgba);
 try{final descriptor=ui.ImageDescriptor.raw(buffer,width:w,height:h,pixelFormat:ui.PixelFormat.rgba8888);
  try{final codec=await descriptor.instantiateCodec();try{final image=(await codec.getNextFrame()).image;try{final bytes=await image.toByteData(format:ui.ImageByteFormat.png);check();if(bytes==null)throw StateError('評価画像のPNG変換に失敗');return ReviewFrame446(metrics,bytes.buffer.asUint8List(bytes.offsetInBytes,bytes.lengthInBytes));}finally{image.dispose();}}finally{codec.dispose();}}finally{descriptor.dispose();}
 }finally{buffer.dispose();}
}
Future<List<ReviewPair446>> sampleReview446(Json plan,void Function() check,void Function(int) progress)async{
 final rate=plan['rate'],rows=plan['samples'];if(rate is! int||rate<=0||rows is! List||rows.isEmpty||rows.length>6)throw const FormatException('映像評価の時刻指定が不正です');
 return withReviewGpu446(()async{
 final out=<ReviewPair446>[];int previous=-1;
 for(final row in rows){check();if(row is! Map||row['tick'] is! int||(row['tick'] as int)<=previous||row['before'] is! List||row['after'] is! List)throw const FormatException('評価サンプル不正');previous=row['tick'] as int;
  final before=await _frame((row['before'] as List).cast<Json>(),check);progress(10+70*(out.length*2+1)~/(rows.length*2));
  final after=await _frame((row['after'] as List).cast<Json>(),check);out.add(ReviewPair446(previous/rate,before,after));progress(10+70*out.length~/rows.length);
 }
 check();return List<ReviewPair446>.unmodifiable(out);
 });
}

/// Up to two chronological pairs, with stable per-image ordinal IDs rather
/// than fabricated source timestamps. Empty plans need no vision inference.
class ReviewVisionInput459 {
 const ReviewVisionInput459(this.id,this.seconds,this.side,this.png);
 final int id;final double seconds;final String side;final Uint8List png;
}
List<ReviewVisionInput459> reviewVisionInputs459(List<ReviewPair446> pairs){
 final visible=pairs.where((p)=>p.before.png!=null||p.after.png!=null).toList();
 if(visible.isEmpty)throw const FormatException('視覚評価できる描画フレームがありません');
 final selected=[visible.first,if(visible.length>1)visible.last];
 final out=<ReviewVisionInput459>[];
 for(final p in selected){
  if(!p.seconds.isFinite||p.seconds<0)throw const FormatException('視覚評価時刻不正');
  if(p.before.png!=null)out.add(ReviewVisionInput459(out.length,p.seconds,'before',p.before.png!));
  if(p.after.png!=null)out.add(ReviewVisionInput459(out.length,p.seconds,'after',p.after.png!));
 }
 return List.unmodifiable(out);
}
