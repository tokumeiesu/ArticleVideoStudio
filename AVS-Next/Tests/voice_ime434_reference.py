"""Execute the actual voice catalog under a simulated Japanese Windows ANSI locale.
Fixtures are not real VOICEVOX weights; actual synthesis requires the installed runtime.
"""
from pathlib import Path
from unittest.mock import patch
import contextlib,io,json,runpy,tempfile,unittest,zipfile
ROOT=Path(__file__).resolve().parents[1]
ASSETS=ROOT/'Flutter/assets/environment'
PACK=runpy.run_path(str(ASSETS/'voice_pack433.py'))
READ_TEXT=Path.read_text

def ansi_read(self,encoding=None,errors=None):
    return READ_TEXT(self,encoding=encoding or 'cp932',errors=errors)

def vvm(path,style):
    with zipfile.ZipFile(path,'w') as z:
        z.writestr('metas.json',json.dumps([{'name':'四国めたん','styles':[{'name':'ノーマル','id':style,'type':'talk'}]}],ensure_ascii=False).encode('utf8'))

class VoiceLocale(unittest.TestCase):
    def test_catalog_cp932_and_read_only_base(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);target=root/'0.16.4';voice=target/'voicevox';voice.mkdir(parents=True)
            vvm(voice/'0.vvm',2);manifest=voice/'manifest.json'
            raw=json.dumps({'models':[{'file':'0.vvm','sha256':PACK['digest'](voice/'0.vvm'),'credit':'四国めたん・ずんだもん・日本語😀'}]},ensure_ascii=False).encode('utf8');manifest.write_bytes(raw)
            with self.assertRaises(UnicodeDecodeError):raw.decode('cp932')
            packs=root/'packs433';packs.mkdir();extra=packs/'1.vvm';vvm(extra,8)
            sha=PACK['PACKS'][1][0];receipt=extra.with_suffix('.ready');receipt.write_text(f'{sha}:{extra.stat().st_size}:{extra.stat().st_mtime_ns}',encoding='utf8')
            with patch.object(Path,'read_text',ansi_read):
                rows=PACK['entries'](root,target)
                self.assertEqual([row[3] for row in rows],[{2},{8}]);self.assertEqual(rows[0][2][0]['name'],'四国めたん')
                # Invalid optional pack does not disable the verified base.
                extra.write_bytes(b'broken zip');receipt.write_text(f'{sha}:{extra.stat().st_size}:{extra.stat().st_mtime_ns}',encoding='utf8')
                log=io.StringIO()
                with contextlib.redirect_stderr(log):rows=PACK['entries'](root,target)
                self.assertEqual(len(rows),1);self.assertIn('pack 1',log.getvalue())
                # Base corruption is not silently accepted.
                (voice/'0.vvm').write_bytes(b'bad')
                with self.assertRaises(zipfile.BadZipFile):PACK['entries'](root,target)
            self.assertEqual(manifest.read_bytes(),raw)
    def test_worker_utf8_and_guard_connections(self):
        for name in ('environment_voice_execution.dart','voice_pack433.dart'):
            self.assertIn("'-I','-X','utf8','-S'",(ROOT/'Flutter/lib'/name).read_text(encoding='utf8'))
        for name in ('main.dart','mesh_editor.dart','modeling_scene.dart','photocraft_smart_contents.dart','material_pool_dock.dart','midi_docks.dart'):
            self.assertIn('shortcutEventReservedForInput(', (ROOT/'Flutter/lib'/name).read_text(encoding='utf8'))
        self.assertNotIn('PhotoCraft — 画像編集',(ROOT/'Flutter/lib/dock_registry.dart').read_text(encoding='utf8'))
        self.assertNotIn('PhotoCraft 画像編集',(ROOT/'Flutter/lib/raster_docks.dart').read_text(encoding='utf8'))
if __name__=='__main__':unittest.main()
