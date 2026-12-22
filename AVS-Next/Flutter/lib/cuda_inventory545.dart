import 'dart:convert';

/// Physical CUDA identity and measured dedicated memory, not an admission guarantee.
class CudaDevice545 {
 const CudaDevice545(this.uuid,this.ordinal,this.arch,this.free,this.total);
 final String uuid;final int ordinal,arch,free,total;
 String get label=>'CUDA$ordinal · SM ${arch~/10}.${arch%10}';
 String get memoryLabel=>'${(free/1073741824).toStringAsFixed(2)} / ${(total/1073741824).toStringAsFixed(2)} GiB 空き / 合計';
}
List<CudaDevice545> parseCudaInventory545(String raw){
 if(raw.length>32768)throw const FormatException('GPU一覧の容量上限');
 final data=jsonDecode(raw);if(data is! List||data.isEmpty||data.length>128)throw const FormatException('GPU一覧不正');
 final result=<CudaDevice545>[],ids=<String>{};
 for(final row in data){
  if(row is! Map||row.length!=5)throw const FormatException('GPU情報不正');
  final id=row['uuid'],ordinal=row['ordinal'],arch=row['arch'],free=row['free'],total=row['total'];
  if(id is! String||!RegExp(r'^GPU-[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$').hasMatch(id)||!ids.add(id)||ordinal is! int||ordinal!=result.length||arch is! int||!const [75,80,86,87,89,90,100,101,120,121].contains(arch)||free is! int||total is! int||free<0||total<=0||free>total)throw const FormatException('GPU識別・メモリ情報不正');
  result.add(CudaDevice545(id,ordinal,arch,free,total));
 }
 return List.unmodifiable(result);
}
