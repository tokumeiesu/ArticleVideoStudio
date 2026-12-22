import 'dart:io';
import 'dart:typed_data';

/// Write the validated workflow result bytes without another picture encoding.
Future<File> writeComfyPng790(Uint8List bytes,{File? destination,Directory? privateRoot}) async {
  if((destination==null)==(privateRoot==null))throw ArgumentError('Select one PNG destination');
  const signature=[137,80,78,71,13,10,26,10];
  if(bytes.length<33||signature.asMap().entries.any((e)=>bytes[e.key]!=e.value))throw const FormatException('PNG output is invalid');
  final File file;
  if(privateRoot!=null){
    await privateRoot.create(recursive:true);
    final folder=await privateRoot.createTemp('comfy-');
    file=File('${folder.path}${Platform.pathSeparator}image.png');
  }else{
    file=destination!;
    if(!file.path.toLowerCase().endsWith('.png'))throw const FormatException('Select a .png file');
  }
  await file.create(exclusive:true);
  await file.writeAsBytes(bytes,flush:true);
  return file;
}
