import 'avs_language822.dart';
import 'package:flutter/material.dart';

/// Stable wire keys shared by placement JSON, image canvas and Rust GPU compositor.
const layerBlendLabels = <String, String>{
  'normal': '通常', 'multiply': '乗算', 'screen': 'スクリーン',
  'overlay': 'オーバーレイ', 'darken': '比較（暗）', 'lighten': '比較（明）',
};
String layerBlendKey(Object? value) => value is String && layerBlendLabels.containsKey(value) ? value : 'normal';
BlendMode layerBlendMode(String key) => switch (key) {
  'multiply' => BlendMode.multiply,
  'screen' => BlendMode.screen,
  'overlay' => BlendMode.overlay,
  'darken' => BlendMode.darken,
  'lighten' => BlendMode.lighten,
  _ => BlendMode.srcOver,
};

Future<String?> showLayerBlend(BuildContext context, String initial) => showDialog<String>(
  context: context,
  builder: (ctx) => SimpleDialog(title:  Text(avsMessage822(context,'gui.36d70119b58da6e5')), children: [
    for (final item in layerBlendLabels.entries) SimpleDialogOption(
      onPressed: () => Navigator.pop(ctx, item.key),
      child: Row(children: [Icon(initial == item.key ? Icons.radio_button_checked : Icons.radio_button_unchecked, size: 18),
        const SizedBox(width: 10), Expanded(child: Text(avsText822(ctx,item.value)))])),
    SimpleDialogOption(onPressed: () => Navigator.pop(ctx), child:  Text(avsMessage822(context,'gui.68f563da140e772e'))),
  ]),
);
