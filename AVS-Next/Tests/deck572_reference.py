"""Master/data source wiring and independent reference checks, not Dart/Rust runtime tests."""
import unittest, re
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def src(p):return (ROOT/p).read_text(encoding='utf8')
class Deck572(unittest.TestCase):
 def test_master_view_and_shared_storage(self):
  ui=src('Flutter/lib/deck_master572.dart');dock=src('Flutter/lib/deck_dock560.dart');core=src('Core/avs_core/src/deck560.rs')
  for token in ['マスター配色','レイアウトのプレビュー','マスターを閉じる','deckLayoutObjects563','onChange({...master,\'palette572\':next},true)']:self.assertIn(token,ui)
  self.assertIn('DeckMasterView572(',dock);self.assertIn('changeMaster563(did,m,restyle:restyle)',dock);self.assertIn('invalid master palette',core);self.assertIn('metadata["palette572"]',core)
 def test_palette_reference_and_diagram_connection(self):
  palette=[0xff112233,0xffffffff,0xff123456,0xff234567,0xff345678,0xff456789,0xff56789a,0xff6789ab];self.assertTrue(all(0xff000000<=v<=0xffffffff for v in palette));accent=palette[2:];self.assertEqual([accent[i%6] for i in range(12)],accent*2)
  design=src('Flutter/lib/deck_design563.dart');render=src('Flutter/lib/deck_diagram564.dart');self.assertIn("'chartPalette572':p.sublist(2)",design);self.assertIn('validDeckPalette572',design);self.assertIn('deckDiagramColor572(recipe,index,accent.toARGB32())',render);self.assertIn('deckDiagramColor572(r,i,accent)',render)
 def test_ai_master_scope_and_atomic_command(self):
  ai=src('Flutter/lib/deck_ai561.dart');branch=ai.split("if(action=='master'){",1)[1].split("}else if(action=='fit')",1)[0];self.assertIn('all.length!=targets.length',branch);self.assertIn('!all.every((n)=>targetById.containsKey(n[\'id\']))',branch);self.assertIn('initial.transfers.editable',branch);self.assertIn('stageDeckBacking561',branch);self.assertIn("'op':'set_deck_master563'",branch);self.assertIn('guard();final result=latest().execute',ai)
 def test_layout_keeps_objects_and_rejects_keys(self):
  ai=src('Flutter/lib/deck_ai561.dart');branch=ai.split("case 'layout':{_keys(s",1)[1].split("case 'data':",1)[0];self.assertIn('steps.length!=1',branch);self.assertIn('transform_keys',branch);self.assertIn("'action':'add'",branch);self.assertIn("'action':'transform'",branch);self.assertIn("'action':'layout563'",branch);self.assertNotIn("'action':'delete'",branch)
 def test_data_patch_scope_and_input_validation(self):
  ai=src('Flutter/lib/deck_ai561.dart');self.assertIn('deckDataKeys572[recipe[\'kind\']]',ai);self.assertIn('_keys(patch,allowed)',ai);self.assertIn('カテゴリーと値の個数が一致しません',ai);self.assertIn('円グラフの値が不正',ai);self.assertIn('60*1024',ai);branch=ai.split("case 'data':",1)[1].split("case 'update':",1)[0];self.assertIn("n['parent']!=id",branch);self.assertIn('!updated.add(oid)',branch);self.assertIn('stageDeckBacking561',branch);self.assertIn("'action':'update'",branch)
 def test_common_chat_and_create_data(self):
  ai=src('Flutter/lib/deck_ai561.dart');chat=src('Flutter/lib/ai_docks.dart');self.assertEqual(chat.count('TextField(controller:instruction,'),1);self.assertIn('$deckExtraPrompt572',chat);self.assertIn('deckDataKeys572[raw[\'kind\']]',ai);self.assertIn("'table','chart','smartart'",ai)
if __name__=='__main__':unittest.main(verbosity=2)
