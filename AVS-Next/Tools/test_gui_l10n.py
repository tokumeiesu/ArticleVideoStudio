import json, tempfile, unittest
from pathlib import Path
from gui_l10n import generate,write
class CatalogTest(unittest.TestCase):
 def setUp(self):
  self.tmp=tempfile.TemporaryDirectory(); self.root=Path(self.tmp.name)
  (self.root/'lib').mkdir();self.l=self.root/'l10n';self.l.mkdir()
  write(self.l/'locales.json',{'ja':'日本語','en':'English'})
  write(self.l/'ja.json',{'number':'{count}件','hello':'こんにちは'})
  write(self.l/'en.json',{'number':'{count} items','hello':'Hello'})
  write(self.l/'legacy_aliases.json',{'こんにちは':'hello'})
 def tearDown(self):self.tmp.cleanup()
 def test_add_language_only_with_data(self):
  write(self.l/'locales.json',{'ja':'日本語','en':'English','fr':'Français'})
  write(self.l/'fr.json',{'number':'{count} éléments','hello':'Bonjour'})
  self.assertIn('fr',generate(self.root,strict=True)['locales'])
  self.assertIn('Bonjour',(self.root/'lib/avs_gui_l10n.g.dart').read_text(encoding='utf8'))
  generate(self.root,check=True,strict=True)
 def test_script_subtag_locale(self):
  write(self.l/'locales.json',{'ja':'日本語','en':'English','zh':'简体中文','zh-Hant':'繁體中文'})
  write(self.l/'zh.json',{'number':'{count} 项','hello':'你好'})
  write(self.l/'zh-Hant.json',{'number':'{count} 項','hello':'您好'})
  res=generate(self.root,strict=True)
  self.assertIn('zh-Hant',res['locales'])
  self.assertIn('您好',(self.root/'lib/avs_gui_l10n.g.dart').read_text(encoding='utf8'))
  generate(self.root,check=True,strict=True)
 def test_missing_strict(self):
  write(self.l/'en.json',{'hello':'Hello'})
  with self.assertRaisesRegex(ValueError,'missing'):generate(self.root,strict=True)
 def test_invalid_placeholder(self):
  write(self.l/'en.json',{'number':'{n} items','hello':'Hello'})
  with self.assertRaisesRegex(ValueError,'incompatible placeholders'):generate(self.root)
 def test_extra_key(self):
  write(self.l/'en.json',{'hello':'Hello','number':'{count} items','typo':'typographical error'})
  with self.assertRaisesRegex(ValueError,'unknown keys'):generate(self.root)
 def test_stale_generated_output(self):
  generate(self.root);write(self.l/'en.json',{'hello':'Hi','number':'{count} items'})
  with self.assertRaisesRegex(ValueError,'out of date'):generate(self.root,check=True)
 def test_invalid_alias(self):
  write(self.l/'legacy_aliases.json',{'missing':'typo'})
  with self.assertRaisesRegex(ValueError,'legacy alias'):generate(self.root)
if __name__=='__main__':unittest.main()

