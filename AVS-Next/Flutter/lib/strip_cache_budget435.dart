import 'dart:io';

/// Only disposable, known strip files are eligible. Never traverse symlinks,
/// remove asset directories, or modify source media.
Future<int> trimStripCache435(Directory root,{int limitBytes=1024*1024*1024}) async {
 if(limitBytes<0)throw ArgumentError.value(limitBytes);
 if(await FileSystemEntity.type(root.path,followLinks:false)!=FileSystemEntityType.directory)return 0;
 final candidates=<(File,int,DateTime)>[];int total=0;
 final key=RegExp(r'^[0-9a-f]{64}$'),name=RegExp(r'^(frame-[0-9]+\.png|wave-[0-9]+\.bin)$');
 String basename(FileSystemEntity e)=>e.uri.pathSegments.where((s)=>s.isNotEmpty).last;
 await for(final d in root.list(followLinks:false)){
  if(d is! Directory||!key.hasMatch(basename(d)))continue;
  await for(final f in d.list(followLinks:false)){
   if(f is! File||!name.hasMatch(basename(f)))continue;
   try{final stat=await f.stat();if(stat.type!=FileSystemEntityType.file)continue;total+=stat.size;candidates.add((f,stat.size,stat.modified));}on FileSystemException{/* concurrent cache eviction */}
  }
 }
 if(total<=limitBytes)return 0;
 candidates.sort((a,b)=>a.$3.compareTo(b.$3));int removed=0;
 for(final e in candidates){if(total<=limitBytes)break;try{if(await FileSystemEntity.type(e.$1.path,followLinks:false)!=FileSystemEntityType.file)continue;final stat=await e.$1.stat();if(stat.modified!=e.$3||stat.size!=e.$2)continue;await e.$1.delete();total-=e.$2;removed+=e.$2;}on FileSystemException{/* cache is disposable */}}
 return removed;
}
