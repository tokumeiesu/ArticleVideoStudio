from pathlib import Path
import json
import unittest
a=Path(__file__).resolve().parents[1]/'Flutter/assets/embedded_python'
ns={}
for n in ('avs_japanese_frontend343.py','aivmx_metadata278.py','mobile_aivis_frontend.py'):
    exec(compile((a/n).read_text(encoding='utf8'),str(a/n),'exec'),ns)
def ask(op,text):
    return json.loads(ns['dispatch'](json.dumps({'op':op,'text':text})))
class MobileDialogue(unittest.TestCase):
    def test_long_punctuation_and_empty_trailing_pause(self):
        source='こんにちは。'*35
        self.assertFalse(ask('jp_segments',source)['ok'])
        parts=ask('jp_long_segments',source)['recipe']['parts']
        self.assertEqual(len(parts),35)
        self.assertTrue(all(x=={'text':'こんにちは.','pause_ms':220} for x in parts[:-1]))
        self.assertEqual(parts[-1]['pause_ms'],0)
    def test_real_old_limits_are_applied_on_every_returned_clause(self):
        text='あ'*150+'？\r\nおはよう、またね。'
        result=ask('jp_long_segments',text)['recipe']['parts']
        self.assertEqual(''.join(x['text'].rstrip('?') for x in result[:3]),'あ'*150)
        self.assertEqual([x['pause_ms'] for x in result],[0,0,220,120,0])
        for part in result:
            self.assertTrue(ask('jp_segments',part['text'])['ok'])
    def test_unsupported_and_limits(self):
        for text in ('。あ','１．５円','あ\0い','あ。'*257,'あ'*12001):
            self.assertFalse(ask('jp_long_segments',text)['ok'])
if __name__=='__main__':
    unittest.main()

