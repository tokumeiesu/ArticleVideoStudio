import 'avs_language822.dart';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show compute;
import 'core.dart';
import 'dock_services.dart';
import 'modeling_chrome.dart' show modelingAxisVector;
import 'scene_curve_editor851.dart';
import 'scene_key_track846.dart';
import 'scene_rigid_motion873.dart';
import 'scene_rigid_surface875.dart';
import 'scene_rigid_edge876.dart';
import 'scene_rigid_world881.dart';
import 'scene_rigid_hull_mesh887.dart';
import 'scene_rigid_kinematic889.dart';
import 'rigid_rotation884.dart';
import 'rigid_angular885.dart';
import 'mesh_editor.dart' show MeshDocument;

/// Bounded analytical 1D active rigid-body drop; uses origin/plane contact,
/// not a mesh solver. Keys are ordinary shared scene curves, never a live
/// project clock or an independently stepping simulation scene.
List<SceneCurveKey851> rigidDropKeys872({required int first,required int last,
    required int rate,required double z,required double plane,
    required double gravity,required double restitution}) {
  if(rate<1||first<0||last<=first||last-first>30*rate||
      [z,plane,gravity,restitution].any((n)=>!n.isFinite)||
      z>1000||plane< -1000||z<plane||gravity<=0||gravity>100||
      restitution<0||restitution>1) {
    throw const FormatException('開始位置、平面、重力、反発、尺を確認してください（最大30秒）');
  }
  final impact=math.sqrt(2*(z-plane)/gravity);
  final inv=gravity*impact;
  final duration=(last-first)/rate;
  final phases=<({double start,double end,double velocity,bool fromPlane})>[];
  if(impact>0)phases.add((start:0.0,end:impact,velocity:0.0,fromPlane:false));
  var start=impact,up=inv*restitution;
  for(var b=0;start<duration&&up>.025&&b<96;b++){
    final end=start+2*up/gravity;
    phases.add((start:start,end:end,velocity:up,fromPlane:true));
    start=end;up*=restitution;
  }
  final step=math.max(1,(rate/30).round());
  final times=<int>{first,last};
  final contact=<int>{};
  for(var t=first;t<last;t+=step){times.add(t);}
  void marker(double at,{bool ground=false}){
    final t=first+(at*rate).round();
    if(t>=first&&t<=last){
      times.add(t);
      if(ground&&t>first){contact.add(t);}
    }
  }
  for(final p in phases){
    marker(p.start);
    if(p.fromPlane)marker(p.start+p.velocity/gravity);
    marker(p.end,ground:true);
  }
  double sample(int tick){
    if(tick==first)return z;
    if(contact.contains(tick))return plane;
    final t=(tick-first)/rate;
    for(final p in phases){
      if(t>=p.start&&t<p.end){
        final dt=t-p.start;
        return math.max(plane,(p.fromPlane?plane:z)+p.velocity*dt-.5*gravity*dt*dt);
      }
    }
    return plane;
  }
  final ticks=times.toList()..sort();
  return [for(final tick in ticks)SceneCurveKey851(tick,sample(tick))];
}

// The Blender-facing viewport remaps display Z to the native Y-up scene.
int get _rigidUpAxis872=>modelingAxisVector(2).indexOf(1);
String get rigidUpTrack872=>'location_${'xyz'[_rigidUpAxis872]}';

bool canBakeRigid872(Json node){
  final legacy=node['legacy'];
  if(legacy is! Map)return true;
  return legacy['scene_parent_v1']==null&&
    legacy['scene_parent_animation_v1']!=true&&legacy['scene_relative_bind_v1']==null&&
    (legacy['scene_pose_keys_v1'] as List?)?.isNotEmpty!=true&&
    sceneCurves851(node)[rigidUpTrack872]?.isNotEmpty!=true;
}

bool canBakeRigid875(Json node)=>staticPassiveModel875({'legacy':{if(node['legacy'] case final Map l)...l,'scene_curves851':const {}}})&&sceneCurves851(node)['location_z']?.isNotEmpty!=true;

// An override is a dialog-only draft, never an AVSM scene property.
// Static, projected collider dimensions. This is a spherical envelope or
// one-sided support distance along the plane normal, not mesh contact solving.
double rigidExtentFromGeometry879(List<List<double>> world,List<double> center,
    List<double> normal,RigidCollision873 shape){
  if(shape==RigidCollision873.origin)return 0;
  var reach=0.0;
  for(final v in world){
    final d=[for(var i=0;i<3;i++)v[i]-center[i]];
    if(d.any((x)=>!x.isFinite))throw const FormatException('物体の寸法を取得できません。');
    reach=math.max(reach,shape==RigidCollision873.sphere?
      math.sqrt(d.fold<double>(0,(x,y)=>x+y*y)):-List.generate(3,(i)=>d[i]*normal[i]).reduce((a,b)=>a+b));
  }
  if(reach<.001||reach>100)throw const FormatException('接触寸法は0.001〜100の範囲です。手動値も指定できます。');
  return reach;
}
class _RigidSettings878 {
  _RigidSettings878(this.shape,this.size,this.rest,this.friction,this.fromGeometry,List<String> velocity):velocity=List.of(velocity);
  RigidCollision873 shape;
  String size,rest,friction;
  bool fromGeometry;
  final List<String> velocity;
}
class RigidSubject877 {
  const RigidSubject877(this.node,this.track,this.pose);
  final Json node,pose;
  final SceneKeyTrack846 track;
}
class SceneRigidBakePanel872 extends StatelessWidget{
  const SceneRigidBakePanel872({super.key,required this.folder,required this.node,
    required this.track,required this.pose,required this.enabled,this.models=const [],this.worldVertex,this.extraBodies=const []});
  final String folder;
  final Json node,pose;
  final SceneKeyTrack846 track;
  final bool enabled;
  final List<Json> models;
  final List<RigidSubject877> extraBodies;
  List<RigidSubject877> get bodies=>[RigidSubject877(node,track,pose),...extraBodies];
  bool get able=>bodies.length<=16&&bodies.every((b)=>!rigidPassiveRegistered883(b.node)&&canBakeRigid875(b.node)&&!b.track.repeat);
  final List<double> Function(Json,MeshDocument,List<double>)? worldVertex;
  @override Widget build(BuildContext context){
    final services=DockServices.of(context);
    final raw=services.snapshot['scene_rigid_preview882'];
    final cached=raw is Map && raw['folder']==folder ? raw : null;
    final bodyIds=(cached?['body_ids'] as List?)?.whereType<String>().toSet();
    final selectedIds=(services.snapshot['selection'] as List?)?.whereType<String>().toSet() ?? <String>{};
    final sameSelection=bodyIds==null ||
      (bodyIds.length==selectedIds.length && selectedIds.containsAll(bodyIds));
    final rate=((services.snapshot['project'] as Map?)?['tick_rate'] as num?)?.toDouble() ?? 0;
    String time(Object? tick)=>tick is num && rate>0?'${(tick/rate).toStringAsFixed(2)} 秒':'–';
    return ExpansionTile(
      subtitle:cached==null?null: Text(avsMessage822(context,'gui.c328beb250df3437'),
        key:ValueKey('rigid-world-preview-active882')),
      title: Text(avsMessage822(context,'gui.323e568bb22437b7')),
      children:[
         Text(avsMessage822(context,'gui.2bae155561a064dc'),style:TextStyle(fontSize:11)),
        if(extraBodies.isNotEmpty)Text(avsFormat822(context,'format.30c10aefa5a80e51',{'v1': (bodies.length).toString()}),style:const TextStyle(fontSize:11)),
        TextButton.icon(icon:const Icon(Icons.sports_baseball_outlined),
          label: Text(avsMessage822(context,'gui.3cbfbc4be37b6c82')),
          onPressed:enabled&&able?()=>_bake(context):null),
        TextButton.icon(key:const ValueKey('rigid-interactions881'),
          icon:const Icon(Icons.blur_circular),
          label: Text(avsMessage822(context,'gui.eadc4d4be23084d3')),
          onPressed:enabled&&able?()=>_bakeWorld881(context):null),
        if(cached!=null) ...[
          Text(avsFormat822(context,'format.b04f155151226185',{'v1': (cached['body_count'] ?? '–').toString(), 'v2': (time(cached['start_tick'])).toString(), 'v3': (time(cached['end_tick'])).toString()}),
            key:const ValueKey('rigid-world-preview-range882')),
           Text(avsMessage822(context,'gui.853449a812a780e1'),
            style:TextStyle(fontSize:11)),
          TextButton.icon(key:const ValueKey('rigid-world-preview-commit882'),
            icon:const Icon(Icons.key),
            label: Text(avsMessage822(context,'gui.af41cd43687423a4')),
            onPressed:sameSelection&&services.writable&&!services.playing
              ?()=>services.command({'op':'bake_scene_rigid_preview882','folder':folder,
                'expected_revision':services.snapshot['revision']}):null),
          if(!sameSelection) Text(avsMessage822(context,'gui.6dbe498518e7d395'),
            style:TextStyle(fontSize:11)),
          TextButton.icon(key:const ValueKey('rigid-world-preview-clear882'),icon:const Icon(Icons.clear),
            label: Text(avsMessage822(context,'gui.228531b4bfcd3472')),
            onPressed:!services.busy&&!services.playing
              ?()=>services.command({'op':'clear_scene_rigid_preview882'}):null),
        ],
        if(bodies.any((b)=>rigidPassiveRegistered883(b.node)))
           Text(avsMessage822(context,'gui.d719075777fa1b98'),style:TextStyle(fontSize:11))
        else if(!able) Text(avsMessage822(context,'gui.326e37d1dd9cef5e'),style:TextStyle(fontSize:11)),
      ]);
  }
  Future<void> _bakeWorld881(BuildContext context) async {
    final services = DockServices.of(context);
    final snapshot = services.snapshot;
    final start = snapshot['tick'] as int?;
    final rev = snapshot['revision'];
    final selection = jsonEncode(snapshot['selection']);
    final rate = ((snapshot['project'] as Map?)?['tick_rate'] ?? 1000) as int;
    final selected = bodies;
    if (start == null || rate < 1 || !able ||
        selected.any((b) => b.track.sourceAt(start) == null)) return;
    final maxTicks = math.min((RigidWorld881.maxSeconds * rate).floor(), selected.map((b) =>
      math.min(b.track.right, b.track.start + b.track.span) - start - 1
    ).reduce(math.min));
    if (maxTicks < 1) return;
    final draft = <String, Map<String, String>>{
      for (final b in selected) b.node['id'] as String: {
        ..._guiDraft881(b.node),
      },
    };
    // Cached evaluation is displayed but is not a new starting pose.
    // Starting another solve never feeds the old simulation back into itself.
    final previous=snapshot['scene_rigid_preview882'];
    List<double> initialPosition(RigidSubject877 b) {
      final legacy=b.node['legacy'];
      final saved=legacy is Map?legacy['scene_pose_v1']:null;
      final ids=previous is Map && previous['folder']==folder?previous['body_ids']:null;
      final cachedBody=previous is Map && previous['folder']==folder &&
          (ids is! List || ids.contains(b.node['id']));
      final raw=cachedBody?(saved is Map?saved['location']:null):b.pose['location'];
      return raw is List && raw.length==3 && raw.every((v)=>v is num)
        ?raw.map((v)=>(v as num).toDouble()).toList():[0,0,0];
    }
    final positions={for(final b in selected)b.node['id'] as String:initialPosition(b)};
    final bodyById={for(final b in selected)b.node['id'] as String:b};
    final minHeight = positions.values.map((v)=>v[2]).reduce(math.min);
    String seconds = (maxTicks/rate).toStringAsPrecision(12);
    String ground = math.min(0.0,minHeight-.5).toString();
    String groundHalf = '100';
    String gravity = '9.81';
    String outputFps = '30';
    var active = draft.keys.first;
    final project=(snapshot['project'] as Json?)??const <String,dynamic>{};
    final passiveCount=models.where(rigidPassiveRegistered883).length;
    final animatedCount=models.where(isKinematicRigid889).length;
    var hasFloor = !models.any((model)=>rigidPassiveRegistered883(model)&&
        (sceneKeyTrack846(project,model['id'] as String?)?.contains(start)??false));
    var solving = false;
    var previewOnly = false;
    var error = '';
    double numIn(String raw,double min,double max,String label) {
      final v=double.tryParse(raw.trim());
      if(v==null || !v.isFinite || v<min || v>max) {
        throw FormatException('$label は $min から $max の数値を指定してください。');
      }
      return v;
    }
    final result = await showDialog<({List<Json> edits,int end,bool preview})>(
      context:context,builder:(dialog)=>StatefulBuilder(builder:(ctx,set){
      final values=draft[active]!;
      Widget field(String label,String id,String value,ValueChanged<String> edit) =>
        TextFormField(key:ValueKey(id),initialValue:value,onChanged:edit,
          decoration:InputDecoration(labelText:label),
          keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true));
      Widget bodyField(String label,String id)=>field(label,'rigid-world-$active-$id',
        values[id]!,(v)=>values[id]=v);
      return AlertDialog(
        title: Text(avsMessage822(context,'gui.222fd00644e2e83d')),
        content:SizedBox(width:480,child:SingleChildScrollView(child:Column(
          mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,
          children:[
            SegmentedButton<bool>(
              key:const ValueKey('rigid-world-output882'),
              segments: [
                ButtonSegment(value:true,label:Text(avsMessage822(context,'gui.17ad9a8e497528aa'))),
                ButtonSegment(value:false,label:Text(avsMessage822(context,'gui.82474813c3e61c99'))),
              ],
              selected:{previewOnly},
              onSelectionChanged:solving?null:(choice)=>set(()=>previewOnly=choice.single),
            ),
            if(previewOnly) Text(avsMessage822(context,'gui.d2c5181335a157bf')),
             Text(avsMessage822(context,'gui.b383dedce4ac8f2b')),
             Text(avsMessage822(context,'gui.572787fce1c40357')),
            DropdownButtonFormField<String>(
              key:const ValueKey('rigid-world-active881'),initialValue:active,
              decoration: InputDecoration(labelText:avsMessage822(context,'gui.e1abebaeb14c1de1')),
              items:[for(final b in selected) DropdownMenuItem(value:b.node['id'] as String,
                child:Text(b.node['name'] as String? ?? b.node['id'] as String))],
              onChanged:(id){if(id!=null)set(()=>active=id);}),
            DropdownButtonFormField<String>(
              key:ValueKey(('rigid-world-shape881',active)),initialValue:values['shape'],
              decoration: InputDecoration(labelText:avsMessage822(context,'gui.c4ed5361815e6622')),
              items: [DropdownMenuItem(value:'sphere',child:Text(avsMessage822(context,'gui.4041da126ea26be7'))),
                DropdownMenuItem(value:'box',child:Text(avsMessage822(context,'gui.f22ebd2569133720')))],
              onChanged:(v){if(v!=null)set(()=>values['shape']=v);}),
            if(values['shape']=='sphere')bodyField('球の半径','x') else
              Row(children:[for(final a in ['x','y','z']) Expanded(child:bodyField('ローカル半寸法 ${a.toUpperCase()}',a))]),
            if(values['shape']=='box') SwitchListTile(key:ValueKey(('rigid-angular-preview885',active)),
              dense:true,title: Text(avsMessage822(context,'gui.888ab6be294c3aad')),
              subtitle: Text(avsMessage822(context,'gui.ad2d088d39b5d10a')),
              value:values['angular']=='true',onChanged:solving?null:(v)=>set(()=>values['angular']='$v')),
            bodyField('質量 (Mass)','mass'),
            bodyField('反発 (Bounciness)','bounce'),
            bodyField('摩擦 (Friction)','friction'),
            Row(children:[for(final a in ['x','y','z']) Expanded(child:bodyField('初速 ${a.toUpperCase()}','v$a'))]),
            const Divider(),
            if(passiveCount>0) Text(avsFormat822(context,'format.8be58509dbe486eb',{'v1': (passiveCount).toString()}),
              key:const ValueKey('rigid-scene-passive-count883')),
            if(animatedCount>0)Text(avsFormat822(context,'format.4ae39bbe70f34261',{'v1': (animatedCount).toString()}),
              key:const ValueKey('rigid-889-animated-count')),
            SwitchListTile(key:const ValueKey('rigid-world-floor881'),dense:true,
              title: Text(avsMessage822(context,'gui.33bf70a5eb241722')),value:hasFloor,
              onChanged:solving?null:(v)=>set(()=>hasFloor=v)),
            if(hasFloor) ...[
              field('固定床の高さ Z','rigid-world-ground881',ground,(v)=>ground=v),
              field('固定床の半幅（XY、原点中心）','rigid-world-ground-half881',groundHalf,(v)=>groundHalf=v),
            ],
            field('重力','rigid-world-gravity881',gravity,(v)=>gravity=v),
            field('ベイク範囲（秒）','rigid-world-duration881',seconds,(v)=>seconds=v),
            field('ベイク FPS（1–60）','rigid-world-fps881',outputFps,(v)=>outputFps=v),
          ],
        ))),
        actions:[
          if(error.isNotEmpty)Text(error,key:const ValueKey('rigid-world-error881'),
            style:TextStyle(color:Theme.of(ctx).colorScheme.error)),
          TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),
          FilledButton(key:const ValueKey('rigid-world-bake881'),onPressed:solving?null:() async {
            try {
              final dt=math.min(maxTicks,(numIn(seconds,1/rate,maxTicks/rate+1e-9,'範囲')*rate).round());
              final fps=int.tryParse(outputFps.trim());
              if(fps==null || fps<1 || fps>60)throw const FormatException('ベイク FPS は1～60の整数を指定してください。');
              final spinning=draft.values.any((d)=>d['shape']=='box'&&d['angular']=='true');
              if(spinning&&fps<24)throw const FormatException('角運動のベイクFPSは24〜60に設定してください。');
              final z=hasFloor?numIn(ground,-1000,1000,'床の高さ Z'):null;
              final half=hasFloor?numIn(groundHalf,.01,100,'床の半幅'):null;
              final passive=rigidSceneColliders883(models,project,start,start+dt,skipHull:true);
              final isPreview=previewOnly;
              final g=numIn(gravity,0,100,'重力');
              final saved={for(final e in draft.entries)e.key:Map<String,String>.of(e.value)};
              final hullSlots=RigidWorld881.maxBodies-saved.length-passive.length-(hasFloor?1:0);
              if(hullSlots<0)throw const FormatException('剛体とパッシブ形状の数が上限を超えています');
              set((){solving=true;error='';});
              final hulls=await rigidMeshColliders887(models,project,start,start+dt,worldVertex,maxBodies:hullSlots);
              if(!ctx.mounted || ModalRoute.of(ctx)?.isCurrent!=true)return;
              passive.addAll(hulls);
              if(passive.length+draft.length+(hasFloor?1:0)>RigidWorld881.maxBodies){
                throw FormatException('コライダーを含め最大 ${RigidWorld881.maxBodies} 体です。');
              }
              final occupied={...draft.keys,...passive.map((b)=>b.id)};
              String floor='__avs_passive_floor__';
              while(occupied.contains(floor)){floor+='_';}
              final world=RigidWorld881(
                gravity:[0,-g,0],
                bodies:[
                  if(z!=null && half!=null) RigidBody881(id:floor,shape:RigidShape881.plane,position:[0,z,0],
                    halfExtents:[half,0,half],dynamic:false,restitution:1),
                  ...passive,
                  for(final e in saved.entries)
                    _guiBody881(e.key,e.value,positions[e.key]!,numIn,z,half,
                      rotationDegrees:rigidBodyStartRotation884(bodyById[e.key]!,e.value['shape']!)),
                ],
              );
              final frames=await compute(rigidSolve881,(world,dt/rate,fps));
              if(!ctx.mounted || ModalRoute.of(ctx)?.isCurrent!=true)return;
              final edits=<Json>[];
              for(final body in selected){
                final id=body.node['id'] as String, first=body.track.sourceAt(start)!;
                final settings=saved[id]!;
                final angular=settings['shape']=='box'&&settings['angular']=='true';
                final keys=rigidWorldCurves881(frames,id,first,dt,rate);
                if(angular)keys.addAll(rigidAngularCurves885(frames,id,first,dt,rate,
                  rigidBodyStartRotation884(body,'box')));
                if(!rigidCanMerge873(sceneCurves851(body.node),keys)){
                  throw FormatException('${body.node['name'] ?? id}: 位置に既存キーがあるため上書きしません。');
                }
                final x=double.parse(settings['x']!);
                edits.add({'id':id,'settings881':{
                  'body_type':'active',if(angular)'angular_dynamics':true,
                  'shape':settings['shape'],'mass':double.parse(settings['mass']!),
                  'restitution':double.parse(settings['bounce']!),
                  'friction':double.parse(settings['friction']!),
                  'half_extents':[x,for(final a in ['y','z']) settings['shape']=='sphere'?x:double.parse(settings[a]!)],
                  'velocity':[for(final a in ['x','y','z']) double.parse(settings['v$a']!)],
                },'curves':{
                  for(final e in keys.entries)e.key:e.value.map((k)=>k.toJson()).toList(),
                }});
              }
              Navigator.pop(ctx,(edits:edits,end:start+dt,preview:isPreview));
            } on FormatException catch(e) {
              if(ctx.mounted)set((){error=e.message;solving=false;});
            } on ArgumentError catch(e) {
              if(ctx.mounted)set((){error='剛体設定を確認してください: ${e.message ?? ''}';solving=false;});
            }
          },child:Text(solving?avsMessage822(context,'gui.dad005d276d4e81a'):previewOnly?avsMessage822(context,'gui.7d5be9433cb367c5'):avsMessage822(context,'gui.82474813c3e61c99'))),
        ],
      );
    }));
    if(result==null || !context.mounted)return;
    final now=DockServices.of(context);
    if(!now.writable || now.busy || now.playing || now.snapshot['revision']!=rev ||
      now.snapshot['tick']!=start || now.folderFocus('scene')!=folder ||
      jsonEncode(now.snapshot['selection'])!=selection) return;
    now.command({'op':result.preview?'set_scene_rigid_preview882':'set_scene_rigid_bake877',
      'folder':folder,'edits':result.edits,
      'expected_revision':rev,'expected_tick':start,'end_tick':result.end});
  }

  Future<void> _bake(BuildContext context)async{
    final s=DockServices.of(context);
    final rev=s.snapshot['revision'],at=s.snapshot['tick'] as int?;
    final project=s.snapshot['project'] as Map?;
    final rate=(project?['tick_rate']??1000) as int;
    final selected=bodies;
    if(at==null||rate<1||!able||selected.any((b)=>b.track.sourceAt(at)==null))return;
    final end=selected.map((b)=>math.min(b.track.right,b.track.start+b.track.span)).reduce(math.min);
    final maxTicks=math.min(end-at-1,rate*30);
    if(maxTicks<1)return;
    final z=selected.map((b)=>(b.pose['location'][2] as num).toDouble()).reduce(math.min);
    final ids=selected.map((b)=>b.node['id']).toSet();
    final limit=maxTicks/rate;
    var seconds=limit.toStringAsPrecision(8),ground=math.min(0.0,z-1).toString(),gravity='9.81',rest='0.45',friction='0.5',extent='0.5',slope='0',azimuth='0',error='';
    var collision=RigidCollision873.origin;
    var mode='level', passiveId='', resolving=false, fallOff=false, autoExtent=false;
    final visible=(s.snapshot['preview'] as List?)?.whereType<Map>().map((x)=>x['id']).toSet()??<Object?>{};
    final passive={
      for(final candidate in models)
        if(!ids.contains(candidate['id'])&&visible.contains(candidate['id'])&&candidate['path'] is String&&
            staticPassiveModel875(candidate)&&worldVertex!=null)
         candidate['id'] as String : candidate
    };
    var fps880='30',step880='1';
    final velocity=['0','0','0'];
    final individual=<String,_RigidSettings878>{};
    var activeId='';

    final keys=await showDialog<({List<Json> edits,int end})>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,set)=>AlertDialog(
      title:Text(selected.length==1?avsMessage822(context,'gui.fa3412c09d6584e0'):avsFormat822(context,'format.4b4b7f218fe03bae',{'v1': (selected.length).toString()})),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
         Text(avsMessage822(context,'gui.8e89b17de7fff3eb')),
        DropdownButtonFormField<String>(key:const ValueKey('rigid-collider-source875'),
          initialValue:mode,isExpanded:true,decoration: InputDecoration(labelText:avsMessage822(context,'gui.b91f7bce8e18442f')),
          items:[ DropdownMenuItem(value:'level',child:Text(avsMessage822(context,'gui.710fbb1b15d93f17'))),
             DropdownMenuItem(value:'inclined',child:Text(avsMessage822(context,'gui.18cfdd885fe5f6ca'))),
            if(passive.isNotEmpty) DropdownMenuItem(value:'mesh',child:Text(avsMessage822(context,'gui.3dcbfcf498afeb37')))],
          onChanged:resolving?null:(value){if(value!=null)set(()=>mode=value);}),
        if(mode=='mesh')...[
          DropdownButtonFormField<String>(key:const ValueKey('rigid-collider-picker875'),
            initialValue:passiveId.isEmpty?null:passiveId,isExpanded:true,
            decoration: InputDecoration(labelText:avsMessage822(context,'gui.075af3d64a5cc197')),
            items:[for(final e in passive.entries)DropdownMenuItem(value:e.key,
              child:Text(e.value['name'] as String? ??e.key,overflow:TextOverflow.ellipsis))],
            onChanged:resolving?null:(value){if(value!=null)set(()=>passiveId=value);}),
          SwitchListTile(key:const ValueKey('rigid-fall-edge876'),dense:true,
            title: Text(avsMessage822(context,'gui.8f234d57986250a6')),
            subtitle: Text(avsMessage822(context,'gui.6a5e974b743a9288')),
            value:fallOff,onChanged:resolving?null:(v)=>set(()=>fallOff=v)),
           Text(avsMessage822(context,'gui.b1be4d1b7ade73e0'),style:TextStyle(fontSize:11)),
        ],
        if(mode=='inclined')...[
           Text(avsMessage822(context,'gui.973388453e5379b8')),
          Row(children:[
            for(final (label,value,onEdit) in [
              ('傾斜角（°）',slope,(String x)=>slope=x),
              ('上り方向（°）',azimuth,(String x)=>azimuth=x),
            ]) Expanded(child:Padding(padding:const EdgeInsets.symmetric(horizontal:4),
              child:TextFormField(initialValue:value,onChanged:onEdit,decoration:InputDecoration(labelText:label),
                  keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true)))),
          ]),
        ],
        DropdownButtonFormField<RigidCollision873>(
          initialValue:collision,decoration: InputDecoration(labelText:avsMessage822(context,'gui.c4ed5361815e6622')),
          items:[for(final v in RigidCollision873.values)DropdownMenuItem(value:v,child:Text(v.label))],
          onChanged:(v){if(v!=null)set(()=>collision=v);}),
        if(collision!=RigidCollision873.origin&&worldVertex!=null)SwitchListTile(
          key:const ValueKey('rigid-auto-extent879'),dense:true,title: Text(avsMessage822(context,'gui.c0b871d57d8ff539')),
          subtitle: Text(avsMessage822(context,'gui.c2746597ffc3960a')),
          value:autoExtent,onChanged:resolving?null:(v)=>set(()=>autoExtent=v)),
        if(collision!=RigidCollision873.origin&&!autoExtent)TextFormField(key:ValueKey(collision),initialValue:extent,
          decoration:InputDecoration(labelText:collision==RigidCollision873.sphere?avsMessage822(context,'gui.65a642d0d9794e29'):(mode!='level'?avsMessage822(context,'gui.40b8ec33676cf61f'):avsMessage822(context,'gui.90880e8b97031327'))),
          keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:false),onChanged:(v)=>extent=v),
         Text(avsMessage822(context,'gui.bd355c7f400c6793')),
        Row(key:const ValueKey('rigid-velocity-row877'),children:[for(var i=0;i<3;i++)Expanded(child:Padding(padding:const EdgeInsets.symmetric(horizontal:4),
          child:TextFormField(key:ValueKey(('rigid-velocity877',i)),initialValue:velocity[i],onChanged:(v)=>velocity[i]=v,
            decoration:InputDecoration(labelText:'XYZ'[i]),
            keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true))))]),
         Text(avsMessage822(context,'gui.c4667c69a995753b'),style:TextStyle(fontSize:11)),
         Text(avsMessage822(context,'gui.e04798e96bbfbceb'),style:TextStyle(fontSize:11)),
        if(selected.length>1)...[
          const Divider(),
          DropdownButtonFormField<String>(key:const ValueKey('rigid-body-picker878'),
            isExpanded:true,initialValue:activeId,decoration: InputDecoration(labelText:avsMessage822(context,'gui.f0d4976e677c4ac9')),
            items:[
               DropdownMenuItem(value:'',child:Text(avsMessage822(context,'gui.ad43c2e441fae60c'))),
              for(final b in selected)DropdownMenuItem(value:b.node['id'] as String,
                child:Text(b.node['name'] as String? ??b.node['id'] as String,overflow:TextOverflow.ellipsis)),
            ],onChanged:resolving?null:(id){if(id!=null)set(()=>activeId=id);}),
          if(activeId.isNotEmpty)SwitchListTile(
            key:ValueKey(('rigid-override878',activeId)),dense:true,
            title: Text(avsMessage822(context,'gui.801a52325cd0c73f')),
            value:individual.containsKey(activeId),
            onChanged:resolving?null:(v)=>set((){
              if(v){individual[activeId]=_RigidSettings878(collision,extent,rest,friction,autoExtent,velocity);}
              else{individual.remove(activeId);}
            })),
          if(individual[activeId] case final _RigidSettings878 draft)...[
            DropdownButtonFormField<RigidCollision873>(key:ValueKey(('rigid-shape878',activeId)),
              initialValue:draft.shape,decoration: InputDecoration(labelText:avsMessage822(context,'gui.0f6a6ea45d5a4765')),
              items:[for(final v in RigidCollision873.values)DropdownMenuItem(value:v,child:Text(v.label))],
              onChanged:resolving?null:(v){if(v!=null)set(()=>draft.shape=v);}),
            if(draft.shape!=RigidCollision873.origin&&worldVertex!=null)SwitchListTile(
              key:ValueKey(('rigid-auto-body879',activeId)),dense:true,title: Text(avsMessage822(context,'gui.965c0f7c11175840')),
              value:draft.fromGeometry,onChanged:resolving?null:(v)=>set(()=>draft.fromGeometry=v)),
            for(final (label,value,edit) in [
              if(draft.shape!=RigidCollision873.origin&&!draft.fromGeometry)('接触寸法',draft.size,(String s)=>draft.size=s),
              ('物体の反発（0〜1）',draft.rest,(String s)=>draft.rest=s),
              ('物体の摩擦（0〜1）',draft.friction,(String s)=>draft.friction=s),
            ])TextFormField(key:ValueKey(('rigid-body-field878',activeId,label)),initialValue:value,onChanged:edit,
                decoration:InputDecoration(labelText:label),
                keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:false)),
            Row(key:ValueKey(('rigid-body-vel878',activeId)),children:[
              for(var i=0;i<3;i++)Expanded(child:Padding(padding:const EdgeInsets.symmetric(horizontal:4),
                child:TextFormField(key:ValueKey(('rigid-body-axis878',activeId,i)),initialValue:draft.velocity[i],
                  onChanged:(v)=>draft.velocity[i]=v,decoration:InputDecoration(labelText:avsFormat822(context,'format.75d7c99669c2d8eb',{'v1': ('XYZ'[i]).toString()})),
                  keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true)))),
            ]),
          ],
          if(individual.isNotEmpty)Text(avsFormat822(context,'format.5e112d277f157565',{'v1': (individual.length).toString()}),style:const TextStyle(fontSize:11)),
        ],

        for(final (label,value,onEdit) in [
          ('終了まで（秒）',seconds,(String x)=>seconds=x),
          ('ベイク基準 FPS（1〜120）',fps880,(String x)=>fps880=x),
          ('ベイク間隔（フレーム）',step880,(String x)=>step880=x),
          if(mode!='mesh')('床の高さ Z',ground,(String x)=>ground=x),
          ('重力（シーン単位/s²）',gravity,(String x)=>gravity=x),
          ('反発（0〜1）',rest,(String x)=>rest=x),
          ('摩擦（0〜1）',friction,(String x)=>friction=x),
        ])TextFormField(key:ValueKey(('rigid-parameter877',label)),initialValue:value,onChanged:onEdit,decoration:InputDecoration(labelText:label),
            keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true)),
        if(error.isNotEmpty)Text(error,style:TextStyle(color:Theme.of(ctx).colorScheme.error)),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),
        FilledButton(onPressed:resolving?null:()async{
          try{
            final duration=double.parse(seconds);
            if(!duration.isFinite||duration<=0||duration>limit+1e-6)throw const FormatException('範囲は現在のクリップ内にしてください');
            final dt=math.min(maxTicks,(duration*rate).round());
            final fps=int.tryParse(fps880),step=int.tryParse(step880);
            if(fps==null||step==null||fps<1||fps>120||step<1||step>120){
              throw const FormatException('ベイク基準 FPS と間隔は1〜120の整数を指定してください。');
            }
            final cadence=fps==30&&step==1?null:RigidBakeSamples880(fps,step);
            final base=_RigidSettings878(collision,extent,rest,friction,autoExtent,velocity);
            final g=double.parse(gravity);
            RigidPassiveSurface875? surface;
            if(mode=='mesh'){
              final model=passive[passiveId];
              if(model==null)throw const FormatException('パッシブオブジェクトを選択してください。');
              final contactTrack=sceneKeyTrack846(s.snapshot['project'] as Json,passiveId);
              if(contactTrack==null||contactTrack.repeat||!contactTrack.contains(at)||!contactTrack.contains(at+dt)){
                throw const FormatException('選んだ床の素材はベイク範囲の全体に配置してください。');
              }
              set(()=>resolving=true);
              final file=File(model['path'] as String);
              if(await file.length()>MeshDocument.maxBytes)throw const FormatException('パッシブ素材のサイズ制限を超えています。');
              final doc=MeshDocument.parse(jsonDecode(await file.readAsString()));
              if(doc.hasDeformation855||doc.hasModifiers||doc.curveRecipe!=null||
                  doc.vertices.length!=4||doc.faces.length!=2){
                throw const FormatException('パッシブ面には変形していない4頂点の平面を指定してください。');
              }
              surface=RigidPassiveSurface875([
                for(final v in doc.vertices)worldVertex!(model,doc,v),
              ],doc.faces);
            }
            final edits=<Json>[];
            for(final body in selected){
              final first=body.track.sourceAt(at)!;
              final pos=(body.pose['location'] as List).map((x)=>(x as num).toDouble()).toList();
              try{
                final setup=individual[body.node['id']]??base;
                final v=setup.velocity.map(double.parse).toList();
                final shape=setup.shape;
                var size=0.0;
                if(shape!=RigidCollision873.origin){
                  if(setup.fromGeometry){
                    final host=models.where((m)=>m['id']==body.node['id']).firstOrNull;
                    final path=host?['path'];
                    if(path is! String||worldVertex==null)throw const FormatException('実寸を取得できる3Dモデルを指定してください。');
                    if(!resolving)set(()=>resolving=true);
                    final f=File(path);
                    if(await f.length()>MeshDocument.maxBytes)throw const FormatException('モデルのサイズ上限を超えています。');
                    final doc=MeshDocument.parse(jsonDecode(await f.readAsString()));
                    if(doc.hasDeformation855||doc.hasModifiers||doc.curveRecipe!=null){
                      throw const FormatException('変形・モディファイア付きモデルは接触寸法を手動で指定してください。');
                    }
                    final posed={...body.node,'legacy':{if(body.node['legacy'] case final Map l)...l,'scene_pose_v1':body.pose}};
                    final tilt=mode=='inclined'?double.parse(slope)*math.pi/180:0.0;
                    final direction=mode=='inclined'?double.parse(azimuth)*math.pi/180:0.0;
                    final normal=surface?.normal??[-math.sin(tilt)*math.cos(direction),-math.sin(tilt)*math.sin(direction),math.cos(tilt)];
                    size=rigidExtentFromGeometry879([for(final v in doc.vertices)worldVertex!(posed,doc,v)],pos,normal,shape);
                  }else{size=double.parse(setup.size);}
                }
                final bounce=double.parse(setup.rest),mu=double.parse(setup.friction);
                final result=surface==null?rigidDisplayMotion875(first:first,last:first+dt,rate:rate,position:pos,velocity:v,
                  slope:mode=='inclined'?double.parse(slope):0,azimuth:mode=='inclined'?double.parse(azimuth):0,
                  plane:double.parse(ground),gravity:g,restitution:bounce,friction:mu,collision:shape,extent:size,cadence:cadence)
                  :fallOff?rigidBakeOffEdge876(surface,first:first,last:first+dt,rate:rate,position:pos,velocity:v,
                    gravity:g,restitution:bounce,friction:mu,collision:shape,extent:size,cadence:cadence)
                    :surface.bake(first:first,last:first+dt,rate:rate,position:pos,velocity:v,
                      gravity:g,restitution:bounce,friction:mu,collision:shape,extent:size,cadence:cadence);
                if(result.values.any((keys)=>keys.length>2048)){
                  throw const FormatException('キー上限を超えます。時間か反発を小さくしてください。');
                }
                if(!rigidCanMerge873(sceneCurves851(body.node),result)){
                  throw const FormatException('適用する位置チャンネルに既存キーがあります。');
                }
                edits.add({'id':body.node['id'],'curves':{for(final e in result.entries)e.key:e.value.map((k)=>k.toJson()).toList()}});
              }on FormatException catch(e){
                throw FormatException(selected.length==1?e.message:'${body.node['name']??body.node['id']}: ${e.message}');
              }
            }
            if(ctx.mounted)Navigator.pop(ctx,(edits:edits,end:at+dt));
          }on FormatException catch(e){
            if(ctx.mounted)set((){error=e.message;resolving=false;});
          }on FileSystemException {
            if(ctx.mounted)set((){error='パッシブ素材を読み込めませんでした。';resolving=false;});
          }
        },child: Text(avsMessage822(context,'gui.82474813c3e61c99')))],
    )));
    if(keys==null||!context.mounted)return;
    final now=DockServices.of(context);
    if(!now.writable||now.busy||now.playing||now.snapshot['revision']!=rev||now.snapshot['tick']!=at||
      now.folderFocus('scene')!=folder||jsonEncode(now.snapshot['selection'])!=jsonEncode(s.snapshot['selection']))return;
    now.command({'op':'set_scene_rigid_bake877','folder':folder,'edits':keys.edits,'expected_revision':rev,
      'expected_tick':at,'end_tick':keys.end});
  }
}

bool rigidPassiveRegistered883(Json node){
  final legacy=node['legacy'];
  final cfg=legacy is Map?legacy['rigid_body_settings881']:null;
  return cfg is Map&&cfg['body_type']=='passive';
}

/// Active body data is independent from scene's static contact proxies.
/// A partially timed collider cannot silently remain enabled across the range.
List<RigidBody881> rigidSceneColliders883(List<Json> models,Json project,int start,int end,{bool skipHull=false}){
  final out=<RigidBody881>[];
  final seen=<String>{};
  for(final node in models){
    if(!rigidPassiveRegistered883(node))continue;
    final id=node['id'];
    if(id is! String||!seen.add(id))continue;
    final track=sceneKeyTrack846(project,id);
    if(track==null)continue; // only native AVSM placements are registered colliders
    if(track.left>end||track.right<=start)continue;
    final label=node['name']??id;
    final driven=isKinematicRigid889(node);
    if(track.repeat||(!driven&&!staticPassiveModel875(node))||
        (node['transform_keys'] as List?)?.isNotEmpty==true){
      throw FormatException('$label: パッシブ剛体はアニメーション・親子変形・ループに対応していません。');
    }
    if(!track.contains(start)||!track.contains(end)){
      throw FormatException('$label: パッシブ剛体のクリップ全体が計算範囲を覆うようにしてください。');
    }
    if(isRigidMeshCollider887(node)){
      if(skipHull)continue;
      throw FormatException('$label: パッシブ形状には元のメッシュの読み込みが必要です');
    }
    final pose=(node['legacy'] as Map)['scene_pose_v1'];
    final position=pose is Map?pose['location']:null;
    if(position!=null&&(position is! List||position.length!=3||position.any((v)=>v is! num))){
      throw FormatException('$label: パッシブ剛体の位置が無効です。');
    }
    final p=position is List?position.cast<num>().map((v)=>v.toDouble()).toList():[0.0,0.0,0.0];
    final samples=driven?sampleRigidKinematic889(track,start,end,project['tick_rate'] as int? ?? 1000):null;
    double read(String raw,double min,double max,String field){
      final v=double.tryParse(raw);
      if(v==null||!v.isFinite||v<min||v>max)throw FormatException('$label: $field の設定が無効です。');
      return v;
    }
    final f=_guiDraft881(node);
    final proto=_guiBody881(id,f,p,read,null,null,
      rotationDegrees:rigidPoseDegrees884(pose is Map?pose['rotation']:null));
    out.add(RigidBody881(id:proto.id,shape:proto.shape,position:samples?.first.position??proto.position,
      halfExtents:proto.halfExtents,orientation:samples?.first.orientation??proto.orientation,
      kinematicPoses:samples,
      restitution:proto.restitution,friction:proto.friction,dynamic:false));
  }
  return out;
}

Map<String,String> _guiDraft881(Json node){
  final legacy=node['legacy'];
  final settings=legacy is Map?legacy['rigid_body_settings881']:null;
  final m=settings is Map?settings:const {};
  String field(String key,String fallback)=>m[key] is num?'${m[key]}':fallback;
  String axis(String key,int i,String fallback){
    final a=m[key];
    return a is List && a.length==3 && a[i] is num?'${a[i]}':fallback;
  }
  return {
    'shape':m['shape']=='box'?'box':'sphere',
    'angular':m['angular_dynamics']==true?'true':'false',
    for(var i=0;i<3;i++) 'xyz'[i]:axis('half_extents',i,'.5'),
    for(var i=0;i<3;i++) 'v${'xyz'[i]}':axis('velocity',i,'0'),
    'mass':field('mass','1'),'bounce':field('restitution','.2'),'friction':field('friction','.5'),
  };
}

/// Position-only bake requires the rendered box to keep this orientation.
List<double> rigidBodyStartRotation884(RigidSubject877 body,String shape){
  if(shape!='box')return const [0,0,0];
  final c=sceneCurves851(body.node);
  if(['rotation_x','rotation_y','rotation_z'].any((axis)=>c[axis]?.isNotEmpty??false)){
    throw FormatException('${body.node['name'] ?? body.node['id']}: 回転キー付きの箱は固定姿勢の衝突に使えません。');
  }
  return rigidPoseDegrees884(body.pose['rotation']);
}

RigidBody881 _guiBody881(String id,Map<String,String> fields,List<double> pos,
    double Function(String,double,double,String) read,double? ground,double? floorHalf,
    {List<double> rotationDegrees=const [0,0,0]}){
  final sphere=fields['shape']=='sphere';
  final x=read(fields['x']!,.005,100,'半径／X 半寸法');
  final y=sphere?x:read(fields['y']!,.005,100,'Y 半寸法');
  final z=sphere?x:read(fields['z']!,.005,100,'Z 半寸法');
  if(pos.any((n)=>!n.isFinite||n.abs()>1000)){
    throw FormatException('$id: 開始位置は各軸 ±1000 以内です。');
  }
  final localExtents=[x,z,y];
  final orientation=sphere?null:rigidSolverOrientation884(rotationDegrees);
  double reach(int axis)=>orientation==null?x:
    List<double>.generate(3,(i)=>orientation[i][axis].abs()*localExtents[i]).reduce((a,b)=>a+b);
  if(ground!=null && floorHalf!=null && pos[0].abs() < floorHalf+reach(0) &&
      pos[1].abs() < floorHalf+reach(2) && pos[2] < ground+reach(1)-1e-7){
    throw FormatException('$id: 開始位置が固定床に食い込んでいます。');
  }
  return RigidBody881(id:id,shape:sphere?RigidShape881.sphere:RigidShape881.box,
    position:[pos[0],pos[2],-pos[1]],halfExtents:localExtents,orientation:orientation,
    angularDynamics:!sphere&&fields['angular']=='true',
    velocity:[read(fields['vx']!,-100,100,'初速 X'),read(fields['vz']!,-100,100,'初速 Z'),
      -read(fields['vy']!,-100,100,'初速 Y')],
    mass:read(fields['mass']!,.001,10000,'質量'),
    restitution:read(fields['bounce']!,0,1,'反発'),
    friction:read(fields['friction']!,0,1,'摩擦'));
}

List<RigidFrame881> rigidSolve881((RigidWorld881,double,int) setup)=>
   setup.$1.bake(durationSeconds:setup.$2,outputHz:setup.$3);

/// Persist Blender-facing XYZ, with source-clip offsets and exact endpoints.
Map<String,List<SceneCurveKey851>> rigidWorldCurves881(
    List<RigidFrame881> frames,String id,int sourceStart,int duration,int rate) {
  final positions=<int,List<double>>{};
  for(final frame in frames){
    final p=frame.positions[id]!;
    final tick=(frame.timeSeconds*rate).round().clamp(0,duration).toInt();
    if(tick==0 && positions.containsKey(0))continue;
    if(p.any((v)=>!v.isFinite||v.abs()>1000)){
      throw const FormatException('物体が計算範囲外に移動しました。');
    }
    positions[tick]=[p[0],-p[2],p[1]];
  }
  if(!positions.containsKey(0)||!positions.containsKey(duration)||positions.length>2048){
    throw const FormatException('範囲内の開始・終了キーを作成できませんでした。');
  }
  return {
    for(var a=0;a<3;a++)'location_${'xyz'[a]}':[
      for(final t in positions.keys.toList()..sort())SceneCurveKey851(sourceStart+t,positions[t]![a]),
    ],
  };
}


/// Preserve the dense sampled handoff and the exact same source ticks as the
/// position bake. No results are written if angular motion is under-sampled.
Map<String,List<SceneCurveKey851>> rigidAngularCurves885(List<RigidFrame881> frames,
    String id,int sourceStart,int duration,int rate,List<double> initial){
  var previous=initial;
  final rotations=<int,List<double>>{};
  var previousT=0.0,previousSpeed=0.0;
  for(final frame in frames){
    final w=frame.angularVelocities[id],q=frame.orientations[id];
    if(q==null||w==null)throw const FormatException('角運動のサンプルが取得できませんでした。');
    final speed=math.sqrt(w.fold<double>(0,(s,v)=>s+v*v));
    final sampleStep=frame.timeSeconds-previousT;
    if(!speed.isFinite || math.max(previousSpeed,speed)*sampleStep>math.pi*.55){
      throw const FormatException('回転が速すぎます。ベイクFPSを上げるか衝突速度を下げてください。');
    }
    previousT=frame.timeSeconds;previousSpeed=speed;
    final tick=(frame.timeSeconds*rate).round().clamp(0,duration).toInt();
    if(tick==0 && rotations.containsKey(0))continue;
    previous=rigidBlenderEuler885(q,previous);
    rotations[tick]=previous;
  }
  if(!rotations.containsKey(0)||!rotations.containsKey(duration)||rotations.length>2048){
    throw const FormatException('範囲内の開始・終了回転キーを作成できませんでした。');
  }
  final ticks=rotations.keys.toList()..sort();
  return {for(var axis=0;axis<3;axis++)'rotation_${'xyz'[axis]}':[
    for(final tick in ticks)SceneCurveKey851(sourceStart+tick,rotations[tick]![axis],shortest:true),
  ]};
}
