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
      title:const Text('剛体 (Rigid Body)'),
      subtitle:settings==null?null:Text(
        settings['body_type']=='passive'?'パッシブ (Passive)':'アクティブ (Active)',
        key:const ValueKey('rigid-body-type883'),
      ),
      children:[
        if(settings==null)
          TextButton.icon(key:const ValueKey('rigid-body-add883'),icon:const Icon(Icons.add),
            label:const Text('剛体を追加'),
            onPressed:writable?()=>_send(s,_defaults,s.snapshot['revision']):null)
        else ...[
          Text(settings['shape']=='mesh'?'衝突形状：メッシュ (Mesh)':settings['shape']=='hull'?'衝突形状：凸包 (Convex Hull)':settings['shape']=='box'?'衝突形状：箱':'衝突形状：球',
            key:const ValueKey('rigid-body-shape-summary883')),
          if(settings['shape']=='box')
            Text('開始方向：$_orientation884',
              key:const ValueKey('rigid-box-orientation884'),
              style:const TextStyle(fontSize:11)),
          if(settings['shape']=='box' && settings['body_type']!='passive')
            Text(settings['angular_dynamics']==true?'回転：衝突で変化':'回転：開始方向を維持',
              key:const ValueKey('rigid-box-angular-summary885'),style:const TextStyle(fontSize:11)),
          if(settings['kinematic']==true)
            const Text('アニメーション駆動 (Animated)',key:ValueKey('rigid-889-animated-summary')),
          Text('摩擦 ${settings['friction']} ／ 反発 ${settings['restitution']}',
            style:const TextStyle(fontSize:11)),
          if(settings['body_type']!='passive')
            Text('質量 ${settings['mass']}',style:const TextStyle(fontSize:11)),
          TextButton.icon(key:const ValueKey('rigid-body-edit883'),icon:const Icon(Icons.tune),
            label:const Text('剛体設定…'),
            onPressed:writable?()=>_edit(context,s,settings):null),
          TextButton.icon(key:const ValueKey('rigid-body-remove883'),icon:const Icon(Icons.remove_circle_outline),
            label:const Text('剛体を削除'),
            onPressed:writable?()=>_send(s,null,s.snapshot['revision']):null),
        ],
        if(selected.length!=1)
          const Text('設定を編集するにはオブジェクトを1つ選択してください。',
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
        return AlertDialog(title:Text('剛体設定：${node['name']??id}'),
          content:SizedBox(width:410,child:SingleChildScrollView(child:Column(
            mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
              DropdownButtonFormField<String>(key:const ValueKey('rigid-883-role'),
                decoration:const InputDecoration(labelText:'タイプ (Type)'),initialValue:role,
                items:const [DropdownMenuItem(value:'active',child:Text('アクティブ')),
                  DropdownMenuItem(value:'passive',child:Text('パッシブ'))],
                onChanged:(v){if(v!=null)set((){role=v;if(v!='active')angular=false;else {driven=false;if(shape=='hull'||shape=='mesh')shape='box';}});}),
              if(role=='active')valueField('mass','質量 (Mass)',values['mass']!,(v)=>values['mass']=v),
              const SizedBox(height:8),
              DropdownButtonFormField<String>(key:ValueKey(shape=='mesh'?'rigid-888-mesh-shape':shape=='hull'?'rigid-887-hull-shape':'rigid-883-shape'),
                decoration:const InputDecoration(labelText:'衝突形状 (Collision Shape)'),initialValue:shape,
                items:[const DropdownMenuItem(value:'sphere',child:Text('球')),
                  const DropdownMenuItem(value:'box',child:Text('箱')),
                  if(role=='passive')...[
                    const DropdownMenuItem(value:'hull',child:Text('凸包 (Convex Hull)')),
                    const DropdownMenuItem(value:'mesh',child:Text('メッシュ (Mesh)')),
                  ]],
                onChanged:(v){if(v!=null)set((){shape=v;if(v!='box')angular=false;});}),
              if(shape=='sphere')valueField('radius','半径',half[0],(v)=>half[0]=v)
              else if(shape=='mesh')const Text('メッシュの三角形そのものに衝突します。アニメーションをオンにすると、開口部を残したまま位置・回転・正の拡縮キーに沿って動きます。頂点変形は対象外です。',
                key:ValueKey('rigid-888-mesh-help'),style:TextStyle(fontSize:11))
              else if(shape=='hull')const Text('元メッシュの頂点から凸包を計算します。くぼみはふさがります。アニメーションをオンにすると、固定寸法のまま位置・回転キーに沿って動きます。',key:ValueKey('rigid-887-hull-help'),style:TextStyle(fontSize:11))
              else ...[
                Row(children:[for(var i=0;i<3;i++)Expanded(child:valueField(
                  'half-$i','${'XYZ'[i]} 半寸法',half[i],(v)=>half[i]=v))]),
                Text('開始方向：$_orientation884',key:const ValueKey('rigid-box-dialog-orientation884')),
                const Text('箱は開始時のオブジェクトの回転に沿います。箱のローカルXYZに沿う半寸法はシーン単位で、表示モデルの拡縮には連動しません。',
                  key:ValueKey('rigid-box-dimensions-help884'),style:TextStyle(fontSize:11)),
              ],
              if(role=='active' && shape=='box')
                SwitchListTile(
                  key:const ValueKey('rigid-883-angular885'),
                  dense:true,contentPadding:EdgeInsets.zero,
                  title:const Text('衝突による回転'),
                  subtitle:Text(angular?'接触で回転し、プレビューとベイクに反映します。':
                    'オフでは衝突しても開始方向を維持します。'),
                  value:angular,onChanged:(v)=>set(()=>angular=v),
                )
              else if(shape=='box')const Text('固定物体の向きは変化しません。',
                key:ValueKey('rigid-883-angular-passive885'),style:TextStyle(fontSize:11)),
              if(role=='passive'&&(shape=='box'||shape=='sphere'||shape=='hull'||shape=='mesh'))
                SwitchListTile(key:const ValueKey('rigid-889-animated'),dense:true,
                  contentPadding:EdgeInsets.zero,title:const Text('アニメーション (Animated)'),
                  subtitle:Text(shape=='mesh'?'共有タイムラインの位置・回転・拡縮を当たり判定に反映します。メッシュ側のキーは変えません。': '共有タイムラインの位置・向きで動き、他の剛体を押します。この物体のキーはベイクで変更しません。'),
                  value:driven,onChanged:(v)=>set(()=>driven=v)),
              valueField('friction','摩擦 (Friction)',values['friction']!,(v)=>values['friction']=v),
              valueField('restitution','反発 (Bounciness)',values['restitution']!,(v)=>values['restitution']=v),
              if(role=='active')Row(children:[for(var i=0;i<3;i++)Expanded(child:valueField(
                'speed-$i','初速 ${'XYZ'[i]}',speed[i],(v)=>speed[i]=v))]),
              if(role=='passive')Padding(padding:EdgeInsets.only(top:8),child:Text(
                driven?'アニメーションで動くパッシブ形状です。': '他の剛体を受け止める固定物体です。位置は記録されません。',style:const TextStyle(fontSize:11))),
            ],
          ))),
          actions:[
            if(error.isNotEmpty)Text(error,key:const ValueKey('rigid-883-error'),
              style:TextStyle(color:Theme.of(ctx).colorScheme.error)),
            TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('取消')),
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
            },child:const Text('保存')),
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

