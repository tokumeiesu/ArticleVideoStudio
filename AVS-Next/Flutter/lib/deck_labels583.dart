// Presentation labels only. Persisted identifiers and user content stay unchanged.
const deckLabels583=<String,String>{
 'Home':'ホーム','Insert':'挿入','Draw':'描画','Design':'デザイン','Transitions':'画面切り替え','Animations':'アニメーション','Slide Show':'スライドショー','Record':'記録','Review':'校閲','View':'表示',
 'DeckCraft':'標準','Harbor':'港','Ember':'暖色','Meadow':'草原','theme':'テーマ既定','sans-serif':'ゴシック体','serif':'明朝体','monospace':'等幅',
 'left':'左揃え','center':'中央揃え','right':'右揃え','justify':'両端揃え',
 'column':'縦棒','bar':'横棒','line':'折れ線','pie':'円','stackedColumn':'積み上げ縦棒','stackedBar':'積み上げ横棒','percentColumn':'100%積み上げ縦棒','percentBar':'100%積み上げ横棒','scatter':'散布図','combo':'複合',
 'process':'工程','list':'一覧','hierarchy':'階層','cycle':'循環',
 'Lines':'線','Basic Shapes':'基本図形','Block Arrows':'矢印','Flowchart':'フローチャート','Stars and Banners':'星とリボン','Callouts':'吹き出し',
};
String deckLabel583(String key)=>deckLabels583[key]??key;
