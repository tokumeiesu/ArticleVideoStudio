import 'dart:convert';
import 'dart:io';

import 'core.dart';
import 'mesh_editor.dart' show MeshDocument;
import 'scene_key_track846.dart';
import 'scene_rigid_surface875.dart' show staticPassiveModel875;
import 'scene_rigid_world881.dart';
import 'scene_rigid_kinematic889.dart';

typedef RigidMeshWorldVertex887 = List<double> Function(
    Json placement, MeshDocument doc, List<double> vertex);

Map? _hullSettings887(Json node) {
  final legacy = node['legacy'];
  final settings = legacy is Map ? legacy['rigid_body_settings881'] : null;
  return settings is Map ? settings : null;
}

bool isRigidMeshCollider887(Json node) {
  final settings = _hullSettings887(node);
  return (settings?['shape'] == 'hull' || settings?['shape'] == 'mesh') && settings?['body_type'] == 'passive';
}

/// Reuse the modeling viewport's placement transform, then convert to Y-up once.
Future<List<RigidBody881>> rigidMeshColliders887(
    List<Json> models, Json project, int start, int end,
    RigidMeshWorldVertex887? worldVertex,{int maxBodies=RigidWorld881.maxBodies}) async {
  final colliders = <RigidBody881>[];
  final seen = <String>{};
  for (final node in models) {
    if (!isRigidMeshCollider887(node)) continue;
    final id = node['id'];
    if (id is! String || !seen.add(id)) continue;
    final track = sceneKeyTrack846(project, id);
    if (track == null || track.left > end || track.right <= start) continue;
    final label = node['name'] ?? id;
    final settings = _hullSettings887(node)!;
    final mesh = settings['shape']=='mesh';
    final driven=isKinematicRigid889(node);
    final modeLabel = mesh?'メッシュ':'凸包';
    Never fail(String message) => throw FormatException('$label: $message');
    if (track.repeat || (!driven && !staticPassiveModel875(node)) ||
        ((node['transform_keys'] as List?)?.isNotEmpty ?? false)) {
      fail('パッシブ形状にはアニメーション、親子変形、ループのない配置が必要です');
    }
    if (!track.contains(start) || !track.contains(end)) {
      fail('パッシブ形状のクリップは計算範囲全体を覆う必要があります');
    }
    if (colliders.length >= maxBodies) fail('剛体とパッシブ形状の数が上限を超えています');
    final motion=driven?sampleRigidKinematicTransform890(track,start,end,project['tick_rate'] as int? ?? 1000,sampleMeshScale:mesh):null;
    // Static hull/mesh vertices remain in world coordinates; animated colliders supply
    // shape-local points; hulls bake fixed scale, triangle meshes sample it. Apply pose in the
    // solver only once, using the same scale/axis order as the viewport.
    final placement=motion==null?node:<String,dynamic>{
      ...node,'legacy':{...node['legacy'] as Map,
        'scene_pose_v1':{'location':[0.0,0.0,0.0],'rotation':[0.0,0.0,0.0],'scale':mesh?[1.0,1.0,1.0]:motion.scale}}
    };
    final path = node['path'];
    if (path is! String || path.isEmpty || worldVertex == null) {
      fail('$modeLabel の元になる編集可能な3Dメッシュが見つかりません');
    }
    final file = File(path);
    late final MeshDocument doc;
    try {
      final input=await file.open();
      try {
        if (await input.length()>MeshDocument.maxBytes) {
          fail('元メッシュのファイルサイズが上限を超えています');
        }
        final bytes=await input.read(MeshDocument.maxBytes+1);
        if (bytes.length>MeshDocument.maxBytes) fail('元メッシュのファイルサイズが上限を超えています');
        doc=MeshDocument.parse(jsonDecode(utf8.decode(bytes)));
      } finally {await input.close();}
    } on FileSystemException {
      fail('$modeLabel の元メッシュを読み込めません');
    } on FormatException catch (e) {
      fail('$modeLabel の元メッシュが無効です ('+e.message+')');
    }
    if (doc.hasDeformation855 || doc.hasModifiers || doc.curveRecipe != null) {
      fail('$modeLabel には変形・モディファイアのない元メッシュを使用してください');
    }
    final used = doc.faces.expand((face) => face).toSet().toList()..sort();
    if(mesh && doc.faces.length>RigidWorld881.maxMeshTriangles888) {
      fail('メッシュの三角形数が上限（'+RigidWorld881.maxMeshTriangles888.toString()+'）を超えています');
    }
    final points = <List<double>>[];
    final indices=<int,int>{};
    final unique = <(double,double,double)>{};
    for (final index in used) {
      final p = worldVertex(placement, doc, doc.vertices[index]);
      if (p.length != 3 || p.any((n) => !n.isFinite)) fail('頂点座標が無効です');
      if (mesh){indices[index]=points.length;}
      else if(!unique.add((p[0],p[1],p[2]))) {continue;}
      points.add([p[0],p[2],-p[1]]);
      if (mesh && points.length>RigidWorld881.maxMeshVertices888) {
        fail('メッシュの頂点数が上限を超えています');
      }
      if (!mesh && points.length > RigidWorld881.maxHullVertices887) {
        fail('凸包の頂点数が上限（' +
          RigidWorld881.maxHullVertices887.toString() + '）を超えています');
      }
    }
    if (!mesh && points.length < 4) fail('凸包を作るには立体を成す4頂点以上が必要です');
    double property(String key, double fallback) {
      final v = settings[key] ?? fallback;
      if (v is! num || !v.isFinite || v < 0 || v > 1) fail('摩擦または反発が無効です');
      return v.toDouble();
    }
    colliders.add(RigidBody881(id:id, shape:mesh?RigidShape881.mesh:RigidShape881.hull,
      position:const [0,0,0], halfExtents:const [.5,.5,.5], dynamic:false,
      friction:property('friction',.5), restitution:property('restitution',.2),
      kinematicPoses:motion?.poses,hullVertices:mesh?null:points,meshVertices:mesh?points:null,
      meshTriangles:mesh?[for(final face in doc.faces)[for(final index in face)indices[index]!]]:null));
  }
  return colliders;
}
