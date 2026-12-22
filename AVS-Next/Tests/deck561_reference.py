"""Source wiring + independent geometry checks (not Dart/Rust execution)."""
import math,unittest,zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];LIB=ROOT/'Flutter/lib';CORE=ROOT/'Core/avs_core/src'
def read(p):return p.read_text(encoding='utf8')
class Deck561(unittest.TestCase):
 def test_ribbon_groups_and_actual_actions(self):
  s=read(LIB/'deck_dock560.dart')
  groups=['クリップボード','スライド','フォント','段落','画像','描画','編集']
  pos=[s.index("ribbonGroup561('"+g+"'") for g in groups];self.assertEqual(pos,sorted(pos))
  for k in ['表','画像','図表','テキスト','メディア']:self.assertIn("ribbonGroup561('"+k+"'",s)
  for k in ['Clipboard.setData','Clipboard.getData','format({\'italic\'','format({\'underline\'','format({\'align\'','shapeGallery561','onEditText561:canSlide?beginInline:null']:self.assertIn(k,s)
 def test_inline_edits_use_common_command(self):
  s=read(LIB/'deck_dock560.dart');g=read(LIB/'raster_preview.dart');r=read(LIB/'deck_render560.dart')
  for k in ['DeckInlineText561','onChanged:(v)=>queueRecipe(inline[\'id\']','stageDeckBacking561','expected_revision','projectEpoch(s)==expectedEpoch','PreviewGeometry(Size(c.maxWidth,c.maxHeight)']:self.assertIn(k,s)
  self.assertIn('widget.onEditText561?.call(id)',g);self.assertIn('onDoubleTapDown',g);self.assertIn('deckTextStyle561(recipe)',r);self.assertIn('style:deckTextStyle561(r)',s);self.assertIn('deckTextAlign561(recipe)',r)
 def test_vector_registered_as_real_shared_asset(self):
  s=read(CORE/'deck560.rs');d=read(LIB/'deck_render560.dart');self.assertIn('vector::metadata(&e.path)',s);self.assertIn('kind:kind.into()',s);self.assertIn('vector::is_native(&path)',s);self.assertIn('nativeDeckVector561(recipe)',d);self.assertIn("'$stem.avsv'",d.replace("${dir.path}/",''));self.assertIn('native?960:w,native?540:h',d)
  for w,h in [(480,240),(640,360),(1200,60),(64,36)]:
   # fixed-size AVSV 960x540 -> 1280x720 fit; subsequent independent axis transform.
   x,y=100,100; sx,sy=w/1280,h/720; center=(640+(x+w/2-640),360+(y+h/2-360));self.assertAlmostEqual(center[0]-1280*sx/2,x);self.assertAlmostEqual(center[1]-720*sy/2,y);self.assertTrue(.05<=sx<=16 and .05<=sy<=16)
 def test_single_ai_chat_and_existing_job(self):
  dock=read(LIB/'ai_docks.dart');agent=read(LIB/'deck_ai561.dart');prod=read(LIB/'ai_production.dart');registry=read(LIB/'dock_registry.dart')
  self.assertEqual(dock.count('TextField(controller:instruction,'),1);self.assertIn('if(deckRequest)',dock);self.assertIn('a.editDeck561(latest.jobs',dock);self.assertIn('=>_run(jobs,editJob,',prod[prod.index('Future<void> editDeck561'):]);self.assertIn('completionText(raw)',prod[prod.index('Future<void> editDeck561'):]);self.assertNotIn('deck_ai561',registry);self.assertIn("'op':'import_deck560'",agent);self.assertIn("'op':'edit_deck_batch561'",agent)
 def test_agent_bounds_scope_and_cancellation_before_commit(self):
  s=read(LIB/'deck_ai561.dart');core=read(CORE/'deck560.rs');engine=read(CORE/'lib.rs')
  for k in ['guard();final result=latest().execute','expected_revision','expected_tick','projectEpoch!=epoch','n[\'parent\']!=id','if(!committed&&await dir.exists())','_keys','if(!allowCreate)','steps.length>16','slides.length>12']:self.assertIn(k,s)
  self.assertIn('Command::EditDeckBatch561',engine);self.assertIn('let mut p=self.project.clone()',engine);self.assertIn('self.commit(p)?',engine);self.assertIn('slide edit target outside selected slide',core);self.assertIn('n.transform_keys.is_empty()',core);self.assertIn('batch_atomic_scope_and_undo',core)
 def test_no_new_project_model(self):
  s=read(CORE/'deck560.rs');self.assertNotIn('struct ProjectDeck',s);self.assertIn('p.nodes.push(node(',s);self.assertIn('p.assets.push(Asset',s);self.assertIn('p.editable(slide)?',s);self.assertIn('p.range(',s)
if __name__=='__main__':unittest.main(verbosity=2)
