import 'avs_language822.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'floating_docks.dart';
import 'wide_dock_toolbar.dart';

/// Immutable common layout: a leaf contains one dock or an ordered tab group.
class DockNode {
  const DockNode.leaf(this.name):axis=null,ratio=.5,first=null,second=null,tabs=null;
  DockNode.stack(List<String> names,String active):name=active,axis=null,ratio=.5,first=null,second=null,tabs=List.unmodifiable(names);
  const DockNode.branch(this.axis,this.ratio,this.first,this.second):name=null,tabs=null;
  final String? name,axis;
  final List<String>? tabs;
  final double ratio;
  final DockNode? first,second;
  bool get leaf=>name!=null;
  List<String> get names=>leaf?(tabs??[name!]):[...first!.names,...second!.names];
  Map<String,dynamic> toJson()=>leaf?(tabs==null?{'dock':name}:{'tabs':tabs,'active':name}):{'axis':axis,'ratio':ratio,'first':first!.toJson(),'second':second!.toJson()};
  static DockNode? parse(dynamic raw,List<String> allowed){
    final seen=<String>{};
    DockNode decode(dynamic v,int depth){
      if(depth>64||v is! Map)throw const FormatException('分割ツリー形式不正');
      if(v.containsKey('tabs')){
        final list=v['tabs'],active=v['active'];
        if(v.length!=2||list is! List||list.length<2||active is! String||!list.contains(active))throw const FormatException('タブ形式不正');
        final names=<String>[];
        for(final n in list){if(n is! String||!allowed.contains(n)||!seen.add(n))throw const FormatException('タブドックID不正');names.add(n);}
        return DockNode.stack(names,active);
      }
      if(v.containsKey('dock')){
        final n=v['dock'];if(v.length!=1||n is! String||!allowed.contains(n)||!seen.add(n))throw const FormatException('分割ドックID不正');
        return DockNode.leaf(n);
      }
      final axis=v['axis'],ratio=v['ratio'];
      if(v.length!=4||!['horizontal','vertical'].contains(axis)||ratio is! num||!ratio.isFinite||ratio<.025||ratio>.975)throw const FormatException('分割比率不正');
      return DockNode.branch(axis as String,ratio.toDouble(),decode(v['first'],depth+1),decode(v['second'],depth+1));
    }
    final root=raw==null?null:decode(raw,0);
    if(seen.length!=allowed.length||!seen.containsAll(allowed))throw const FormatException('表示ドックと分割ツリーが一致しません');
    return root;
  }
  static DockNode? remove(DockNode? node,String name){
    if(node==null)return null;
    if(node.leaf){
      if(!node.names.contains(name))return node;
      final rest=node.names.where((n)=>n!=name).toList();
      if(rest.isEmpty)return null;if(rest.length==1)return DockNode.leaf(rest.single);
      return DockNode.stack(rest,rest.contains(node.name)?node.name!:rest.first);
    }
    final a=remove(node.first,name),b=remove(node.second,name);
    if(a==null)return b;if(b==null)return a;
    return DockNode.branch(node.axis,node.ratio,a,b);
  }
  static DockNode? sync(DockNode? node,List<String> visible){
    var root=node;
    for(final name in root?.names??<String>[]) {if(!visible.contains(name))root=remove(root,name);}
    for(final name in visible){if(!(root?.names.contains(name)??false)){final child=DockNode.leaf(name);root=root==null?child:DockNode.branch('vertical',.5,root,child);}}
    return root;
  }
  static DockNode? initial(List<String> names,int columns){
    if(names.isEmpty)return null;
    DockNode row(List<String> v){if(v.length==1)return DockNode.leaf(v.single);return DockNode.branch('horizontal',(1/v.length).clamp(.15,.85).toDouble(),DockNode.leaf(v.first),row(v.sublist(1)));}
    final rows=<DockNode>[];final count=columns.clamp(1,4).toInt();
    for(int i=0;i<names.length;i+=count){rows.add(row(names.sublist(i,math.min(i+count,names.length))));}
    DockNode stack(List<DockNode> v)=>v.length==1?v.single:DockNode.branch('vertical',(1/v.length).clamp(.15,.85).toDouble(),v.first,stack(v.sublist(1)));
    return stack(rows);
  }
  /// Convert the compatibility grid to the same editable split topology.
  /// Preserve relative row heights and width weights; fill the workspace.
  static DockNode? fromGrid(List<String> names,int columns,double width,double height,Map<String,double> heights,Map<String,double> widths){
    if(names.isEmpty)return null;
    final count=columns.clamp(1,(width/300).floor().clamp(1,4)).toInt();
    DockNode combine(List<DockNode> nodes,List<double> extents,String axis){
      if(nodes.length==1)return nodes.single;
      final sum=extents.fold<double>(0,(a,b)=>a+b)+(axis=='horizontal'?_gap*(nodes.length-2):0);
      return DockNode.branch(axis,(extents.first/sum).clamp(.15,.85).toDouble(),nodes.first,combine(nodes.sublist(1),extents.sublist(1),axis));
    }
    final rows=<DockNode>[],sizes=<double>[];
    final groups=<List<String>>[];var pending=<String>[];
    for(final name in names){
      if(isWideDock(name)){if(pending.isNotEmpty){groups.add(pending);pending=[];}groups.add([name]);}
      else{pending.add(name);if(pending.length==count){groups.add(pending);pending=[];}}
    }
    if(pending.isNotEmpty)groups.add(pending);
    for(final row in groups){
      final n=row.length;
      final usable=math.max(1.0,width-(n-1)*_gap),minWidth=math.min(_minWidth,usable/n);
      final weights=[for(final id in row)widths[id]??1.0];
      final total=weights.fold<double>(0,(a,b)=>a+b);
      rows.add(combine([for(final id in row)DockNode.leaf(id)],[for(final w in weights)minWidth+(usable-minWidth*n)*w/total],'horizontal'));
      sizes.add(row.fold<double>(0,(a,id)=>math.max(a,heights[id]??height)));
    }
    return combine(rows,sizes,'vertical');
  }
  DockNode move(String source,String target,String side){
    if(source==target||!names.contains(source)||!names.contains(target)||!['left','right','top','bottom','tab'].contains(side))return this;
    return remove(this,source)!.insert(source,target,side);
  }
  /// Insert a dock not present in the tree, including a floating card.
  DockNode insert(String source,String target,String side){
    if(names.contains(source)||!names.contains(target)||!['left','right','top','bottom','tab'].contains(side))return this;
    DockNode insertAt(DockNode n){
      if(n.leaf){if(!n.names.contains(target))return n;
        if(side=='tab')return DockNode.stack([...n.names,source],source);
        final other=DockNode.leaf(source),before=side=='left'||side=='top';return DockNode.branch(side=='left'||side=='right'?'horizontal':'vertical',.5,before?other:n,before?n:other);}
      return DockNode.branch(n.axis,n.ratio,insertAt(n.first!),insertAt(n.second!));
    }
    return insertAt(this);
  }
  DockNode activate(String name){
    if(!names.contains(name))return this;
    if(leaf)return tabs==null?this:DockNode.stack(tabs!,name);
    return DockNode.branch(axis,ratio,first!.activate(name),second!.activate(name));
  }
  DockNode resize(String path,double value){
    if(leaf||!value.isFinite)return this;
    if(path.isEmpty)return DockNode.branch(axis,value.clamp(.025,.975).toDouble(),first,second);
    return path[0]=='0'?DockNode.branch(axis,ratio,first!.resize(path.substring(1),value),second):DockNode.branch(axis,ratio,first,second!.resize(path.substring(1),value));
  }
}

const _gap=10.0,_minWidth=240.0,_minHeight=220.0;
// Tool rail and command/transport docks can occupy compact regions.
double _leafWidth(DockNode n)=>n.leaf&&n.names.every((id)=>id=='画像ツール')?60.0:_minWidth;
double _leafHeight(DockNode n)=>n.names.every((id)=>id=='音楽トランスポート')?64.0:n.names.every((id)=>id=='画像コマンド')?96.0:n.names.every((id)=>id=='タイムライン'||id=='タイムライン 2')?116.0:n.names.every((id)=>id=='ツールプロパティ'||id=='サブツール'||id=='カラーサークル'||id=='ナビゲーター'||id=='楽器・音源ブラウザー'||id=='2Dメッシュ')?130.0:_minHeight;
bool _horizontal(DockNode n,double width)=>n.axis=='horizontal'&&width>=_leafWidth(n.first!)+_leafWidth(n.second!)+_gap;
double _firstExtent(double available,double ratio,double a,double b)=>(available*ratio).clamp(a,math.max(a,available-b)).toDouble();
/// Narrow windows stack horizontal splits vertically without altering saved topology.
double dockTreeMinHeight(DockNode n,double width){
  if(n.leaf)return _leafHeight(n);
  if(_horizontal(n,width)){
    final available=width-_gap,a=_firstExtent(available,n.ratio,_leafWidth(n.first!),_leafWidth(n.second!));
    return math.max(dockTreeMinHeight(n.first!,a),dockTreeMinHeight(n.second!,available-a));
  }
  return dockTreeMinHeight(n.first!,width)+_gap+dockTreeMinHeight(n.second!,width);
}

/// Fit the saved topology to the actual viewport. Fold sibling regions into
/// tabs instead of increasing the workspace extent. No dock IDs are discarded.
DockNode fitDockTree(DockNode root,Size area,{String? preferred}){
  String active(DockNode n)=>n.leaf?n.name!:active(n.first!);
  Iterable<String> branches(DockNode n,[String path=''])sync*{
    if(n.leaf)return;
    yield* branches(n.first!,'${path}0');yield* branches(n.second!,'${path}1');yield path;
  }
  DockNode at(DockNode n,String path)=>path.isEmpty?n:at(path[0]=='0'?n.first!:n.second!,path.substring(1));
  var fitted=root;
  while(!fitted.leaf&&dockTreeMinHeight(fitted,area.width)>area.height+.01){
    DockNode? best;var bestCost=1<<30;var bestHeight=double.infinity;
    for(final path in branches(fitted)){
      final node=at(fitted,path),names=node.names;
      final chosen=preferred!=null&&names.contains(preferred)?preferred:active(node);
      final candidate=_replaceRegion(fitted,path,DockNode.stack(names,chosen));
      final h=dockTreeMinHeight(candidate,area.width);
      // Prefer the least destructive fold that fits. Otherwise choose the
      // greatest height reduction; ties prefer the smallest folded subtree.
      final fits=h<=area.height+.01,oldFits=bestHeight<=area.height+.01;
      if(best==null||(fits&&!oldFits)||(fits==oldFits&&(fits?names.length<bestCost||names.length==bestCost&&h<bestHeight:h<bestHeight||h==bestHeight&&names.length<bestCost))){best=candidate;bestCost=names.length;bestHeight=h;}
    }
    fitted=best!;
  }
  return preferred==null?fitted:fitted.activate(preferred);
}

/// Shared geometry used by rendering and local edge resizing. Coordinates are
/// workspace logical pixels, including the splitter gap; never screen pixels.
class _Region {
  _Region(this.node,this.rect,this.path,{this.first,this.second});
  final DockNode node;final Rect rect;final String path;final _Region? first,second;
  bool get horizontal=>first!=null&&second!=null&&first!.rect.left!=second!.rect.left;
  Iterable<_Region> get leaves sync*{if(node.leaf){yield this;}else{yield* first!.leaves;yield* second!.leaves;}}
  static _Region layout(DockNode node,Rect rect,[String path='']){
    if(node.leaf)return _Region(node,rect,path);
    final h=_horizontal(node,rect.width),available=(h?rect.width:rect.height)-_gap;
    final a=_firstExtent(available,node.ratio,h?_leafWidth(node.first!):dockTreeMinHeight(node.first!,rect.width),h?_leafWidth(node.second!):dockTreeMinHeight(node.second!,rect.width));
    final first=h?Rect.fromLTWH(rect.left,rect.top,a,rect.height):Rect.fromLTWH(rect.left,rect.top,rect.width,a);
    final second=h?Rect.fromLTRB(first.right+_gap,rect.top,rect.right,rect.bottom):Rect.fromLTRB(rect.left,first.bottom+_gap,rect.right,rect.bottom);
    return _Region(node,rect,path,first:layout(node.first!,first,'${path}0'),second:layout(node.second!,second,'${path}1'));
  }
}

/// Actual leaf bounds for regression tests and for the overlay edge handles.
Map<String,Rect> dockLeafRects(DockNode root,Size area)=>{
  for(final leaf in _Region.layout(root,Offset.zero&area).leaves)
    for(final name in leaf.node.names)name:leaf.rect,
};

DockNode _replaceRegion(DockNode node,String path,DockNode replacement){
  if(path.isEmpty)return replacement;
  return path[0]=='0'?DockNode.branch(node.axis,node.ratio,_replaceRegion(node.first!,path.substring(1),replacement),node.second):DockNode.branch(node.axis,node.ratio,node.first,_replaceRegion(node.second!,path.substring(1),replacement));
}

/// All four directions use the same axis-transposed operation. A short overlap
/// across a neighbouring boundary can be snapped, but a real intersected dock
/// is never split or removed. In that case resize the existing shared divider.
DockNode resizeDockEdge(DockNode root,Size area,String name,String side,double delta){
  if(!delta.isFinite||!['left','right','top','bottom'].contains(side)||!root.names.contains(name)||delta.abs()<.01)return root;
  final horizontal=side=='left'||side=='right',before=side=='left'||side=='top';
  final region=_Region.layout(root,Offset.zero&area);
  final leaf=region.leaves.firstWhere((r)=>r.node.names.contains(name));
  double alongStart(Rect r)=>horizontal?r.left:r.top;
  double alongEnd(Rect r)=>horizontal?r.right:r.bottom;
  double crossStart(Rect r)=>horizontal?r.top:r.left;
  double crossEnd(Rect r)=>horizontal?r.bottom:r.right;
  double extent(Rect r,bool h)=>h?r.width:r.height;
  final ancestors=<_Region>[];
  var current=region;
  while(!current.node.leaf){ancestors.add(current);current=current.first!.node.names.contains(name)?current.first!:current.second!;}
  for(final r in ancestors.reversed){
    if(r.horizontal!=horizontal)continue;
    final a=r.first!,b=r.second!,inFirst=a.node.names.contains(name);
    if(before==inFirst)continue;
    final touching=before?(alongStart(leaf.rect)-alongStart(b.rect)).abs():(alongEnd(leaf.rect)-alongEnd(a.rect)).abs();
    if(touching>.01)continue;
    final span=crossEnd(r.rect)-crossStart(r.rect);
    final tolerance=math.min(48.0,span*.08);
    final cuts=<double>[crossStart(r.rect)];
    if(crossStart(leaf.rect)-cuts.first>_gap)cuts.add(crossStart(leaf.rect)-_gap/2);
    final selected=cuts.length-1;
    if(crossEnd(r.rect)-crossEnd(leaf.rect)>_gap)cuts.add(crossEnd(leaf.rect)+_gap/2);
    cuts.add(crossEnd(r.rect));
    final bandCount=cuts.length-1;
    int band(Rect rect){final middle=(crossStart(rect)+crossEnd(rect))/2;
      for(var i=0;i<bandCount;i++){if(middle<=cuts[i+1])return i;}return bandCount-1;}
    bool fits(_Region child){for(final l in child.leaves){final i=band(l.rect);if(crossStart(l.rect)<cuts[i]-tolerance||crossEnd(l.rect)>cuts[i+1]+tolerance)return false;}return true;}
    // Prune only entire leaves/tab groups. Ratios use their measured extents.
    (DockNode,Rect)? part(_Region child,int i){
      if(child.node.leaf)return band(child.rect)==i?(child.node,child.rect):null;
      final x=part(child.first!,i),y=part(child.second!,i);
      if(x==null)return y;if(y==null)return x;
      final h=child.horizontal,w=extent(x.$2,h),z=extent(y.$2,h);
      return (DockNode.branch(h?'horizontal':'vertical',(w/(w+z)).clamp(.15,.85).toDouble(),x.$1,y.$1),x.$2.expandToInclude(y.$2));
    }
    final available=extent(r.rect,horizontal)-_gap,first=extent(a.rect,horizontal);
    DockNode resized(DockNode x,DockNode y,double cross,bool active){
      final minA=horizontal?_leafWidth(x):dockTreeMinHeight(x,cross),minB=horizontal?_leafWidth(y):dockTreeMinHeight(y,cross);
      final value=active?_firstExtent(available,(first+delta)/available,minA,minB):first;
      return DockNode.branch(horizontal?'horizontal':'vertical',(value/available).clamp(.025,.975).toDouble(),x,y);
    }
    if(r.node.axis==(horizontal?'horizontal':'vertical')&&bandCount>1&&fits(a)&&fits(b)){
      final bands=<DockNode>[],widths=<double>[];
      for(var i=0;i<bandCount;i++){
        final x=part(a,i),y=part(b,i),cross=cuts[i+1]-cuts[i]-(i==0||i==bandCount-1?_gap/2:_gap);
        // Do not make a narrow sliver or a band missing a neighbour.
        if(x==null||y==null||cross<(horizontal?_minHeight:_minWidth)){bands.clear();break;}
        bands.add(resized(x.$1,y.$1,cross,i==selected));widths.add(cross);
      }
      if(bands.length==bandCount){
        DockNode join(int i){if(i==bands.length-1)return bands[i];final remaining=widths.skip(i).fold<double>(0,(v,w)=>v+w)+_gap*(bands.length-i-2);
          return DockNode.branch(horizontal?'vertical':'horizontal',(widths[i]/remaining).clamp(.15,.85).toDouble(),bands[i],join(i+1));}
        final candidate=_replaceRegion(root,r.path,join(0));
        if(dockTreeMinHeight(candidate,area.width)<=area.height+.01){return candidate;}
      }
    }
    // On a narrow-screen visual stack keep the original saved axis.
    final result=resized(a.node,b.node,span,true);
    return root.resize(r.path,result.ratio);
  }
  return root;
}

class DockTreeView extends StatelessWidget {
  const DockTreeView({super.key,required this.root,required this.onChanged,required this.buildDock,this.floatingNames=const [],this.onFloatingDock,this.onDetach,this.onHide,this.onFreeDrop,this.controller,this.buildHeader,this.preferred});
  final List<String> floatingNames;
  final ValueChanged<String>? onDetach,onHide;
  final void Function(String,Offset)? onFreeDrop;
  final ScrollController? controller;
  final Widget? Function(String)? buildHeader;final String? preferred;
  final void Function(String,String,String)? onFloatingDock;
  final DockNode? root;final ValueChanged<DockNode> onChanged;final Widget Function(String) buildDock;
  @override Widget build(BuildContext context)=>LayoutBuilder(builder:(ctx,c){
    final original=root;if(original==null)return  Center(child:Text(avsMessage822(context,'gui.e509a05f0ea83119')));
    if(c.maxWidth<=0||c.maxHeight<=0)return const SizedBox.shrink();
    final height=c.maxHeight;
    final tree=fitDockTree(original,Size(c.maxWidth,height),preferred:preferred);
    final area=Size(c.maxWidth,height);
    final geometry=_Region.layout(tree,Offset.zero&area);
    return SizedBox(width:c.maxWidth,height:height,child:Stack(clipBehavior:Clip.hardEdge,children:[
      _build(tree,'',c.maxWidth,height,tree),
      for(final leaf in geometry.leaves)for(final side in ['left','right','top','bottom'])
        if(switch(side){'left'=>leaf.rect.left>0,'right'=>leaf.rect.right<area.width,'top'=>leaf.rect.top>0,_=>leaf.rect.bottom<area.height})
          _edgeHandle(tree,area,leaf,side),
    ]));
  });
  Widget _edgeHandle(DockNode tree,Size area,_Region leaf,String side){
    final r=leaf.rect,h=side=='left'||side=='right';
    return Positioned(key:ValueKey('dock-edge-${leaf.node.name}-$side'),
      left:h?(side=='left'?r.left-3:r.right-6):r.left+12,
      top:h?r.top+12:(side=='top'?r.top-3:r.bottom-6),
      width:h?9:math.max(0.0,r.width-24),height:h?math.max(0.0,r.height-24):9,
      child:_LocalEdgeGrip(root:tree,area:area,name:leaf.node.name!,side:side,onChanged:onChanged));
  }
  Widget _build(DockNode n,String path,double width,double height,DockNode rendered){
    if(n.leaf)return _DockLeaf(key:ValueKey('leaf-${n.name}'),name:n.name!,tabs:n.names,all:rendered.names,floatingNames:floatingNames,onActivate:(name)=>onChanged(rendered.activate(name)),onMove:(source,target,side){if(floatingNames.contains(source)){onFloatingDock?.call(source,target,side);}else{onChanged(rendered.move(source,target,side));}},onDetach:onDetach==null?null:()=>onDetach!(n.name!),onHide:onHide==null?null:()=>onHide!(n.name!),onFreeDrop:onFreeDrop,header:buildHeader?.call(n.name!),child:buildDock(n.name!));
    final horizontal=_horizontal(n,width),available=(horizontal?width:height)-_gap;
    final aMin=horizontal?_leafWidth(n.first!):dockTreeMinHeight(n.first!,width),bMin=horizontal?_leafWidth(n.second!):dockTreeMinHeight(n.second!,width);
    final a=_firstExtent(available,n.ratio,aMin,bMin),b=math.max(0.0,available-a);
    final first=_build(n.first!,'${path}0',horizontal?a:width,horizontal?height:a,rendered);
    final second=_build(n.second!,'${path}1',horizontal?b:width,horizontal?height:b,rendered);
    final grip=_TreeGrip(key:ValueKey('split-$path'),horizontal:horizontal,extent:available,first:a,minFirst:aMin,minSecond:bMin,onResize:(v)=>onChanged(rendered.resize(path,v)));
    return Stack(clipBehavior:Clip.none,children:[
      if(horizontal)Row(children:[SizedBox(width:a,height:height,child:first),const SizedBox(width:_gap),SizedBox(width:b,height:height,child:second)])
      else Column(children:[SizedBox(width:width,height:a,child:first),const SizedBox(height:_gap),SizedBox(width:width,height:b,child:second)]),
      if(horizontal)Positioned(left:a-4,top:0,bottom:0,width:_gap+8,child:grip)
      else Positioned(top:a-4,left:0,right:0,height:_gap+8,child:grip),
    ]);
  }
}
class _LocalEdgeGrip extends StatefulWidget{
  const _LocalEdgeGrip({required this.root,required this.area,required this.name,required this.side,required this.onChanged});
  final DockNode root;final Size area;final String name,side;final ValueChanged<DockNode> onChanged;
  @override State<_LocalEdgeGrip> createState()=>_LocalEdgeGripState();
}
class _LocalEdgeGripState extends State<_LocalEdgeGrip>{
  DockNode? original;Size? area;Offset? origin;
  bool get horizontal=>widget.side=='left'||widget.side=='right';
  void start(DragStartDetails d){original=widget.root;area=widget.area;origin=d.globalPosition;}
  void update(DragUpdateDetails d){if(original==null||origin==null||area==null)return;final shift=d.globalPosition-origin!;widget.onChanged(resizeDockEdge(original!,area!,widget.name,widget.side,horizontal?shift.dx:shift.dy));}
  void end([dynamic _]){original=null;area=null;origin=null;}
  void cancel(){if(original!=null)widget.onChanged(original!);end();}
  @override Widget build(BuildContext context)=>MouseRegion(cursor:horizontal?SystemMouseCursors.resizeLeftRight:SystemMouseCursors.resizeUpDown,
    child:GestureDetector(behavior:HitTestBehavior.opaque,onHorizontalDragStart:horizontal?start:null,onHorizontalDragUpdate:horizontal?update:null,onHorizontalDragEnd:horizontal?end:null,onHorizontalDragCancel:horizontal?cancel:null,onVerticalDragStart:horizontal?null:start,onVerticalDragUpdate:horizontal?null:update,onVerticalDragEnd:horizontal?null:end,onVerticalDragCancel:horizontal?null:cancel,child:const SizedBox.expand()));
}
class _TreeGrip extends StatefulWidget {
  const _TreeGrip({super.key,required this.horizontal,required this.extent,required this.first,required this.minFirst,required this.minSecond,required this.onResize});
  final bool horizontal;final double extent,first,minFirst,minSecond;final ValueChanged<double> onResize;
  @override State<_TreeGrip> createState()=>_TreeGripState();
}
class _TreeGripState extends State<_TreeGrip>{
  double? pending;
  void start(DragStartDetails d){pending=widget.first;}
  void update(DragUpdateDetails d){if(pending==null||widget.extent<=0)return;pending=_firstExtent(widget.extent,((pending!)+(widget.horizontal?d.delta.dx:d.delta.dy))/widget.extent,widget.minFirst,widget.minSecond);widget.onResize(pending!/widget.extent);}
  void end([dynamic _]){pending=null;}
  @override Widget build(BuildContext context)=>MouseRegion(cursor:widget.horizontal?SystemMouseCursors.resizeLeftRight:SystemMouseCursors.resizeUpDown,child:GestureDetector(behavior:HitTestBehavior.opaque,onHorizontalDragStart:widget.horizontal?start:null,onHorizontalDragUpdate:widget.horizontal?update:null,onHorizontalDragEnd:widget.horizontal?end:null,onHorizontalDragCancel:widget.horizontal?end:null,onVerticalDragStart:!widget.horizontal?start:null,onVerticalDragUpdate:!widget.horizontal?update:null,onVerticalDragEnd:!widget.horizontal?end:null,onVerticalDragCancel:!widget.horizontal?end:null,child:const SizedBox.expand()));
}
class _DockLeaf extends StatefulWidget{
  const _DockLeaf({super.key,required this.name,required this.tabs,required this.all,required this.floatingNames,required this.onActivate,required this.onMove,required this.child,this.header,this.onDetach,this.onHide,this.onFreeDrop});
  final Widget? header;
  final VoidCallback? onDetach,onHide;
  final void Function(String,Offset)? onFreeDrop;
  final String name;final List<String> tabs,all,floatingNames;final ValueChanged<String> onActivate;final void Function(String,String,String) onMove;final Widget child;
  @override State<_DockLeaf> createState()=>_DockLeafState();
}
class _DockLeafState extends State<_DockLeaf>{
  String? zone;
  String? zoneAt(Offset global){final box=context.findRenderObject();if(box is! RenderBox||!box.hasSize)return null;return dockDropZone(box.globalToLocal(global)-const Offset(2,2),Size(math.max(0.0,box.size.width-4),math.max(0.0,box.size.height-4)));}
  void preview(String? next){if(mounted&&zone!=next)setState(()=>zone=next);}
  @override Widget build(BuildContext context)=>DragTarget<String>(
    onWillAcceptWithDetails:(d)=>widget.all.contains(d.data)||widget.floatingNames.contains(d.data),
    onMove:(d)=>preview(widget.tabs.contains(d.data)?null:zoneAt(d.offset)),
    onLeave:(_)=>preview(null),
    onAcceptWithDetails:(d){
      final destination=zoneAt(d.offset);preview(null);
      if(widget.tabs.contains(d.data)){
        if(destination==null)widget.onFreeDrop?.call(d.data,d.offset);
        return;
      }
      if(destination!=null)widget.onMove(d.data,widget.name,destination);
      else widget.onFreeDrop?.call(d.data,d.offset);
    },
    builder:(ctx,candidates,rejected)=>LayoutBuilder(builder:(ctx,c)=>Stack(fit:StackFit.expand,children:[
      ExpressiveDockCard(name:widget.name,tabs:widget.tabs,onActivate:widget.onActivate,onDetach:widget.onDetach,onHide:widget.onHide,onDetachAt:widget.onFreeDrop==null?null:(point)=>widget.onFreeDrop!(widget.name,point),header:widget.header,child:widget.child),
      if(candidates.isNotEmpty&&zone!=null)Positioned.fromRect(rect:dockDropPreview(Offset.zero&Size(c.maxWidth,c.maxHeight),zone!),child:IgnorePointer(child:DockDropHighlight(zone:zone!))),
    ])),
  );
}
