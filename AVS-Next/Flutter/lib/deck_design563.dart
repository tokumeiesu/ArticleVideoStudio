import 'core.dart';

// Design presets use the original DeckCraft palette names/colours. The master
// is metadata on the ordinary deck folder; every visible object stays a clip.
const deckThemes563=<String,List<int>>{
 'DeckCraft':[0xff000000,0xffffffff,0xff2e6fd8,0xfff26b1d,0xff2ea36f,0xff8a5cd8,0xffd83f6b,0xffe3b21c],
 'Harbor':[0xff0b1f2a,0xffffffff,0xff1b7fa6,0xff36b3a8,0xfff2c14e,0xfff78154,0xff5d576b,0xff8aa29e],
 'Ember':[0xff1a1a1a,0xfffffcf7,0xffd9480f,0xfff59f00,0xffa61e4d,0xff5c940d,0xff1971c2,0xff862e9c],
 'Meadow':[0xff14281d,0xffffffff,0xff4c9a2a,0xffa4c639,0xff2f6f4e,0xffe9b44c,0xff9b2915,0xff50a2a7],
};
const deckLayouts563={'blank':'空白','title':'タイトル','title_content':'タイトルと本文','two_content':'2つの本文','section':'セクション見出し'};
const deckFonts563=['theme','sans-serif','serif','monospace'];
Json deckMaster563(Json? node){final raw=node?['legacy'];final master=raw is Map&&raw['deck560'] is Map?raw['deck560']['master563']:null;final m=master is Map?master:const {};return {'theme':deckThemes563.containsKey(m['theme'])?m['theme']:'DeckCraft','variant':m['variant'] is int&&(m['variant'] as int)>=0&&(m['variant'] as int)<4?m['variant']:0,'layout':deckLayouts563.containsKey(m['layout'])?m['layout']:'blank','font':deckFonts563.contains(m['font'])?m['font']:'theme',if(validDeckPalette572(m['palette572']))'palette572':List<int>.from(m['palette572'] as List)};}
bool validDeckPalette572(Object? v)=>v is List&&v.length==8&&v.every((c)=>c is int&&c>=0xff000000&&c<=0xffffffff);
List<int> deckPalette563(Json master){if(validDeckPalette572(master['palette572']))return List<int>.from(master['palette572'] as List);final p=deckThemes563[master['theme']]??deckThemes563['DeckCraft']!;final v=master['variant'];final shift=v==1?1:v==2?3:0;return [v==3?p[1]:p[0],v==3?p[0]:p[1],for(var i=0;i<6;i++)p[2+(i+shift)%6]];}
String deckFont563(Json master,bool title){final f=master['font'];if(f is String&&f!='theme'&&deckFonts563.contains(f))return f;return switch(master['theme']){'Harbor'||'Meadow'=>title?'Merriweather':'Open Sans','Ember'=>title?'Montserrat':'Lato',_=>'Inter'};}
Json deckThemeRecipe563(Json r,Json master){final p=deckPalette563(master);return switch(r['kind']){'background'=>{...r,'fill':p[1]},'text'=>{...r,'textColor':p[0],'fontFamily':deckFont563(master,r['placeholder563']=='title')},'shape'=>{...r,'fill':p[2]},'chart'||'smartart'=>{...r,'chartAccent563':p[2],'chartPalette572':p.sublist(2)},'table'=>{...r,'tableHeader564':0xff000000 | ((((p[2]>>16)&255)+3*255)~/4<<16) | ((((p[2]>>8)&255)+3*255)~/4<<8) | (((p[2]&255)+3*255)~/4)},_=>r};}
List<Json> deckLayoutObjects563(String layout,Json master){
 Json text(String role,String value,double x,double y,double w,double h,double size,{String align='left'})=>deckThemeRecipe563({'kind':'text','name':role=='title'?'タイトル':role=='subtitle'?'サブタイトル':role=='body2'?'本文 2':'本文','placeholder563':role,'text':value,'x':x,'y':y,'w':w,'h':h,'fontSize':size,'bold':role=='title','align':align,'fill':0},master);
 return switch(layout){
 'title'=>[text('title','タイトル',100,210,1080,115,56,align:'center'),text('subtitle','サブタイトル',160,355,960,140,32,align:'center')],
 'title_content'=>[text('title','タイトル',72,44,1136,110,48),text('body','本文',72,185,1136,460,32)],
 'two_content'=>[text('title','タイトル',72,44,1136,110,48),text('body','本文',72,185,544,460,32),text('body2','本文 2',664,185,544,460,32)],
 'section'=>[text('title','セクションタイトル',100,250,1080,150,56),text('subtitle','サブタイトル',100,425,1080,130,30)],
 _=>[],};
}
Json deckNewSlide563(int duration,String name,Json master)=>{'name':name,'duration':duration,'layout563':master['layout'],'notes':'','elements':[deckThemeRecipe563({'name':'背景','kind':'background','x':0.0,'y':0.0,'w':1280.0,'h':720.0},master),...deckLayoutObjects563(master['layout'] as String,master)]};
