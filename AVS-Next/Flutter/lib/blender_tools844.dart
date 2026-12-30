import 'avs_language822.dart';
// AVS implementation. Embedded Blender Authors' original toolbar vectors are
// credited in Docs/Next-00.844-BlenderVectorMaterial.md; see accompanying GPL.
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

class BlenderVector844 {
  BlenderVector844._(this.vertices,this.width,this.height);
  final ui.Vertices vertices;
  final int width,height;
  factory BlenderVector844.parse(Uint8List data) {
    if(data.length<26||data[0]!=86||data[1]!=67||data[2]!=79||data[3]!=0||
       (data.length-8)%18!=0||data[4]==0||data[5]==0||data.length>100000){
      throw const FormatException('Invalid Blender VCO toolbar mesh');
    }
    final count=(data.length-8)~/6;
    final xy=Float32List(count*2), colors=Int32List(count);
    final w=data[4],h=data[5], rgba=8+count*2;
    for(var i=0;i<count;i++){
      xy[i*2]=data[8+i*2].toDouble();
      xy[i*2+1]=(h-data[9+i*2]).toDouble();
      final c=rgba+i*4;
      colors[i]=(data[c+3]<<24)|(data[c]<<16)|(data[c+1]<<8)|data[c+2];
    }
    return BlenderVector844._(ui.Vertices.raw(ui.VertexMode.triangles,xy,colors:colors),w,h);
  }
}
class _VectorPainter844 extends CustomPainter {
  const _VectorPainter844(this.m);
  final BlenderVector844 m;
  @override void paint(Canvas c,Size s){
    final scale=(s.width/m.width<s.height/m.height?s.width/m.width:s.height/m.height);
    c.save();
    c.translate((s.width-m.width*scale)/2,(s.height-m.height*scale)/2);
    c.scale(scale);
    c.drawVertices(m.vertices,BlendMode.dst,Paint());
    c.restore();
  }
  @override bool shouldRepaint(_VectorPainter844 old)=>old.m!=m;
}

class BlenderToolShelf844 extends StatelessWidget {
  const BlenderToolShelf844({super.key,required this.edit,required this.enabled,required this.selected,required this.actions,this.hidden=const {}});
  final bool edit,enabled;
  final String? selected;
  final Map<String,VoidCallback> actions; final Set<String> hidden;
  static final _mesh={for(final e in _vco844.entries)e.key:BlenderVector844.parse(base64Decode(e.value))};
  static const rows=[
    ('select','選択','generic.select',false),
    ('box','範囲選択 (B)','generic.select_box',false),
    ('cursor','3Dカーソル','cursor',false),
    ('move','移動 (G)','transform.translate',false),
    ('rotate','回転 (R)','transform.rotate',false),
    ('scale','拡縮 (S)','transform.resize',false),
    ('transform','変形ツール','transform',false),
    ('annotate','注釈','annotate',false),
    ('measure','計測','measure',false),
    ('add','プリミティブ追加','add',false),
    ('extrude','押し出し (E)','mesh.extrude_region_move',true),
    ('inset','面の差し込み (I)','mesh.inset',true),
    ('bevel','ベベル (Ctrl+B)','mesh.bevel',true),
    ('loop','ループカット (Ctrl+R)','mesh.loopcut_slide',true),
    ('knife','ナイフ (K)','mesh.knife_tool',true),
    ('edge_slide','辺スライド','edge_slide',true),
  ];
  @override Widget build(BuildContext context)=>Material(
    color:const Color(0xf12a2a2a),borderRadius:BorderRadius.circular(4),clipBehavior:Clip.hardEdge,
    child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
      for(final (id,label,asset,editOnly) in rows)if(!hidden.contains(id)&&(edit||!editOnly)&&(id!='box'||!actions.containsKey('selection_group'))&&(!const {'cursor','measure','transform','annotate','add','edge_slide'}.contains(id)||actions.containsKey(id)))...[
        if(id=='move'||id=='extrude')const SizedBox(width:46,child:Divider(height:4,indent:4,endIndent:4,color:Color(0xff505050))),
        SizedBox(width:46,height:44,child:GestureDetector(onLongPress:id=='select'?actions['selection_group']:null,
          onSecondaryTap:id=='select'?actions['selection_group']:null,child:IconButton(
          key:ValueKey('blender-shelf-$id'),
          tooltip:id=='select'&&actions.containsKey('selection_group')?avsMessage822(context,'gui.2fae803e59fa63cc'):avsText822(context,label),isSelected:selected==id||(id=='select'&&selected=='box'),onPressed:enabled?actions[id]:null,
          style:IconButton.styleFrom(shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(3)),padding:EdgeInsets.zero,
            backgroundColor:selected==id?const Color(0xff30587b):const Color(0x00000000),
            hoverColor:const Color(0xff464646),focusColor:const Color(0xff4b6c85)),
          icon:Opacity(opacity:enabled&&actions[id]!=null?1:.4,
            child:asset=='cursor'?const Icon(Icons.my_location,color:Colors.white70,size:24):const {'measure','transform','annotate','add','edge_slide'}.contains(asset)?
                Icon(switch(asset){'measure'=>Icons.straighten,'transform'=>Icons.control_camera,'annotate'=>Icons.draw_outlined,
                  'add'=>Icons.add_box_outlined,_=>Icons.swap_horiz},color:Colors.white70,size:24):CustomPaint(size:const Size.square(27),painter:_VectorPainter844(_mesh[asset]!))),
        ))),
      ],
    ])));
}

const _vco844=<String,String>{
  'generic.select':'VkNPAP//AACyiqOglYqgcKeGoIbCXddswnu9cKdovWiVTqM4sk6naKBSp1KFe3BshV2gaIpwimincKBop2igcKdwp4a9cKdwp2inaKBooFKgaKBwinCncKBwoGhBy1uKgYpBy0FxW4rl5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f8=',
  'generic.select_box':'VkNPAP//AABgL18sYicnuym4MbosUydQMFAnkiyPMJLYb9Nyz2/PhdOC2IXKz8zQztRa11jUXM/YxtPJz8Y1LzQsNyeF14TUh88weyx+J3vPRc8x2EWOJ6YnjjBgKGInXyxiJ3onYzBgL2InYzB6J3wofSx9LHwveid8L3oweid6MGMweicpuCy2L7gvuDG6KbgxujHPJ7sxz0bPRthGz0jQRthG2EjQSNdI0ErTSNdG2C/YMc8v2C3YMc8t2CvXMc8r1ynWMc8p1ijVMc8o1SjTMc8o0ye7Mc8sOC85MDswOzBQJzswUC9SLFMnOzBQJ1AsUyhSJ1AnOyg5LDgsODA7JzswkjCnJ5Iwpy+pLKonpyyqKKkwpyyqJ6cnpyeSMKcnkiiQLI8sjy+QMJLPb89a2G/PWtBY01fYWtNX11jPWtNX2FrYWthvz1rYb9dx03LTctBxz2/Yhdibz4XYm9ed057Pm9Oe0J3Ym9Oez5vPm8+F2JvPhdCE04LTgteE2IXO1MzXys/M18rYys/K2LPYys+z2LHXs8/Kz7PYs8+x16/Us8+v1LHQs89Z0FzPWNRcz3PPXNha11zPXNhzz3XQdtR21HXXc89113PYc89z2FzYc8/YxtbI08nTydDIz8bPxs+x2MbPsdCv067YsdOu16/PsdOu2LHYsdjGz7E1KDcnNCw3J08nNzA1LzcnNzBPJ1EoUixSLFEvTydRL04wTydOMDcwTyeF0IfPhNSHz5/Ph9iF14fPh9ifz6HQotSi1KHXn8+h15/Yn8+f2IfYn88oZCxjJ2YsYy9kMGYwZjB7J2Ywey99LH4sfih9J3sneydmMHssYzBmJ2bPMboxuie6Mbcvuie6J7cvtym3L7Ystym6J9EnzzHRJ9MozzHTKNUozzHVKNYpzzHWKdcrzzHXK9gszzHYLNhFzzHYRddHz0XXR9RJ0EfPRddH0EeoKKkspiepLKgvpieoL6YwpiemMI4wpieOMIwvjieML4ssjieLLIwojidnrIFrp2tnrGdSgWv/sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK///sCv//7Ar//+wK//l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f8=',
  'mesh.bevel':'VkNPAP//AADJWM9Xz16oN8lSyVjJmc9ez5+iNjAwqDBfxlKxZ8aTrc6jsckwfDY2NnyifKg3qHyigUWtMIFryqjGrMpjymfGa8rJWMlSz1eoN6gwyVLJmclYz16iNjY2MDCoMKg3ojZfxkqxUrGTraiAzqMwfDAwNjaifKI2qDeigY2tRa1rymfGqMZjyl/GZ8bl5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f91/6//df+v/3X/r//l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f91/6//df+v/3X/r//l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f91/6//df+v/3X/r//l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f91/6//df+v/3X/r//l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f8=',
  'mesh.extrude_region_move':'VkNPAP//AADJWM9Xz16oN8lSyVjJqM9ez66iNjAwqDBU5KnCzOStv8+xz+AwizY2Nouii6g3qIuojjC9MI7JWMlSz1eoN6gwyVLJqMlYz16iNjY2MDCoMKg3ojZU5DDCqcKtv62Qz7EwizAwNjaii6I2qDeojqi9ML3l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f91/6//df+v/3X/r/91/6//df+v/3X/r//l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f91/6//df+v/3X/r//l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f91/6//df+v/3X/r/91/6//df+v/3X/r//l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f91/6//df+v/3X/r/8=',
  'mesh.inset':'VkNPAP//AADJyczPxcnJWM9Xz16rO8lSyVirq8XJp6s7q1LJNKtZyVfPUsnFyZ/Pn8mrq8nEycnJyc/Lz8/JxM9ez8t8yV7PWcl8z5/Jn8/Jyc/PzM/JWMlSz1erO6s0yVKrq8nJxck7q1nJUslZyV7PV8/FyczPn8+rq6unycTJycnEz8vJxMlYz158yXzPXs98z3zJn8mkqFeFgYWkMFdTNDCoNIWBhVcwNFOBMKSkqDSoV4WkMIFTV1OoNKikhYEwNFNXU4Hl5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/8=',
  'mesh.knife_tool':'VkNPAP//AADJyczPxcnJWM9Xz16oN8lSyVioqMXJo6gwMDY2NqI4qFLJMKhZyVfPUsnFyZ/Pn8k4qEmiSaioqMnEycnJyc/Lz8/JxM9ez8uoo6KiqDeiNpswqDB5MDY2MDBrqKKio6h8yV7PWcnJyc/PzM/JWMlSz1eoN6gwyVKoqMnJxck2ojioMKgwqDAwNqI4qFnJUslZyV7PV8/FyczPn884qDaiSaKoqKijycTJycnEz8vJxMlYz16oo6ioo6ijqKKiqKOioqI2qDeoMKg3ojaiNps2mzB5MHk2NjZrqGuioqJ8yXzPXs+HM1ymVqOHM4w1XKaLxVqrXaaLxYjKWquFKJYvjz9+OH40hSh+NH4vhSh+L4ErhSiFKIonli+KJ48oli+PKJMrli+WL5c0jz+XNJY4jz+WOJM8jz+PP4pAfjiKQIU/fjiFP4E8fjh+OIUojz9VmmWgXrFOqk2lVZpNpU6gVZpOoFGcVZpVmlqZZaBamV6aZaBemmKcZaBloGalXrFmpWWqXrFlqmKuXrFesVqyTqpaslWxTqpVsVGuTqpOqlWaXrGJwJrHk9eC0YHMicCBzILHicCCx4XDicCJwI6/mseOv5PAmseTwJfDmseax5vMk9ebzJrRk9ea0ZfVk9eT147YgtGO2InXgtGJ14XVgtGC0YnAk9fl5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/91/6//df+v/3X/r/8=',
  'mesh.loopcut_slide':'VkNPAP//AADPz8nEz17JWM9Xz16oN8lSyVioqMXJo6gwMDY2NqI4qFLJMKheojioNqKoqMnEycmionyofKI2Nl0wXTaoo6KiqDdXz1nJfMlmMG+mZqiiNnowqDCmz6DJxclvpo/PZqjJycnEz8/JxMlYz17JWMlSz1eoN6gwyVKoqMnJxck2ojioMKgwqDAwNqI4qFnJUsleol6oOKioqKijycSioqOofKg2NjAwXTCoo6ioo6ijqKKiqKOioqI2qDd8yYLPV89Xz1LJWclmMG8wb6aiNno2ejCoMKg3ojbJyc/PxcnPz6bPxclvpprPj8/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f91/6//df+v/3X/r//l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f91/6//df+v/3X/r//l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f91/6//df+v/3X/r//l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f91/6//df+v/3X/r/8=',
  'transform.resize':'VkNPAP//AAA9wrm5wsKMPblGjEbCwrlGwj09jEa5PcI9wka5ubmMPcI9uUbCwrm5uUY9jEaMRrk4OICAOIA4OIA4gICvr5ienpiemIOJiYOemKePr6+vr4+nmJ6emJieg4mzs7P/s7Oz/7Ozs/+zs7P/s7Oz/7Ozs/+zs7P/s7Oz/7Ozs/+zs7P/s7Oz/7Ozs/+zs7P/s7Oz/7Ozs/+zs7P/s7Oz/7Ozs/+zs7P/s7Oz/7Ozs/+zs7P/s7Oz/7Ozs//l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f8=',
  'transform.rotate':'VkNPAP//AABigJ2Af51igH9inYCGO4AzhzOONIY7hzOTPo40ljadOZM+ljagQ505pDyqQKBDpDywRKVHqkCwT7BEtkm0VLZJu0+/VbRUu0+8X79Vw1vGYrxfw1vBbMZiyWnCcMlpy3FUS0lJT0RaR09EVUBbPFpHVUBiOV9DWzxpNmVAYjlyPGk2cTR4M3I8cTSAO3gzgDPdeMadr3iGO4A7gDOONI08hjuTPo08jjSdOZpAkz6gQ5pAnTmqQKVHoEOwRKtLpUewT6tLsES0VLBPtkm/VbhatFS8X7hav1XGYr9lvF/BbL9lxmLCcMFsyWlUS09PSUlaR1RLT0RbPF9DWkdiOWVAX0NpNmw+ZUByPGw+aTZ4M3k7cjyAO3k7eDN5xH/MeMxxy3nEeMxswXHLaclixmzBaclfvGLGW8NVv1+8W8NPu1q4Vb9PsE+7SbZLq0m2RLBAqkurRLBDoECqPKQ5nUOgPKQ+kzmdNpY9jzaWNI6rtLa2sLuluLC7qr+kw6W4qr+dxqC8pMOWyZq/ncaNw5bJjsuHzI3Djst/xIfMf8wihzliUId5xH/Ef8xxy3LDecRswXLDcctixmW/bMFfvGW/YsZVv1q4X7xPu1S0WrhPsFS0T7tLq0+wSbZAqkelS6tDoEelQKo5nUCaQ6A+k0CaOZ09jz6TNpartLCwtraluKu0sLukw6C8pbidxpq/oLyWyZPBmr+Nw5PBlsmHzIbEjcN/xIbEh8yzs7P/s7Oz/7Ozs/+zs7P/s7Oz/7Ozs//l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f8=',
  'transform.translate':'VkNPAP//AAC6Z91/upiahrJ5soaahpp5snlnRX8imEWGZXlNhk2GZXlleU1FmCKARWdleU2GTXlleWWGTYaYuoDdZ7p5moayebJ5moaahrLl5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f8=',
};
