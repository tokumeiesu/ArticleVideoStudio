import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import '../media_import.dart' show findMediaFfmpeg;
import 'windows_capture_adapter.dart';
import 'linux_capture_adapter.dart';
import 'macos_capture_adapter.dart';
export 'linux_capture_adapter.dart';
export 'windows_capture_adapter.dart';

/// OS-specific acquisition only; UI, timestamps and lifetime are in live_capture.
/// XWayland cannot provide reliable full-desktop capture, so do not claim it.
bool get nativeSystemDisplay762=>iosSystemDisplayCapture762;
bool get nativeSystemDisplayAudio776=>iosSystemDisplayAudio776;
bool get nativeScopedCapture761=>macScreenCaptureScoped761;
bool get nativeScreenCapture=>Platform.isAndroid||macScreenCaptureAvailable||iosScreenCaptureAvailable||nativeSystemDisplay762;
bool get screenCaptureAvailable=>nativeScreenCapture||Platform.isWindows||waylandHelperAvailable||(Platform.isLinux&&Platform.environment['XDG_SESSION_TYPE']?.toLowerCase()!='wayland'&&(Platform.environment['WAYLAND_DISPLAY']??'').isEmpty&&(Platform.environment['DISPLAY']??'').isNotEmpty);
String get screenCaptureUnavailableReason=>Platform.isIOS?'iOS ReplayKit対応ビルドが必要です。':Platform.isMacOS?'macOS 14以降のScreenCaptureKit対応ビルドが必要です。':Platform.isLinux?'画面共有にはX11またはWaylandヘルパーとOSのポータル環境が必要です。':'このOSの画面共有アダプターは未接続です。';
// Desktop capture acquisition/availability belongs to this OS adapter.
bool get desktopCaptureWindowSupported=>Platform.isWindows||x11WindowCapture;
Future<bool> desktopCaptureWindowValid(CaptureWindow window)async=>Platform.isWindows?captureWindowValid(window):x11CaptureWindowValid(window);
bool get desktopCaptureAudioSupported=>Platform.isWindows||Platform.isLinux;
Future<Process> openDesktopCaptureAudio(CaptureAudioDevice device)async{
  if(Platform.isLinux)return openLinuxCaptureAudio(device);
  if(Platform.isWindows)return openWindowsCaptureAudio(device);
  throw UnsupportedError('このOSの音声デバイス入力は未接続です');
}
const captureVideoOutputArgs=['-an','-sn','-dn','-vf','scale=768:432:force_original_aspect_ratio=decrease,pad=768:432:(ow-iw)/2:(oh-ih)/2','-pix_fmt','rgba','-c:v','rawvideo','-threads:v','1','-f','rawvideo','pipe:1'];
List<String> screenCaptureArgs({required bool windows,required String display})=>[
  '-hide_banner','-loglevel','error','-nostdin','-f',windows?'gdigrab':'x11grab','-framerate','30','-draw_mouse','1','-i',windows?'desktop':display,
  ...captureVideoOutputArgs,
];
Future<Process> openScreenCapture({CaptureWindow? window,String portalMode='monitor',bool waylandCursor=false})async{
  if(!screenCaptureAvailable||nativeScreenCapture)throw UnsupportedError(screenCaptureUnavailableReason);
  if(window!=null){
    if(Platform.isWindows)return openWindowsCaptureWindow(window,captureVideoOutputArgs);
    if(x11WindowCapture)return openX11CaptureWindow(window,captureVideoOutputArgs);
    throw UnsupportedError('この環境ではアプリ画面を取得できません。画面全体には切り替えません。');
  }
  if(Platform.isWindows)return openWindowsNativeCapture941(null);
  if(waylandCapture)return openWaylandCapture(portalMode,includeCursor:waylandCursor);
  final executable=await findMediaFfmpeg();
  return Process.start(executable,screenCaptureArgs(windows:false,display:Platform.environment['DISPLAY']??''),runInShell:false);
}

// Android requests consent on every start. No capture frames are saved to disk.
const _screenChannel=MethodChannel('avs.capture.screen');
Future<void> startNativeScreenCapture(String id,{bool audio=false,String scope='system'})=>Platform.isMacOS||Platform.isIOS?startMacCapture(id,audio:audio,scope:scope):_screenChannel.invokeMethod<void>('start',{'id':id,'audio':audio});
Future<Map<Object?,Object?>> pollNativePlaybackAudio(String id)async=>Platform.isMacOS||Platform.isIOS?await pollMacAudio(id):await _screenChannel.invokeMapMethod<Object?,Object?>('pollAudio',{'id':id})??const {};
Future<Uint8List?> pollNativeScreenCapture(String id)=>Platform.isMacOS||Platform.isIOS?pollMacCapture(id):_screenChannel.invokeMethod<Uint8List>('poll',{'id':id});
Future<void> stopNativeScreenCapture(String id)async{if(Platform.isMacOS||Platform.isIOS){stopMacCapture(id);return;}await _screenChannel.invokeMethod<void>('stop',{'id':id});}
