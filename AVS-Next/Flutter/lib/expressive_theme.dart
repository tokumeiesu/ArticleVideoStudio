import 'avs_language822.dart';
import 'package:flutter/material.dart';

/// Shared AVS design tokens, inspired by Google's Material 3 Expressive.
/// Keep editing density and project state independent of theme or OS.
const avsThemeSeeds=[Color(0xff3686db),Color(0xff9764dc),Color(0xff20a185),Color(0xffd65c8d),Color(0xffcd943e),Color(0xff8999ad)];
ThemeData avsExpressiveTheme(Brightness brightness,{Color seed=const Color(0xff7864ac)}) {
  final colors = ColorScheme.fromSeed(seedColor: seed,
    brightness: brightness, dynamicSchemeVariant: DynamicSchemeVariant.expressive).copyWith(primary:seed,onPrimary:ThemeData.estimateBrightnessForColor(seed)==Brightness.dark?Colors.white:Colors.black);
  final base = ThemeData(useMaterial3: true, colorScheme: colors,
    materialTapTargetSize: MaterialTapTargetSize.padded);
  return base.copyWith(
    scaffoldBackgroundColor: colors.surface,
    cardTheme: CardThemeData(color: colors.surfaceContainer, elevation: 0,
      margin: const EdgeInsets.all(4), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
    appBarTheme: AppBarThemeData(backgroundColor: colors.surface, foregroundColor: colors.onSurface,
      elevation: 0, scrolledUnderElevation: 0, centerTitle: false),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
      minimumSize: const Size(48, 48), shape: const StadiumBorder())),
    iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(
      minimumSize: const Size(48,48))),
    textTheme: base.textTheme.copyWith(titleSmall: base.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
      titleLarge: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
  );
}

const workspaceIcons = <String,IconData>{
  '素材': Icons.folder_open_outlined, '編集': Icons.content_cut,
  '書き出し': Icons.file_upload_outlined, '画像編集': Icons.brush_outlined,
  '2Dモデリング': Icons.layers_outlined, '3Dモデリング': Icons.view_in_ar,
  'アニメーション': Icons.movie_creation_outlined, 'DAW': Icons.music_note_outlined,
};

String workspaceDisplayName822(BuildContext context,String name)=>
    workspaceIcons.containsKey(name)?avsText822(context,name):name;

/// One toolbar row. On small displays the workspace selector collapses to
/// a picker rather than wrapping the entire editing area into extra rows.
class ExpressiveWorkspaceTabs extends StatelessWidget {
  const ExpressiveWorkspaceTabs({super.key,required this.names,required this.selected,required this.onSelected,required this.actions,this.leading=const [],this.addAction,this.onReorder});
  final List<String> names; final String selected; final ValueChanged<String> onSelected;
  final void Function(String source,String target)? onReorder;
  final List<Widget> actions,leading; final Widget? addAction;
  @override Widget build(BuildContext context) => SizedBox(height:52,child:Row(children:[
    ...leading,
    Expanded(child:LayoutBuilder(builder:(context,c){
      final fullWidth=48.0*names.length+(addAction==null?0:48);
      if(c.maxWidth<fullWidth){
        return Center(child:FittedBox(fit:BoxFit.scaleDown,child:Row(mainAxisSize:MainAxisSize.min,children:[
          SizedBox(width:48,child:PopupMenuButton<String>(
            key:const ValueKey('workspace-picker'),tooltip:avsText822(context,'ワークスペース切り替え','Switch workspace')+': '+workspaceDisplayName822(context,selected),
            icon:Icon(workspaceIcons[selected]??Icons.dashboard_outlined),onSelected:onSelected,
            itemBuilder:(_)=>[for(final name in names)CheckedPopupMenuItem(value:name,checked:name==selected,child:Text(workspaceDisplayName822(context,name)))])),
          if(addAction!=null)SizedBox(width:48,child:addAction!),
        ])));
      }
      return Row(mainAxisAlignment:MainAxisAlignment.center,children:[
        for(final name in names) _tab(context,name),
        if(addAction!=null)addAction!,
      ]);
    })),
    ...actions,
  ]));
  Widget _tab(BuildContext context,String name){
    final tab=_WorkspaceTab(name:name,selected:name==selected,onTap:()=>onSelected(name),reorderable:onReorder!=null);
    if(onReorder==null)return KeyedSubtree(key:ValueKey(name),child:tab);
    final scheme=Theme.of(context).colorScheme;
    return DragTarget<String>(key:ValueKey(name),
      onWillAcceptWithDetails:(details)=>details.data!=name&&names.contains(details.data),
      onAcceptWithDetails:(details)=>onReorder!(details.data,name),
      builder:(context,candidates,rejected)=>LongPressDraggable<String>(
        data:name, maxSimultaneousDrags:1, axis:Axis.horizontal,
        dragAnchorStrategy:pointerDragAnchorStrategy,
        feedback:Material(color:scheme.secondaryContainer,borderRadius:BorderRadius.circular(16),
          child:SizedBox(key:ValueKey(('workspace-drag-feedback',name)),width:48,height:48,child:Icon(workspaceIcons[name]??Icons.dashboard_outlined,color:scheme.onSecondaryContainer))),
        childWhenDragging:Opacity(opacity:0.35,child:tab),
        child:DecoratedBox(decoration:BoxDecoration(borderRadius:BorderRadius.circular(12),
          border:Border.all(color:candidates.isEmpty?Colors.transparent:scheme.primary,width:2)),
          position:DecorationPosition.foreground,child:tab)));
  }

}
class _WorkspaceTab extends StatelessWidget {
  const _WorkspaceTab({ required this.name, required this.selected, required this.onTap, required this.reorderable});
  final String name; final bool selected,reorderable; final VoidCallback onTap;
  @override Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final duration = MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 220);
    return Semantics(selected: selected, button: true, child: TweenAnimationBuilder<double>(
      tween: Tween<double>(end: selected ? 1 : 0), duration: duration, curve: Curves.easeOutCubic,
      builder: (context, value, _) {
        final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12 + 16 * value));
        final fg = selected ? scheme.onSecondaryContainer : scheme.onSurfaceVariant;
        return Material(color: Color.lerp(scheme.surfaceContainer, scheme.secondaryContainer, value)!,
          shape: shape, clipBehavior: Clip.antiAlias, child: InkWell(customBorder: shape, onTap: onTap,
            child: Tooltip(message:workspaceDisplayName822(context,name),triggerMode:reorderable?TooltipTriggerMode.manual:TooltipTriggerMode.longPress,child:SizedBox(width:48,height:48,
              child:Center(child:Icon(workspaceIcons[name]??Icons.dashboard_outlined,color:fg,size:20))))));
      }));
  }
}
