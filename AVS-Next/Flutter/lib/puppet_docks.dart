import 'avs_language822.dart';
import 'inp2_bc7_preview739.dart';
import 'puppet_node_selection732.dart';
import 'puppet_node_tree731.dart';
import 'puppet_path_edit728.dart';
import 'package:flutter/services.dart';
import 'puppet_path_bake692.dart';
import 'niji_tracking_editor680.dart';
import 'puppet_welding673.dart';
import 'puppet_auto_physics671.dart';
import 'puppet_path_nested671.dart';
import 'puppet_viewport670.dart';
import 'puppet_anim_view643.dart';
import 'puppet_timeline_view642.dart';
import 'puppet_physics639.dart';
import 'puppet_physics637.dart';
import 'puppet_skeleton636.dart';
import 'puppet_kra633.dart';
import 'puppet_skin_batch630.dart';
import 'puppet_ik629.dart';
import 'puppet_skin628.dart';
import 'puppet_skin627.dart';
import 'puppet_bone626.dart';
import 'puppet_bone625.dart';
import 'puppet_bone_refresh681.dart';
import 'puppet_depth_fit682.dart';
import 'puppet_depth_batch623.dart';
import 'puppet_depth_bake622.dart';
import 'puppet_depth_view620.dart';
import 'puppet_depth619.dart';
import 'puppet_compact619.dart';
import 'puppet_contour634.dart';
import 'puppet_optimum635.dart';
import 'puppet_automesh618.dart';
import 'puppet_composite615.dart';
import 'puppet_path614.dart';
import 'puppet_path_physics690.dart';
import 'puppet_grid_edit613.dart';
import 'puppet_edge612.dart';
import 'puppet_mirror612.dart';
import 'puppet_grid_deformer612.dart';
import 'puppet_key_tools611.dart';
import 'puppet_grid611.dart';
import 'dart:io';
import 'puppet_pose606.dart';
import 'puppet_keys609.dart';
import 'puppet_mesh610.dart';
import 'puppet_mesh_topology745.dart';
import 'puppet_mesh_topology746.dart';
import 'puppet_mesh_topology747.dart';
import 'puppet_mesh_topology748.dart';
import 'puppet_topology610.dart';
import 'puppet_hierarchy610.dart';
import 'niji_session607.dart';
import 'dart:async';
import 'dart:isolate';
import 'package:file_selector/file_selector.dart';
import 'dock_transfer.dart';
import 'puppet_tga606.dart';
import 'material_context_menu.dart';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'core.dart';
import 'dock_services.dart';
import 'puppet_document.dart';
import 'workspace_contract.dart' show insideFolder,isFolderNode,resolvePuppetFolder608;

List<Json> puppetFolderModels(List<Json> nodes,List<Json> assets,String? folder){if(folder==null||!nodes.any((n)=>n['id']==folder&&isFolderNode(n)))return [];final byId={for(final a in assets)a['id']:a};return [for(final n in nodes)if(byId[n['asset']]?['kind']=='puppet'&&insideFolder(nodes,n['id'] as String,folder)) {...n,'path':byId[n['asset']]!['path']}];}
Widget buildPuppetCanvas(String _) => const PuppetDock('canvas');
Widget buildPuppetParts(String _) => const PuppetDock('parts');
Widget buildPuppetAttributes(String _) => const PuppetDock('attributes');
Widget buildPuppetMesh(String _) => const PuppetDock('mesh');
Widget buildPuppetParameters(String _) => const PuppetDock('parameters');
Widget buildPuppetAssets(String _) => const PuppetDock('assets');
class PuppetDock extends StatelessWidget {
  const PuppetDock(this.kind,{super.key});final String kind;
  Future<void> choose(BuildContext context,DockServices s) async {final rev=s.snapshot['revision'];final id=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.9da686fa5b4073e2')),content:SizedBox(width:320,child:ListView(shrinkWrap:true,children:[for(final n in s.items('nodes').where(isFolderNode))ListTile(leading:const Icon(Icons.folder_outlined),title:Text('${n['name']}'),onTap:()=>Navigator.pop(ctx,n['id'] as String))])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e')))]));if(!context.mounted||id==null)return;final current=DockServices.of(context);if(current.snapshot['revision']==rev)current.changeFolderFocus('puppet',id);}
  Future<void> commit(BuildContext context,DockServices s,Json model,String folder,PuppetDocument doc)async{try{await s.puppet!.save(doc.encode(),model['id'] as String,folder,s.snapshot['revision'] as int,model['path'] as String);}catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}}
  Future<void> editPart(BuildContext context,DockServices s,Json model,String folder,PuppetDocument doc,PuppetPart part)async{final name=TextEditingController(text:part.name),z=TextEditingController(text:'${part.raw['zsort']??0}');var opacity=((part.raw['opacity'] as num?)??1).toDouble().clamp(0,1).toDouble();var visible=part.visible;try{final next=await showDialog<PuppetDocument>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setLocal)=>AlertDialog(title: Text(avsMessage822(context,'gui.4e8e13d49ea3c345')),content:Column(mainAxisSize:MainAxisSize.min,children:[TextField(controller:name,decoration: InputDecoration(labelText:avsMessage822(context,'gui.d896e617f5cd669e'))),TextField(controller:z,keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true),decoration: InputDecoration(labelText:avsMessage822(context,'gui.7c92124fc3a2c201'))),Slider(value:opacity,onChanged:(v)=>setLocal(()=>opacity=v)),SwitchListTile(title: Text(avsMessage822(context,'gui.92b0b1833a5bb8af')),value:visible,onChanged:(v)=>setLocal(()=>visible=v))]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:(){final zz=double.tryParse(z.text);if(name.text.trim().isEmpty||name.text.length>160||zz==null||!zz.isFinite||zz.abs()>1e9)return;Navigator.pop(ctx,doc.changed(part.index,(raw){raw['name']=name.text.trim();raw['zsort']=zz;raw['opacity']=opacity;raw['enabled']=visible;raw.remove('avs_visible');}));},child: Text(avsMessage822(context,'gui.27c55bf4ef6632d4')))])));if(context.mounted&&next!=null)await commit(context,s,model,folder,next);}finally{name.dispose();z.dispose();}}
  @override Widget build(BuildContext context){final s=DockServices.of(context),b=s.puppet;final folder=s.folderFocus('puppet');final root=s.transfers.node(folder);if(b==null)return  Text(avsMessage822(context,'gui.05f54cf3bb07c19f'));final models=puppetFolderModels(s.items('nodes'),s.items('assets'),folder);final selection=(s.snapshot['selection'] as List?)??[];final model=models.isEmpty?null:models.firstWhere((n)=>selection.contains(n['id']),orElse:()=>models.first);
    final heading=Row(children:[IconButton(tooltip:avsMessage822(context,'gui.9da686fa5b4073e2'),onPressed:()=>choose(context,s),icon:const Icon(Icons.folder_open_outlined)),Expanded(child:Text('${root?['name']??avsMessage822(context,'gui.083dc248f9be9f2d')}',overflow:TextOverflow.ellipsis))]);
    if(kind=='assets')return Column(children:[heading,if(folder!=null)DragTarget<Object>(onWillAcceptWithDetails:(d)=>s.writable&&s.transfers.hierarchyDropCommand(d.data,folder,s.snapshot['tick'] as int)!=null,onAcceptWithDetails:(d){final cmd=s.transfers.hierarchyDropCommand(d.data,folder,s.snapshot['tick'] as int);if(cmd!=null)s.command(cmd);},builder:(ctx,a,r)=> Padding(padding:EdgeInsets.all(8),child:Text(avsMessage822(context,'gui.c32900933ed1c7ab')))),Expanded(child:ListView(children:[for(final n in models)placementContextTarget(context,n['id'] as String,ListTile(selected:model?['id']==n['id'],title:Text('${n['name']}'),leading:const Icon(Icons.person_outline),onTap:()=>s.select(n['id'] as String,false))),if(models.isEmpty) Text(avsMessage822(context,'gui.5c8ef9d2dea29220'))]))]);
    if(folder==null||model==null)return Column(children:[heading, Expanded(child:Center(child:Text(avsMessage822(context,'gui.9998af105402d18b'))))]);
    final path=model['path'] as String,editable=s.writable&&!s.playing&&s.transfers.editable(model['id'] as String);
    return Column(children:[heading,DropdownButton<String>(isExpanded:true,value:model['id'] as String,items:[for(final n in models)DropdownMenuItem(value:n['id'] as String,child:Text('${n['name']}',overflow:TextOverflow.ellipsis))],onChanged:(id){if(id!=null)s.select(id,false);}),Expanded(child:FutureBuilder<PuppetDocument>(key:ValueKey(path),future:b.controls.load(path),builder:(ctx,snap){if(snap.hasError)return Center(child:Text('${snap.error}'));if(!snap.hasData)return const Center(child:CircularProgressIndicator());final doc=snap.data!;return ListenableBuilder(listenable:b.controls,builder:(ctx,_){final part=doc.parts[b.controls.part.clamp(0,doc.parts.length-1).toInt()];switch(kind){
      case 'parts':return ListView(children:[for(final p in doc.parts)ListTile(dense:true,contentPadding:EdgeInsets.only(left:math.min(p.depth,8)*12.0),selected:p.index==part.index,leading:Icon(p.mesh==null?Icons.account_tree_outlined:Icons.grid_on),title:Text(p.name,overflow:TextOverflow.ellipsis),trailing:Icon(p.opacity>0?Icons.visibility_outlined:Icons.visibility_off_outlined),onTap:()=>b.controls.selectPart(p.index))]);
      case 'attributes':return ListView(children:[ListTile(title:Text(part.name),subtitle:Text('${part.raw['type']??''} / #${part.index}')),ListTile(title: Text(avsMessage822(context,'gui.0a6943450455cb86')),subtitle:Text('${part.raw['opacity']??1}')),ListTile(title: Text(avsMessage822(context,'gui.7c92124fc3a2c201')),subtitle:Text('${part.raw['zsort']??0}')),ListTile(title: Text(avsMessage822(context,'gui.92b0b1833a5bb8af')),subtitle:Text(part.visible?'ON':'OFF')),FilledButton.tonal(onPressed:editable?()=>editPart(context,s,model,folder,doc,part):null,child: Text(avsMessage822(context,'gui.d5feb0bcf4267bb9')))]);
      case 'parameters':return ListView(children:[for(final p in doc.parameters)ListTile(dense:true,title:Text('${p['name']??'Parameter'}'),subtitle:Text(avsFormat822(context,'format.22b14cbf1a02b2ae',{'v1': (p['min']).toString(), 'v2': (p['max']).toString(), 'v3': (p['defaults']).toString(), 'v4': (p['is_vec2'] == true ? 'XY' : '1D').toString()}))),if(doc.parameters.isEmpty) Text(avsMessage822(context,'gui.be4157143cbd46bd')), Text(avsMessage822(context,'gui.afa570f29dc471f4'))]);
      case 'mesh':return Column(children:[Expanded(child:CustomPaint(painter:_PuppetWirePainter(doc,part.index,true,Theme.of(ctx).colorScheme.primary),child:const SizedBox.expand())),Text(avsFormat822(context,'format.de2d2b9648f8fa08',{'v1': (part.name).toString(), 'v2': (part.vertices.length ~/ 2).toString(), 'v3': (part.indices.length ~/ 3).toString()})),FilledButton.tonal(onPressed:editable&&doc.canSubdivide(part.index)?()async{try{await commit(context,s,model,folder,doc.subdivide(part.index));}catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}}:null,child: Text(avsMessage822(context,'gui.14e2e12416c7ce8f'))), Text(avsMessage822(context,'gui.8ed03ddc4b580291'))]);
      default:return Column(children:[Expanded(child:PuppetTextureCanvas(key:ValueKey(path),doc:doc,selected:part.index)), Text(avsMessage822(context,'gui.4a3aff1d95868ea8'))]);
    }});}))]);
  }
}
class _PuppetWirePainter extends CustomPainter {
  _PuppetWirePainter(this.doc,this.selected,this.only,this.color,{this.textures=const {},this.frameDoc,this.strict=false,this.exclude});final int? exclude;final PuppetDocument? frameDoc;final bool strict;final PuppetDocument doc;final int selected;final bool only;final Color color;final Map<int,ui.Image> textures;
  @override void paint(Canvas c,Size size){
    final parts=doc.parts.where((p)=>p.mesh!=null&&p.index!=exclude&&(only?p.index==selected:p.opacity>0)).toList()..sort((a,b){final z=a.z.compareTo(b.z);return z==0?a.index.compareTo(b.index):z;});
    final restDoc=frameDoc??doc;
    final selectedRig=!strict&&!only&&PuppetBone625.validIndex(restDoc,selected)&&PuppetBone625.types.contains(restDoc.parts[selected].raw['type'])?PuppetBone625.rigOf(restDoc,selected):null;
    if(size.isEmpty||(parts.isEmpty&&selectedRig==null))return;
    final points=[for(final p in (frameDoc==null?parts:frameDoc!.parts.where((p)=>p.mesh!=null)))...p.worldVertices];if(points.isEmpty){if(selectedRig==null)return;points.addAll([-180.0,-300.0,180.0,300.0]);}
    double x0=points[0],x1=x0,y0=points[1],y1=y0;for(var i=0;i<points.length;i+=2){x0=math.min(x0,points[i]);x1=math.max(x1,points[i]);y0=math.min(y0,points[i+1]);y1=math.max(y1,points[i+1]);}
    final scale=math.min(math.max(1.0,size.width-20)/math.max(1e-9,x1-x0),math.max(1.0,size.height-20)/math.max(1e-9,y1-y0));
    Offset project(double x,double y)=>Offset((x-(x0+x1)/2)*scale+size.width/2,(y-(y0+y1)/2)*scale+size.height/2);
    final bounds=Offset.zero&size;
    // Blend against the transparent model, not the editor background or other docks.
    final isolate=!only&&parts.any((p)=>PuppetComposite615.blendId(p.raw)!=0);
    c.save();c.clipRect(bounds);if(isolate)c.saveLayer(bounds,Paint());
    final wires=<PuppetPart>[];
    try{
      try{for(final p in parts){
        if(p.raw['type']=='Mask'&&p.index!=selected)continue;
        final drawn=!only&&PuppetComposite615.draw(c,bounds,doc,p,textures,project);
        if(!strict&&(!drawn||p.index==selected))wires.add(p);
      }}finally{if(isolate)c.restore();}
      // Editor overlays must never enter the blend destination.
      for(final p in wires){final xy=p.worldVertices,idx=p.indices;Offset pt(int i)=>project(xy[2*i],xy[2*i+1]);
        final paint=Paint()..color=color.withValues(alpha:p.index==selected?1:.35)..style=PaintingStyle.stroke..strokeWidth=p.index==selected?1.4:.7;
        for(var i=0;i<idx.length;i+=3){final a=pt(idx[i]),b=pt(idx[i+1]),d=pt(idx[i+2]);c.drawPath(Path()..moveTo(a.dx,a.dy)..lineTo(b.dx,b.dy)..lineTo(d.dx,d.dy)..close(),paint);}
      }
      // Layout-mode rest skeleton, never drawn into recorded/live output.
      if(selectedRig!=null){final rig=restDoc.parts[selectedRig],m=rig.matrix;Offset point(List<double> v)=>project(m[0]*v[0]+m[2]*v[1]+m[4],m[1]*v[0]+m[3]*v[1]+m[5]);
        for(final bone in PuppetBone625.bones(restDoc,selectedRig)){try{final a=point(PuppetBone625.head(bone)),b=point(PuppetBone625.tail(bone)),active=bone.index==selected,paint=Paint()..color=(active?Colors.orange:color)..strokeWidth=(active?2.5:1.5);c.drawLine(a,b,paint);c.drawCircle(a,active?4:3,paint);c.drawCircle(b,active?4:2,paint);}catch(_){/* malformed rest data stays preserved, Inspector reports it */}}
      }
    }finally{c.restore();}
  }
  @override bool shouldRepaint(covariant _PuppetWirePainter old)=>old.doc!=doc||old.selected!=selected||old.only!=only||old.color!=color||old.textures!=textures||old.frameDoc!=frameDoc||old.exclude!=exclude||old.strict!=strict;
}

/// The same textured triangle renderer used by the modeling viewport.
void paintPuppetLive607(Canvas canvas,Size size,PuppetDocument posed,PuppetDocument framing,Map<int,ui.Image> images){
  _PuppetWirePainter(posed,-1,false,Colors.transparent,textures:images,frameDoc:framing,strict:true).paint(canvas,size);
}

/// Viewport triangle hit test using the painter's fixed model frame. Transparent
/// texture pixels are not sampled; z-order follows the rendered mesh order.
int? hitPuppetPart608(PuppetDocument doc,PuppetDocument frame,Size size,Offset point){
  final points=[for(final p in frame.parts.where((p)=>p.mesh!=null))...p.worldVertices];if(points.isEmpty||size.isEmpty)return null;
  double x0=points[0],x1=x0,y0=points[1],y1=y0;
  for(var i=0;i<points.length;i+=2){x0=math.min(x0,points[i]);x1=math.max(x1,points[i]);y0=math.min(y0,points[i+1]);y1=math.max(y1,points[i+1]);}
  final scale=math.min(math.max(1.0,size.width-20)/math.max(1e-9,x1-x0),math.max(1.0,size.height-20)/math.max(1e-9,y1-y0));
  final world=Offset((point.dx-size.width/2)/scale+(x0+x1)/2,(point.dy-size.height/2)/scale+(y0+y1)/2);
  double cross(Offset a,Offset b,Offset p)=>(b.dx-a.dx)*(p.dy-a.dy)-(b.dy-a.dy)*(p.dx-a.dx);
  final parts=doc.parts.where((p)=>p.mesh!=null&&p.opacity>0&&p.raw['type']!='Mask').toList()..sort((a,b){final z=a.z.compareTo(b.z);return z==0?a.index.compareTo(b.index):z;});
  for(final p in parts.reversed){final xy=p.worldVertices,idx=p.indices;Offset pt(int i)=>Offset(xy[2*i],xy[2*i+1]);
    for(var i=0;i<idx.length;i+=3){final a=pt(idx[i]),b=pt(idx[i+1]),c=pt(idx[i+2]);if(cross(a,b,c).abs()<1e-9)continue;final u=cross(a,b,world),v=cross(b,c,world),w=cross(c,a,world);if((u>=0&&v>=0&&w>=0)||(u<=0&&v<=0&&w<=0))return p.index;}}
  return null;
}

/// Decode only used textures, with the same dimensional and total budget as
/// the legacy decoder. Remaining unsupported masks/blend modes stay wireframe, not fake
/// normal compositing. Model painting never owns a second editing project.
class PuppetTextureCanvas extends StatefulWidget {
  const PuppetTextureCanvas({super.key,required this.doc,required this.selected,this.framing,this.onSelectPart,this.meshBuilder});final PuppetDocument doc;final int selected;final PuppetDocument? framing;final ValueChanged<int>? onSelectPart;final Widget Function(Map<int,ui.Image>)? meshBuilder;
  @override State<PuppetTextureCanvas> createState()=>_PuppetTextureCanvasState();
}
class _PuppetTextureCanvasState extends State<PuppetTextureCanvas>{
  Map<int,ui.Image> images={};String? warning;bool loading=true;int generation=0;
  @override void initState(){super.initState();_load();}
  @override void didUpdateWidget(covariant PuppetTextureCanvas old){super.didUpdateWidget(old);if(!identical(old.doc.textures,widget.doc.textures))_load();}
  Future<void> _load()async{final ticket=++generation,doc=widget.doc;final next=<int,ui.Image>{};var budget=0;String? message;loading=true;try{for(final index in doc.parts.where((p)=>p.mesh!=null&&p.raw['type']!='Mask').map((p)=>p.textureIndex).toSet()){
    if(index<0||index>=doc.textures.length)continue;if(doc.textureFormats[index]==2){try{final bytes=doc.textures[index];final decoded=await Isolate.run(()=>Inp2Bc7Preview739.decodeForIsolate(bytes));final w=decoded[0] as int,h=decoded[1] as int,rgba=decoded[2] as Uint8List;budget+=w*h*4;if(w<1||h<1||w>4096||h>4096||budget>128*1024*1024)throw const FormatException('テクスチャ容量制限');final done=Completer<ui.Image>();ui.decodeImageFromPixels(rgba,w,h,ui.PixelFormat.rgba8888,done.complete);next[index]=await done.future;}catch(e){message='BC7: $e';}if(!mounted||ticket!=generation)break;continue;}if(doc.textureFormats[index]!=0&&doc.textureFormats[index]!=1){message='未対応テクスチャ形式を保持しました';continue;}if(doc.textureFormats[index]==1){try{final bytes=doc.textures[index];final (w,h)=PuppetTga606.dimensions(bytes);budget+=w*h*4;if(budget>128*1024*1024)throw const FormatException('テクスチャ容量制限');final decoded=await Isolate.run(()=>PuppetTga606.decode(bytes));final done=Completer<ui.Image>();ui.decodeImageFromPixels(decoded.rgba,w,h,ui.PixelFormat.rgba8888,done.complete);next[index]=await done.future;}catch(e){message='TGA: $e';}if(!mounted||ticket!=generation)break;continue;}
    final buffer=await ui.ImmutableBuffer.fromUint8List(doc.textures[index]);ui.ImageDescriptor? descriptor;ui.Codec? codec;try{descriptor=await ui.ImageDescriptor.encoded(buffer);final w=descriptor.width,h=descriptor.height;budget+=w*h*4;if(w<1||h<1||w>4096||h>4096||budget>128*1024*1024)throw const FormatException('テクスチャ容量制限');codec=await descriptor.instantiateCodec();final frame=await codec.getNextFrame();next[index]=frame.image;}catch(e){message='一部のテクスチャを表示できません: $e';}finally{codec?.dispose();descriptor?.dispose();buffer.dispose();}if(!mounted||ticket!=generation)break;
  }}catch(e){message='$e';}if(!mounted||ticket!=generation){for(final i in next.values){i.dispose();}return;}final old=images;setState((){images=next;warning=message;loading=false;});for(final i in old.values){i.dispose();}}
  @override void dispose(){generation++;for(final i in images.values){i.dispose();}super.dispose();}
  @override Widget build(BuildContext context){if(widget.meshBuilder!=null)return Column(children:[Expanded(child:widget.meshBuilder!(images)),if(loading)const LinearProgressIndicator(),if(warning!=null)Text(warning!)]);final doc=widget.doc;final partial=doc.parts.any((p)=>p.mesh!=null&&p.raw['type']!='Mask'&&PuppetComposite615.issue(doc,p,images:images)!=null);return Column(children:[Expanded(child:LayoutBuilder(builder:(ctx,c)=>GestureDetector(behavior:HitTestBehavior.opaque,onTapUp:widget.onSelectPart==null?null:(d){final index=hitPuppetPart608(doc,widget.framing??doc,Size(c.maxWidth,c.maxHeight),d.localPosition);if(index!=null)widget.onSelectPart!(index);},child:CustomPaint(painter:_PuppetWirePainter(doc,widget.selected,false,Theme.of(context).colorScheme.primary,textures:images,frameDoc:widget.framing),child:const SizedBox.expand())))),if(loading)const LinearProgressIndicator(),if(warning!=null)Text(warning!),if(!loading&&partial) Text(avsMessage822(context,'gui.c2d64d59d381a1d2'))]);}
}

/// Physics preview owns its clock only while the model test canvas is mounted.
class _PuppetPhysicsCanvas638 extends StatefulWidget {
  const _PuppetPhysicsCanvas638({super.key,required this.doc,required this.base});
  final PuppetDocument doc;final Map<int,(double,double)> base;
  @override State<_PuppetPhysicsCanvas638> createState()=>_PuppetPhysicsCanvas638State();
}
class _PuppetPhysicsCanvas638State extends State<_PuppetPhysicsCanvas638>{
  late PuppetPhysicsSession639 session;late PuppetPose606 sample;
  final clock=Stopwatch();Timer? timer;bool paused=false;String? failure;
  void initialize(){session=PuppetPhysicsSession639(widget.doc);sample=PuppetPose606.evaluate(widget.doc,widget.base);failure=null;try{sample=session.step(widget.base,0);}catch(e){failure='$e';}clock..reset()..start();}
  @override void initState(){super.initState();initialize();timer=Timer.periodic(const Duration(milliseconds:33),(_){final dt=clock.elapsedMicroseconds/1e6;clock.reset();if(!mounted||paused||failure!=null||session.activeCount==0)return;advance(dt);});}
  @override void didUpdateWidget(covariant _PuppetPhysicsCanvas638 old){super.didUpdateWidget(old);if(!identical(old.doc,widget.doc)){initialize();}else if((paused||session.activeCount==0)&&!session.rolledBack730){sample=session.currentPose690(widget.base);}}
  void advance(double dt){try{setState((){final candidate=session.step(widget.base,dt);if(!session.rolledBack730)sample=candidate;});}catch(e){setState(()=>failure='$e');}}
  void reset(){setState((){session.reset();failure=null;try{sample=session.step(widget.base,0);}catch(e){failure='$e';}clock.reset();});}
  @override void dispose(){timer?.cancel();clock.stop();super.dispose();}
  @override Widget build(BuildContext context){final issues=[...session.issues,...session.runtimeIssues,if(failure!=null)failure!];return Column(children:[Row(children:[Expanded(child:Text('Physics / ${session.outputs.length} parameter + ${session.pathCount690} Path / ${session.layerCount} stages',style:const TextStyle(fontSize:11))),IconButton(tooltip:paused?avsMessage822(context,'gui.805ec87351fd2281'):avsMessage822(context,'gui.df610116fec7604a'),onPressed:session.activeCount==0?null:()=>setState(()=>paused=!paused),icon:Icon(paused?Icons.play_arrow:Icons.pause,size:16)),IconButton(tooltip:avsMessage822(context,'gui.e3ffd774ae4e3961'),onPressed:reset,icon:const Icon(Icons.refresh,size:16))]),if(issues.isNotEmpty)Tooltip(message:issues.join('\n'),child:Text(avsFormat822(context,'format.1cc87b9acb64725a',{'v1': (issues.first).toString(), 'v2': (issues.length > 1 ? ' (+${issues.length - 1})' : '').toString()}),maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:10))),if(sample.unsupported>0)Text(avsFormat822(context,'format.2abb68d4232914b2',{'v1': (sample.unsupported).toString()}),style:const TextStyle(fontSize:10)),Expanded(child:PuppetTextureCanvas(doc:sample.document,framing:widget.doc,selected:-1))]);}
}

/// Interactive single-driver test. The drag surface is a synthetic anchor,
/// not a change to the actual model transform or its saved parameter keys.
class _PuppetPhysicsTest637 extends StatefulWidget {
  const _PuppetPhysicsTest637({required this.doc,required this.driver,required this.parameter,required this.base});
  final PuppetDocument doc;final int driver,parameter;final Map<int,(double,double)> base;
  @override State<_PuppetPhysicsTest637> createState()=>_PuppetPhysicsTest637State();
}
class _PuppetPhysicsTest637State extends State<_PuppetPhysicsTest637>{
  late final PuppetPhysics637 spec;late final PuppetPhysicsMotion637 motion;late PuppetPose606 sample;
  final clock=Stopwatch();Timer? timer;int last=0;double x=0,y=0;String? error;bool paused=false;
  @override void initState(){super.initState();spec=PuppetPhysics637.read(widget.doc.parts[widget.driver]);motion=PuppetPhysicsMotion637(spec,PuppetPhysics637.acceleration(widget.doc,spec));sample=PuppetPose606.evaluate(widget.doc,widget.base);updateSample();clock.start();timer=Timer.periodic(const Duration(milliseconds:33),tick);}
  void updateSample(){sample=PuppetPose606.evaluate(widget.doc,PuppetPhysics637.driven(widget.doc,widget.parameter,widget.base,motion.output));}
  void tick(Timer _){if(!mounted)return;final now=clock.elapsedMicroseconds,dt=(now-last)/1e6;last=now;if(paused)return;setState((){try{motion.step(dt,x,y);updateSample();}catch(e){error='$e';paused=true;}});}
  void reset(){setState((){motion.reset();x=0;y=0;error=null;paused=false;last=clock.elapsedMicroseconds;try{updateSample();}catch(e){error='$e';paused=true;}});}
  @override void dispose(){timer?.cancel();clock.stop();super.dispose();}
  @override Widget build(BuildContext context){
    final size=MediaQuery.sizeOf(context),output=motion.output;
    return Dialog(child:SizedBox(width:math.min(680.0,math.max(220.0,size.width-70)),height:math.min(550.0,math.max(240.0,size.height-80)),child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Row(children:[const Expanded(child:Text('SimplePhysics / Test',style:TextStyle(fontWeight:FontWeight.bold))),IconButton(tooltip:paused?avsMessage822(context,'gui.626982b4d2a6028b'):avsMessage822(context,'gui.72ba4103725f31b0'),onPressed:error!=null?null:()=>setState(()=>paused=!paused),icon:Icon(paused?Icons.play_arrow:Icons.pause)),IconButton(tooltip:avsMessage822(context,'gui.c6fcc13426833034'),onPressed:reset,icon:const Icon(Icons.refresh)),IconButton(tooltip:avsMessage822(context,'gui.603bc62f3f34e958'),onPressed:()=>Navigator.pop(context),icon:const Icon(Icons.close))]),
      Text('${widget.doc.parameters[widget.parameter]['name']} / ${spec.model} / ${spec.mapping}',style:const TextStyle(fontSize:11)),
      Expanded(child:PuppetTextureCanvas(doc:sample.document,framing:widget.doc,selected:-1)),
      if(sample.unsupported>0)Text(avsFormat822(context,'format.8e1e6bc6dc0b25ec',{'v1': (sample.unsupported).toString()}),style:const TextStyle(fontSize:11)),
      if(error!=null)Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error,fontSize:11)),
      SizedBox(height:100,child:LayoutBuilder(builder:(ctx,c){final center=Offset(c.maxWidth/2,20),scale=math.min(c.maxWidth/5,60.0)/spec.length;void move(Offset p){if(error!=null)return;setState((){x=((p.dx-center.dx)/scale).clamp(-2*spec.length,2*spec.length).toDouble();y=((p.dy-center.dy)/scale).clamp(-spec.length,spec.length).toDouble();});}return GestureDetector(behavior:HitTestBehavior.opaque,onPanStart:(d)=>move(d.localPosition),onPanUpdate:(d)=>move(d.localPosition),onTapDown:(d)=>move(d.localPosition),child:ClipRect(child:CustomPaint(painter:_PuppetPhysicsPainter637(center,scale,motion.ax,motion.ay,motion.bx,motion.by,Theme.of(ctx).colorScheme.primary),child:const SizedBox.expand())));})),
      Text(avsFormat822(context,'format.02a69fa2536c4258',{'v1': (output.$1.toStringAsFixed(3)).toString(), 'v2': (output.$2.toStringAsFixed(3)).toString()}),style:const TextStyle(fontSize:11)),
       Text(avsMessage822(context,'gui.29d6e7e1e6621dba'),style:TextStyle(fontSize:10)),
    ]))));
  }
}
class _PuppetPhysicsPainter637 extends CustomPainter{
  const _PuppetPhysicsPainter637(this.center,this.scale,this.ax,this.ay,this.bx,this.by,this.color);
  final Offset center;final double scale,ax,ay,bx,by;final Color color;
  @override void paint(Canvas c,Size size){final a=center+Offset(ax,ay)*scale,b=center+Offset(bx,by)*scale,p=Paint()..color=color..strokeWidth=2;c.drawLine(a,b,p);c.drawCircle(a,5,p);c.drawCircle(b,7,p);}
  @override bool shouldRepaint(covariant _PuppetPhysicsPainter637 old)=>old.center!=center||old.scale!=scale||old.ax!=ax||old.ay!=ay||old.bx!=bx||old.by!=by||old.color!=color;
}

Widget buildPuppetModeling606(String _) => const PuppetModeling606();

/// All Creator-style panels belong to this single shared dock. Project data
/// and edits stay on the existing Rust placement transaction path.
class PuppetModeling606 extends StatefulWidget {
  const PuppetModeling606({super.key});
  @override State<PuppetModeling606> createState()=>_PuppetModeling606State();
}
class _PuppetModeling606State extends State<PuppetModeling606>{
  final collapsed=<int>{};final pose=<int,(double,double)>{};final transform=TransformationController();final viewport674=GlobalKey();
  String? lastPath;Object? armed609;(PuppetDocument,int,Set<int>)? meshPick729;bool meshPan609=false,depthMode620=false,boneRefreshing681=false;int page=0;bool timeline642=false;bool meshMode=false,testing=false,saving=false,resourcesVisible=true,inspectorOpen=false;String query='';bool reverseNodes731=false,followNodes731=false;final nodeFilter731=TextEditingController();final nodeSelection732=PuppetNodeSelection732();bool touchMulti732=false;double resourceWidth=285;double parameterFraction671=.44;
  final helper=const PuppetDock('canvas');
  @override void dispose(){nodeFilter731.dispose();transform.dispose();super.dispose();}
  Widget panel(String title,Widget child,{Widget? action})=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Container(color:Theme.of(context).colorScheme.surfaceContainerHighest,padding:const EdgeInsets.symmetric(horizontal:6,vertical:3),child:Row(children:[Expanded(child:Text(avsText822(context,title),style:const TextStyle(fontSize:12,fontWeight:FontWeight.w600))),if(action!=null)action])),Expanded(child:child)]);
  Widget tool(String name,IconData icon,VoidCallback? action,{bool selected=false})=>IconButton(tooltip:avsText822(context,name),visualDensity:VisualDensity.compact,iconSize:16,padding:EdgeInsets.zero,constraints:const BoxConstraints.tightFor(width:30,height:30),isSelected:selected,onPressed:action,icon:Icon(icon));
  Future<bool> save(DockServices s,Json model,String folder,PuppetDocument doc)async{if(saving)return false;setState(()=>saving=true);try{await s.puppet!.save(doc.encode(),model['id'] as String,folder,s.snapshot['revision'] as int,model['path'] as String);return true;}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));return false;}finally{if(mounted)setState(()=>saving=false);}}
  Future<void> export(PuppetDocument doc,String path)async{try{final lower=path.toLowerCase(),ext=lower.endsWith('.inx')?'inx':lower.endsWith('.inp2')?'inp2':'inp';final location=await getSaveLocation(suggestedName:'model.$ext',acceptedTypeGroups:[XTypeGroup(label:'Inochi2D',extensions:[ext])]);if(location==null)return;await XFile.fromData(doc.encode(),name:'model.$ext').saveTo(location.path);}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}}
  Json? imageDrop(DockServices s,Object data){if(data is! PoolAssetDrag||!data.validIn(s.snapshot))return null;for(final a in s.items('assets')){if(a['id']==data.id&&a['kind']=='image')return a;}return null;}
  Future<void> newModel(DockServices s,String folder)async{if(saving||s.puppet?.create==null)return;setState(()=>saving=true);try{await s.puppet!.create!(PuppetDocument.empty('Puppet').encode(),'Puppet',folder,s.snapshot['revision'] as int);}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}finally{if(mounted)setState(()=>saving=false);}}
  Future<void> importPsd617(DockServices s,String folder)async{
    final importer=s.puppet?.importPsd617;if(saving||importer==null)return;final revision=s.snapshot['revision'] as int;
    setState(()=>saving=true);try{final file=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'Photoshop PSD (RGB8)',extensions:['psd'],uniformTypeIdentifiers:['com.adobe.photoshop-image'])]);if(file==null||!mounted)return;
      final accepted=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.af6b42b053b8e1ec')),content: Text(avsMessage822(context,'gui.4de90aca4804aad1')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.73e7a319fefa9a32')))]));
      if(accepted==true&&mounted)await importer(file,folder,revision);
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}finally{if(mounted)setState(()=>saving=false);}
  }
  Future<void> importKra633(DockServices s,String folder)async{
    if(saving||s.puppet?.create==null)return;final revision=s.snapshot['revision'] as int,at=s.snapshot['tick'];
    setState(()=>saving=true);try{
      final file=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'Krita KRA (RGBA8)',extensions:['kra'])]);if(file==null||!mounted)return;
      final accepted=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.056ee91ce7544251')),content: Text(avsMessage822(context,'gui.cdbf53db9736e257')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.73e7a319fefa9a32')))]));
      if(accepted!=true||!mounted)return;if(await file.length()>PuppetKra633.maxFile)throw const FormatException('KRAは128 MiB以下です');
      final bytes=await file.readAsBytes(),name=file.name.replaceFirst(RegExp(r'\.kra$',caseSensitive:false),'');
      final converted=await Isolate.run(()=>PuppetKra633.convert(bytes,name));
      if(!mounted)return;final current=DockServices.of(context);
      if(current.snapshot['revision']!=revision||current.snapshot['tick']!=at||!current.writable||current.playing||!current.transfers.editable(folder)||current.puppet?.create==null)throw StateError('2D作成対象が変更されました');
      await current.puppet!.create!(converted,name,folder,revision);
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}finally{if(mounted)setState(()=>saving=false);}
  }
  Future<void> skeleton636(DockServices s,Json model,String folder,PuppetDocument doc,int part,int count)async{
    if(saving||!PuppetSkeleton636.allowed(doc,part))return;
    final index=doc.parts[part].textureIndex,rev=s.snapshot['revision'] as int;
    if(index<0||index>=doc.textureCount||doc.textureFormats[index]!=0){ScaffoldMessenger.of(context).showSnackBar( SnackBar(content:Text(avsMessage822(context,'gui.4c2cff45cb5479fa'))));return;}
    setState(()=>saving=true);ui.ImmutableBuffer? buffer;ui.ImageDescriptor? descriptor;ui.Codec? codec;ui.Image? image;
    try{
      final refine=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Skeleton → PathDeformer'),content:Text(avsFormat822(context,'format.947caf4d62cbbc73',{'v1': (count).toString()})),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.bd95eb279991b5c8'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.1607a4e8f7cfa3b6')))]));
      if(refine==null||!mounted)return;
      buffer=await ui.ImmutableBuffer.fromUint8List(doc.textures[index]);descriptor=await ui.ImageDescriptor.encoded(buffer);final w=descriptor.width,h=descriptor.height;
      if(w<1||h<1||w>4096||h>4096)throw const FormatException('Skeleton texture dimensions');codec=await descriptor.instantiateCodec();image=(await codec.getNextFrame()).image;
      final data=await image.toByteData(format:ui.ImageByteFormat.rawRgba);if(data==null)throw const FormatException('Skeleton alpha unavailable');final rgba=data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes);
      final budget=10000-doc.parts.where((p)=>p.index!=part&&p.mesh!=null).fold<int>(0,(a,p)=>a+p.indices.length~/3);
      final (uv,mesh)=await Isolate.run(()=>PuppetSkeleton636.plan(rgba,w,h,count,refine,budget));
      if(!mounted)return;final current=DockServices.of(context);if(current.snapshot['revision']!=rev||!current.writable||current.playing||!current.transfers.editable(model['id'] as String))throw StateError('編集中に対象が変わりました');
      final next=PuppetSkeleton636.create(doc,part,uv,mesh:mesh);await current.puppet!.save(next.encode(),model['id'] as String,folder,rev,model['path'] as String);
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(avsFormat822(context,'format.de147b4d1093b7e5',{'v1': (uv.length ~/ 2).toString()}))));
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}finally{image?.dispose();codec?.dispose();descriptor?.dispose();buffer?.dispose();if(mounted)setState(()=>saving=false);}
  }
  Future<void> autoMesh618(DockServices s,Json model,String folder,PuppetDocument doc,int part,int divisions,{bool compact=false,bool contour=false,bool optimum=false})async{
    if(saving||!PuppetGrid611.allowed(doc,part))return;
    final index=doc.parts[part].textureIndex,rev=s.snapshot['revision'] as int;
    if(index<0||index>=doc.textureCount||doc.textureFormats[index]!=0){ScaffoldMessenger.of(context).showSnackBar( SnackBar(content:Text(avsMessage822(context,'gui.2ad1d78507430506'))));return;}
    setState(()=>saving=true);ui.ImmutableBuffer? buffer;ui.ImageDescriptor? descriptor;ui.Codec? codec;ui.Image? image;
    try{buffer=await ui.ImmutableBuffer.fromUint8List(doc.textures[index]);descriptor=await ui.ImageDescriptor.encoded(buffer);final w=descriptor.width,h=descriptor.height;
      if(w<1||h<1||w>4096||h>4096)throw const FormatException('AutoMesh texture dimensions');codec=await descriptor.instantiateCodec();image=(await codec.getNextFrame()).image;
      final data=await image.toByteData(format:ui.ImageByteFormat.rawRgba);if(data==null)throw const FormatException('AutoMesh alpha unavailable');final rgba=data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes);
      final triangleBudget=10000-doc.parts.where((p)=>p.index!=part&&p.mesh!=null).fold<int>(0,(a,p)=>a+p.indices.length~/3);
      final contourResult=optimum?await Isolate.run(()=>PuppetOptimum635.generate(rgba,w,h,divisions,budget:triangleBudget)):contour?await Isolate.run(()=>PuppetContour634.geometry(divisions,PuppetContour634.cells(rgba,w,h,divisions))):null;
      final cells=(contour||optimum)? <bool>[] : await Isolate.run(()=>PuppetAutoMesh618.cells(rgba,w,h,divisions,divisions));
      if(!mounted)return;final current=DockServices.of(context);if(current.snapshot['revision']!=rev||!current.writable||current.playing||!current.transfers.editable(model['id'] as String))throw StateError('編集中に対象が変わりました');
      final next=contourResult!=null?PuppetContour634.create(doc,part,contourResult):compact?PuppetCompact619.create(doc,part,divisions,divisions,cells):PuppetAutoMesh618.create(doc,part,divisions,divisions,cells);await current.puppet!.save(next.encode(),model['id'] as String,folder,rev,model['path'] as String);
      if(contourResult!=null&&mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(optimum?avsFormat822(context,'format.ae95783ac8640ded',{'v1': (contourResult.$2.length~/3).toString(), 'v2': (contourResult.$3?avsMessage822(context,'gui.dd99fdb810634158'):"").toString()}):contourResult.$3?avsMessage822(context,'gui.3cdcfed742b37899'):avsFormat822(context,'format.a1000e39c510a888',{'v1': (contourResult.$2.length~/3).toString()}))));
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}finally{image?.dispose();codec?.dispose();descriptor?.dispose();buffer?.dispose();if(mounted)setState(()=>saving=false);}
  }
  Future<void> importImage(DockServices s,Json asset,Json? model,String folder)async{
    if(saving)return;final selectedPart=s.puppet!.controls.part;setState(()=>saving=true);try{final path=asset['path'] as String,file=File(path);if(await file.length()>64*1024*1024)throw const FormatException('画像容量上限');final bytes=await file.readAsBytes();final buffer=await ui.ImmutableBuffer.fromUint8List(bytes);ui.ImageDescriptor? descriptor;ui.Codec? codec;ui.Image? image;Uint8List png;int w,h;
      try{descriptor=await ui.ImageDescriptor.encoded(buffer);w=descriptor.width;h=descriptor.height;if(w<1||h<1||w>4096||h>4096)throw const FormatException('画像寸法上限');codec=await descriptor.instantiateCodec();image=(await codec.getNextFrame()).image;final data=await image.toByteData(format:ui.ImageByteFormat.png);if(data==null)throw const FormatException('PNG変換失敗');png=data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes);}finally{image?.dispose();codec?.dispose();descriptor?.dispose();buffer.dispose();}
      final name='${asset['name']??'Part'}';final rev=s.snapshot['revision'] as int;final b=s.puppet!;
      if(model==null){if(b.create==null)throw StateError('作成未接続');final doc=PuppetDocument.empty(name).appendImage(0,name,png,w,h);await b.create!(doc.encode(),name,folder,rev);}else{if(b.append==null)throw StateError('画像追加未接続');final doc=await b.controls.load(model['path'] as String);final part=doc.parts[selectedPart.clamp(0,doc.parts.length-1).toInt()];final parent=part.mesh==null?part.index:part.parent??0;final next=doc.appendImage(parent,name,png,w,h);await b.append!(next.encode(),model['id'] as String,folder,rev,model['path'] as String);}
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}finally{if(mounted)setState(()=>saving=false);}
  }
  Json? dropCommand(DockServices s,Object data,String? folder){if(!s.writable||s.playing||saving)return null;if(data is FolderTransferDrag||data is HierarchyDrag&&isFolderNode(s.transfers.node(data.id)))return null;if(folder==null)return null;
    // Use auto lane allocation, not overwrite. Nested folder assets remain mixed.
    return s.transfers.autoPlaceCommand(data,folder,s.snapshot['tick'] as int);
  }
  Widget menu608(String label,List<PopupMenuEntry<String>> items,ValueChanged<String> action,{String? english})=>PopupMenuButton<String>(tooltip:avsText822(context,label,english),padding:EdgeInsets.zero,onSelected:action,itemBuilder:(_)=>items,child:Padding(padding:const EdgeInsets.symmetric(horizontal:9,vertical:7),child:Text(avsText822(context,label,english),style:const TextStyle(fontSize:12))));
  Widget chrome608(DockServices s,String? folder,Json? model,PuppetDocument? doc,Widget body){
    final canCreate=folder!=null&&s.writable&&!s.playing&&!saving&&s.puppet?.create!=null&&s.transfers.editable(folder);
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(mainAxisSize:MainAxisSize.min,children:[
      menu608('ファイル',[PopupMenuItem(value:'new',enabled:canCreate,child: Text(avsMessage822(context,'gui.93160c4f64127a15'))),PopupMenuItem(value:'psd',enabled:canCreate&&s.puppet?.importPsd617!=null,child: Text(avsMessage822(context,'gui.c41bfe8399cdf99a'))),PopupMenuItem(value:'kra',enabled:canCreate,child: Text(avsMessage822(context,'gui.fa04fc34bb500534'))),PopupMenuItem(value:'save',enabled:doc!=null&&model!=null,child: Text(avsMessage822(context,'gui.74398ea643b9e62b')))],(v){if(v=='new'&&folder!=null)newModel(s,folder);if(v=='psd'&&folder!=null)importPsd617(s,folder);if(v=='kra'&&folder!=null)importKra633(s,folder);if(v=='save'&&doc!=null&&model!=null)export(doc,model['path'] as String);}),
      menu608('編集',[PopupMenuItem(value:'undo',enabled:s.writable&&!saving&&!s.playing&&s.snapshot['can_undo']==true,child: Text(avsMessage822(context,'gui.e844746110d68793'))),PopupMenuItem(value:'redo',enabled:s.writable&&!saving&&!s.playing&&s.snapshot['can_redo']==true,child: Text(avsMessage822(context,'gui.32247b5c6feb668a')))],(v)=>s.command({'op':v})),
      menu608('表示',[ PopupMenuItem(value:'resources',child:Text(avsMessage822(context,'gui.65f38747b059f4c0'))), PopupMenuItem(value:'reset',child:Text(avsMessage822(context,'gui.18bad377282bb6e7'))), PopupMenuItem(value:'pose',child:Text(avsMessage822(context,'gui.8e0eeb0fa2a6a4e6')))],(v){if(v=='resources')setState(()=>resourcesVisible=!resourcesVisible);if(v=='reset')transform.value=Matrix4.identity();if(v=='pose')setState(()=>pose.clear());},english:'View'),
      menu608('ツール',[ PopupMenuItem(value:'mesh',child:Text(avsMessage822(context,'gui.e6215825e115b5eb'))), PopupMenuItem(value:'test',child:Text(avsMessage822(context,'gui.ee905be6c21135cf'))), PopupMenuItem(value:'inspector',child:Text(avsMessage822(context,'gui.c360628655e2a0eb')))],(v)=>setState((){if(v=='mesh')meshMode=!meshMode;if(v=='test'){testing=!testing;timeline642=false;if(testing){meshMode=false;armed609=null;depthMode620=false;}}if(v=='inspector'){resourcesVisible=true;page=3;}})),
      if(model!=null)...[const SizedBox(width:12),Text('${model['name']??''}',style:const TextStyle(fontSize:12))],if(saving)const Padding(padding:EdgeInsets.all(5),child:SizedBox(width:14,height:14,child:CircularProgressIndicator(strokeWidth:2))),
    ])),const Divider(height:1),Expanded(child:body)]);
  }
  Widget resourceLayout608(Widget nodes,Widget params,Widget inspector,Widget tools,Widget history,Widget canvas,{Widget? add,Widget? modelPicker}){
    final combined=LayoutBuilder(builder:(ctx,c)=>Column(children:[
      Expanded(flex:(parameterFraction671*100).round(),child:params),
      MouseRegion(cursor:SystemMouseCursors.resizeRow,child:GestureDetector(behavior:HitTestBehavior.opaque,onVerticalDragUpdate:(d){if(c.maxHeight>0)setState(()=>parameterFraction671=(parameterFraction671+d.delta.dy/c.maxHeight).clamp(.15,.85).toDouble());},child:SizedBox(height:6,child:Center(child:Divider(height:1,color:Theme.of(context).dividerColor))))),
      Expanded(flex:100-(parameterFraction671*100).round(),child:nodes),
    ]));
    final contents=[combined,params,nodes,inspector,tools,history];
    final resourceBody=Column(children:[
      if(modelPicker!=null)modelPicker,
      Expanded(child:contents[page.clamp(0,5).toInt()]),
      const Divider(height:1),
      Row(children:[if(add!=null)add,Expanded(child:SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:[
        for(var i=0;i<contents.length;i++)InkWell(onTap:()=>setState((){page=i;inspectorOpen=false;}),child:Container(
          padding:const EdgeInsets.symmetric(horizontal:7,vertical:8),
          decoration:BoxDecoration(border:Border(bottom:BorderSide(color:page==i?Theme.of(context).colorScheme.primary:Colors.transparent,width:2))),
          child:Text(avsText822(context,['全体','パラメータ','ノード','属性','ツール','履歴'][i],i==0?'All':null),style:const TextStyle(fontSize:11))))
      ])))])
    ]);
    final resources=panel('Resources',resourceBody,action:tool('Resourcesを閉じる',Icons.close,()=>setState(()=>resourcesVisible=false)));
    Widget view671()=>LayoutBuilder(builder:(ctx,c){
      if(!inspectorOpen||page==3||c.maxHeight<150||c.maxWidth<155)return canvas;
      return Stack(children:[Positioned.fill(child:canvas),Positioned(top:8,right:c.maxWidth>=300?42:4,bottom:42,width:math.min(264.0,c.maxWidth-(c.maxWidth>=300?50:12)),child:Material(key:const ValueKey('niji-floating-inspector'),elevation:5,color:Theme.of(context).colorScheme.surfaceContainerHigh,child:Column(children:[Align(alignment:Alignment.centerRight,child:tool('インスペクターを閉じる',Icons.close,()=>setState(()=>inspectorOpen=false))),Expanded(child:inspector)])))]);
    });
    return LayoutBuilder(builder:(ctx,c){
      if(!resourcesVisible)return view671();
      if(c.maxWidth<240)return Stack(children:[Positioned.fill(child:view671()),Positioned(left:0,top:0,bottom:0,width:math.min(c.maxWidth*.70,resourceWidth),child:Material(elevation:3,color:Theme.of(context).colorScheme.surface,child:resources))]);
      if(c.maxWidth<460)return Row(children:[SizedBox(width:math.min(c.maxWidth*.43,resourceWidth),child:resources),const VerticalDivider(width:1),Expanded(child:view671())]);
      final width=resourceWidth.clamp(150.0,math.max(150.0,c.maxWidth*.54)).toDouble();
      return Row(children:[SizedBox(width:width,child:resources),GestureDetector(behavior:HitTestBehavior.opaque,onHorizontalDragUpdate:(d)=>setState(()=>resourceWidth=(width+d.delta.dx).clamp(150.0,math.max(150.0,c.maxWidth*.54)).toDouble()),child:MouseRegion(cursor:SystemMouseCursors.resizeColumn,child:Container(width:5,color:Theme.of(context).dividerColor))),Expanded(child:view671())]);
    });
  }
  Widget empty608(DockServices s,String? folder,{String? error,bool loading=false}){
    Widget blank(String name)=>panel(name,const SizedBox.expand());
    final canCreate=folder!=null&&s.writable&&!s.playing&&!saving&&s.puppet?.create!=null&&s.transfers.editable(folder);
    final canvas=Column(children:[
      Expanded(child:Row(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        NijiViewportRail670(key:const ValueKey('niji-empty-left-tools'),children:[
          tool('Resources',Icons.account_tree_outlined,()=>setState(()=>resourcesVisible=!resourcesVisible),selected:resourcesVisible),
          tool('通常表示',Icons.open_with,null),tool('頂点編集 (Points)',Icons.grid_on,null),tool('Depth / Adjust Vertex Depth',Icons.view_in_ar,null),
        ]),
        Expanded(child:ColoredBox(color:Theme.of(context).colorScheme.surface,child:Center(child:loading?const CircularProgressIndicator():Column(mainAxisSize:MainAxisSize.min,children:[
          Text(error??(folder==null?avsMessage822(context,'gui.b8db76313513a237'):avsMessage822(context,'gui.cdf4a277acfd991a')),textAlign:TextAlign.center,style:TextStyle(color:Theme.of(context).colorScheme.onSurfaceVariant,fontSize:12)),
          if(error==null&&canCreate)TextButton.icon(onPressed:()=>newModel(s,folder),icon:const Icon(Icons.add,size:16),label: Text(avsMessage822(context,'gui.93160c4f64127a15'))),
        ])))),
        NijiViewportRail670(key:const ValueKey('niji-empty-right-options'),children:[tool('Tool Settings',Icons.tune,()=>setState((){resourcesVisible=true;page=4;inspectorOpen=false;}))]),
      ])),
      const Divider(height:1),
      NijiViewportControls670(controller:transform,enabled:!loading,children:[tool('表示をリセット',Icons.center_focus_strong,()=>transform.value=Matrix4.identity()),tool('INX / INP 保存',Icons.save_outlined,null),tool('テストモード',Icons.play_arrow,null),tool('パラメータを初期化',Icons.refresh,null)]),
      const Divider(height:1),Align(alignment:Alignment.centerLeft,child:Text(folder==null?avsMessage822(context,'gui.832f43a34d7a4500'):avsFormat822(context,'format.591223169dd1edf1',{'v1': (s.transfers.node(folder)?['name']??'').toString()}),style:const TextStyle(fontSize:11)))
    ]);
    return chrome608(s,folder,null,null,resourceLayout608(blank('Nodes'),blank('Parameters'),blank('Inspector'),blank('Tool Settings'),blank('History'),canvas,add:tool('新規パペット',Icons.add,folder!=null&&s.writable&&!s.playing&&!saving&&s.puppet?.create!=null&&s.transfers.editable(folder)?()=>newModel(s,folder):null)));
  }
  @override Widget build(BuildContext context){final s=DockServices.of(context),b=s.puppet;if(b==null)return empty608(s,null,error:avsText822(context,'2D編集サービス未接続'));
    final selection=(s.snapshot['selection'] as List?)??[];
    final folder=resolvePuppetFolder608(s.items('nodes'),s.items('assets'),selection,s.folderFocus('puppet'));
    if(folder!=null&&folder!=s.folderFocus('puppet'))WidgetsBinding.instance.addPostFrameCallback((_){if(!mounted)return;final current=context.getInheritedWidgetOfExactType<DockServices>();if(current==null)return;final actual=resolvePuppetFolder608(current.items('nodes'),current.items('assets'),(current.snapshot['selection'] as List?)??[],current.folderFocus('puppet'));if(identical(current.focus,s.focus)&&actual==folder&&current.folderFocus('puppet')!=folder)current.changeFolderFocus('puppet',folder);});
    final models=puppetFolderModels(s.items('nodes'),s.items('assets'),folder);
    final model=models.isEmpty?null:models.firstWhere((n)=>selection.contains(n['id']),orElse:()=>models.firstWhere((n)=>n['id']==lastPath,orElse:()=>models.first));
    final path=model?['path'] as String?;final identity=model?['id'] as String?;if(lastPath!=identity){lastPath=identity;nodeSelection732.clear();touchMulti732=false;meshPick729=null;pose.clear();collapsed.clear();query='';nodeFilter731.clear();inspectorOpen=false;armed609=null;meshPan609=false;depthMode620=false;meshMode=false;testing=false;timeline642=false;}
    final editable=model!=null&&s.writable&&!s.playing&&!saving&&s.transfers.editable(model['id'] as String);
    final imageAllowed=folder!=null&&s.writable&&!s.playing&&!saving&&s.transfers.editable(folder)&&(model==null?b.create!=null:editable&&b.append!=null);
    return DragTarget<Object>(onWillAcceptWithDetails:(d)=>(imageDrop(s,d.data)!=null?imageAllowed:dropCommand(s,d.data,folder)!=null)||d.data is HierarchyDrag&&s.transfers.canCapture(d.data as HierarchyDrag),onAcceptWithDetails:(d){final data=d.data;final image=imageDrop(s,data);if(image!=null){if(imageAllowed)importImage(s,image,model,folder);return;}if(data is HierarchyDrag&&s.transfers.canCapture(data)){s.select(data.id,false);s.changeFolderFocus('puppet',data.id);return;}final cmd=dropCommand(s,data,folder);if(cmd!=null)s.command(cmd);},builder:(context,accepted,rejected)=>Column(children:[if(accepted.isNotEmpty)const LinearProgressIndicator(),Expanded(child:path==null||folder==null?empty608(s,folder):FutureBuilder<PuppetDocument>(key:ValueKey(path),future:b.controls.load(path),builder:(ctx,snap){if(snap.hasError)return empty608(s,folder,error:'${snap.error}');if(!snap.hasData)return empty608(s,folder,loading:true);final doc=snap.data!;return ListenableBuilder(listenable:b.controls,builder:(ctx,_){final part=doc.parts[b.controls.part.clamp(0,doc.parts.length-1).toInt()];return chrome608(s,folder,model,doc,editor(s,model!,folder,doc,part,editable,models));});}))]));
  }
  Widget editor(DockServices s,Json model,String folder,PuppetDocument doc,PuppetPart part,bool editable,List<Json> models){
    final effective=<int,(double,double)>{};for(var i=0;i<doc.parameters.length;i++){try{final p=doc.parameters[i],ax=PuppetAxis606.read(p,0),ay=p['is_vec2']==true?PuppetAxis606.read(p,1):null;effective[i]=pose[i]??(ax.normalized(ax.initial),ay?.normalized(ay.initial)??0.0);}catch(_){}}final preview=PuppetPose606.evaluate(doc,effective);final shown=preview.document;
    final armedIndex=armed609==null?-1:doc.parameters.indexWhere((p)=>p['uuid']==armed609);
    PuppetKey609? key609;List<double> meshVertices=part.vertices;String? keyError;String keyLabel='ベースメッシュ';
    if(armedIndex>=0){try{final key=PuppetKey609.nearest(doc,armedIndex,effective[armedIndex]!);key609=key;final at=key.position(doc),p=doc.parameters[armedIndex];keyLabel="${p['name']} / ${PuppetAxis606.read(p,0).value(at.$1).toStringAsFixed(2)}${p['is_vec2']==true?' , ${PuppetAxis606.read(p,1).value(at.$2).toStringAsFixed(2)}':''}";if(part.mesh!=null){final offsets=key.resolvedOffsets685(doc,part.index);meshVertices=List.generate(meshVertices.length,(i)=>meshVertices[i]+offsets[i]);}}catch(e){keyError='$e';}}
    void report609(Object e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}
    final gridSelected=part.raw['type']=='GridDeformer';
    final pathSelected=part.raw['type']=='PathDeformer';
    final depthView620=depthMode620&&(gridSelected||pathSelected)&&!testing&&armedIndex<0;
    Future<void> bakeDepth622() async {
      final key=key609;if(key==null||!editable||testing||!PuppetDepthBake622.allowed(doc,part.index))return;
      final revision=s.snapshot['revision'];
      double yaw=0,pitch=0;bool replace=false,centerPivot=true;
      final result=await showDialog<PuppetDocument>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh){
        PuppetDocument? next;PuppetPose606? sample;String? error;
        try{next=PuppetDepthBake622.write(doc,key,part.index,yaw:yaw*math.pi/180,pitch:pitch*math.pi/180,replace:replace,centerPivot:centerPivot);sample=PuppetPose606.evaluate(next,{...effective,key.parameter:key.position(doc)});}catch(e){error='$e';}
        Widget angle(String name,double value,ValueChanged<double> change)=>Row(children:[SizedBox(width:44,child:Text(name)),Expanded(child:Slider(min:-60,max:60,value:value,onChanged:(v)=>refresh(()=>change(v)))),SizedBox(width:52,child:Text('${value.toStringAsFixed(0)}°'))]);
        final candidate=next,previewDoc=sample?.document;
        return AlertDialog(title:const Text('Depth → Deform Key'),content:SizedBox(width:460,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
          Text(keyLabel),angle('Yaw',yaw,(v)=>yaw=v),angle('Pitch',pitch,(v)=>pitch=v),
          CheckboxListTile(dense:true,contentPadding:EdgeInsets.zero,value:centerPivot,onChanged:(v)=>refresh(()=>centerPivot=v??true),title: Text(avsMessage822(context,'gui.5c83eb5e16e6b740'))),
          CheckboxListTile(dense:true,contentPadding:EdgeInsets.zero,value:replace,onChanged:(v)=>refresh(()=>replace=v??false),title: Text(avsMessage822(context,'gui.90aee3e048b2310f'))),
          if(error!=null)Text(error),if(previewDoc!=null)SizedBox(height:220,child:PuppetTextureCanvas(doc:previewDoc,framing:doc,selected:-1)),
          if(sample!=null&&sample.unsupported>0)Text(avsFormat822(context,'format.b5f215310589a764',{'v1': (sample.unsupported).toString()})),
           Text(avsMessage822(context,'gui.d7745339ca2d7878'),style:TextStyle(fontSize:11)),
        ]))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),FilledButton(onPressed:candidate==null?null:()=>Navigator.pop(ctx,candidate),child: Text(avsMessage822(context,'gui.f3eb01b5d932a287')))]);
      }));
      if(!mounted||result==null)return;
      try{final now=context.getInheritedWidgetOfExactType<DockServices>();if(now==null||now.snapshot['revision']!=revision||now.playing||!now.writable||saving||!now.transfers.editable(model['id'] as String)||now.puppet?.controls.part!=part.index||armed609!=doc.parameters[key.parameter]['uuid']||lastPath!=model['id'])throw StateError('変形キー編集対象が変更されました');
        save(now,model,folder,result);
      }catch(e){report609(e);}
    }
    final groupDepth624=part.raw['type']=='Node'?PuppetDepthBatch623.descendants(doc,part.index):<int>[];
    Future<void> batchDepth623({bool group=false}) async {
      final key=key609;if(key==null||!editable||testing||(!group&&!PuppetDepthBake622.allowed(doc,part.index)))return;
      final candidates=group?groupDepth624:[part.index];
      final supported={for(final i in candidates)if(PuppetDepthBake622.allowed(doc,i))i};
      final selected=<int>{...supported};
      if(supported.isEmpty){report609('有効な深度を持つ直接PartのGrid/Pathがありません');return;}
      final revision=s.snapshot['revision'], param=doc.parameters[key.parameter];
      final (nx,ny)=key.dimensions(doc);
      double yaw=30,pitch=20;bool replace=false,centerPivot=true;int px=nx-1,py=ny-1;
      String? cachedSignature;(PuppetDocument,int,int)? cachedBatch;
      final result=await showDialog<PuppetDocument>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh){
        PuppetDocument? next;PuppetPose606? sample;String? error;int written=0,kept=0;
        try{
          final signature='$yaw:$pitch:$replace:$centerPivot:${selected.join(",")}';
          if(cachedSignature!=signature||cachedBatch==null){
            cachedBatch=group?PuppetDepthBatch623.writeMany(doc,key.parameter,selected,yaw:yaw*math.pi/180,pitch:pitch*math.pi/180,replace:replace,centerPivot:centerPivot):PuppetDepthBatch623.write(doc,key.parameter,part.index,yaw:yaw*math.pi/180,pitch:pitch*math.pi/180,replace:replace,centerPivot:centerPivot);
            cachedSignature=signature;
          }
          final batch=cachedBatch!;next=batch.$1;written=batch.$2;kept=batch.$3;
          sample=PuppetPose606.evaluate(next,{...effective,key.parameter:PuppetKey609(key.parameter,px,py).position(doc)});
        }catch(e){error='$e';}
        Widget angle(String name,double value,ValueChanged<double> change)=>Row(children:[SizedBox(width:78,child:Text(name)),Expanded(child:Slider(min:-60,max:60,value:value,onChanged:(v)=>refresh(()=>change(v)))),SizedBox(width:46,child:Text('${value.toStringAsFixed(0)}°'))]);
        Widget axis(int a,int value,ValueChanged<int> change){final spec=PuppetAxis606.read(param,a);return DropdownButton<int>(value:value,isExpanded:true,items:[for(var i=0;i<spec.points.length;i++)DropdownMenuItem(value:i,child:Text(spec.value(spec.points[i]).toStringAsFixed(2)))],onChanged:(v){if(v!=null)refresh(()=>change(v));});}
        final candidate=next,previewDoc=sample?.document;
        return AlertDialog(title:Text(group?'Depth → Group Deform Keys':'Depth → All Deform Keys'),content:SizedBox(width:460,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
          Text('${param['name']} / $nx × $ny keys'),
          if(group)...[Text(avsFormat822(context,'format.4210ee10c35a1c8a',{'v1': (part.name).toString(), 'v2': (selected.length).toString(), 'v3': (candidates.length - supported.length).toString()})),
            for(final i in candidates)CheckboxListTile(dense:true,contentPadding:EdgeInsets.zero,value:selected.contains(i),onChanged:supported.contains(i)?(v)=>refresh((){if(v==true){selected.add(i);}else{selected.remove(i);}}):null,title:Text(doc.parts[i].name),subtitle:Text(supported.contains(i)?'${doc.parts[i].raw['type']}':avsMessage822(context,'gui.9578a734c642651a')))],
          angle('Yaw / X',yaw,(v)=>yaw=v),angle(ny==1?'Pitch / X':'Pitch / Y',pitch,(v)=>pitch=v),
          CheckboxListTile(dense:true,contentPadding:EdgeInsets.zero,value:centerPivot,onChanged:(v)=>refresh(()=>centerPivot=v??true),title: Text(avsMessage822(context,'gui.236f59f30c20be3a'))),
          CheckboxListTile(dense:true,contentPadding:EdgeInsets.zero,value:replace,onChanged:(v)=>refresh(()=>replace=v??false),title: Text(avsMessage822(context,'gui.9b70a4eb374d24a2'))),
          Text(avsFormat822(context,'format.c7cc61c669d9c0d8',{'v1': (written).toString(), 'v2': (kept).toString()})),const Text('Preview key'),Row(children:[Expanded(child:axis(0,px,(v)=>px=v)),if(ny>1)Expanded(child:axis(1,py,(v)=>py=v))]),
          if(error!=null)Text(error),if(previewDoc!=null)SizedBox(height:220,child:PuppetTextureCanvas(doc:previewDoc,framing:doc,selected:-1)),
          if(sample!=null&&sample.unsupported>0)Text(avsFormat822(context,'format.a56272a3f440c2be',{'v1': (sample.unsupported).toString()})),
          Text(group?avsMessage822(context,'gui.8d7393cfacf8311b'):avsMessage822(context,'gui.29dd98241701e1e3'),style:const TextStyle(fontSize:11)),
        ]))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),FilledButton(onPressed:candidate==null||written==0||error!=null?null:()=>Navigator.pop(ctx,candidate),child: Text(avsMessage822(context,'gui.e0ebcac90d17cb53')))]);
      }));
      if(!mounted||result==null)return;
      try{final now=context.getInheritedWidgetOfExactType<DockServices>();if(now==null||now.snapshot['revision']!=revision||now.playing||!now.writable||saving||!now.transfers.editable(model['id'] as String)||now.puppet?.controls.part!=part.index||armed609!=doc.parameters[key.parameter]['uuid']||lastPath!=model['id'])throw StateError('変形キー編集対象が変更されました');save(now,model,folder,result);}catch(e){report609(e);}
    }
    final boneActive625=editable&&!testing&&armedIndex<0&&PuppetBone625.editable(doc);
    Future<void> autoBoneCommit683(PuppetDocument Function() action,{int? rigOverride}) async {
      if(!boneActive625||boneRefreshing681||saving)return;
      final rig=rigOverride??PuppetBone625.rigOf(doc,part.index);
      if(rig==null)return;
      final revision=s.snapshot['revision'];
      setState(()=>boneRefreshing681=true);
      try{
        final edited=action();
        if(identical(edited,doc))return;
        final next=await PuppetBoneRefresh681.autoRun683(doc,edited,rig);
        if(!mounted)return;
        final now=context.getInheritedWidgetOfExactType<DockServices>();
        if(now==null||now.snapshot['revision']!=revision||now.playing||!now.writable||saving||!now.transfers.editable(model['id'] as String)||now.puppet?.controls.part!=part.index||armed609!=null||lastPath!=model['id'])throw StateError('Automatic DepthBone refresh target changed');
        await save(now,model,folder,next);
      }catch(e){report609(e);}finally{if(mounted)setState(()=>boneRefreshing681=false);}
    }
    Widget depthCanvas620(){try{
      final cage=PuppetDepthCage620.read(part),revision=s.snapshot['revision'] as int,bones=PuppetDepthBonePoint620.read(doc,part.index),rig=bones.isEmpty?null:bones.first.rigIndex;
      return PuppetDepthView620(key:ValueKey('${model['id']}:${part.raw['uuid']}'),cage:cage,bones:bones,revision:revision,editable:editable&&PuppetDepth619.editable(doc,part.index),onError:report609,onCommit:(values){try{
        final now=context.getInheritedWidgetOfExactType<DockServices>();if(now==null||now.snapshot['revision']!=revision||now.playing||!now.writable||saving||!now.transfers.editable(model['id'] as String)||now.puppet?.controls.part!=part.index)throw StateError('深度編集対象が変更されました');
        save(now,model,folder,PuppetDepth619.write(doc,part.index,values));
      }catch(e){report609(e);}},onBoneMove:rig==null?null:(index,tail,delta)=>autoBoneCommit683(()=>PuppetBone626.moveRest3D(doc,index,tail,delta),rigOverride:rig));
    }catch(e){return Center(child:Text('Depth: $e'));}}
    Widget pathCanvas614(Map<int,ui.Image> images){try{
      final spec=PuppetPath614.read(part),key=key609;
      final offsets=key==null?List<double>.filled(spec.coordinateCount,0):key.resolvedOffsets685(doc,part.index);
      final values=key==null?effective:{...effective,key.parameter:key.position(doc)};
      final display=key==null?preview:PuppetPose606.evaluate(doc,values);
      final composed=display.pathOffsets671[part.index]??offsets,pts=spec.displaced(composed);
      final active=editable&&!testing&&!meshPan609&&keyError==null&&part.raw['physics_only']!=true;
      final revision=s.snapshot['revision'];
      PuppetDocument candidate(List<Offset> points,bool defining)=>defining?PuppetPathEdit728.define(doc,part.index,points):PuppetPathEdit728.transform(doc,key!,part.index,pts,points);
      PuppetDocument draftPose(List<Offset> points,bool defining){
        final result=PuppetPose606.evaluate(candidate(points,defining),values);
        if(result.unsupported>display.unsupported)throw const FormatException('Path preview: unsupported deformation');
        return result.document;
      }
      void commit729(List<Offset> points,bool defining){try{
        final now=context.getInheritedWidgetOfExactType<DockServices>();
        if(now==null||now.snapshot['revision']!=revision||now.playing||!now.writable||saving||!now.transfers.editable(model['id'] as String)||now.puppet?.controls.part!=part.index||lastPath!=model['id']||(key!=null&&armed609!=doc.parameters[key.parameter]['uuid']))throw StateError('Path編集対象が変更されました');
        draftPose(points,defining);save(now,model,folder,candidate(points,defining));
      }catch(e){report609(e);}}
      return _PathOverlay614(key:ValueKey('${model['path']}:${part.raw['uuid']}:${key?.parameter}:${key?.x}:${key?.y}:$revision'),part:display.document.parts[part.index],doc:doc,display:display.document,images:images,points:pts,rest:spec.points,spline:spec.spline,armed:key!=null,
          editable:active&&key!=null&&(PuppetPathNested671.root(doc,part.index)==part.index||PuppetPathNested671.mixedScope708(doc,part.index)),
          defineEditable:active&&armedIndex<0&&PuppetPathEdit728.canDefine(doc,part.index),
          preview729:draftPose,onPick729:(i,vertex){setState((){meshPick729=(doc,i,{if(vertex!=null)vertex});meshMode=true;depthMode620=false;meshPan609=false;});s.puppet!.controls.selectPart(i);},
          onDefine:(points)=>commit729(points,true),onMove:(points){if(key!=null)commit729(points,false);},onError:report609);
    }catch(e){return Center(child:Text('$e'));}}
    Widget pathControls614(){try{final spec=PuppetPath614.read(part),key=key609;final offsets=key==null?List<double>.filled(spec.coordinateCount,0):key.resolvedOffsets685(doc,part.index);final active=editable&&!testing&&key!=null&&keyError==null;
      return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(avsFormat822(context,'format.443694396f9f346a',{'v1': (spec.spline ? 'Spline' : 'Bezier').toString(), 'v2': (spec.points.length).toString()})),Text(part.raw['dynamic_deformation']==true?avsMessage822(context,'gui.05669fb62bbe9040'):avsMessage822(context,'gui.434a475f76e736a5')),if(PuppetPathNested671.scope(doc,part.index)) Text(avsMessage822(context,'gui.c722831d3f88c12d')),if(PuppetPathNested671.mixedScope708(doc,part.index)) Text(avsMessage822(context,'gui.7808d1c7083dcc06')),if(editable&&!testing&&armedIndex<0&&doc.canWrapOuterPath671(part.index))ListTile(dense:true,leading:const Icon(Icons.timeline),title: Text(avsMessage822(context,'gui.08c29fb61262ae1b')),onTap:(){try{save(s,model,folder,doc.wrapOuterPath671(part.index));}catch(e){report609(e);}}),for(var i=0;i<spec.points.length;i++)Row(children:[Text('$i'),for(var axis=0;axis<2;axis++)Expanded(child:_field('path:${part.index}:$keyLabel:$i:$axis',axis==0?'ΔX':'ΔY',offsets[i*2+axis],active,(v){if(!active)return;try{final next=List<double>.of(offsets);next[i*2+axis]=v;save(s,model,folder,key.write(doc,part.index,next));}catch(e){report609(e);}}))])]);}catch(e){return Text('$e');}}

    Widget gridCanvas613(Map<int,ui.Image> images){
      try{final grid=PuppetGridDeformer612.read(part),key=key609;
        final nested=PuppetGridDeformer612.nestedScope631(doc,part.index);
        final displayPose=nested&&key!=null?PuppetPose606.evaluate(doc,{...effective,key.parameter:key.position(doc)}):preview;
        final authored=key==null?List<double>.filled(grid.coordinateCount,0.0):key.resolvedOffsets685(doc,part.index);
        final offsets=displayPose.gridOffsets631[part.index]??authored;
        final active=editable&&!testing&&!meshPan609&&key!=null&&keyError==null&&PuppetGridDeformer612.editableScope631(doc,part.index)&&PuppetGridDeformer612.canDragNested632(doc,part.index);
        return Stack(fit:StackFit.expand,children:[CustomPaint(painter:_PuppetWirePainter(displayPose.document,-1,false,Theme.of(context).colorScheme.primary,textures:images,frameDoc:doc)),PuppetGridOverlay613(key:ValueKey('${model['path']}:${part.raw['uuid']}:${key?.parameter}:${key?.x}:${key?.y}'),node:displayPose.document.parts[part.index],framing:doc,grid:grid,offsets:offsets,editable:active,onMove:(i,delta){if(!active)return;try{save(s,model,folder,PuppetGridEdit613.move(doc,key,part.index,i,delta));}catch(e){report609(e);}},onError:report609)]);
      }catch(e){return Center(child:Text('$e'));}
    }
    Widget gridControls612(){try{final grid=PuppetGridDeformer612.read(part),key=key609;final active=editable&&!testing&&key!=null&&PuppetGridDeformer612.editableScope631(doc,part.index)&&keyError==null;
      final offsets=key==null?List<double>.filled(grid.coordinateCount,0):key.resolvedOffsets685(doc,part.index);
      void commit(int index,double v){if(!active)return;try{final next=List<double>.of(offsets);next[index]=v;save(s,model,folder,key.write(doc,part.index,next));}catch(e){report609(e);}}
      return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('GridDeformer / ${grid.x.length} × ${grid.y.length}'),if(PuppetGridDeformer612.nestedScope631(doc,part.index)) Text(avsMessage822(context,'gui.888abba3dc7c4c75')),if(!PuppetGridDeformer612.canDragNested632(doc,part.index)) Text(avsMessage822(context,'gui.dda025b824b36d55')),if(editable&&!testing&&armedIndex<0&&PuppetGridDeformer612.canWrapOuter631(doc,part.index))PopupMenuButton<int>(tooltip:avsMessage822(context,'gui.f47e6db62808fc36'),onSelected:(n){try{save(s,model,folder,PuppetGridDeformer612.wrapOuter631(doc,part.index,n));}catch(e){report609(e);}},itemBuilder:(_)=>[for(final n in [1,2,3,4,8])PopupMenuItem(value:n,child:Text(avsFormat822(context,'format.ae15348f88a1e112',{'v1': (n + 1).toString(), 'v2': (n + 1).toString()})))],child: ListTile(dense:true,leading:Icon(Icons.grid_on),title:Text(avsMessage822(context,'gui.50a20bd804e522a4')))),SwitchListTile(dense:true,contentPadding:EdgeInsets.zero,title:const Text('Dynamic'),subtitle:Text(PuppetGridDeformer612.editableScope631(doc,part.index)?avsMessage822(context,'gui.8320a1db6e12b0ad'):avsMessage822(context,'gui.c3a67ae993db1cce')),value:part.raw['dynamic']==true,onChanged:editable&&!testing&&armedIndex<0&&(PuppetGridDeformer612.directScope617(doc,part.index)||PuppetGridDeformer612.nestedScope631(doc,part.index))?(v)=>save(s,model,folder,doc.changed(part.index,(r)=>r['dynamic']=v)):null),if(key==null) Text(avsMessage822(context,'gui.e5ed385c2f76758f')),if(key!=null)for(var i=0;i<math.min(grid.coordinateCount~/2,256);i++)Row(children:[Text('${i%grid.x.length},${i~/grid.x.length}',style:const TextStyle(fontSize:10)),for(var axis=0;axis<2;axis++)Expanded(child:_field('grid:${part.index}:$keyLabel:$i:$axis',axis==0?'ΔX':'ΔY',offsets[i*2+axis],active,(v)=>commit(i*2+axis,v)))]),if(grid.coordinateCount~/2>256) Text(avsMessage822(context,'gui.e04e0f4d8fdd9814'))]);
    }catch(e){return Text('$e');}}
    final meshEditable=editable&&!testing&&!saving&&keyError==null&&part.mesh!=null&&(armed609==null||key609!=null);
    void moveGroup610(Set<int> vertices,Offset delta,{Map<int,double>? weights}){if(!meshEditable||vertices.isEmpty)return;try{final key=key609;final xy=key!=null?key.resolvedOffsets685(doc,part.index):List<double>.of(part.vertices);for(final i in vertices){if(i<0||i>=xy.length~/2)throw const FormatException('vertex index');final w=weights?[i]??1.0;xy[i*2]+=delta.dx*w;xy[i*2+1]+=delta.dy*w;}final next=key!=null?key.write(doc,part.index,xy):doc.changed(part.index,(raw){(raw['mesh'] as Json)['verts']=xy;});save(s,model,folder,next);}catch(e){report609(e);}}
    void move609(int vertex,Offset delta)=>moveGroup610({vertex},delta);
    void transformGroup743(Map<int,Offset> deltas){
      if(!meshEditable||deltas.isEmpty)return;
      try{
        final key=key609;
        final xy=key!=null?key.resolvedOffsets685(doc,part.index):List<double>.of(part.vertices);
        for(final entry in deltas.entries){
          final i=entry.key,v=entry.value;
          if(i<0||i>=xy.length~/2||!v.dx.isFinite||!v.dy.isFinite||v.dx.abs()>1e9||v.dy.abs()>1e9)throw const FormatException('メッシュ変形データ不正');
          xy[i*2]+=v.dx;xy[i*2+1]+=v.dy;
        }
        final next=key!=null?key.write(doc,part.index,xy):doc.changed(part.index,(raw){(raw['mesh'] as Json)['verts']=xy;});
        save(s,model,folder,next);
      }catch(e){report609(e);}
    }
    final topology610=meshEditable&&key609==null&&PuppetTopology610.allowed(doc,part.index);
    void insert610(Offset point){if(!topology610)return;try{save(s,model,folder,PuppetTopology610.insert(doc,part.index,point));}catch(e){report609(e);}}
    void delete610(Set<int> ids){if(!topology610)return;try{save(s,model,folder,PuppetTopology610.remove(doc,part.index,ids));}catch(e){report609(e);}}
    Future<Set<int>?> duplicate745(Set<int> ids)async{if(!topology610||ids.isEmpty)return null;try{final result=PuppetMeshTopology745.duplicate(doc,part.index,ids);final committed=await save(s,model,folder,result.document);return committed?result.selectedVertices:null;}catch(e){report609(e);return null;}}
    Future<int?> merge746(Set<int> ids)async{if(!topology610||ids.length<2)return null;try{final result=PuppetMeshTopology746.mergeAtCenter(doc,part.index,ids);final committed=await save(s,model,folder,result.document);return committed?result.selectedVertex:null;}catch(e){report609(e);return null;}}
    Future<int?> splitEdge747(Set<int> ids)async{if(!topology610||ids.length!=2)return null;try{final result=PuppetMeshTopology747.splitEdge(doc,part.index,ids);final committed=await save(s,model,folder,result.document);return committed?result.newVertex:null;}catch(e){report609(e);return null;}}
    Future<Set<int>?> splitEdges748(Set<int> ids)async{if(!topology610||ids.length<3)return null;try{final result=PuppetMeshTopology748.splitSelectedEdges(doc,part.index,ids);final committed=await save(s,model,folder,result.document);return committed?result.newVertices:null;}catch(e){report609(e);return null;}}
    void keyAction609(String action){final key=key609;if((!meshEditable&&!((gridSelected||pathSelected)&&editable&&!testing&&keyError==null))||key==null)return;try{if((gridSelected||pathSelected)&&const {'flipDeform','symmetrize'}.contains(action))throw const FormatException('Grid対称化は未対応');if(const {'mirrorX','mirrorY','flipDeform','symmetrize'}.contains(action)){save(s,model,folder,PuppetMirror612.apply(doc,key,part.index,action));return;}if(action=='fill'){final next=PuppetKeyTools611.fill(doc,key,part.index);if(identical(next,doc)){report609('補完できる中間キーはありません');return;}save(s,model,folder,next);return;}if(action=='invert'){save(s,model,folder,PuppetKeyTools611.invert(doc,key,part.index));return;}if(const {'Nearest','Linear','Cubic','Step'}.contains(action)){save(s,model,folder,PuppetKeyTools611.interpolation(doc,key,part.index,action));return;}final values=action=='set'?key.resolvedOffsets685(doc,part.index):List<double>.filled(PuppetKey609.coordinateCount(part),0.0);save(s,model,folder,key.write(doc,part.index,values,unset:action=='unset'));}catch(e){report609(e);}}
    final filtering731=query.trim().isNotEmpty;
    final nodeRows731=PuppetNodeTree731.rows(doc,collapsed,query,reverse:reverseNodes731);
    nodeSelection732.sync(doc,part.index,identity:model['id']);
    final selected732=nodeSelection732.selected;
    final multi732=selected732.length>1;
    final batchActive732=editable&&!testing&&armedIndex<0&&!meshMode&&!depthMode620;
    // Commit from the current project snapshot only; async menus must not write stale assets.
    void batch732(Set<int> indices,{bool? visible,double? opacity,double? zsort,double? translationX,double? translationY,double? rotationZ,double? scaleX,double? scaleY,bool resetTransform=false}){
      try{
        final now=context.getInheritedWidgetOfExactType<DockServices>();
        if(!mounted||!batchActive732||now==null||now.snapshot['revision']!=s.snapshot['revision']||now.playing||!now.writable||saving||lastPath!=model['id']||!now.transfers.editable(model['id'] as String)||now.puppet?.controls.part!=part.index||!puppetFolderModels(now.items('nodes'),now.items('assets'),folder).any((n)=>n['id']==model['id']&&n['path']==model['path'])||nodeSelection732.selected.length!=selected732.length||!nodeSelection732.selected.containsAll(selected732))throw StateError('ノード編集対象が変更されました');
        final next=PuppetNodeBatch732.apply(doc,indices,visible:visible,opacity:opacity,zsort:zsort,translationX:translationX,translationY:translationY,rotationZ:rotationZ,scaleX:scaleX,scaleY:scaleY,resetTransform:resetTransform);
        save(now,model,folder,next);
      }catch(e){report609(e);}
    }
    void choose732(int index,{bool toggle=false,bool range=false}){
      final canGroup=!testing&&!meshMode&&!depthMode620&&armedIndex<0;
      final rows=nodeRows731.contains(index)?nodeRows731:<int>[index];
      final primary=nodeSelection732.pick(rows,index,toggle:canGroup&&toggle,range:canGroup&&range);
      s.puppet!.controls.selectPart(primary);setState(()=>inspectorOpen=true);
    }
    Future<void> menu732(PuppetPart p,Offset position)async{
      final targets=selected732.contains(p.index)?selected732:{p.index};
      final overlay=Overlay.of(context).context.findRenderObject();if(overlay is! RenderBox)return;
      final local=overlay.globalToLocal(position);
      final action=await showMenu<String>(context:context,position:RelativeRect.fromRect(Rect.fromLTWH(local.dx,local.dy,1,1),Offset.zero&overlay.size),items:[
        PopupMenuItem(value:'show',enabled:batchActive732,child:const Text('Show')),
        PopupMenuItem(value:'hide',enabled:batchActive732,child:const Text('Hide')),
        PopupMenuItem(value:'mesh',enabled:batchActive732&&targets.length==1&&p.mesh!=null,child:const Text('Edit Mesh')),
        PopupMenuItem(value:'info',child:const Text('More Info')),
      ]);
      if(!mounted||action==null)return;
      if(action=='show'||action=='hide'){batch732(targets,visible:action=='show');return;}
      if(action=='mesh'){
        final now=context.getInheritedWidgetOfExactType<DockServices>();if(now==null||now.snapshot['revision']!=s.snapshot['revision']||lastPath!=model['id']||now.playing||saving)return;
        choose732(p.index);setState((){meshMode=true;depthMode620=false;meshPan609=false;});return;
      }
      if(action=='info')await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(title:const Text('More Info'),content:SizedBox(width:320,child:ListView(shrinkWrap:true,children:[for(final i in targets)ListTile(dense:true,title:Text(doc.parts[i].name),subtitle:Text('ID: ${doc.parts[i].raw['uuid']??i}'))])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.603bc62f3f34e958')))]));
    }
    Widget batchInspector732()=>ListView(padding:const EdgeInsets.all(7),children:[
      Text('${selected732.length} Nodes',style:const TextStyle(fontWeight:FontWeight.bold)),
      if(selected732.any((i)=>!nodeRows731.contains(i))) Text(avsMessage822(context,'gui.d9db3706750e17d2'),style:TextStyle(fontSize:11)),
      Row(children:[Expanded(child:TextButton(onPressed:batchActive732?()=>batch732(selected732,visible:true):null,child:const Text('Show'))),Expanded(child:TextButton(onPressed:batchActive732?()=>batch732(selected732,visible:false):null,child:const Text('Hide')))]),
      _field('batch732:${model['path']}:${selected732.join(',')}:opacity','不透明度',(part.raw['opacity'] as num?)?.toDouble()??1,batchActive732,(v)=>batch732(selected732,opacity:v.clamp(0.0,1.0).toDouble())),
      _field('batch732:${model['path']}:${selected732.join(',')}:zsort','Z順序',(part.raw['zsort'] as num?)?.toDouble()??0,batchActive732,(v)=>batch732(selected732,zsort:v)),
      const Divider(height:12),
       Text(avsMessage822(context,'gui.02b780c2f07842bd'),style:TextStyle(fontWeight:FontWeight.w600,fontSize:11)),
      Row(children:[Expanded(child:_field('batch732:${model['path']}:${selected732.join(',')}:tx','移動 X',_transformValue(part,'trans',0,0),batchActive732,(v)=>batch732(selected732,translationX:v))),Expanded(child:_field('batch732:${model['path']}:${selected732.join(',')}:ty','移動 Y',_transformValue(part,'trans',1,0),batchActive732,(v)=>batch732(selected732,translationY:v)))]),
      _field('batch732:${model['path']}:${selected732.join(',')}:rz','回転 Z (°)',_transformValue(part,'rot',2,0)*180/math.pi,batchActive732,(v)=>batch732(selected732,rotationZ:v*math.pi/180)),
      Row(children:[Expanded(child:_field('batch732:${model['path']}:${selected732.join(',')}:sx','スケール X',_transformValue(part,'scale',0,1),batchActive732,(v)=>batch732(selected732,scaleX:v))),Expanded(child:_field('batch732:${model['path']}:${selected732.join(',')}:sy','スケール Y',_transformValue(part,'scale',1,1),batchActive732,(v)=>batch732(selected732,scaleY:v)))]),
      Align(alignment:Alignment.centerRight,child:TextButton.icon(onPressed:batchActive732?()=>batch732(selected732,resetTransform:true):null,icon:const Icon(Icons.restart_alt,size:15),label: Text(avsMessage822(context,'gui.62217d913971fd4b')))),
       Text(avsMessage822(context,'gui.a89091bd0748a3fe'),style:TextStyle(fontSize:11)),
      for(final i in selected732)ListTile(dense:true,title:Text(doc.parts[i].name,overflow:TextOverflow.ellipsis),onTap:()=>choose732(i)),
      TextButton(onPressed:()=>choose732(part.index),child: Text(avsMessage822(context,'gui.82613bdf885f961b'))),
    ]);
    final nodeParents731={for(final p in doc.parts)if(p.parent!=null)p.parent!};
    bool validDrop610(int source,int target,bool before)=>editable&&!multi732&&!touchMulti732&&!filtering731&&!reverseNodes731&&armedIndex<0&&PuppetHierarchy610.canMove(doc,source,target,before:before);
    void drop610(int source,int target,bool before){if(!validDrop610(source,target,before))return;try{final next=PuppetHierarchy610.move(doc,source,target,before:before);collapsed.clear();s.puppet!.controls.selectPart(0);save(s,model,folder,next);}catch(e){report609(e);}}
    Widget nodeRow610(PuppetPart p){final label=InkWell(onSecondaryTapDown:(d)=>menu732(p,d.globalPosition),onTap:(){final keys=HardwareKeyboard.instance;final toggle=keys.isControlPressed||keys.isMetaPressed||touchMulti732;final range=keys.isShiftPressed;
      if(!toggle&&!range&&!multi732&&p.index==part.index&&!testing&&!meshMode){final box=viewport674.currentContext?.findRenderObject();if(box is RenderBox&&box.hasSize){final target=<double>[];for(final n in shown.parts){var i=n.index;while(i!=p.index&&shown.parts[i].parent!=null){i=shown.parts[i].parent!;}if(i==p.index&&n.mesh!=null)target.addAll(n.worldVertices);}final matrix=NijiViewportControls670.focusMatrix674(box.size,[for(final n in doc.parts.where((n)=>n.mesh!=null))...n.worldVertices],target);if(matrix!=null)transform.value=matrix;}}choose732(p.index,toggle:toggle,range:range);},child:Container(color:selected732.contains(p.index)?Theme.of(context).colorScheme.primaryContainer:null,padding:const EdgeInsets.symmetric(vertical:5,horizontal:3),child:Text(p.name,style:const TextStyle(fontSize:12),overflow:TextOverflow.ellipsis)));
      final row=Row(children:[SizedBox(width:math.min(p.depth,8)*9.0),if(nodeParents731.contains(p.index))InkWell(onTap:filtering731?null:()=>setState(()=>collapsed.contains(p.index)?collapsed.remove(p.index):collapsed.add(p.index)),child:Icon(!filtering731&&collapsed.contains(p.index)?Icons.chevron_right:Icons.expand_more,size:16))else const SizedBox(width:16),Tooltip(message:'${p.raw['type']??'Node'}',child:Icon(switch(p.raw['type']){'GridDeformer'=>Icons.grid_on,'PathDeformer'=>Icons.timeline,'DepthBone'||'DepthRigRoot'=>Icons.account_tree_outlined,'SimplePhysics'=>Icons.waves,'Camera'=>Icons.camera_alt_outlined,'Mask'=>Icons.shield_outlined,'Composite'||'DynamicComposite'=>Icons.layers_outlined,_=>p.mesh==null?Icons.account_tree_outlined:Icons.grid_on},size:14,color:p.visible?null:Theme.of(context).disabledColor)),Expanded(child:editable&&!multi732&&!touchMulti732&&!filtering731&&!reverseNodes731&&armedIndex<0&&p.parent!=null?LongPressDraggable<int>(data:p.index,feedback:Material(child:Padding(padding:const EdgeInsets.all(6),child:Text(p.name))),child:label):label),tool(p.visible?'非表示':'表示',p.visible?Icons.visibility_outlined:Icons.visibility_off_outlined,multi732&&selected732.contains(p.index)?(batchActive732?()=>batch732(selected732,visible:!p.visible):null):(editable?()=>save(s,model,folder,doc.changed(p.index,(r){r['enabled']=!p.visible;r.remove('avs_visible');})):null))]);
      return Column(mainAxisSize:MainAxisSize.min,children:[if(p.parent==null)const SizedBox(height:5) else DragTarget<int>(onWillAcceptWithDetails:(d)=>validDrop610(d.data,p.index,true),onAcceptWithDetails:(d)=>drop610(d.data,p.index,true),builder:(ctx,items,_)=>Container(height:5,color:items.isEmpty?Colors.transparent:Theme.of(context).colorScheme.primary)),DragTarget<int>(onWillAcceptWithDetails:(d)=>validDrop610(d.data,p.index,false),onAcceptWithDetails:(d)=>drop610(d.data,p.index,false),builder:(ctx,items,_)=>ColoredBox(color:items.isEmpty?Colors.transparent:Theme.of(context).colorScheme.primaryContainer,child:row))]);}
    final nodes=panel('Nodes',Column(children:[TextField(controller:nodeFilter731,decoration:InputDecoration(isDense:true,prefixIcon:const Icon(Icons.search,size:16),hintText:avsMessage822(context,'gui.87085b922cb65165'),suffixIcon:filtering731?tool('検索を解除',Icons.close,(){nodeFilter731.clear();setState(()=>query='');}):null),onChanged:(v)=>setState(()=>query=v)),Expanded(child:nodeRows731.isEmpty? Center(child:Text(avsMessage822(context,'gui.2353e64d120712bf'))):NijiNodeList731(key:ValueKey('nodes731:${model['id']}'),rows:nodeRows731,selected:part.index,follow:followNodes731,rowBuilder:(i)=>nodeRow610(doc.parts[i]))),const Divider(height:1),Row(children:[tool('複数選択モード',Icons.checklist,()=>setState(()=>touchMulti732=!touchMulti732),selected:touchMulti732),if(multi732)Text('${selected732.length}',style:const TextStyle(fontSize:10)),tool('ノード表示順を反転',Icons.swap_vert,()=>setState(()=>reverseNodes731=!reverseNodes731),selected:reverseNodes731),tool('選択ノードを追従',Icons.my_location,()=>setState(()=>followNodes731=!followNodes731),selected:followNodes731),Builder(builder:(ctx)=>tool('ノード操作',Icons.more_vert,(){final box=ctx.findRenderObject();if(box is RenderBox)menu732(part,box.localToGlobal(Offset.zero));})),if(filtering731||reverseNodes731||multi732||touchMulti732) Expanded(child:Text(avsMessage822(context,'gui.515c4160e915e5cd'),style:TextStyle(fontSize:10),overflow:TextOverflow.ellipsis))])]),action:tool('子ノード追加',Icons.add,editable&&!multi732?()=>save(s,model,folder,doc.addNode(part.index,'Node')):null));
    Widget transformGroup(String label,String key,int count,double fallback,{bool degrees=false})=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:const TextStyle(fontSize:11)),Row(children:[for(var axis=0;axis<count;axis++)Expanded(child:Padding(padding:const EdgeInsets.only(right:3),child:_field('${model['path']}:${part.index}:$key:$axis',['X','Y','Z'][axis],_transformValue(part,key,axis,fallback)*(degrees?180/math.pi:1),editable&&armedIndex<0&&(key=='trans'?axis<2:key=='rot'?axis==2:true),(v)=>save(s,model,folder,doc.changed(part.index,(raw){final tr=Map<String,dynamic>.from(raw['transform'] as Map? ?? {});final list=List<dynamic>.of(tr[key] as List? ?? (key=='scale'?[1.0,1.0]:[0.0,0.0,0.0]));while(list.length<=axis){list.add(fallback);}list[axis]=degrees?v*math.pi/180:v;tr[key]=list;raw['transform']=tr;})))))])]);
    Widget maskInspector615(){
      final active=editable&&armedIndex<0&&!testing;
      try{final links=PuppetComposite615.links(part.raw);
        void update(List<Json> next){try{save(s,model,folder,PuppetComposite615.changeLinks(doc,part.index,next));}catch(e){report609(e);}}
        void add(int i){try{save(s,model,folder,PuppetComposite615.add(doc,part.index,i));}catch(e){report609(e);}}
        void action(int i,String op){final next=[for(final l in links)Map<String,dynamic>.of(l)];if(op=='remove'){next.removeAt(i);}else if(op=='up'&&i>0){next.insert(i-1,next.removeAt(i));}else if(op=='down'&&i+1<next.length){next.insert(i+1,next.removeAt(i));}else if(op=='mask'||op=='dodge'){final old=next[i]['mode'];next[i]['mode']=old is num?(op=='mask'?0:1):(op=='mask'?'Mask':'DodgeMask');}else{return;}update(next);}
        final candidates=doc.parts.where((p)=>PuppetComposite615.canAdd(doc,part.index,p.index)).toList();
        return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('Blending',style:TextStyle(fontSize:12,fontWeight:FontWeight.bold)),
          DropdownButton<int>(isExpanded:true,isDense:true,value:PuppetComposite615.modes.containsKey(PuppetComposite615.blendId(part.raw))?PuppetComposite615.blendId(part.raw):null,hint:Text(avsFormat822(context,'format.2cf975981705fd5d',{'v1': (part.raw['blend_mode'] ?? 'Normal').toString()})),items:[for(final i in PuppetComposite615.modes.keys)DropdownMenuItem(value:i,child:Text(PuppetComposite615.names[i],overflow:TextOverflow.ellipsis))],onChanged:active?(i){if(i!=null)save(s,model,folder,PuppetComposite615.changeBlend(doc,part.index,i));}:null),
          const Divider(),const Text('Masks',style:TextStyle(fontSize:12,fontWeight:FontWeight.bold)),
          _field('${model['path']}:${part.index}:mask_threshold','Threshold',PuppetComposite615.threshold(part.raw),active,(v)=>save(s,model,folder,doc.changed(part.index,(r)=>r['mask_threshold']=v.clamp(0.0,1.0)))),
          const Text('Mask Sources',style:TextStyle(fontSize:11)),
          DragTarget<int>(onWillAcceptWithDetails:(d)=>active&&PuppetComposite615.canAdd(doc,part.index,d.data),onAcceptWithDetails:(d)=>add(d.data),builder:(ctx,items,_)=>Container(decoration:BoxDecoration(color:items.isEmpty?null:Theme.of(context).colorScheme.primaryContainer,border:Border.all(color:Theme.of(context).dividerColor)),constraints:const BoxConstraints(minHeight:42),child:Column(children:[
            if(links.isEmpty)const Padding(padding:EdgeInsets.all(5),child:Text('(Drag a Part or Mask Here)',style:TextStyle(fontSize:11))),
            for(var i=0;i<links.length;i++)Row(children:[Expanded(child:Text('${PuppetComposite615.source(doc,part,links[i]).name} (${PuppetComposite615.maskMode(links[i]['mode'])==0?'Mask':'Dodge'})',style:const TextStyle(fontSize:11),overflow:TextOverflow.ellipsis)),PopupMenuButton<String>(enabled:active,tooltip:'Mask Settings',onSelected:(op){if(op=='focus'){s.puppet!.controls.selectPart(PuppetComposite615.source(doc,part,links[i]).index);}else{action(i,op);}},itemBuilder:(_)=>[const PopupMenuItem(value:'focus',child:Text('Focus')),const PopupMenuItem(value:'mask',child:Text('Mask')),const PopupMenuItem(value:'dodge',child:Text('Dodge')),PopupMenuItem(value:'up',enabled:i>0,child:const Text('Move Up')),PopupMenuItem(value:'down',enabled:i+1<links.length,child:const Text('Move Down')),const PopupMenuItem(value:'remove',child:Text('Remove'))])])
          ]))),
          PopupMenuButton<int>(enabled:active&&candidates.isNotEmpty,tooltip:'Add Mask',onSelected:add,itemBuilder:(_)=>[for(final p in candidates)PopupMenuItem(value:p.index,child:Text(p.name))],child:const Row(children:[Icon(Icons.add,size:15),Text('Add Mask',style:TextStyle(fontSize:11))]))
        ]);
      }catch(e){return Text(avsFormat822(context,'format.8b67fce8d67394e8',{'v1': (e).toString()}),style:const TextStyle(fontSize:11));}
    }
    Widget weldingInspector673(){
      final active=editable&&armedIndex<0&&!testing;
      try{
        PuppetWelding673.validate(doc);final links=PuppetWelding673.links(part);
        void commit(PuppetDocument Function() op){try{save(s,model,folder,op());}catch(e){report609(e);}}
        void add(int i)=>commit(()=>PuppetWelding673.add(doc,part.index,i));
        return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Divider(),const Text('Welding',style:TextStyle(fontSize:12,fontWeight:FontWeight.bold)),
          DragTarget<int>(onWillAcceptWithDetails:(d)=>active&&PuppetWelding673.canAdd(doc,part.index,d.data),onAcceptWithDetails:(d)=>add(d.data),builder:(ctx,items,_)=>Container(constraints:const BoxConstraints(minHeight:64),decoration:BoxDecoration(border:Border.all(color:Theme.of(context).dividerColor),color:items.isEmpty?null:Theme.of(context).colorScheme.primaryContainer),child:Column(children:[
            const Padding(padding:EdgeInsets.all(8),child:Text('(Drag a Part Here)',style:TextStyle(fontSize:11))),
            for(final link in links)Row(children:[Expanded(child:Text(PuppetWelding673.target(doc,link).name,overflow:TextOverflow.ellipsis)),SizedBox(width:100,child:Builder(builder:(_){var w=(link['weight'] as num).toDouble();return StatefulBuilder(builder:(context,update)=>Row(children:[Expanded(child:Slider(value:w,onChanged:active?(v)=>update(()=>w=v):null,onChangeEnd:active?(v)=>commit(()=>PuppetWelding673.change(doc,part.index,targetIndex:PuppetWelding673.target(doc,link).index,weight:v)):null)),Text(w.toStringAsFixed(2),style:const TextStyle(fontSize:10))]));})),PopupMenuButton<String>(enabled:active,onSelected:(op){if(op=='focus'){final target=PuppetWelding673.target(doc,link);final box=viewport674.currentContext?.findRenderObject();if(box is RenderBox&&box.hasSize){final matrix=NijiViewportControls670.focusMatrix674(box.size,[for(final p in doc.parts.where((p)=>p.mesh!=null))...p.worldVertices],shown.parts[target.index].worldVertices);if(matrix!=null)transform.value=matrix;}s.puppet!.controls.selectPart(target.index);}else{commit(()=>PuppetWelding673.change(doc,part.index,targetIndex:PuppetWelding673.target(doc,link).index,remove:true));}},itemBuilder:(_)=>const [PopupMenuItem(value:'focus',child:Text('Focus')),PopupMenuItem(value:'delete',child:Text('Delete'))])])
          ])))
        ]);
      }catch(e){return Text('Welding: $e',style:const TextStyle(fontSize:11));}
    }
    Widget depthInspector619(){try{
      final values=PuppetDepth619.read(part),count=PuppetDepth619.count(part),active=editable&&!testing&&armedIndex<0&&PuppetDepth619.editable(doc,part.index);
      void commit(List<double>? next){try{save(s,model,folder,PuppetDepth619.write(doc,part.index,next));}catch(e){report609(e);}}
      return ExpansionTile(tilePadding:EdgeInsets.zero,title:const Text('Depth mapping',style:TextStyle(fontSize:12)),children:[
         Text(avsMessage822(context,'gui.475bd3f9d3f70f8b'),style:TextStyle(fontSize:10)),
        if(!active) Text(avsMessage822(context,'gui.efcd38fb73f37fe6'),style:TextStyle(fontSize:10)),
        if(values==null)TextButton(onPressed:active?()=>commit(List<double>.filled(count,0.0)):null,child:const Text('Initialize depths')),
        if(values!=null)...[Row(children:[Expanded(child:Text('$count control points')),TextButton(onPressed:active?()=>commit(List<double>.filled(count,0.0)):null,child:const Text('Reset')),TextButton(onPressed:active?()=>commit(null):null,child:const Text('Clear'))]),
        for(var i=0;i<math.min(count,256);i++)_field('depth619:${model['path']}:${part.index}:$i','Z $i',values[i],active,(v){final next=List<double>.of(values);next[i]=v;commit(next);}),if(count>256) Text(avsMessage822(context,'gui.7a92c96c1b536771'))]
      ]);
    }catch(e){return Text('Depth mapping: $e');}}
    void boneCommit625(PuppetDocument Function() action){try{final next=action();if(!identical(next,doc))save(s,model,folder,next);}catch(e){report609(e);}}
    Future<void> forceBoneRefresh681(int rig) async {
      if(armedIndex<0||!editable||testing||saving||boneRefreshing681)return;
      final revision=s.snapshot['revision'],parameter=armedIndex;
      final accepted=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
        title:const Text('Force Depth Bone Refresh'),
        content: Text(avsMessage822(context,'gui.432424095181b6fb')),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Refresh'))]));
      if(accepted!=true||!mounted||boneRefreshing681)return;
      setState(()=>boneRefreshing681=true);
      try{
        final (next,_)=await PuppetBoneRefresh681.run(doc,rig,parameter);
        if(!mounted)return;
        final now=context.getInheritedWidgetOfExactType<DockServices>();
        if(now==null||now.snapshot['revision']!=revision||now.playing||!now.writable||saving||!now.transfers.editable(model['id'] as String)||now.puppet?.controls.part!=part.index||armed609!=doc.parameters[parameter]['uuid']||lastPath!=model['id'])throw StateError('DepthBone refresh target changed');
        await save(now,model,folder,next);
      }catch(e){report609(e);}finally{if(mounted)setState(()=>boneRefreshing681=false);}
    }
    Future<void> standardFaceRoll681(int rig,{String name='Face::Roll'}) async {
      if(!boneActive625||boneRefreshing681)return;
      final revision=s.snapshot['revision'];
      setState(()=>boneRefreshing681=true);
      try{
        final (next,_)=name=='Face::Roll'?await PuppetBoneRefresh681.addFaceRoll(doc,rig):await PuppetBoneRefresh681.addStandard682(doc,rig,name);
        if(!mounted)return;
        final now=context.getInheritedWidgetOfExactType<DockServices>();
        if(now==null||now.snapshot['revision']!=revision||now.playing||!now.writable||saving||!now.transfers.editable(model['id'] as String)||now.puppet?.controls.part!=part.index||armed609!=null||lastPath!=model['id'])throw StateError('DepthBone standard parameter target changed');
        await save(now,model,folder,next);
      }catch(e){report609(e);}finally{if(mounted)setState(()=>boneRefreshing681=false);}
    }
    Future<void> fitDepth682(int selected) async {
      if(!boneActive625||boneRefreshing681||saving)return;
      final revision=s.snapshot['revision'];
      setState(()=>boneRefreshing681=true);
      try{
        final (next,_)=await PuppetDepthFit682.run(doc,selected);
        if(!mounted)return;
        final now=context.getInheritedWidgetOfExactType<DockServices>();
        if(now==null||now.snapshot['revision']!=revision||now.playing||!now.writable||saving||!now.transfers.editable(model['id'] as String)||now.puppet?.controls.part!=part.index||armed609!=null||lastPath!=model['id'])throw StateError('Depth fit target changed');
        if(!identical(next,doc))await save(now,model,folder,next);
      }catch(e){report609(e);}finally{if(mounted)setState(()=>boneRefreshing681=false);}
    }
    Widget fitButton682(int index)=>TextButton(onPressed:boneActive625&&!boneRefreshing681&&!saving?()=>fitDepth682(index):null,child:const Text('Fit Z to Depth'));
    Widget forceBoneButton681(int rig)=>IconButton(tooltip:'Force Depth Bone Refresh',icon:const Icon(Icons.refresh,size:18),onPressed:editable&&!testing&&!saving&&!boneRefreshing681&&armedIndex>=0&&PuppetBone625.editable(doc)?()=>forceBoneRefresh681(rig):null);
    Widget boneInspector625(){try{
      if(part.raw['type']=='DepthRigRoot'){
        final bones=PuppetBone625.bones(doc,part.index);
        return ExpansionTile(initiallyExpanded:true,tilePadding:EdgeInsets.zero,title:const Text('Depth Rig',style:TextStyle(fontSize:12)),children:[
          Row(children:[const Expanded(child:Text('Depth Bone keypoints',style:TextStyle(fontSize:11))),forceBoneButton681(part.index)]),
          TextButton(onPressed:boneActive625&&PuppetBone625.canBone(doc,part.index)?()=>boneCommit625(()=>PuppetBone625.addBone(doc,part.index)):null,child:const Text('Add Bone')),
          TextButton(onPressed:boneActive625&&bones.isEmpty?()=>boneCommit625(()=>PuppetBone625.standard(doc,part.index)):null,child:const Text('Add Standard Skeleton')),
          Text('${bones.length} bones / ${PuppetBone625.bindings(part).length} targets'),
          PopupMenuButton<String>(enabled:boneActive625&&!boneRefreshing681&&!saving&&PuppetBone625.bindings(part).isNotEmpty,onSelected:(name)=>standardFaceRoll681(part.index,name:name),itemBuilder:(_)=>[
            for(final (name,ids) in [('Face::Roll',['Neck']),('Face::Yaw-Pitch',['Head']),('Body::Roll',['Pelvis','Spine','Chest']),('Body::Yaw-Pitch',['Pelvis','Spine','Chest','Clavicle.L','Shin.L','Shin.R'])])
              PopupMenuItem(value:name,enabled:!doc.parameters.any((p)=>p['name']==name)&&ids.every((id)=>bones.where((b)=>b.raw['boneId']==id).length==1),child:Text(name=='Face::Roll'?'Add Standard Parameters (Face::Roll)':name)),
          ],child:const Padding(padding:EdgeInsets.all(8),child:Row(mainAxisSize:MainAxisSize.min,children:[Text('Add Standard Parameters'),Icon(Icons.arrow_drop_down,size:18)]))),
          fitButton682(part.index),
          if(boneRefreshing681)const LinearProgressIndicator(),
          for(final b in bones)ListTile(dense:true,contentPadding:EdgeInsets.zero,title:Text(b.name,style:const TextStyle(fontSize:11)),leading:const Icon(Icons.account_tree_outlined,size:16),onTap:()=>s.puppet!.controls.selectPart(b.index)),
        ]);
      }
      if(part.raw['type']!='DepthBone')return const SizedBox.shrink();
      Widget vector(String label,String field,List<double> values)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:const TextStyle(fontSize:11)),Row(children:[for(var axis=0;axis<3;axis++)Expanded(child:_field('bone:${part.index}:$field:$axis',['X','Y','Z'][axis],values[axis],boneActive625&&!boneRefreshing681,(v)=>autoBoneCommit683(()=>PuppetBone625.rest(doc,part.index,field,axis,v))))])]);
      return ExpansionTile(initiallyExpanded:true,tilePadding:EdgeInsets.zero,title:const Text('Depth Bone',style:TextStyle(fontSize:12)),children:[
        Row(children:[Expanded(child:Text('Bone ID: ${part.raw['boneId']??part.name}')),if(PuppetBone625.rigOf(doc,part.index)!=null)forceBoneButton681(PuppetBone625.rigOf(doc,part.index)!)]),vector('Rest Head Position','restHead',PuppetBone625.head(part)),vector('Rest Tail Position','restTail',PuppetBone625.tail(part)),
        fitButton682(part.index),
        _field('bone:${part.index}:roll','Rest Roll Angle (°)',((part.raw['restRoll'] as num?)?.toDouble()??0)*180/math.pi,boneActive625&&!boneRefreshing681,(v)=>autoBoneCommit683(()=>doc.changed(part.index,(r)=>r['restRoll']=v*math.pi/180))),
        vector('Hinge Axis','hingeAxis',PuppetBone625.vec(part.raw['hingeAxis']??[0,0,1])),
        for(final (field,label,defaultValue) in [('lockRotation','Lock Rotation',false),('lockTranslation','Lock Translation',false),('allowParentToTargets','Allow Parent to Targets',true)])
          CheckboxListTile(dense:true,contentPadding:EdgeInsets.zero,title:Text(label,style:const TextStyle(fontSize:11)),value:part.raw[field] is bool?part.raw[field] as bool:defaultValue,onChanged:boneActive625&&!boneRefreshing681?(v)=>autoBoneCommit683(()=>doc.changed(part.index,(r)=>r[field]=v??defaultValue)):null),
        if(boneRefreshing681)const LinearProgressIndicator(),
         Text(avsMessage822(context,'gui.f6d82675581cc412'),style:TextStyle(fontSize:10)),
      ]);
    }catch(e){return Text('DepthBone: $e');}}
    Future<void> skinBake627(int rig) async {
      final key=key609;if(key==null||!editable||testing)return;
      final revision=s.snapshot['revision'],bones=PuppetBone625.bones(doc,rig),rolls=<int,double>{},poses=<int,SkinPose628>{};
      final endpoints630=<int,Map<int,SkinPose628>>{};
      final xy630=doc.parameters[key.parameter]['is_vec2']==true;
      bool replace=false,spatial=true,ik=false,reverseIk=false,baking672=false;Offset? ikTarget;String? ikError;int selected=bones.isEmpty?-1:bones.first.raw['uuid'] as int;
      final result=await showDialog<PuppetDocument>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh){
        PuppetDocument? next;PuppetPose606? sample;String? error;
        try{final preview=spatial?PuppetSkin628.write(doc,key,rig,part.index,poses,replace:true):PuppetSkin627.write(doc,key,rig,part.index,rolls,replace:true);sample=PuppetPose606.evaluate(preview,{...effective,key.parameter:key.position(doc)});final old=key.binding(doc,part.index);if(!replace&&old!=null&&old['isSet'][key.x][key.y]==true){error='既存キーを保持します（プレビューのみ）';}else{next=preview;}}catch(e){next=null;error='$e';}
        final candidate=next,previewDoc=sample?.document;
        final selectedMatches=bones.where((b)=>b.raw['uuid']==selected);final selectedBone=selectedMatches.isEmpty?null:selectedMatches.first;
        final pose=poses[selected]??const SkinPose628();
        void aim(Offset target){refresh((){try{final solved=PuppetIk629.solve(doc,rig,selected,poses,target,reverse:reverseIk);poses..clear()..addAll(solved);ikTarget=target;ikError=null;}catch(e){ikError='$e';}});}
        Widget ikCanvas(){try{
          final (a,b)=PuppetIk629.chain(doc,rig,selected,poses);final rt=PuppetSkin628.runtime(doc,rig,poses);
          final root=PuppetIk629.xy(rt[a]!.posed);
          final joint=PuppetIk629.xy(rt[b]!.posed);
          final tip=PuppetIk629.tip(rt[b]!);
          final target=ikTarget??tip,extent=math.max(1.0,((joint-root).distance+(tip-joint).distance)*1.2);
          return Column(children:[ Text(avsMessage822(context,'gui.205c865c855be9b7')),SizedBox(height:210,child:PuppetIkCanvas629(root:root,joint:joint,tip:tip,target:target,extent:extent,onTarget:aim)),Text(avsFormat822(context,'format.c18f9d38b5b7e969',{'v1': ((tip - target).distance.toStringAsFixed(2)).toString()})),CheckboxListTile(dense:true,contentPadding:EdgeInsets.zero,title: Text(avsMessage822(context,'gui.f621e8b16c2c75b3')),value:reverseIk,onChanged:(v){reverseIk=v??false;aim(target);}),if(ikError!=null)Text(ikError!)]);
        }catch(e){return Text('$e');}}
        Future<void> batch630() async {
          if(baking672)return;
          final captured={for(final e in endpoints630.entries)e.key:Map<int,SkinPose628>.of(e.value)},allowReplace=replace;
          refresh(()=>baking672=true);
          try{
            final (batch,written,kept)=await PuppetSkinBatch630.writeGpu673(doc,key.parameter,rig,part.index,captured,replace:allowReplace);
            if(!ctx.mounted)return;
            refresh(()=>baking672=false);
            if(written==0){if(ctx.mounted)await showDialog<void>(context:ctx,builder:(c)=>AlertDialog(content:Text(avsFormat822(context,'format.7ba82d07c9054196',{'v1': (kept).toString()})),actions:[TextButton(onPressed:()=>Navigator.pop(c),child: Text(avsMessage822(context,'gui.603bc62f3f34e958')))]));return;}
            final (nx,ny)=key.dimensions(doc);var bx=key.x,by=key.y;
            if(!ctx.mounted)return;
            final accepted=await showDialog<bool>(context:ctx,builder:(c)=>StatefulBuilder(builder:(c,update){
              final previewKey=PuppetKey609(key.parameter,bx,by),preview=PuppetPose606.evaluate(batch,{...effective,key.parameter:previewKey.position(doc)});
              return AlertDialog(title:const Text('DepthBone / All Keys'),content:SizedBox(width:460,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
                Text(avsFormat822(context,'format.a1878a4d4c149e01',{'v1': (written).toString(), 'v2': (kept).toString()})),
                Row(children:[const Text('X'),Expanded(child:DropdownButton<int>(isExpanded:true,value:bx,items:[for(var i=0;i<nx;i++)DropdownMenuItem(value:i,child:Text(PuppetAxis606.read(doc.parameters[key.parameter],0).value(PuppetAxis606.read(doc.parameters[key.parameter],0).points[i]).toStringAsFixed(3)))],onChanged:(v){if(v!=null)update(()=>bx=v);}))]),
                if(xy630)Row(children:[const Text('Y'),Expanded(child:DropdownButton<int>(isExpanded:true,value:by,items:[for(var i=0;i<ny;i++)DropdownMenuItem(value:i,child:Text(PuppetAxis606.read(doc.parameters[key.parameter],1).value(PuppetAxis606.read(doc.parameters[key.parameter],1).points[i]).toStringAsFixed(3)))],onChanged:(v){if(v!=null)update(()=>by=v);}))]),
                SizedBox(height:240,child:PuppetTextureCanvas(doc:preview.document,framing:doc,selected:-1)),
                if(preview.unsupported>0)Text(avsFormat822(context,'format.a56272a3f440c2be',{'v1': (preview.unsupported).toString()})),
              ]))),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),FilledButton(onPressed:()=>Navigator.pop(c,true),child: Text(avsMessage822(context,'gui.e0ebcac90d17cb53')))]);
            }));
            if(accepted==true&&ctx.mounted)Navigator.pop(ctx,batch);
          }catch(e){if(ctx.mounted){refresh(()=>baking672=false);await showDialog<void>(context:ctx,builder:(c)=>AlertDialog(content:Text('$e'),actions:[TextButton(onPressed:()=>Navigator.pop(c),child: Text(avsMessage822(context,'gui.603bc62f3f34e958')))]));}}
        }
        Widget poseSlider(String label,int axis,bool translation){
          final v=translation?pose.translation:pose.rotation,values=[v.x,v.y,v.z],factor=translation?1.0:180/math.pi;
          final extent=translation?math.max(100.0,values[axis].abs()):180.0;
          return Row(children:[SizedBox(width:84,child:Text(label)),Expanded(child:Slider(min:-extent,max:extent,value:(values[axis]*factor).clamp(-extent,extent).toDouble(),onChanged:selectedBone==null||selectedBone.raw[translation?'lockTranslation':'lockRotation']==true?null:(n)=>refresh((){values[axis]=n/factor;final changed=SkinVec628.list(values);poses[selected]=SkinPose628(rotation:translation?pose.rotation:changed,translation:translation?changed:pose.translation);}))),SizedBox(width:54,child:Text((values[axis]*factor).toStringAsFixed(1)))]);
        }
        return AlertDialog(title:const Text('DepthBone → Deform Key (FK / IK)'),content:AbsorbPointer(absorbing:baking672,child:SizedBox(width:460,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
          Text(keyLabel),SwitchListTile(dense:true,contentPadding:EdgeInsets.zero,title:const Text('Spatial FK (XYZ)'),value:spatial,onChanged:(v)=>refresh((){spatial=v;ik=false;ikTarget=null;})),Text(spatial?avsMessage822(context,'gui.ba7d51bdadac4c4c'):avsMessage822(context,'gui.fcb72c1f3c59bdca')),
          if(bones.isNotEmpty)DropdownButton<int>(isExpanded:true,value:selected,items:[for(final b in bones)DropdownMenuItem(value:b.raw['uuid'] as int,child:Text(b.name))],onChanged:(v){if(v!=null)refresh((){selected=v;ikTarget=null;ikError=null;});}),
          if(spatial)SwitchListTile(dense:true,contentPadding:EdgeInsets.zero,title:const Text('2-Bone IK (XY)'),value:ik,onChanged:(v)=>refresh((){ik=v;ikTarget=null;ikError=null;})),
          if(spatial&&ik)ikCanvas(),
          if(spatial&&!ik)...[for(var i=0;i<3;i++)poseSlider(['Pitch X','Yaw Y','Roll Z'][i],i,false),for(var i=0;i<3;i++)poseSlider(['Move X','Move Y','Move Z'][i],i,true)]else if(!spatial)Row(children:[const Text('Roll'),Expanded(child:Slider(min:-180,max:180,value:((rolls[selected]??0)*180/math.pi).clamp(-180.0,180.0).toDouble(),onChanged:selectedBone==null||selectedBone.raw['lockRotation']==true?null:(v)=>refresh(()=>rolls[selected]=v*math.pi/180))),Text('${((rolls[selected]??0)*180/math.pi).toStringAsFixed(1)}°')]),
          TextButton(onPressed:()=>refresh((){rolls.clear();poses.clear();ikTarget=null;ikError=null;}),child: Text(avsMessage822(context,'gui.e440896a561d5296'))),
          CheckboxListTile(dense:true,contentPadding:EdgeInsets.zero,value:replace,onChanged:(v)=>refresh(()=>replace=v??false),title: Text(avsMessage822(context,'gui.98d89a7609005cb8'))),
          if(spatial)ExpansionTile(tilePadding:EdgeInsets.zero,title:const Text('DepthBone → All Deform Keys'),children:[
             Text(avsMessage822(context,'gui.964bcc8fed9eed18')),
            for(var i=0;i<(xy630?4:2);i++)Row(children:[Expanded(child:Text('${['X −','X +','Y −','Y +'][i]}: ${endpoints630.containsKey(i)?'${endpoints630[i]!.length} bones':'Rest'}')),
              TextButton(onPressed:ik&&ikError!=null?null:()=>refresh(()=>endpoints630[i]=Map<int,SkinPose628>.of(poses)),child: Text(avsMessage822(context,'gui.8f1c528740e3efdb'))),
              IconButton(tooltip:avsMessage822(context,'gui.3425f2491b95e05e'),onPressed:!endpoints630.containsKey(i)?null:()=>refresh((){poses..clear()..addAll(endpoints630[i]!);ikTarget=null;ikError=null;}),icon:const Icon(Icons.restore,size:18)),
              IconButton(tooltip:avsMessage822(context,'gui.21c014e6bc9d26ad'),onPressed:!endpoints630.containsKey(i)?null:()=>refresh(()=>endpoints630.remove(i)),icon:const Icon(Icons.close,size:18))]),
            FilledButton.tonal(onPressed:endpoints630.isEmpty||ik&&ikError!=null?null:batch630,child: Text(avsMessage822(context,'gui.b2668f2901798431'))),
          ]),
          if(error!=null)Text(error),if(previewDoc!=null)SizedBox(height:240,child:PuppetTextureCanvas(doc:previewDoc,framing:doc,selected:-1)),
          if(sample!=null&&sample.unsupported>0)Text(avsFormat822(context,'format.a56272a3f440c2be',{'v1': (sample.unsupported).toString()})),
           Text(avsMessage822(context,'gui.a3dc40a2fadf62d0'),style:TextStyle(fontSize:11)),
        ])))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),FilledButton(onPressed:candidate==null||ik&&ikError!=null||baking672?null:()async{
          if(!spatial){Navigator.pop(ctx,candidate);return;}
          final captured=Map<int,SkinPose628>.of(poses),allowReplace=replace;
          refresh(()=>baking672=true);
          try{final result=await PuppetSkin628.writeGpu672(doc,key,rig,part.index,captured,replace:allowReplace);if(ctx.mounted)Navigator.pop(ctx,result);}
          catch(e){if(ctx.mounted){refresh(()=>baking672=false);report609(e);}}
        },child:Text(baking672?avsMessage822(context,'gui.dc6d93d2a85b621d'):avsMessage822(context,'gui.f3eb01b5d932a287')))]);
      }));
      if(!mounted||result==null)return;
      try{final now=context.getInheritedWidgetOfExactType<DockServices>();if(now==null||now.snapshot['revision']!=revision||now.playing||!now.writable||saving||!now.transfers.editable(model['id'] as String)||now.puppet?.controls.part!=part.index||armed609!=doc.parameters[key.parameter]['uuid']||lastPath!=model['id'])throw StateError('骨格変形の編集対象が変更されました');save(now,model,folder,result);}catch(e){report609(e);}
    }
    Widget boneSources625(){try{
      final rigs=doc.parts.where((p)=>p.raw['type']=='DepthRigRoot').toList();
      if(rigs.isEmpty)return const SizedBox.shrink();
      return ExpansionTile(tilePadding:EdgeInsets.zero,title:const Text('Depth Bone Sources',style:TextStyle(fontSize:12)),children:[
         Text(avsMessage822(context,'gui.e3cc37b96818931a'),style:TextStyle(fontSize:10)),
        for(final rig in rigs)Builder(builder:(_){final links=PuppetBone625.bindings(rig).where((b)=>b['target']==part.raw['uuid']).toList(),ids=links.isEmpty?<int>[]:PuppetBone625.sources(links.single),bones=PuppetBone625.bones(doc,rig.index),candidates=bones.where((b)=>!ids.contains(b.raw['uuid'])).toList();
          void add(int index)=>boneCommit625(()=>PuppetBone625.link(doc,rig.index,part.index,index));
          return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(rig.name,style:const TextStyle(fontWeight:FontWeight.bold,fontSize:11)),
            for(final id in ids)Row(children:[Expanded(child:Text(bones.any((b)=>b.raw['uuid']==id)?bones.firstWhere((b)=>b.raw['uuid']==id).name:'Missing UUID $id',style:const TextStyle(fontSize:11))),if(bones.any((b)=>b.raw['uuid']==id))tool('Remove Bone Source',Icons.close,boneActive625?()=>boneCommit625(()=>PuppetBone625.link(doc,rig.index,part.index,bones.firstWhere((b)=>b.raw['uuid']==id).index,remove:true)):null)]),
            DragTarget<int>(onWillAcceptWithDetails:(d)=>boneActive625&&candidates.any((b)=>b.index==d.data),onAcceptWithDetails:(d)=>add(d.data),builder:(ctx,accepted,_)=>Container(padding:const EdgeInsets.all(6),decoration:BoxDecoration(color:accepted.isEmpty?null:Theme.of(context).colorScheme.primaryContainer,border:Border.all(color:Theme.of(context).dividerColor)),child:const Text('Drag a DepthBone Here',style:TextStyle(fontSize:10)))),
            PopupMenuButton<int>(enabled:boneActive625&&candidates.isNotEmpty,onSelected:add,itemBuilder:(_)=>[for(final b in candidates)PopupMenuItem(value:b.index,child:Text(b.name))],child:const Row(children:[Icon(Icons.add,size:16),Text('Add Bone Source',style:TextStyle(fontSize:11))])),
            if(ids.isNotEmpty)TextButton(onPressed:key609!=null&&editable&&!testing&&keyError==null?()=>skinBake627(rig.index):null,child:const Text('DepthBone → Deform Key')),
            if(links.isNotEmpty)Builder(builder:(_){final b=links.single,r=PuppetBone626.rule(b);void edit(String field,dynamic value)=>boneCommit625(()=>PuppetBone626.editRule(doc,rig.index,part.index,field,value));
              return ExpansionTile(tilePadding:EdgeInsets.zero,title:const Text('Influence Rule',style:TextStyle(fontSize:11)),children:[
                for(final (field,label,fallback) in [('maxInfluences','Max Influences',4.0),('radiusScale','Radius Scale',1.0),('minimumRadius','Minimum Radius',1.0)])_field('bone626:${rig.index}:${part.index}:$field',label,PuppetBone626.number(r[field],fallback),boneActive625,(v)=>edit(field,v)),
                Row(children:[const Text('Falloff'),const Spacer(),DropdownButton<String>(value:const {'gaussian','linear'}.contains(r['falloff']??'gaussian')?(r['falloff']??'gaussian') as String:null,items:const [DropdownMenuItem(value:'gaussian',child:Text('Gaussian')),DropdownMenuItem(value:'linear',child:Text('Linear'))],onChanged:boneActive625?(v){if(v!=null)edit('falloff',v);}:null)]),
                for(final id in ids)if(bones.any((n)=>n.raw['uuid']==id))ExpansionTile(tilePadding:EdgeInsets.zero,title:Text(bones.firstWhere((n)=>n.raw['uuid']==id).name,style:const TextStyle(fontSize:11)),children:[
                  for(final (field,label) in [('weight','Weight'),('depthOffset','Depth Offset'),('depthScale','Depth Scale'),('rotation','Rotation (°)')])_field('bone626:${rig.index}:${part.index}:$id:$field',label,PuppetBone626.sourceValue(b,id,field)*(field=='rotation'?180/math.pi:1),boneActive625,(v)=>boneCommit625(()=>PuppetBone626.editSource(doc,rig.index,part.index,id,field,v*(field=='rotation'?math.pi/180:1))))
                ])
              ]);}),
          ]);
        }),
      ]);
    }catch(e){return Text('Depth Bone Sources: $e');}}
    Widget physicsInspector637(){try{
      final spec=PuppetPhysics637.read(part),active=editable&&!testing;int? target;String? targetIssue;try{target=PuppetPhysics637.target(doc,part);}catch(e){targetIssue='$e';}final targetIndex=target;
      void change(Json fields){try{save(s,model,folder,PuppetPhysics637.change(doc,part.index,fields));}catch(e){report609(e);}}
      final ids=[for(var i=0;i<doc.parameters.length;i++)if(doc.parameters[i]['uuid'] is int)i];
      void test(){try{if(targetIndex==null)return;PuppetPhysics637.acceleration(doc,spec);PuppetPhysics637.driven(doc,targetIndex,effective,(0.0,0.0));showDialog<void>(context:context,builder:(_)=>_PuppetPhysicsTest637(doc:doc,driver:part.index,parameter:targetIndex,base:Map.of(effective)));}catch(e){report609(e);}}
      Widget field(String key,String label,double value)=>_field('physics637:${part.index}:$key',label,value,active,(v)=>change({key:v}));
      return ExpansionTile(initiallyExpanded:true,tilePadding:EdgeInsets.zero,title:const Text('SimplePhysics',style:TextStyle(fontSize:12)),children:[
        const Text('Target Parameter',style:TextStyle(fontSize:11)),if(targetIssue!=null)Text(targetIssue,style:const TextStyle(fontSize:10)),DropdownButton<int>(isExpanded:true,value:target??-1,items:[ DropdownMenuItem(value:-1,child:Text(avsMessage822(context,'gui.232f42242229a72d'))),for(final i in ids)DropdownMenuItem(value:i,child:Text('${doc.parameters[i]['name']}'))],onChanged:active?(v){if(v!=null)change({'param':v<0?PuppetPhysics637.noTarget:doc.parameters[v]['uuid']});}:null),
        const Text('Type',style:TextStyle(fontSize:11)),DropdownButton<String>(isExpanded:true,value:spec.model,items:[for(final v in PuppetPhysics637.models)DropdownMenuItem(value:v,child:Text(v=='pendulum'?'Pendulum':'SpringPendulum'))],onChanged:active?(v){if(v!=null)change({'model_type':v});}:null),
        const Text('Mapping mode',style:TextStyle(fontSize:11)),DropdownButton<String>(isExpanded:true,value:spec.mapping,items:[for(final v in PuppetPhysics637.mappings)DropdownMenuItem(value:v,child:Text(v))],onChanged:active?(v){if(v!=null)change({'map_mode':v});}:null),
        CheckboxListTile(dense:true,contentPadding:EdgeInsets.zero,title:const Text('Local Transform Lock',style:TextStyle(fontSize:11)),value:spec.localOnly,onChanged:active?(v){if(v!=null)change({'local_only':v});}:null),
        field('gravity','Gravity scale',spec.gravity),field('length','Length',spec.length),field('frequency','Resonant frequency',spec.frequency),field('angle_damping','Damping / Angle',spec.angleDamping),field('length_damping','Damping / Length',spec.lengthDamping),
        _field('physics637:${part.index}:scaleX','Output scale X',spec.scaleX,active,(v)=>change({'output_scale':[v,spec.scaleY]})),_field('physics637:${part.index}:scaleY','Output scale Y',spec.scaleY,active,(v)=>change({'output_scale':[spec.scaleX,v]})),
        OutlinedButton.icon(onPressed:target!=null?test:null,icon:const Icon(Icons.play_arrow,size:16),label:const Text('Physics Test')),
         Text(avsMessage822(context,'gui.c52f61f3aa8732a0'),style:TextStyle(fontSize:10)),
      ]);
    }catch(e){return Text('SimplePhysics: $e',style:const TextStyle(fontSize:11));}}
    final physicsParent637=part.raw['type']=='Node'?part.index:part.parent??0;
    Future<void> bakePath692({bool physics721=false}) async {
      final revision=s.snapshot['revision'],index=part.index;
      try{
        final (next,error)=await Isolate.run(()=>physics721?PuppetPathBake692.bake(doc,index,physics721:true):PuppetPathBake692.bake(doc,index));
        if(!mounted)return;
        final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Apply Deform to Children'),content:Text(avsFormat822(context,'format.f9ab5c8269821357',{'v1': (physics721?avsMessage822(context,'gui.cfc92b84938d4473'):avsMessage822(context,'gui.d5e5312d7674ad2b')).toString(), 'v2': (error.toStringAsFixed(4)).toString()})),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Apply'))]));
        if(!mounted||ok!=true)return;
        final now=DockServices.of(context);
        if(now.snapshot['revision']!=revision||now.playing||!now.writable||saving||!now.transfers.editable(model['id'] as String)||now.puppet?.controls.part!=index||lastPath!=model['id'])throw StateError('Path焼き込み対象が変更されました');
        await save(now,model,folder,next);
      }catch(e){if(mounted)report609(e);}
    }
    List<Widget> pathPhysicsInspector690(){
      final raw=part.raw['physics'];
      final canEdit=editable&&!testing&&armedIndex<0&&part.raw['dynamic_deformation']==true&&(PuppetPath614.directDynamicScope689(doc,part.index)||PuppetPathNested671.mixedScope708(doc,part.index));
      void update(Map<String,dynamic>? settings){try{final next=doc.changed(part.index,(r){if(settings==null){if(r['physics_only']==true)throw const FormatException('Physics Only: baked keys must be restored before removing the driver');r.remove('physics');}else{r['physics']=settings;r['physicsType']=settings['type']=='SpringPendulum'?1:0;}});if(settings!=null){if(!PuppetPathPhysics690.withinBudget719(next))throw const FormatException('Auto-Physics: 32 Path driver limit');PuppetPathMotion690(PuppetPathPhysics690.read(next.parts[part.index]),PuppetPath614.read(next.parts[part.index]).points);if(!PuppetPath614.directDynamicScope689(next,part.index)&&!PuppetPathNested671.mixedScope708(next,part.index))throw const FormatException('Auto-Physics: unsupported Path hierarchy or driver settings');}save(s,model,folder,next);}catch(e){report609(e);}}
      final widgets=<Widget>[CheckboxListTile(dense:true,contentPadding:EdgeInsets.zero,title:const Text('Auto-Physics',style:TextStyle(fontSize:12)),value:raw!=null,onChanged:(canEdit||(raw!=null&&editable&&!testing&&armedIndex<0))&&part.raw['physics_only']!=true?(v){if(v!=null)update(v?PuppetPathPhysics690.defaults('Pendulum'):null);}:null)];
      // nijigenerate Layout inspector order: Dynamic, Auto-Physics, Curve,
      // then Physics Type. Keep a single control, not a second Tools setting.
      try{final spec=PuppetPath614.read(part);widgets.add(DropdownButton<bool>(value:spec.spline,onChanged:editable&&!testing&&armedIndex<0&&doc.canChangePathCurve616(part.index)?(v){if(v!=null){try{save(s,model,folder,doc.changePathCurve616(part.index,v));}catch(e){report609(e);}}}:null,items:const [DropdownMenuItem(value:false,child:Text('Bezier')),DropdownMenuItem(value:true,child:Text('Spline'))]));}catch(e){widgets.add(Text('$e',style:const TextStyle(fontSize:10)));}
      if(part.raw['physics_only']==true)widgets.add(const Text('Physics Only — baked child keys retained',style:TextStyle(fontSize:10)));
      final bakePhysics721=editable&&!testing&&armedIndex<0&&PuppetPathBake692.allowed(doc,part.index,physics721:true);
      if(raw==null||bakePhysics721){widgets.add(OutlinedButton(onPressed:bakePhysics721?()=>bakePath692(physics721:true):editable&&!testing&&armedIndex<0&&PuppetPathBake692.allowed(doc,part.index)?()=>bakePath692():null,child:const Text('Apply Deform to Children')));if(raw==null)return widgets;}
      try{final spec=PuppetPathPhysics690.read(part);final fields=Map<String,dynamic>.from(raw as Map);
        widgets.add(DropdownButtonFormField<String>(initialValue:spec.type,decoration:const InputDecoration(labelText:'Physics Type'),items:[for(final name in ['Pendulum','SpringPendulum'])DropdownMenuItem(value:name,child:Text(name))],onChanged:canEdit?(v){if(v!=null&&v!=spec.type)update(PuppetPathPhysics690.defaults(v));}:null));
        if(spec.type=='Pendulum'){
          for(final f in [('Gravity scale','gravity',spec.gravity),('Restore force','restore',spec.restore),('Damping','damping',spec.damping),('Input scale','inputScale',spec.inputScale),('Propagate scale','propagateScale',spec.propagate)]){
            widgets.add(_field('${model['path']}:${part.index}:physics:${f.$2}',f.$1,f.$3,canEdit,(v){final next={...fields,f.$2:v};if(f.$2=='restore')next.remove('restore_constant');if(f.$2=='inputScale')next.remove('input_scale');if(f.$2=='propagateScale')next.remove('propagate_scale');update(next);}));
          }
        }
      }catch(e){widgets.add(Text('$e',style:const TextStyle(fontSize:10)));}
      return widgets;
    }
    final inspector=panel('Inspector' ,multi732?batchInspector732():ListView(padding:const EdgeInsets.all(7),children:[Row(children:[Icon(part.mesh==null?Icons.account_tree_outlined:Icons.grid_on,size:15),Expanded(child:Text(part.name,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.bold))),tool('名前・属性編集',Icons.edit_outlined,editable?()=>helper.editPart(context,s,model,folder,doc,part):null)]),Text('${part.raw['type']??'Node'} / ${part.raw['uuid']??''}',style:const TextStyle(fontSize:10)),ExpansionTile(initiallyExpanded:true,tilePadding:EdgeInsets.zero,title: Text(avsMessage822(context,'gui.5ea37a051ccf6d2e'),style:TextStyle(fontSize:12)),children:[transformGroup('移動','trans',3,0),transformGroup('回転 (°)','rot',3,0,degrees:true),transformGroup('スケール','scale',2,1),_field('${model['path']}:${part.index}:z','ソート',(part.raw['zsort'] as num?)?.toDouble()??0,editable,(v)=>save(s,model,folder,doc.changed(part.index,(r)=>r['zsort']=v))), Text(avsMessage822(context,'gui.4e013cf41dce12c9'),style:TextStyle(fontSize:10))]),if(part.raw['type']=='SimplePhysics')physicsInspector637(),if(PuppetBone625.types.contains(part.raw['type']))boneInspector625(),if(pathSelected)ExpansionTile(initiallyExpanded:true,tilePadding:EdgeInsets.zero,title:const Text('PathDeformer',style:TextStyle(fontSize:12)),children:[CheckboxListTile(dense:true,contentPadding:EdgeInsets.zero,title:const Text('Dynamic mode(slow)',style:TextStyle(fontSize:12)),value:part.raw['dynamic_deformation']==true,onChanged:editable&&!testing&&armedIndex<0&&part.raw['physics']==null&&PuppetPath614.canSwitchDynamic708(doc,part.index,part.raw['dynamic_deformation']!=true)?(v){if(v!=null){try{save(s,model,folder,PuppetPath614.switchDynamic689(doc,part.index,v));}catch(e){report609(e);}}}:null),...pathPhysicsInspector690()]),if(gridSelected||pathSelected)...[depthInspector619(),boneSources625()],if(part.mesh!=null)ExpansionTile(initiallyExpanded:true,tilePadding:EdgeInsets.zero,title: Text(avsMessage822(context,'gui.e9c18330bb85fdd5'),style:TextStyle(fontSize:12)),children:[Row(children:[for(var i=0;i<3;i++)Expanded(child:Container(margin:const EdgeInsets.all(2),padding:const EdgeInsets.all(5),decoration:BoxDecoration(border:Border.all(color:Theme.of(context).dividerColor)),child:Text('${_puppetTextureLabelL10n(context,i)}\n${part.raw['textures'] is List&&i<(part.raw['textures'] as List).length&&(part.raw['textures'] as List)[i] is int&&(part.raw['textures'] as List)[i]>=0&&(part.raw['textures'] as List)[i]<doc.textureCount?avsMessage822(context,'gui.1c142da8d1bffd3d'):avsMessage822(context,'gui.bedc69ee35839f3c')}',textAlign:TextAlign.center,style:const TextStyle(fontSize:10))))]),_field('${model['path']}:${part.index}:opacity','不透明度',(part.raw['opacity'] as num?)?.toDouble()??1,editable,(v)=>save(s,model,folder,doc.changed(part.index,(r)=>r['opacity']=v.clamp(0,1)))),if(part.raw['type']=='Part')...[maskInspector615(),weldingInspector673()]]) ]));
    final params=panel('Parameters',ListView(padding:const EdgeInsets.all(5),children:[LayoutBuilder(builder:(ctx,c)=>Wrap(spacing:4,runSpacing:4,children:[for(var i=0;i<doc.parameters.length;i++)SizedBox(width:c.maxWidth>=210?(c.maxWidth-4)/2:c.maxWidth,child:_parameter(doc,i,editable,(next)=>save(s,model,folder,next)))])),if(doc.parameters.isEmpty) Padding(padding:EdgeInsets.all(8),child:Text(avsMessage822(context,'gui.be4157143cbd46bd'))),if(doc.parts.any((p)=>PuppetBone625.types.contains(p.raw['type']))) Text(avsMessage822(context,'gui.ac85a36aa214beca'),style:TextStyle(fontSize:11)),if(preview.unsupported>0)Text(avsFormat822(context,'format.a44be5878ca6aa21',{'v1': (preview.unsupported).toString()}),style:const TextStyle(fontSize:11))]),action:tool('ポーズを初期化',Icons.refresh,()=>setState(()=>pose.clear())));
    final rig626=PuppetBone625.types.contains(part.raw['type'])?PuppetBone625.rigOf(doc,part.index):null;
    final boneMesh626=meshMode&&rig626!=null&&!testing;
    final canvas=Column(children:[
      Expanded(child:Row(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        NijiViewportRail670(key:const ValueKey('niji-left-tools'),children:[
        tool('Resources',Icons.account_tree_outlined,()=>setState(()=>resourcesVisible=!resourcesVisible)),
        tool('通常表示',Icons.open_with,()=>setState((){meshMode=false;depthMode620=false;}),selected:!meshMode&&!depthView620),
        tool(rig626!=null?'Rest / ボーン端点編集':'頂点編集 (Points)',Icons.grid_on,testing?null:()=>setState((){meshMode=true;meshPan609=false;depthMode620=false;}),selected:meshMode&&!meshPan609&&!depthView620),
        tool('Depth / Adjust Vertex Depth',Icons.view_in_ar,(gridSelected||pathSelected)&&!testing&&armedIndex<0?()=>setState((){depthMode620=!depthMode620;meshMode=false;}):null,selected:depthView620),
        if(meshMode)tool('ビュー移動',Icons.pan_tool_outlined,()=>setState(()=>meshPan609=!meshPan609),selected:meshPan609),
        ]),
        Expanded(child:Column(children:[
      if(meshMode)Container(width:double.infinity,color:Theme.of(context).colorScheme.surfaceContainerHighest,padding:const EdgeInsets.symmetric(horizontal:6,vertical:3),child:Text(keyError??(key609==null?avsMessage822(context,'gui.3099e0ce005eef82'):avsFormat822(context,'format.9de62d5c12d07f86',{'v1': (keyLabel).toString()})),style:const TextStyle(fontSize:11))),
      Expanded(child:testing&&timeline642?PuppetTimelineView642(key:ValueKey('${model['path']}:${model['id']}:timeline642'),doc:doc,clip:model,tick:s.transport.tick,rate:s.transport.rate,nodes:s.items('nodes'),onAnimationChanged:s.writable&&!s.playing&&!saving&&s.transfers.editable(model['id'] as String)&&(s.snapshot['selection'] as List?)?.length==1&&(s.snapshot['selection'] as List).contains(model['id'])?(choice)=>s.command({'op':'set_puppet_animation648','id':model['id'],'animation':choice,'expected_revision':s.snapshot['revision']}):null):depthView620?depthCanvas620():ClipRect(child:ColoredBox(color:Theme.of(context).colorScheme.surface,child:InteractiveViewer(key:viewport674,transformationController:transform,minScale:.2,maxScale:8,panEnabled:!meshMode||meshPan609,scaleEnabled:!meshMode||meshPan609,child:testing&&doc.parts.any((p)=>p.raw['type']=='SimplePhysics'||(p.raw['type']=='PathDeformer'&&p.raw['physics']!=null))?_PuppetPhysicsCanvas638(key:ValueKey('${model['path']}:physics638'),doc:doc,base:effective):PuppetTextureCanvas(doc:shown,framing:doc,selected:testing?-1:part.index,meshBuilder:meshMode&&boneMesh626?(images)=>Stack(fit:StackFit.expand,children:[CustomPaint(painter:_PuppetWirePainter(shown,-1,false,Theme.of(context).colorScheme.primary,textures:images,frameDoc:doc)),PuppetBoneOverlay626(key:ValueKey('${model['path']}:bone:$rig626'),doc:doc,rig:rig626,selected:part.index,editable:boneActive625&&!meshPan609,onSelect:(i)=>s.puppet!.controls.selectPart(i),onMove:(i,t,v){boneCommit625(()=>PuppetBone626.moveRest(doc,i,t,v));s.puppet!.controls.selectPart(i);},onError:report609)]):meshMode&&part.raw['type']=='Node'&&key609!=null?null:meshMode&&gridSelected?gridCanvas613:meshMode&&pathSelected?pathCanvas614:meshMode?(images)=>PuppetMesh610(key:ValueKey('${model['path']}:${part.raw['uuid']}:${key609?.parameter}:${key609?.x}:${key609?.y}'),part:part,vertices:meshVertices,initialSelection729:meshPick729?.$1==doc&&meshPick729?.$2==part.index?meshPick729!.$3:const <int>{},sceneWorld:PuppetGridFrame613.world(doc),scenePainter:_PuppetWirePainter(shown,-1,false,Theme.of(context).colorScheme.primary,textures:images,frameDoc:doc,exclude:part.index),editable:meshEditable&&!meshPan609,topology:topology610&&!meshPan609,onMove:moveGroup610,onBrush:(weights,delta)=>moveGroup610(weights.keys.toSet(),delta,weights:weights),onTransform:transformGroup743,onInsert:insert610,onDelete:delete610,onDuplicate:duplicate745,onMerge:merge746,onSplitEdge:splitEdge747,onSplitEdges:splitEdges748,onFlipEdge:(a,b){if(!topology610)return;try{save(s,model,folder,PuppetEdge612.flip(doc,part.index,a,b));}catch(e){report609(e);}},onError:report609,texture:(part.raw['masked_by'] is List&&(part.raw['masked_by'] as List).isNotEmpty)||(part.raw['masks'] is List&&(part.raw['masks'] as List).isNotEmpty)||(part.raw['avs_clip_node'] is num&&(part.raw['avs_clip_node'] as num)>=0)||!puppetNormalBlend614(part.raw)?null:images[part.textureIndex]):null,onSelectPart:testing?null:(i){s.puppet!.controls.selectPart(i);}))))),
        if(!testing&&editable&&(part.mesh!=null||gridSelected||pathSelected||rig626!=null))
          Align(alignment:Alignment.centerLeft,child:TextButton.icon(
            key:const ValueKey('niji-edit-confirm'),
            onPressed:()=>setState((){meshMode=!(meshMode||depthView620);meshPan609=false;depthMode620=false;}),
            icon:Icon(meshMode||depthView620?Icons.check:Icons.grid_on,size:16),
            label:Text(meshMode||depthView620?avsMessage822(context,'gui.c3a9917dc83be757'):avsMessage822(context,'gui.4ad5387ef21fb65f')))),
        ])),
        NijiViewportRail670(key:const ValueKey('niji-right-options'),children:[
          tool('Tool Settings',Icons.tune,()=>setState((){resourcesVisible=true;page=4;inspectorOpen=false;}),selected:resourcesVisible&&page==4),
        if(key609!=null&&(gridSelected||pathSelected))tool('Depth → Deform Key',Icons.view_in_ar,editable&&!testing&&PuppetDepthBake622.allowed(doc,part.index)?bakeDepth622:null),
        if(key609!=null&&(gridSelected||pathSelected))tool('Depth → All Deform Keys',Icons.auto_fix_high,editable&&!testing&&keyError==null&&PuppetDepthBake622.allowed(doc,part.index)?()=>batchDepth623():null),
        if(key609!=null&&groupDepth624.isNotEmpty)tool('Depth → Group Deform Keys',Icons.auto_awesome,editable&&!testing&&keyError==null?()=>batchDepth623(group:true):null),
        if(key609!=null)PopupMenuButton<String>(tooltip:avsMessage822(context,'gui.e2a02e48d4b75d9e'),enabled:meshEditable||((gridSelected||pathSelected)&&editable&&!testing&&keyError==null),onSelected:keyAction609,itemBuilder:(_)=> [PopupMenuItem(value:'set',child:Text(avsMessage822(context,'gui.be31fbf94185eae7'))),PopupMenuItem(value:'reset',child:Text(avsMessage822(context,'gui.3120a0ff19dc2931'))),PopupMenuItem(value:'unset',child:Text(avsMessage822(context,'gui.a65f14639b74d130'))),PopupMenuItem(value:'invert',child:Text(avsMessage822(context,'gui.3f31fb38307ac54e'))),PopupMenuItem(value:'mirrorX',child:Text(avsMessage822(context,'gui.21a937aa81db8bc9'))),PopupMenuItem(value:'mirrorY',child:Text(avsMessage822(context,'gui.47386ceeec5ba46b'))),PopupMenuItem(value:'flipDeform',child:Text(avsMessage822(context,'gui.90167d4d353830f9'))),PopupMenuItem(value:'symmetrize',child:Text(avsMessage822(context,'gui.67b60bd3bbb05356'))),PopupMenuItem(value:'fill',child:Text(avsMessage822(context,'gui.64ba41bf94f07631'))),PopupMenuDivider(),PopupMenuItem(value:'Nearest',child:Text('Interpolation / Nearest')),PopupMenuItem(value:'Linear',child:Text('Interpolation / Linear')),PopupMenuItem(value:'Cubic',child:Text('Interpolation / Cubic')),PopupMenuItem(value:'Step',child:Text('Interpolation / Step'))],icon:const Icon(Icons.more_vert,size:16)),
        ]),
      ])),
      const Divider(height:1),
      NijiViewportControls670(controller:transform,enabled:!depthView620&&!(testing&&timeline642),children:[
        tool('表示をリセット',Icons.center_focus_strong,depthView620||testing&&timeline642?null:()=>transform.value=Matrix4.identity()),
        tool('INX / INP 保存',Icons.save_outlined,()=>export(doc,model['path'] as String)),
        tool('Animation Edit',Icons.animation,editable?()async{final rev=s.snapshot['revision'];final next=await showDialog<PuppetDocument>(context:context,builder:(_)=>PuppetAnimView643(doc:doc));if(next==null||!mounted)return;final current=DockServices.of(context);if(current.snapshot['revision']!=rev||!current.writable||current.playing||saving||!current.transfers.editable(model['id'] as String)){report609(StateError('Animation編集中に対象が変わりました'));return;}await save(current,model,folder,next);}:null),
        tool('Timeline / Animation',Icons.movie_outlined,()=>setState((){timeline642=!timeline642;if(timeline642){testing=true;meshMode=false;armed609=null;depthMode620=false;}}),selected:timeline642&&testing),
        tool('テストモード',Icons.play_arrow,()=>setState((){testing=!testing;timeline642=false;if(testing){meshMode=false;armed609=null;depthMode620=false;}}),selected:testing),
        tool('パラメータを初期化',Icons.refresh,()=>setState(()=>pose.clear())),
      ]),
      Padding(padding:const EdgeInsets.all(3),child:Text('${s.transfers.node(folder)?['name']??''} / ${part.name}  |  ${part.vertices.length~/2} vertices  /  ${part.indices.length~/3} triangles',style:const TextStyle(fontSize:11)))]);
    final tools=panel('Tool Settings',ListView(padding:const EdgeInsets.all(5),children:[Text(depthView620?'Depth / Adjust Vertex Depth':meshMode?'Points / $keyLabel':'Model view'),if(gridSelected)gridControls612(),if(pathSelected)pathControls614(),if(pathSelected&&meshMode) Text(avsMessage822(context,'gui.ae1863731aee298f')),if(gridSelected&&meshMode) Text(avsMessage822(context,'gui.10f5ff27cabd869a')),if(!gridSelected&&editable&&armedIndex<0&&doc.canWrapGrid613(part.index))PopupMenuButton<int>(tooltip:avsMessage822(context,'gui.e730d88838f126e1'),onSelected:(n){try{save(s,model,folder,doc.wrapGrid613(part.index,n));}catch(e){report609(e);}},itemBuilder:(_)=>[for(final n in [1,2,3,4,8])PopupMenuItem(value:n,child:Text(avsFormat822(context,'format.ae15348f88a1e112',{'v1': (n + 1).toString(), 'v2': (n + 1).toString()})))],child: ListTile(dense:true,leading:Icon(Icons.grid_on),title:Text(avsMessage822(context,'gui.cce403c45ce61768')))),if(editable&&armedIndex<0&&doc.canWrapGrid613(part.index))PopupMenuButton<int>(tooltip:avsMessage822(context,'gui.c738fc6ad15dd060'),onSelected:(n){try{save(s,model,folder,doc.wrapPath616(part.index,n));}catch(e){report609(e);}},itemBuilder:(_)=>[for(final n in [2,3,4,5,8])PopupMenuItem(value:n,child:Text(avsFormat822(context,'format.c3e3954d91e10483',{'v1': (n).toString()})))],child: ListTile(dense:true,leading:Icon(Icons.timeline),title:Text(avsMessage822(context,'gui.0e539cbfc4553674')))),if(editable&&armedIndex<0&&PuppetSkeleton636.allowed(doc,part.index))PopupMenuButton<int>(tooltip:'Skeleton / PathDeformer',onSelected:(n)=>skeleton636(s,model,folder,doc,part.index,n),itemBuilder:(_)=>[for(final n in [3,5,8])PopupMenuItem(value:n,child:Text(avsFormat822(context,'format.c58db04d377f36e8',{'v1': (n).toString()})))],child: ListTile(dense:true,leading:Icon(Icons.timeline),title:Text('Skeleton / PathDeformer'),subtitle:Text(avsMessage822(context,'gui.941492907183008a')))),if(boneMesh626) Text(avsMessage822(context,'gui.39ab5f0909c4980a')),if(meshMode&&!boneMesh626) Text(avsMessage822(context,'gui.8f0aad77e9bf2f8e')),if(meshMode&&key609!=null) Text(avsMessage822(context,'gui.7d012bf5c9780b33')),if(meshMode&&key609==null&&topology610&&PuppetGrid611.allowed(doc,part.index))PopupMenuButton<int>(tooltip:avsMessage822(context,'gui.f089a8a4aec1a4fd'),onSelected:(n){try{save(s,model,folder,PuppetGrid611.create(doc,part.index,n,n));}catch(e){report609(e);}},itemBuilder:(_)=>[for(final n in [2,3,4,8,16])PopupMenuItem(value:n,child:Text('$n × $n'))],child: ListTile(dense:true,leading:Icon(Icons.grid_on),title:Text(avsMessage822(context,'gui.60f6ae4d0520a5e2')))),if(meshMode&&key609==null&&topology610&&PuppetGrid611.allowed(doc,part.index))PopupMenuButton<int>(tooltip:'AutoMesh / Alpha Grid',onSelected:(n)=>autoMesh618(s,model,folder,doc,part.index,n),itemBuilder:(_)=>[for(final n in [4,8,16,32])PopupMenuItem(value:n,child:Text('$n × $n'))],child: ListTile(dense:true,leading:Icon(Icons.auto_awesome),title:Text('AutoMesh / Alpha Grid'),subtitle:Text(avsMessage822(context,'gui.06db23a60e2b3ef4')))),if(meshMode&&key609==null&&topology610&&PuppetGrid611.allowed(doc,part.index))PopupMenuButton<int>(tooltip:'AutoMesh / Compact Grid',onSelected:(n)=>autoMesh618(s,model,folder,doc,part.index,n,compact:true),itemBuilder:(_)=>[for(final n in [4,8,16,32])PopupMenuItem(value:n,child:Text('$n × $n'))],child: ListTile(dense:true,leading:Icon(Icons.auto_awesome),title:Text('AutoMesh / Compact Grid'),subtitle:Text(avsMessage822(context,'gui.67c26520fa870118')))),if(meshMode&&key609==null&&topology610&&PuppetGrid611.allowed(doc,part.index))PopupMenuButton<int>(tooltip:'AutoMesh / Contour (basic)',onSelected:(n)=>autoMesh618(s,model,folder,doc,part.index,n,contour:true),itemBuilder:(_)=>[for(final n in [16,32,64])PopupMenuItem(value:n,child:Text(avsFormat822(context,'format.349b4fd02a9cf1a6',{'v1': (n).toString(), 'v2': (n).toString()})))],child: ListTile(dense:true,leading:Icon(Icons.auto_awesome),title:Text('AutoMesh / Contour (basic)'),subtitle:Text(avsMessage822(context,'gui.f23406b9c5b22194')))),if(meshMode&&key609==null&&topology610&&PuppetGrid611.allowed(doc,part.index))PopupMenuButton<int>(tooltip:'AutoMesh / Optimum (basic)',onSelected:(n)=>autoMesh618(s,model,folder,doc,part.index,n,optimum:true),itemBuilder:(_)=>[for(final n in [6,12,24])PopupMenuItem(value:n,child:Text(avsFormat822(context,'format.381e0f39cd9cbe0a',{'v1': (n).toString()})))],child: ListTile(dense:true,leading:Icon(Icons.auto_awesome),title:Text('AutoMesh / Optimum (basic)'),subtitle:Text(avsMessage822(context,'gui.0c35ba93225a414a')))),if(meshMode&&key609==null)TextButton(onPressed:topology610&&doc.canSubdivide(part.index)?()=>save(s,model,folder,doc.subdivide(part.index)):null,child: Text(avsMessage822(context,'gui.14e2e12416c7ce8f'))),if(meshMode&&part.mesh!=null)for(var i=0;i<math.min(meshVertices.length~/2,256);i++)Row(children:[Text('$i',style:const TextStyle(fontSize:10)),for(var axis=0;axis<2;axis++)Expanded(child:_field('${model['path']}:${part.index}:$i:$axis:$keyLabel',axis==0?'X':'Y',meshVertices[i*2+axis],meshEditable,(v)=>move609(i,axis==0?Offset(v-meshVertices[i*2],0):Offset(0,v-meshVertices[i*2+1]))))]),if(meshMode&&part.vertices.length~/2>256) Text(avsMessage822(context,'gui.aaee86ce02556688')),if(meshMode&&!gridSelected&&!pathSelected) Text(avsMessage822(context,'gui.5dcd085254324c53')),if(!meshMode) Text(avsMessage822(context,'gui.13054be8141f368f')) ]));
    Future<void> editTracking680()async{
      final rev=s.snapshot['revision'];
      final driven=<int>{for(final n in doc.parts)if(n.raw['type']=='SimplePhysics'&&n.raw['param'] is int)n.raw['param'] as int};
      final next=await showNijiTrackingEditor680(context,doc,drivenIds:driven);
      if(next==null||!mounted)return;
      final current=DockServices.of(context);
      if(current.snapshot['revision']!=rev||!current.writable||current.playing||saving||!current.transfers.editable(model['id'] as String)){report609(StateError('Tracking編集中に対象が変わりました'));return;}
      await save(current,model,folder,next);
    }
    final history=panel('History / Tracking',ListView(padding:const EdgeInsets.all(4),children:[TextButton.icon(onPressed:editable?editTracking680:null,icon:const Icon(Icons.settings),label:const Text('Tracking')),Text(testing?avsMessage822(context,'gui.a9fafc984dabdaf8'):'Not in Test Mode'),Text('Revision ${s.snapshot['revision']}'), Text(avsMessage822(context,'gui.1333d656cc95cb3d'),style:TextStyle(fontSize:11)),Text(avsFormat822(context,'format.3cb9eeb0b6bd6c91',{'v1': (NijiSession607(doc).bindings.length).toString(), 'v2': (NijiSession607(doc).animations.length).toString()}),style:const TextStyle(fontSize:11)), Text(avsMessage822(context,'gui.0c68e1014645fdca'),style:TextStyle(fontSize:11))]));
    Future<void> autoPhysics676()async{
      final rev=s.snapshot['revision'];
      final eligible=doc.parts.where((p)=>PuppetAutoPhysics671.allowed(doc,p.index)).take(256).toList();
      final requests=<int,(String,String,bool)>{};
      final selectedId=part.raw['uuid'];
      if(selectedId is int&&eligible.any((p)=>p.raw['uuid']==selectedId))requests[selectedId]=('hair','top',false);
      final result=await showDialog<Map<int,(String,String,bool)>>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>AlertDialog(
        title:const Text('Auto-Physics / Material Review'),
        content:SizedBox(width:520,height:400,child:ListView(children:[
           Text(avsMessage822(context,'gui.68a9036dfdb78612')),
          for(final p in eligible)Builder(builder:(_){
            final id=p.raw['uuid'] as int,config=requests[id]??('hair','top',false);
            return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              CheckboxListTile(dense:true,contentPadding:EdgeInsets.zero,title:Text(p.name),value:requests.containsKey(id),onChanged:(v)=>refresh((){if(v==true&&requests.length<32){requests[id]=config;}else{requests.remove(id);}})),
              if(requests.containsKey(id))Wrap(spacing:12,crossAxisAlignment:WrapCrossAlignment.center,children:[
                DropdownButton<String>(value:config.$1,items:[for(final key in PuppetAutoPhysics671.profiles.keys)DropdownMenuItem(value:key,child:Text(key))],onChanged:(v){if(v!=null)refresh(()=>requests[id]=(v,config.$2,config.$3));}),
                DropdownButton<String>(value:config.$2,items:[for(final key in PuppetAutoPhysics671.directions.keys)DropdownMenuItem(value:key,child:Text(key))],onChanged:(v){if(v!=null)refresh(()=>requests[id]=(config.$1,v,config.$3));}),
                FilterChip(label:const Text('Two ends'),selected:config.$3,onSelected:(v)=>refresh(()=>requests[id]=(config.$1,config.$2,v))),
              ]),
            ]);
          }),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),FilledButton(onPressed:requests.isEmpty?null:()=>Navigator.pop(ctx,Map<int,(String,String,bool)>.of(requests)),child:Text('Generate (${requests.length})'))],
      )));
      if(result==null||!mounted)return;
      try{
        final next=await Isolate.run(()=>PuppetAutoPhysics671.createMany(doc,result));
        if(!mounted)return;
        final current=DockServices.of(context);
        if(current.snapshot['revision']!=rev||!current.writable||current.playing||saving||!current.transfers.editable(model['id'] as String)){report609(StateError('Auto-Physics処理中に対象が変わりました'));return;}
        await save(current,model,folder,next);
      }catch(e){if(mounted)report609(e);}
    }
    final add=PopupMenuButton<String>(tooltip:avsMessage822(context,'gui.2e4f75da2f20fd03'),icon:const Icon(Icons.add,size:18),enabled:editable,onSelected:(v){if(v=='autoPhysics676'){autoPhysics676();}else if(v.startsWith('autoPhysics671:')){try{final options=v.split(':');save(s,model,folder,PuppetAutoPhysics671.create(doc,part.index,options[1],twoEnds:options[2]=='two'));}catch(e){report609(e);}}else if(v=='autoPhysics637'){try{save(s,model,folder,PuppetPhysics637.autoRotate(doc,part.index));}catch(e){report609(e);}}else if(v=='physics637'||v=='spring637'){try{save(s,model,folder,PuppetPhysics637.create(doc,physicsParent637,parameter:armedIndex>=0?armedIndex:null,spring:v=='spring637'));}catch(e){report609(e);}}else if(v=='rig625'){boneCommit625(()=>PuppetBone625.addRoot(doc,part.index));}else if(v=='bone625'){boneCommit625(()=>PuppetBone625.addBone(doc,part.index));}else if(v=='path'){try{save(s,model,folder,doc.wrapPath616(part.index,3));}catch(e){report609(e);}}else if(v=='grid'){try{save(s,model,folder,doc.wrapGrid613(part.index,2));}catch(e){report609(e);}}else if(v=='node'){save(s,model,folder,doc.addNode(part.mesh==null?part.index:part.parent??0,'Node'));}else{save(s,model,folder,doc.addParameter608(xy:v.startsWith('2'),signed:v=='1signed'||v=='2signed'));}},itemBuilder:(_)=>[ PopupMenuItem(value:'node',child:Text(avsMessage822(context,'gui.75a6a0d159c6dfb2'))),PopupMenuItem(value:'physics637',enabled:PuppetPhysics637.canCreate(doc,physicsParent637),child:const Text('SimplePhysics / Pendulum')),PopupMenuItem(value:'spring637',enabled:PuppetPhysics637.canCreate(doc,physicsParent637),child:const Text('SimplePhysics / SpringPendulum (XY)')),PopupMenuItem(value:'autoPhysics637',enabled:!testing&&armedIndex<0&&PuppetPhysics637.canAutoRotate(doc,part.index),child: Text(avsMessage822(context,'gui.bdfabeacf1ce92f3'))),PopupMenuItem(value:'autoPhysics676',enabled:!testing&&armedIndex<0&&doc.parts.any((p)=>PuppetAutoPhysics671.allowed(doc,p.index)),child:const Text('Auto-Physics / Material Review…')),for(final material in PuppetAutoPhysics671.profiles.keys)PopupMenuItem(value:'autoPhysics671:$material:one',enabled:!testing&&armedIndex<0&&PuppetAutoPhysics671.allowed(doc,part.index),child:Text(avsFormat822(context,'format.630fa273d96a1967',{'v1': (material).toString()}))),PopupMenuItem(value:'autoPhysics671:sheet:two',enabled:!testing&&armedIndex<0&&PuppetAutoPhysics671.allowed(doc,part.index),child: Text(avsMessage822(context,'gui.1b7fe3e42dba88cf'))),PopupMenuItem(value:'rig625',enabled:boneActive625&&PuppetBone625.canRoot(doc,part.index),child:const Text('DepthRigRoot')),PopupMenuItem(value:'bone625',enabled:boneActive625&&PuppetBone625.canBone(doc,part.index),child:const Text('DepthBone')),PopupMenuItem(value:'grid',enabled:armedIndex<0&&doc.canWrapGrid613(part.index),child: Text(avsMessage822(context,'gui.cce403c45ce61768'))),PopupMenuItem(value:'path',enabled:armedIndex<0&&doc.canWrapGrid613(part.index),child: Text(avsMessage822(context,'gui.0e539cbfc4553674'))),const PopupMenuDivider(),PopupMenuItem(value:'1unsigned',child:Text(avsMessage822(context,'gui.0621d78a9cf6dd6e'))),PopupMenuItem(value:'1signed',child:Text(avsMessage822(context,'gui.74109bb9df9d81fe'))),PopupMenuItem(value:'2unsigned',child:Text(avsMessage822(context,'gui.027bd4633093977c'))),PopupMenuItem(value:'2signed',child:Text(avsMessage822(context,'gui.a5511fa606adcb62')))]);
    final picker=models.length<2?null:DropdownButton<String>(isExpanded:true,isDense:true,value:model['id'] as String,items:[for(final n in models)DropdownMenuItem(value:n['id'] as String,child:Text('${n['name']}',overflow:TextOverflow.ellipsis))],onChanged:(id){if(id!=null)s.select(id,false);});
    return resourceLayout608(nodes,params,inspector,tools,history,NijiViewportShortcut726(onExport:saving||s.playing?null:()=>export(doc,model['path'] as String),child:canvas),add:add,modelPicker:picker);
  }
  double _transformValue(PuppetPart part,String key,int index,double fallback){final tr=part.raw['transform'];final a=tr is Map?tr[key]:null;final v=a is List&&a.length>index?a[index]:null;return v is num?v.toDouble():fallback;}
  Widget _field(String key,String label,double value,bool enabled,ValueChanged<double> changed)=>TextFormField(key:ValueKey('$key:$value'),initialValue:value.toStringAsFixed(2),enabled:enabled,keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true),decoration:InputDecoration(labelText:label,isDense:true),style:const TextStyle(fontSize:12),onFieldSubmitted:(s){final v=double.tryParse(s);if(v!=null&&v.isFinite&&v.abs()<=1e9)changed(v);});
  Widget _parameter(PuppetDocument doc,int index,bool editable,ValueChanged<PuppetDocument> commit){final p=doc.parameters[index];try{
    final ax=PuppetAxis606.read(p,0),ay=p['is_vec2']==true?PuppetAxis606.read(p,1):null;
    final pos=pose[index]??(ax.normalized(ax.initial),ay?.normalized(ay.initial)??0.0),armed=armed609!=null&&armed609==p['uuid'];
    void update(double x,double y){final v=(x.clamp(0.0,1.0).toDouble(),y.clamp(0.0,1.0).toDouble());setState(()=>pose[index]=armed?PuppetKey609.nearest(doc,index,v).position(doc):v);}
    return DecoratedBox(decoration:BoxDecoration(border:Border.all(color:armed?Theme.of(context).colorScheme.primary:Colors.transparent)),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Row(children:[Expanded(child:Text('${p['name']??'Parameter'}',maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:11))),tool(armed?'Arm解除':'Arm / パラメータ編集',Icons.edit,editable&&!testing&&p['uuid'] is int?()=>setState((){armed609=armed?null:p['uuid'];if(!armed){pose[index]=PuppetKey609.nearest(doc,index,pos).position(doc);meshMode=true;meshPan609=false;depthMode620=false;inspectorOpen=false;}}):null,selected:armed)]),
      Text('${ax.value(pos.$1).toStringAsFixed(2)}${ay==null?'':'  ${ay.value(pos.$2).toStringAsFixed(2)}'}',style:const TextStyle(fontSize:11)),
      LayoutBuilder(builder:(ctx,c){final height=ay==null?25.0:64.0;void move(Offset local)=>update((local.dx-8)/math.max(1,c.maxWidth-16),ay==null?0:1-(local.dy-8)/(height-16));return GestureDetector(onTapDown:(d)=>move(d.localPosition),onPanUpdate:(d)=>move(d.localPosition),child:CustomPaint(size:Size(c.maxWidth,height),painter:_PuppetParameterGrid606(ax.points,ay?.points??const [0],pos,p,Theme.of(context).colorScheme.onSurface)));}),
      if(editable)TextButton(onPressed:()=>commit(doc.editRoot((r){final target=(r['param'] as List)[index] as Json;final old=target['defaults'];target['defaults']=old is List?List<dynamic>.generate(math.max(old.length,ay==null?1:2),(j)=>j==0?ax.value(pos.$1):j==1&&ay!=null?ay.value(pos.$2):j<old.length?old[j]:0.0):ay==null?ax.value(pos.$1):[ax.value(pos.$1),ay.value(pos.$2)];})),style:TextButton.styleFrom(visualDensity:VisualDensity.compact,padding:EdgeInsets.zero,minimumSize:const Size(0,24)),child: Text(avsMessage822(context,'gui.83c7e4c87fd007d5'),style:TextStyle(fontSize:10)))]));
  }catch(_){return ListTile(dense:true,title:Text('${p['name']}'),subtitle: Text(avsMessage822(context,'gui.1f85a1a925df6291')));}}

}
class _PuppetParameterGrid606 extends CustomPainter{
  _PuppetParameterGrid606(this.x,this.y,this.pos,this.param,this.color);final List<double>x,y;final (double,double)pos;final Json param;final Color color;
  @override void paint(Canvas c,Size s){Offset pt(double a,double b)=>Offset(8+a*(s.width-16),y.length==1?s.height/2:8+(1-b)*(s.height-16));final line=Paint()..color=color.withValues(alpha:.4)..strokeWidth=1;for(final a in x){c.drawLine(pt(a,y.first),pt(a,y.last),line);}for(final b in y){c.drawLine(pt(x.first,b),pt(x.last,b),line);}for(var i=0;i<x.length;i++){for(var j=0;j<y.length;j++){var defined=false;final bs=param['bindings'];if(bs is List){for(final b in bs){final grid=b is Map?b['isSet']:null;if(grid is List&&i<grid.length&&grid[i] is List&&j<(grid[i] as List).length&&grid[i][j]==true){defined=true;break;}}}c.drawCircle(pt(x[i],y[j]),3.2,Paint()..color=defined?Colors.amber:Colors.grey);}}c.drawCircle(pt(pos.$1,pos.$2),4.5,Paint()..color=Colors.redAccent);}
  @override bool shouldRepaint(covariant _PuppetParameterGrid606 old)=>true;
}

class _PathPaint614 extends CustomPainter {
  _PathPaint614(this.part,this.doc,this.points,this.color,this.spline);
  final bool spline;
  final PuppetPart part;final PuppetDocument doc;final List<Offset> points;final Color color;
  @override void paint(Canvas canvas,Size size){final world=PuppetGridFrame613.world(doc);if(world.isEmpty||size.isEmpty)return;final frame=PuppetGridFrame613(part,size,world);Offset p(Offset v)=>frame.screen(v.dx,v.dy);final line=Paint()..color=color..style=PaintingStyle.stroke..strokeWidth=1.5;final curve=Path();for(var i=0;i<=64;i++){final q=p(PuppetPath614.evaluate(points,i/64,spline:spline));if(i==0){curve.moveTo(q.dx,q.dy);}else{curve.lineTo(q.dx,q.dy);}}canvas.drawPath(curve,line);for(var i=0;i<points.length;i++){final q=p(points[i]);if(i>0)canvas.drawLine(p(points[i-1]),q,Paint()..color=color.withAlpha(100)..strokeWidth=1);canvas.drawCircle(q,4,Paint()..color=color);}}
  @override bool shouldRepaint(covariant _PathPaint614 old)=>true;
}

class _PathOverlay614 extends StatefulWidget {
  const _PathOverlay614({super.key,required this.part,required this.doc,required this.points,required this.rest,required this.spline,required this.editable,required this.defineEditable,required this.armed,required this.onMove,required this.onDefine,required this.onError,required this.display,required this.images,required this.preview729,required this.onPick729});
  final PuppetPart part;final PuppetDocument doc;final List<Offset> points,rest;
  final bool spline,editable,defineEditable,armed;
  final ValueChanged<List<Offset>> onMove,onDefine;final ValueChanged<Object> onError;
  final PuppetDocument display;final Map<int,ui.Image> images;
  final PuppetDocument Function(List<Offset>,bool) preview729;final void Function(int,int?) onPick729;
  @override State<_PathOverlay614> createState()=>_PathOverlayState614();
}
class _PathOverlayState614 extends State<_PathOverlay614>{
  final focus=FocusNode(debugLabel:'Path tool');
  late bool defining=!widget.armed;
  bool rotateMode=false,shiftMode=false,shiftDrag=false,pickMode729=false;
  int? drag,pivot;Offset? down;Offset delta=Offset.zero;PuppetGridFrame613? frozen;List<Offset>? draft;
  List<Offset> get base=>defining?widget.rest:widget.points;
  bool get active=>defining?widget.defineEditable:widget.editable;
  void reset(){drag=null;down=null;delta=Offset.zero;frozen=null;draft=null;shiftDrag=false;}
  void switchMode(bool value){setState((){reset();pivot=null;rotateMode=false;defining=value;});}
  @override void dispose(){focus.dispose();super.dispose();}
  @override void didUpdateWidget(covariant _PathOverlay614 old){super.didUpdateWidget(old);if(old.doc!=widget.doc||old.points.length!=widget.points.length||!old.points.asMap().entries.every((e)=>e.value==widget.points[e.key])||old.editable!=widget.editable||old.defineEditable!=widget.defineEditable)reset();if(old.points.length!=widget.points.length||old.armed!=widget.armed){pivot=null;rotateMode=false;defining=!widget.armed;}}
  void commit(List<Offset> points){try{PuppetPathEdit728.validate(points);if(points.length==base.length&&List.generate(points.length,(i)=>points[i]==base[i]).every((v)=>v))return;if(defining){if(widget.defineEditable)widget.onDefine(points);}else if(widget.editable){widget.onMove(points);}}catch(e){widget.onError(e);}}
  void updateDraft(Offset d){final i=drag!;delta+=d;final points=List<Offset>.of(base);if(pivot!=null){draft=PuppetPathEdit728.rotate(points,pivot!,i,points[i],points[i]+delta);}else{points[i]=shiftDrag?PuppetPathEdit728.along(widget.rest,points[i]+delta,spline:widget.spline):points[i]+delta;draft=points;}}
  @override Widget build(BuildContext context)=>LayoutBuilder(builder:(ctx,c){
    final world=PuppetGridFrame613.world(widget.doc);if(world.isEmpty||c.maxWidth<1||c.maxHeight<1)return const SizedBox.shrink();
    final frame=frozen??PuppetGridFrame613(widget.part,Size(c.maxWidth,c.maxHeight),world),points=draft??base;
    int? hit(Offset p)=>frame.hit([for(final q in base)...[q.dx,q.dy]],p);
    void togglePivot(int i){setState((){reset();pivot=pivot==i?null:i;rotateMode=false;});}
    void pick729(Offset p){
      final i=hitPuppetPart608(widget.display,widget.doc,frame.size,p);if(i==null)return;
      // Only descendants of the current Path; use the existing mesh editor.
      var parent=widget.doc.parts[i].parent;while(parent!=null&&parent!=widget.part.index){parent=widget.doc.parts[parent].parent;}
      if(parent!=widget.part.index)return;
      final target=widget.display.parts[i],f=PuppetGridFrame613(target,frame.size,world);
      widget.onPick729(i,f.hit(target.vertices,p));
    }
    void selectPivot(Offset p){if(pickMode729||HardwareKeyboard.instance.isAltPressed){pick729(p);return;}if(!active)return;final i=hit(p);if(i!=null&&(rotateMode||HardwareKeyboard.instance.isControlPressed))togglePivot(i);}
    PuppetDocument display729=widget.display;String? previewError729;
    // Evaluated from an immutable candidate once per widget build, never saved
    // or stepped through a runtime physics session during pointer movement.
    if(draft!=null){try{display729=widget.preview729(draft!,defining);}catch(e){previewError729='$e';}}
    return Focus(focusNode:focus,onKeyEvent:(_,e){if(e is KeyDownEvent&&e.logicalKey==LogicalKeyboardKey.tab&&!HardwareKeyboard.instance.isControlPressed&&!HardwareKeyboard.instance.isAltPressed&&!HardwareKeyboard.instance.isMetaPressed){switchMode(!defining);return KeyEventResult.handled;}return KeyEventResult.ignored;},child:Stack(fit:StackFit.expand,children:[
      IgnorePointer(child:CustomPaint(painter:_PuppetWirePainter(display729,-1,false,Theme.of(context).colorScheme.primary,textures:widget.images,frameDoc:widget.doc))),
      GestureDetector(behavior:HitTestBehavior.opaque,
        onTapDown:(d){focus.requestFocus();},onTapUp:(d)=>selectPivot(d.localPosition),
        onDoubleTapDown:defining&&active&&!pickMode729?(d)=>down=d.localPosition:null,
        onDoubleTap:defining&&active&&!pickMode729?(){final pos=down;setState(reset);if(pos==null||rotateMode||HardwareKeyboard.instance.isControlPressed||HardwareKeyboard.instance.isAltPressed)return;try{final i=hit(pos),local=base.first+frame.localDelta(pos-frame.screen(base.first.dx,base.first.dy));final next=i==null?PuppetPathEdit728.insert(base,local):PuppetPathEdit728.remove(base,i);setState(()=>pivot=null);commit(next);}catch(e){widget.onError(e);}}:null,
        onPanDown:active?(d){focus.requestFocus();down=d.localPosition;}:null,
        onPanStart:active?(d){if(pickMode729||HardwareKeyboard.instance.isAltPressed)return;final start=down??d.localPosition,i=hit(start);if(i==null||i==pivot)return;if(rotateMode||HardwareKeyboard.instance.isControlPressed){togglePivot(i);return;}try{final v=frame.localDelta(d.localPosition-start);setState((){drag=i;delta=Offset.zero;frozen=frame;shiftDrag=shiftMode||HardwareKeyboard.instance.isShiftPressed;updateDraft(v);});}catch(e){setState(reset);widget.onError(e);}}:null,
        onPanUpdate:active?(d){if(drag==null)return;try{final v=frame.localDelta(d.delta);setState(()=>updateDraft(v));}catch(e){setState(reset);widget.onError(e);}}:null,
        onPanEnd:active?(_){final next=draft,changed=delta!=Offset.zero;setState(reset);if(next!=null&&changed)commit(next);}:null,onPanCancel:()=>setState(reset),
        child:CustomPaint(painter:_PathPaint614(widget.part,widget.doc,points,Theme.of(context).colorScheme.primary,widget.spline),child:const SizedBox.expand())),
      if(pivot!=null&&pivot!<points.length)Positioned(left:frame.screen(points[pivot!].dx,points[pivot!].dy).dx-8,top:frame.screen(points[pivot!].dx,points[pivot!].dy).dy-8,child:IgnorePointer(child:Container(width:16,height:16,decoration:BoxDecoration(shape:BoxShape.circle,border:Border.all(color:Theme.of(context).colorScheme.tertiary,width:2))))),
      Positioned(left:4,top:4,child:Material(color:Theme.of(context).colorScheme.surface,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(8)),child:Row(mainAxisSize:MainAxisSize.min,children:[
        IconButton(tooltip:'Define paths (Tab)',isSelected:defining,icon:const Icon(Icons.timeline),onPressed:(){focus.requestFocus();switchMode(true);}),
        IconButton(tooltip:'Transform path (Tab)',isSelected:!defining,icon:const Icon(Icons.gesture),onPressed:(){focus.requestFocus();switchMode(false);}),
        IconButton(tooltip:'Set rotation center (Ctrl)',isSelected:rotateMode||pivot!=null,icon:const Icon(Icons.rotate_right),onPressed:active?(){focus.requestFocus();setState((){reset();if(pivot!=null){pivot=null;rotateMode=false;}else{rotateMode=!rotateMode;}});}:null),
        IconButton(tooltip:'Select child mesh (Alt)',isSelected:pickMode729,icon:const Icon(Icons.ads_click),onPressed:(){focus.requestFocus();setState((){reset();pickMode729=!pickMode729;});}),
        IconButton(tooltip:'Move points along the path (Shift)',isSelected:shiftMode,icon:const Icon(Icons.swap_horiz),onPressed:active?(){focus.requestFocus();setState(()=>shiftMode=!shiftMode);}:null),
      ]))),
      if(previewError729!=null)Positioned(left:8,bottom:28,right:8,child:IgnorePointer(child:Text('Preview: $previewError729',maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:11)))),
      if(!active)Positioned(left:8,bottom:8,child:IgnorePointer(child:Text(defining?'Define: unrigged Path only':'Transform: Arm a supported key',style:const TextStyle(fontSize:11))))
    ]));
  });
}

String _puppetTextureLabelL10n(BuildContext context,int i)=>[avsText822(context,'色相','Hue'),avsText822(context,'発光','Emission'),avsText822(context,'バンプ','Bump')][i];
