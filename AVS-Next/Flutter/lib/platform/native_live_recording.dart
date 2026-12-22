import 'dart:typed_data';

/// Shared sink contract. Each packet must be consumed or copied before return.
abstract class NativeLiveRecording {
  set onDetached(void Function()? callback);
  Future<String> open({required String? path,String? streamKey,required int width,required int height,required int fps,required int bitrate,required bool hevc,required String mode,bool hybrid=false});
  Future<void> video(Uint8List bytes,int pts);
  Future<void> audio(Uint8List bytes,int pts);
  Future<void> finish();
  Future<void> abort();
}
