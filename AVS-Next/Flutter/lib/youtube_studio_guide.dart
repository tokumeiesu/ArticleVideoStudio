import 'avs_language822.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Vector port of Foundation StudioLiveKeyPanelFix18 (640x384).
/// The original drawing coordinates, labels and annotation arrows are retained.
class YouTubeStudioGuide extends StatelessWidget {
  const YouTubeStudioGuide({super.key});
  @override Widget build(BuildContext context)=>Semantics(
    image:true,label:avsMessage822(context,'gui.cc110e5eb953f979'),
    child:ClipRRect(borderRadius:BorderRadius.circular(10),child:const AspectRatio(aspectRatio:640/384,child:CustomPaint(painter:YouTubeStudioGuidePainter()))));
}
class YouTubeStudioGuidePainter extends CustomPainter {
  const YouTubeStudioGuidePainter();
  @override void paint(Canvas canvas,Size size){
    canvas.save();canvas.scale(size.width/640,size.height/384);canvas.clipRect(const Rect.fromLTWH(0,0,640,384));
    Color color(String hex)=>Color(int.parse(hex.substring(1),radix:16)|0xff000000);
    canvas.drawColor(color('#101010'),BlendMode.src);
    void rect(double x,double y,double w,double h,String fill,[String stroke='#333333',double radius=5,double thickness=1]){
      final r=RRect.fromRectAndRadius(Rect.fromLTWH(x,y,w,h),Radius.circular(radius));
      canvas.drawRRect(r,Paint()..color=color(fill));
      canvas.drawRRect(r,Paint()..color=color(stroke)..style=PaintingStyle.stroke..strokeWidth=thickness);
    }
    void text(double x,double y,String value,[double size=15,String ink='#E6E6E6',bool bold=false]){
      final t=TextPainter(text:TextSpan(text:value,style:TextStyle(fontSize:size,color:color(ink),fontWeight:bold?FontWeight.w600:FontWeight.normal)),textDirection:TextDirection.ltr,maxLines:1)..layout();
      t.paint(canvas,Offset(x,y));t.dispose();
    }
    void arrow(double x,double y,double tx,double ty){
      final p=Paint()..color=color('#FFB74D')..strokeWidth=3;
      canvas.drawLine(Offset(x,y),Offset(tx,ty),p);
      final angle=math.atan2(y-ty,x-tx);
      for(final d in [-.55,.55]){canvas.drawLine(Offset(tx,ty),Offset(tx+12*math.cos(angle+d),ty+12*math.sin(angle+d)),p);}
    }
    rect(0, 0, 640, 26, '#171717', '#171717', 0);
    text(12, 3, '≡', 17);
    rect(34, 6, 21, 14, '#FF3030', '#FF3030', 4);
    text(38, 4, '▶', 11, '#FFFFFF');
    text(60, 3, 'Studio', 17, '#FFFFFF', true);
    rect(0, 27, 29, 357, '#171717', '#171717', 0);
    text(8, 45, '◉', 16);
    text(8, 76, '▣', 16);
    text(8, 108, '▤', 16);
    rect(49, 36, 300, 164, '#101010');
    rect(56, 44, 57, 18, '#242424', '#242424', 4);
    text(60, 45, 'データなし', 11);
    rect(225, 44, 87, 18, '#242424', '#242424', 4);
    text(231, 46, 'キー：Default…', 10);
    rect(316, 44, 14, 18, '#242424', '#242424', 6);
    text(317, 44, '⟳', 13);
    rect(333, 43, 15, 20, '#242424', '#FFB74D', 4, 2);
    rect(337, 48, 6, 8, '#242424', '#FFFFFF', 1);
    rect(340, 46, 5, 8, '#242424', '#FFFFFF', 1);
    text(88, 112, 'エンコーダーを接続してください', 13, '#FFFFFF', true);
    rect(355, 36, 95, 164, '#101010');
    text(363, 45, '縦型キャンバス', 10);
    rect(470, 36, 162, 339, '#101010');
    text(482, 45, 'トップチャット', 13);
    rect(478, 322, 145, 27, '#252525', '#252525');
    text(484, 328, 'チャット…', 11);
    rect(39, 207, 420, 23, '#171717');
    text(49, 211, '動画の送信を開始します', 12);
    rect(39, 238, 420, 137, '#111111');
    text(51, 245, 'ライブ配信の設定', 13, '#FFFFFF', true);
    text(189, 246, 'アナリティクス', 11, '#A0A0A0');
    rect(51, 269, 171, 95, '#141414', '#242424');
    text(58, 276, 'ストリーム URL', 12);
    text(58, 294, 'rtmp://…', 11);
    rect(174, 291, 39, 17, '#272727');
    text(179, 293, 'コピー', 10);
    text(58, 324, 'バックアップ URL', 10, '#A0A0A0');
    text(58, 338, 'rtmp://…', 11);
    rect(236, 269, 211, 95, '#272727', '#272727', 5);
    text(245, 276, 'タイトル', 11, '#B9B9B9');
    text(245, 291, '配信タイトル', 13);
    text(245, 316, 'カテゴリ　ゲーム', 11);
    text(245, 339, '公開範囲', 11);
    rect(410, 276, 29, 20, '#484848', '#FFB74D', 7, 2);
    text(414, 278, '編集', 12, '#FFFFFF', true);
    rect(477, 74, 147, 43, '#322615', '#FFB74D', 6, 2);
    text(485, 74, '② コピー', 22, '#FFCB80', true);
    text(485, 99, 'キー横のアイコン', 12, '#FFCB80');
    arrow(477, 95, 349, 53);
    rect(477, 266, 147, 43, '#322615', '#FFB74D', 6, 2);
    text(485, 266, '① 編集', 22, '#FFCB80', true);
    text(485, 291, '配信情報カード', 12, '#FFCB80');
    arrow(477, 288, 440, 286);
    canvas.restore();
  }
  @override bool shouldRepaint(covariant YouTubeStudioGuidePainter oldDelegate)=>false;
}
