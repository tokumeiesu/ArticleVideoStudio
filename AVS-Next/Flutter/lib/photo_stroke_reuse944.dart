
/// A stroke's points are appended, never edited in place. Identity and point
/// count therefore identify exactly the same render request for one source.
class PhotoStrokeReuse944{
  Object? shown,queued;
  int shownCount=0,queuedCount=0;
  void begin(Object stroke,int count){queued=stroke;queuedCount=count;}
  void publish(Object stroke,int count){shown=stroke;shownCount=count;}
  bool ready(Object stroke,int count)=>identical(shown,stroke)&&shownCount==count;
  bool pending(Object stroke,int count)=>identical(queued,stroke)&&queuedCount==count;
  void complete(Object stroke){if(identical(queued,stroke)){queued=null;queuedCount=0;}}
  void reset(){shown=queued=null;shownCount=queuedCount=0;}
}

class PhotoStrokeReadback944<T>{
  Object? _source;
  Future<T>? _readback;
  Future<T> get(Object key,Future<T> Function() read){
    if(identical(_source,key)&&_readback!=null)return _readback!;
    _source=key;
    final pending=read();_readback=pending;
    return pending;
  }
  void clear(){_source=null;_readback=null;}
}
