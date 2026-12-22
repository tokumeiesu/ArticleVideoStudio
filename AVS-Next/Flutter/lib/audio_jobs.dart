import 'dart:isolate';
import 'core.dart';

/// File/codec work uses its own native engine. No GUI engine pointer crosses isolates.
Future<Json> runAudioJob(Json request, {Json? project}) => Isolate.run(() {
  final engine=Core();
  try {
    if(project!=null)engine.call({'op':'load','project':project});
    return engine.call(request);
  } finally {engine.close();}
});
