import 'avs_language822.dart';
import 'package:flutter/material.dart';

import 'core.dart';
import 'dock_services.dart';

/// Persistent per-placement collider configuration. Simulation/cache is separate.
class SceneRigidProperties883 extends StatelessWidget {
  const SceneRigidProperties883({
    super.key, required this.folder, required this.node, required this.enabled,
  });

  final String folder;
  final Json node;
  final bool enabled;

  static const _defaults = <String, dynamic>{
    'body_type': 'active', 'shape': 'sphere', 'mass': 1.0,
    'restitution': .2, 'friction': .5, 'half_extents': [.5, .5, .5],
    'velocity': [0.0, 0.0, 0.0], 'angular_dynamics': false,
  };

  Map<String, dynamic>? get _saved {
    final legacy = node['legacy'];
    final raw = legacy is Map ? legacy['rigid_body_settings881'] : null;
    return raw is Map ? <String, dynamic>{..._defaults, ...Map<String,dynamic>.from(raw)} : null;
  }

  /// Box axes are inherited once at the start of simulation, not animated.
  String get _orientation884 {
    final legacy=node['legacy'];
    final pose=legacy is Map?legacy['scene_pose_v1']:null;
    final rotation=pose is Map?pose['rotation']:null;
    return List.generate(3,(i){
      final raw=rotation is List && rotation.length==3?rotation[i]:null;
      final degrees=raw is num && raw.isFinite?raw.toDouble():0.0;
      return "${'XYZ'[i]} ${degrees.toStringAsFixed(1)}°";
    }).join('  ');
  }

  void _send(DockServices s, Map<String,dynamic>? settings, Object? revision) {
    s.command({'op':'set_scene_rigid_body883','folder':folder,'id':node['id'],
      'settings':settings,'expected_revision':revision});
  }

  @override
  Widget build(BuildContext context) {
    final s=DockServices.of(context);
    final settings=_saved;
    final selected = (s.snapshot['selection'] as List?) ?? const [];
    final writable=enabled && s.writable && !s.playing && selected.length==1 &&
      selected.first==node['id'] && s.folderFocus('scene')==folder;
    return ExpansionTile(
      key:const ValueKey('rigid-properties883'),
      title: Text(avsMessage822(context,'gui.e448de37d25bbf7e')),
      subtitle:settings==null?null:Text(
        settings['body_type']=='passive'?avsMessage822(context,'gui.2d1944a923ceb28b'):avsMessage822(context,'gui.9efe53ec5c1527de'),
        key:const ValueKey('rigid-body-type883'),
      ),
      children:[
        if(settings==null)
          TextButton.icon(key:const ValueKey('rigid-body-add883'),icon:const Icon(Icons.add),
            label: Text(avsMessage822(context,'gui.86153a5b203b7ab2')),
            onPressed:writable?()=>_send(s,_defaults,s.snapshot['revision']):null)
        else ...[
          Text(settings['shape']=='mesh'?avsMessage822(context,'gui.ba100c25b99341cf'):settings['shape']=='hull'?avsMessage822(context,'gui.08ce3cb412bafd1c'):settings['shape']=='box'?avsMessage822(context,'gui.b287ed05eff4d040'):avsMessage822(context,'gui.aaa9b776ecb46b7b'),
            key:const ValueKey('rigid-body-shape-summary883')),
          if(settings['shape']=='box')
            Text(avsFormat822(context,'format.3b6ad12b52d737d0',{'v1': (_orientation884).toString()}),
              key:const ValueKey('rigid-box-orientation884'),
              style:const TextStyle(fontSize:11)),
          if(settings['shape']=='box' && settings['body_type']!='passive')
            Text(settings['angular_dynamics']==true?avsMessage822(context,'gui.c2b3b1d8b69471bb'):avsMessage822(context,'gui.c143080e2d101ad2'),
              key:const ValueKey('rigid-box-angular-summary885'),style:const TextStyle(fontSize:11)),
          if(settings['kinematic']==true)
             Text(avsMessage822(context,'gui.0de772f518baf811'),key:ValueKey('rigid-889-animated-summary')),
          Text(avsFormat822(context,'format.08fd5dfebb389e54',{'v1': (settings['friction']).toString(), 'v2': (settings['restitution']).toString()}),
            style:const TextStyle(fontSize:11)),
          if(settings['body_type']!='passive')
            Text(avsFormat822(context,'format.2a01c61e44e74936',{'v1': (settings['mass']).toString()}),style:const TextStyle(fontSize:11)),
          TextButton.icon(key:const ValueKey('rigid-body-edit883'),icon:const Icon(Icons.tune),
            label: Text(avsMessage822(context,'gui.e3f674093bec369b')),
            onPressed:writable?()=>_edit(context,s,settings):null),
          TextButton.icon(key:const ValueKey('rigid-body-remove883'),icon:const Icon(Icons.remove_circle_outline),
            label: Text(avsMessage822(context,'gui.7490b14c72dc4506')),
            onPressed:writable?()=>_send(s,null,s.snapshot['revision']):null),
        ],
        if(selected.length!=1)
           Text(avsMessage822(context,'gui.0ccbf8e41f1b5974'),
            style:TextStyle(fontSize:11)),
      ],
    );
  }

  Future<void> _edit(BuildContext context, DockServices before, Map<String,dynamic> current) async {
    final rev=before.snapshot['revision'];
    final id=node['id'];
    var role=current['body_type']=='passive'?'passive':'active';
    var shape=role=='passive'&&['hull','mesh'].contains(current['shape'])?current['shape'] as String:current['shape']=='box'?'box':'sphere';
    var angular=current['angular_dynamics']==true && role=='active' && shape=='box';
    var driven=current['kinematic']==true && role=='passive' && (shape=='box'||shape=='sphere'||shape=='hull'||shape=='mesh');
    var error='';
    String numberText(dynamic n,double fallback)=>n is num && n.isFinite?n.toString():fallback.toString();
    List<String> axes(String name,double fallback){
      final v=current[name];
      return List.generate(3,(i)=>numberText(v is List && v.length==3?v[i]:null,fallback));
    }
    final half=axes('half_extents',.5), speed=axes('velocity',0);
    final values={'mass':numberText(current['mass'],1),'friction':numberText(current['friction'],.5),
      'restitution':numberText(current['restitution'],.2)};
    double number(String value,double min,double max,String label){
      final n=double.tryParse(value.trim());
      if(n==null||!n.isFinite||n<min||n>max){
        throw FormatException('$label は $min〜$max の数値を指定してください。');
      }
      return n;
    }
    final next=await showDialog<Map<String,dynamic>>(context:context,
      builder:(ctx)=>StatefulBuilder(builder:(ctx,set){
        Widget valueField(String key,String label,String value,ValueChanged<String> onChange)=>
          TextFormField(key:ValueKey('rigid-883-$key'),initialValue:value,onChanged:onChange,
            decoration:InputDecoration(labelText:label),
            keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true));
        return AlertDialog(title:Text(avsFormat822(context,'format.d05d0975965fa0aa',{'v1': (node['name'] ?? id).toString()})),
          content:SizedBox(width:410,child:SingleChildScrollView(child:Column(
            mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
              DropdownButtonFormField<String>(key:const ValueKey('rigid-883-role'),
                decoration: InputDecoration(labelText:avsMessage822(context,'gui.0ed0c1f5b6c30817')),initialValue:role,
                items: [DropdownMenuItem(value:'active',child:Text(avsMessage822(context,'gui.841bacb3cb415d5d'))),
                  DropdownMenuItem(value:'passive',child:Text(avsMessage822(context,'gui.e3670e1a4b68c9c3')))],
                onChanged:(v){if(v!=null)set((){role=v;if(v!='active')angular=false;else {driven=false;if(shape=='hull'||shape=='mesh')shape='box';}});}),
              if(role=='active')valueField('mass','質量 (Mass)',values['mass']!,(v)=>values['mass']=v),
              const SizedBox(height:8),
              DropdownButtonFormField<String>(key:ValueKey(shape=='mesh'?'rigid-888-mesh-shape':shape=='hull'?'rigid-887-hull-shape':'rigid-883-shape'),
                decoration: InputDecoration(labelText:avsMessage822(context,'gui.62b644ccd536e7f9')),initialValue:shape,
                items:[ DropdownMenuItem(value:'sphere',child:Text(avsMessage822(context,'gui.4041da126ea26be7'))),
                   DropdownMenuItem(value:'box',child:Text(avsMessage822(context,'gui.4b2bdf89455ff19e'))),
                  if(role=='passive')...[
                     DropdownMenuItem(value:'hull',child:Text(avsMessage822(context,'gui.d1a1e03e0761c3dd'))),
                     DropdownMenuItem(value:'mesh',child:Text(avsMessage822(context,'gui.4bc73885f8384dd4'))),
                  ]],
                onChanged:(v){if(v!=null)set((){shape=v;if(v!='box')angular=false;});}),
              if(shape=='sphere')valueField('radius','半径',half[0],(v)=>half[0]=v)
              else if(shape=='mesh') Text(avsMessage822(context,'gui.22340ded66ac0d85'),
                key:ValueKey('rigid-888-mesh-help'),style:TextStyle(fontSize:11))
              else if(shape=='hull') Text(avsMessage822(context,'gui.c525cfd0be762b62'),key:ValueKey('rigid-887-hull-help'),style:TextStyle(fontSize:11))
              else ...[
                Row(children:[for(var i=0;i<3;i++)Expanded(child:valueField(
                  'half-$i','${'XYZ'[i]} 半寸法',half[i],(v)=>half[i]=v))]),
                Text(avsFormat822(context,'format.3b6ad12b52d737d0',{'v1': (_orientation884).toString()}),key:const ValueKey('rigid-box-dialog-orientation884')),
                 Text(avsMessage822(context,'gui.d3c499032dbf7d3c'),
                  key:ValueKey('rigid-box-dimensions-help884'),style:TextStyle(fontSize:11)),
              ],
              if(role=='active' && shape=='box')
                SwitchListTile(
                  key:const ValueKey('rigid-883-angular885'),
                  dense:true,contentPadding:EdgeInsets.zero,
                  title: Text(avsMessage822(context,'gui.bfe781e6580d7bb8')),
                  subtitle:Text(angular?avsMessage822(context,'gui.9e86a274d6b6d4d7'):
                    avsMessage822(context,'gui.fa95e6ab3c22da6c')),
                  value:angular,onChanged:(v)=>set(()=>angular=v),
                )
              else if(shape=='box') Text(avsMessage822(context,'gui.ca01ab413a28f51c'),
                key:ValueKey('rigid-883-angular-passive885'),style:TextStyle(fontSize:11)),
              if(role=='passive'&&(shape=='box'||shape=='sphere'||shape=='hull'||shape=='mesh'))
                SwitchListTile(key:const ValueKey('rigid-889-animated'),dense:true,
                  contentPadding:EdgeInsets.zero,title: Text(avsMessage822(context,'gui.2eae66749cd1a8af')),
                  subtitle:Text(shape=='mesh'?avsMessage822(context,'gui.e574c3a85220f1fb'): avsMessage822(context,'gui.ab273041519b4bcd')),
                  value:driven,onChanged:(v)=>set(()=>driven=v)),
              valueField('friction','摩擦 (Friction)',values['friction']!,(v)=>values['friction']=v),
              valueField('restitution','反発 (Bounciness)',values['restitution']!,(v)=>values['restitution']=v),
              if(role=='active')Row(children:[for(var i=0;i<3;i++)Expanded(child:valueField(
                'speed-$i','初速 ${'XYZ'[i]}',speed[i],(v)=>speed[i]=v))]),
              if(role=='passive')Padding(padding:EdgeInsets.only(top:8),child:Text(
                driven?avsMessage822(context,'gui.769270f4267f3f11'): avsMessage822(context,'gui.9a2b713b5203ba69'),style:const TextStyle(fontSize:11))),
            ],
          ))),
          actions:[
            if(error.isNotEmpty)Text(error,key:const ValueKey('rigid-883-error'),
              style:TextStyle(color:Theme.of(ctx).colorScheme.error)),
            TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),
            FilledButton(key:const ValueKey('rigid-883-save'),onPressed:(){
              try {
                final x=(shape=='hull'||shape=='mesh') ? .5 : number(half[0],.005,100,'半径／X半寸法');
                final data={
                  'body_type':role,'shape':shape,'angular_dynamics':role=='active' && shape=='box' && angular,
                  if(driven&&role=='passive'&&(shape=='box'||shape=='sphere'||shape=='hull'||shape=='mesh'))'kinematic':true,
                  'half_extents':shape!='box'?[x,x,x]:
                    [x,number(half[1],.005,100,'Y半寸法'),number(half[2],.005,100,'Z半寸法')],
                  'mass':role=='active'?number(values['mass']!,.001,10000,'質量'):1.0,
                  'friction':number(values['friction']!,0,1,'摩擦'),
                  'restitution':number(values['restitution']!,0,1,'反発'),
                  'velocity':role=='active'?[for(final v in speed)number(v,-100,100,'初速')]:[0.0,0.0,0.0],
                };
                Navigator.pop(ctx,data);
              } on FormatException catch(e){set(()=>error=e.message);}
            },child: Text(avsMessage822(context,'gui.80b89d5ebaad6bbf'))),
          ],
        );
      }));
    if(next==null||!context.mounted)return;
    final now=DockServices.of(context);
    final selected=(now.snapshot['selection'] as List?)??const [];
    if(!now.writable||now.playing||now.snapshot['revision']!=rev||
        now.folderFocus('scene')!=folder||selected.length!=1||selected.first!=id)return;
    _send(now,next,rev);
  }
}

