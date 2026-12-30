import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'package:file_selector/file_selector.dart';
import 'platform/native_library.dart' show windowsShellFilePickerSupported;

/// Windows shell extensions can block the native Flutter platform thread while
/// opening a modal file dialog. Keep that dialog in a separate STA process.
/// No user-provided text is interpolated into the PowerShell source.
Future<List<XFile>> pickFiles590({bool project=false,String? initialDirectory,void Function(void Function())? registerCancel}) async {
  if(!windowsShellFilePickerSupported){
    if(!project)return openFiles(initialDirectory:initialDirectory);
    final file=await openFile(initialDirectory:initialDirectory,acceptedTypeGroups:const [XTypeGroup(label:'AVS Next プロジェクト',extensions:['json'],uniformTypeIdentifiers:['public.json'])]);
    return file==null?[]:[file];
  }
  final system=Platform.environment['SystemRoot']??r'C:\Windows';
  final executable='$system\\System32\\WindowsPowerShell\\v1.0\\powershell.exe';
  final script=r'''
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
$dialog = New-Object System.Windows.Forms.OpenFileDialog
$owner = New-Object System.Windows.Forms.Form
try {
  $owner.TopMost = $true
  $owner.ShowInTaskbar = $false
  $owner.Opacity = 0
  $owner.Show()
  $dialog.CheckFileExists = $true
  $dialog.RestoreDirectory = $true
  if ($env:AVS_PICKER_INITIAL_DIR -and (Test-Path -LiteralPath $env:AVS_PICKER_INITIAL_DIR)) {
    $dialog.InitialDirectory = $env:AVS_PICKER_INITIAL_DIR
  }
''' + (project ? r'''
  $dialog.Multiselect = $false
  $dialog.Filter = 'AVS Next project (*.json)|*.json'
''' : r'''
  $dialog.Multiselect = $true
  $dialog.Filter = 'Supported media|*.png;*.jpg;*.jpeg;*.webp;*.bmp;*.gif;*.wav;*.mp3;*.flac;*.ogg;*.opus;*.m4a;*.aac;*.mp4;*.mov;*.mkv;*.webm;*.avi;*.mid;*.midi;*.svg;*.avsv;*.avsm;*.obj;*.glb;*.gltf;*.txt;*.inp;*.inp2;*.inx|All files (*.*)|*.*'
''') + r'''
  if ($dialog.ShowDialog($owner) -eq [System.Windows.Forms.DialogResult]::OK) {
    foreach ($file in $dialog.FileNames) {
      [Console]::WriteLine([Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($file)))
    }
  }
} finally { $dialog.Dispose(); $owner.Dispose() }
''';
  final encoded=base64Encode([for(final unit in script.codeUnits)...[unit&255,unit>>8]]);
  final process=await Process.start(executable,['-NoLogo','-NoProfile','-NonInteractive','-STA','-EncodedCommand',encoded],environment:initialDirectory==null?null:{'AVS_PICKER_INITIAL_DIR':initialDirectory});
  registerCancel?.call((){process.kill();});
  final output=process.stdout.transform(utf8.decoder).join(),errors=process.stderr.transform(const Utf8Decoder(allowMalformed:true)).join();
  final exit=await process.exitCode;final streams=await Future.wait([output,errors]);
  if(exit!=0)throw StateError('ファイル選択を開けませんでした: ${streams[1]}');
  return [for(final line in const LineSplitter().convert(streams[0]))if(line.trim().isNotEmpty)XFile(utf8.decode(base64Decode(line.trim())))];
}
