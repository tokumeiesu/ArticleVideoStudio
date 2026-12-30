import 'avs_language822.dart';
import 'package:flutter/material.dart';
import 'workflow_canvas435.dart';

/// Routes only to existing, admitted execution paths. The actual compiler and
/// backend still validate the complete graph; this is not execution approval.
enum ComfyRunRoute557 {
  invalid('ノードを追加してください'), compatible('互換ノード実行'),
  diffusion('SD 1.5 実行'), batch('SD 1.5 複数出力'), video559('AVS動画生成');
  const ComfyRunRoute557(this.label);
  final String label;
}
ComfyRunRoute557 comfyRunRoute557(String text) {
  try {
    final graph = parseGraph435(text);
    if (graph.isEmpty) return ComfyRunRoute557.invalid;
    final types = graph.values.map((n) => n['class_type']).toList();
    if(types.contains('AVSVideoGenerate559')||types.contains('AVSSaveVideo559'))return ComfyRunRoute557.video559;
    if (types.contains('KSampler') || types.contains('CheckpointLoaderSimple') ||
        types.contains('EmptyLatentImage') || types.contains('VAEDecode')) {
      return types.where((t) => t == 'SaveImage').length > 1
          ? ComfyRunRoute557.batch : ComfyRunRoute557.diffusion;
    }
    return ComfyRunRoute557.compatible;
  } catch (_) { return ComfyRunRoute557.invalid; }
}

/// One viewport, a toolbar and optional utility sidebar. Never put the graph
/// in the settings ListView. The native canvas stays mounted in official mode.
class ComfyWorkspace557 extends StatefulWidget {
  const ComfyWorkspace557({super.key, required this.enabled, required this.run,
    required this.runLabel, required this.active, required this.stop, this.progress,
    required this.status, required this.resultCount, required this.preset,
    required this.runActions, required this.templates, required this.settings,
    required this.advanced, required this.results, required this.nativeCanvas,
    required this.officialCanvas,this.tabs,this.queue=const [],this.nodes=const [],this.models=const []});
  final bool enabled, active;
  final double? progress;
  final VoidCallback? run, preset;
  final VoidCallback stop;
  final String runLabel, status;
  final int resultCount;
  final List<Widget> runActions, templates, settings, advanced, results;
  final Widget nativeCanvas, officialCanvas;final Widget? tabs;final List<Widget> queue,nodes,models;
  @override State<ComfyWorkspace557> createState() => _ComfyWorkspace557State();
}
class _ComfyWorkspace557State extends State<ComfyWorkspace557> {
  int? panel;
  bool official = false, switching = false;
  void toggle(int index) => setState(() => panel = panel == index ? null : index);
  Future<void> switchMode() async {
    if (!widget.enabled || switching) return;
    if (!official) { setState(() { official = true; panel = null; }); return; }
    switching = true;
    try {
      final yes = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        title:  Text(avsMessage822(context,'gui.f63fb8648457b080')),
        content:  Text(avsMessage822(context,'gui.12d6e15e9fb783bb')),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child:  Text(avsMessage822(context,'gui.68f563da140e772e'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child:  Text(avsMessage822(context,'gui.fe5a52d5dc274140')))]));
      if (mounted && yes == true && widget.enabled) setState(() { official = false; panel = null; });
    } finally { switching = false; }
  }
  Widget rail(int index, IconData icon, String label) => IconButton(
    tooltip: avsText822(context, label), isSelected: panel == index, onPressed: () => toggle(index), icon: Icon(icon, size: 20));
  @override Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return LayoutBuilder(builder: (context, bounds) {
      final width = bounds.hasBoundedWidth ? bounds.maxWidth : 800.0;
      final height = bounds.hasBoundedHeight ? bounds.maxHeight : 520.0;
      final narrow = width < 600;
      final panelWidth = (official && narrow ? (width - 44) * .55 : width - 48).clamp(0.0, 340.0).toDouble();
      final contents = switch (panel) {
        0 => widget.templates, 1 => widget.settings, 2 => widget.advanced,
        3 => widget.results, 4 => widget.runActions, 5 => widget.queue, 6 => widget.nodes, 7 => widget.models, _ => const <Widget>[],
      };
      const titles = ['テンプレート', '設定・拡張機能', '詳細 / API JSON', '生成結果', '実行オプション', 'Queue / 履歴', 'ノードライブラリ', 'モデルライブラリ'];
      return SizedBox(width: width, height: height, child: Column(children: [
        if(!official&&widget.tabs!=null)widget.tabs!,
        Material(color: colors.surfaceContainer, child: SizedBox(height: 48, child: Row(children: [
          Expanded(child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
            TextButton.icon(onPressed: widget.enabled ? switchMode : null,
              icon: Icon(official ? Icons.web : Icons.account_tree_outlined, size: 18),
              label: Text(official ? avsMessage822(context,'gui.3dcea56c5598b067') : avsMessage822(context,'gui.f2ebb02fbcff8f52'))),
            if (!official) IconButton(key: const ValueKey('comfy-preset-open469'), tooltip: avsMessage822(context,'gui.48b0d832a6089e4c'), onPressed: widget.preset, icon: const Icon(Icons.folder_open, size: 20)),
            if (!official && !narrow) Text('Workflow', style: Theme.of(context).textTheme.labelMedium),
          ]))),
          if (!official) ...[
            if(width>=340) Tooltip(message: widget.runLabel, child: FilledButton.icon(key: const ValueKey('comfy-run557'),
              onPressed: widget.run, icon: const Icon(Icons.play_arrow, size: 18), label: const Text('Run'))) else IconButton(key:const ValueKey('comfy-run557'),tooltip:'Run: ${widget.runLabel}',onPressed:widget.run,icon:const Icon(Icons.play_arrow)),
            if(!narrow)TextButton(onPressed:()=>toggle(5),child:Text(widget.active?'1 active':'0 active')),
            IconButton(tooltip: avsMessage822(context,'gui.d32a5a97295601db'), onPressed: () => toggle(4), icon: const Icon(Icons.arrow_drop_down)),
            IconButton(tooltip: avsMessage822(context,'gui.436dc09ad9b04fbf'), onPressed: widget.active ? widget.stop : null, icon: const Icon(Icons.stop_circle_outlined)),
          ],
          IconButton(tooltip: avsMessage822(context,'gui.1275766841c0fe3a'), onPressed: () => toggle(1), icon: const Icon(Icons.settings_outlined)),
        ]))),
        if (!official && widget.active) LinearProgressIndicator(minHeight: 2,value:widget.progress?.clamp(0.0,1.0).toDouble()),
        Expanded(key:const ValueKey('comfy-viewport557'),child: Row(children: [
          Material(color: colors.surfaceContainerLow, child: SizedBox(width: 44, child: Column(children: [
            Expanded(child: ListView(padding: EdgeInsets.zero, children: [
              if (!official) rail(5, Icons.queue_outlined, 'Queue / 履歴'),
              if (!official) rail(6, Icons.account_tree_outlined, 'ノードライブラリ'),
              rail(7, Icons.view_in_ar, 'モデルライブラリ'),
              if (!official) rail(0, Icons.dashboard_customize_outlined, 'テンプレート'),
              rail(1, Icons.extension_outlined, '設定・拡張機能'),
              if (!official) rail(2, Icons.code, '詳細 / API JSON'),
              if (!official) rail(3, Icons.photo_library_outlined, avsFormat822(context,'comfy.resultsCount',{'count':widget.resultCount})),
              if (!official) rail(4, Icons.tune, '実行オプション'),
            ])),
          ]))),
          Expanded(child: Stack(children: [
            Positioned.fill(left: panel != null && (!narrow || official) ? panelWidth : 0,
              child: IndexedStack(index: official ? 1 : 0, children: [
                TickerMode(enabled:!official&&panel!=3,child:widget.nativeCanvas),
                if (official) widget.officialCanvas else const SizedBox.shrink(),
              ])),
            if (panel != null) Positioned(left: 0, top: 0, bottom: 0, width: panelWidth,
              child: Material(elevation: 4, color: colors.surfaceContainer, child: Column(children: [
                ListTile(dense: true, title: Text(avsText822(context, titles[panel!])), trailing: IconButton(tooltip: avsMessage822(context,'gui.bec4e3860289d8b2'), onPressed: () => setState(() => panel = null), icon: const Icon(Icons.close))),
                const Divider(height: 1),
                Expanded(child: ListView(key: ValueKey(panel), padding: const EdgeInsets.all(8), children: contents)),
              ]))),
          ])),
        ])),
        if (!official && widget.status.isNotEmpty) Material(color: colors.surfaceContainerLow, child: SizedBox(height: 26, child: Row(children: [
          const SizedBox(width: 8), Expanded(child: Tooltip(message: widget.status, child: Text(widget.status, maxLines: 1, overflow: TextOverflow.ellipsis))),
          InkWell(onTap: () => toggle(3),child:Padding(padding:const EdgeInsets.symmetric(horizontal:8),child:Text(avsFormat822(context,'format.60dbb63ecee7dc3b',{'v1': (widget.resultCount).toString()})))),
        ]))),
      ]));
    });
  }
}

class ComfyNodeLibrary558 extends StatefulWidget {
 const ComfyNodeLibrary558({super.key,required this.types,required this.enabled,required this.onAdd});
 final List<String> types;final bool enabled;final ValueChanged<String> onAdd;
 @override State<ComfyNodeLibrary558> createState()=>_ComfyNodeLibrary558State();
}
class _ComfyNodeLibrary558State extends State<ComfyNodeLibrary558>{
 String query='';
 @override Widget build(BuildContext context)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[TextField(decoration: InputDecoration(prefixIcon:Icon(Icons.search),hintText:avsMessage822(context,'gui.13b4934ae022eab4')),onChanged:(v)=>setState(()=>query=v)),for(final type in searchNodes479(widget.types,query))ListTile(dense:true,title:Text(type),trailing:const Icon(Icons.add),onTap:widget.enabled?()=>widget.onAdd(type):null)]);
}
