part of 'mesh_editor.dart';

/// Snapshot of sampled local XY spline paths, not a live reference to another asset.
/// Existing curve_recipe keys are reused; the normal recipe parser and native
/// validation remain authoritative. No source mesh or source settings are changed.
class MeshCurveProfileCapture {
  static List<List<double>> planar(MeshCurveSpec s){
    final path=MeshCurveTube.path(s.controls,s.kind,s.resolution,s.weights,s.radii,s.tilts,s.closed,s.trimStart,s.trimEnd,s.reverse,degree:s.degree,knots:s.knots).points;
    if(path.any((p)=>p[2].abs()>1e-5))throw const FormatException('ローカルXY平面（Z=0）のカーブを使用してください');
    final xy=path.map((p)=>[p[0],p[1]]).toList();
    final edges=s.closed?xy.length:xy.length-1;
    for(var i=0;i<edges;i++){final a=xy[i],b=xy[(i+1)%xy.length];if(math.pow(a[0]-b[0],2)+math.pow(a[1]-b[1],2)<=1e-12)throw const FormatException('断面・テーパー経路に重複点があります');}
    // Remove only forward collinear sample points (e.g. subdivided polyline).
    // No uniform decimation: preserve corners and reject oversize curved paths.
    var changed=true;
    while(changed&&xy.length>(s.closed?3:2)){
      changed=false;
      for(var i=s.closed?0:1;i<(s.closed?xy.length:xy.length-1);i++){
        final a=xy[(i+xy.length-1)%xy.length],b=xy[i],c=xy[(i+1)%xy.length];
        final dx=c[0]-a[0],dy=c[1]-a[1],len=dx*dx+dy*dy;
        if(len<=1e-12)continue;
        final t=((b[0]-a[0])*dx+(b[1]-a[1])*dy)/len;
        if(t>0&&t<1&&MeshCurveTube.cross2(a,c,b).abs()<=1e-10*math.sqrt(len)) {xy.removeAt(i);changed=true;break;}
      }
    }
    return xy;
  }
  static List<List<double>> section(MeshCurveSpec s){
    var xy=planar(s);
    if(s.closed){var area=0.0;for(var i=0;i<xy.length;i++){final a=xy[i],b=xy[(i+1)%xy.length];area+=a[0]*b[1]-a[1]*b[0];}if(area<0)xy=xy.reversed.toList();}
    if(xy.length>24)throw const FormatException('断面は最大24点です。元カーブの解像度を下げてください');
    MeshCurveTube.validateSection(xy,xy.length,open:!s.closed);return xy;
  }
  static Json sectionSettings(List<MeshCurveSpec> splines,MeshCurveSpec target){
    if(splines.isEmpty||splines.length>4||splines.length>1&&splines.any((s)=>!s.closed))throw const FormatException('複数輪郭には閉じたスプライン1～4本が必要です');
    final loops=splines.map(section).toList(),open=!splines.first.closed;
    if(loops.length>1){MeshCurveTube.sectionDepths(loops);if(target.caps&&!target.closed)MeshCurveTube.hierarchyCap(loops);}
    else if(!open&&target.caps&&!target.closed){MeshCurveTube.capTriangles(loops.first);}
    return {'section':loops.first,'sides':loops.first.length,'section_open':open,'hole_scale':0,'section_hierarchy':loops.length>1,'section_holes':loops.length>1?loops.skip(1).toList():null,'caps':!open&&target.caps&&!target.closed};
  }
  static List<List<double>> taper(MeshCurveSpec s,{required bool closedTarget}){
    if(s.closed)throw const FormatException('テーパーには開いたカーブが必要です');
    var xy=planar(s);if(xy.first[0]>xy.last[0])xy=xy.reversed.toList();
    final start=xy.first[0],span=xy.last[0]-start;
    if(span<1e-6)throw const FormatException('テーパーのX方向に長さがありません');
    if(xy.length>16)throw const FormatException('テーパーは最大16点です。元カーブの解像度を下げてください');
    final p=List.generate(xy.length,(i)=>[i==0?0.0:i==xy.length-1?1.0:(xy[i][0]-start)/span,xy[i][1]]);
    MeshCurveTube.validateTaper(p,closedTarget);return p;
  }
}

class _CurveCaptureDialog extends StatefulWidget {
  const _CurveCaptureDialog(this.target,this.sources,{required this.taper});
  final MeshCurveSpec target;
  final List<({String name,Future<MeshDocument> Function() load})> sources;
  final bool taper;
  @override State<_CurveCaptureDialog> createState()=>_CurveCaptureDialogState();
}
class _CurveCaptureDialogState extends State<_CurveCaptureDialog>{
  List<MeshCurveSpec> splines=[];int chosen=0;bool all=false,loading=false;String error='',sourceName='';
  Future<void> load(Future<MeshDocument?> Function() read,String name)async{
    setState((){loading=true;error='';});
    try{final d=await read();if(d==null||!mounted)return;final recipe=d.curveRecipe;if(recipe==null)throw const FormatException('カーブ編集設定が保存されたAVSMが必要です');
      setState((){splines=recipe.splines;chosen=0;all=false;sourceName=name;});
    }catch(e){if(mounted)setState(()=>error='$e');}finally{if(mounted)setState(()=>loading=false);}
  }
  Future<MeshDocument?> readFile()async{
    final file=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'AVSM カーブ素材',extensions:['avsm'],uniformTypeIdentifiers:['public.data'])]);if(file==null)return null;
    if(await file.length()>MeshDocument.maxBytes)throw const FormatException('AVSMが大きすぎます');
    return MeshDocument.parse(jsonDecode(await file.readAsString()));
  }
  @override Widget build(BuildContext context){
    Json? settings;String invalid='';MeshCurveSpec? next;
    if(splines.isNotEmpty){try{settings=widget.taper?{'taper_profile':MeshCurveProfileCapture.taper(splines[chosen],closedTarget:widget.target.closed)}:MeshCurveProfileCapture.sectionSettings(all?splines:[splines[chosen]],widget.target);next=widget.target.edit(settings);}on FormatException catch(e){invalid=e.message;settings=null;}}
    final result=settings,preview=next;
    return AlertDialog(scrollable:true,title:Text(widget.taper?'カーブからテーパー取得':'カーブから断面取得'),content:SizedBox(width:400,child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
      OutlinedButton.icon(onPressed:loading?null:()=>load(readFile,'外部AVSM'),icon:const Icon(Icons.folder_open),label:const Text('AVSMから取得')),
      if(widget.sources.isNotEmpty)DropdownButton<int>(isExpanded:true,hint:const Text('素材プールから取得'),items:[for(var i=0;i<widget.sources.length;i++)DropdownMenuItem(value:i,child:Text(widget.sources[i].name,overflow:TextOverflow.ellipsis))],onChanged:loading?null:(i){if(i!=null)load(widget.sources[i].load,widget.sources[i].name);}),
      if(loading)const LinearProgressIndicator(),if(sourceName.isNotEmpty)Text(sourceName),
      if(splines.isNotEmpty)...[Wrap(spacing:4,children:[for(var i=0;i<splines.length;i++)ChoiceChip(label:Text('スプライン ${i+1}（${splines[i].closed?'閉':'開'}）'),selected:!all&&chosen==i,onSelected:loading?null:(_)=>setState((){chosen=i;all=false;}))]),
        if(!widget.taper&&splines.length>1)SwitchListTile(title:const Text('全閉スプラインを階層断面へ'),value:all,onChanged:loading||splines.any((s)=>!s.closed)?null:(v)=>setState(()=>all=v)),
      ],
      if(preview!=null&&widget.taper)SizedBox(height:120,width:double.infinity,child:CustomPaint(painter:_CurveTaperPainter(preview.taperProfile!,-1,Theme.of(context).colorScheme))),
      if(preview!=null&&!widget.taper)SizedBox(height:160,width:160,child:CustomPaint(painter:_CurveSectionPainter(preview.section!,-1,Theme.of(context).colorScheme,open:preview.sectionOpen,holes:preview.sectionHoles))),
      if(invalid.isNotEmpty||error.isNotEmpty)Text([error,invalid].where((x)=>x.isNotEmpty).join('\n'),style:TextStyle(color:Theme.of(context).colorScheme.error)),
      Text(widget.taper?'Xを0～1の弧長位置、Yを0.1～2の倍率として取得します。':'XY経路を断面座標として取得します。最大24点／輪郭。開断面は端面なし。既存の断面・穴設定を置き換えます。'),
      const Text('ローカル座標のスナップショット。直線上の中間サンプルだけ除去します。元の素材への自動追従はありません。'),
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('取消')),FilledButton(onPressed:loading||result==null||error.isNotEmpty?null:()=>Navigator.pop(context,result),child:const Text('取得'))]);
  }
}
