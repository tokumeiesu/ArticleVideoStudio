"""Narrow source regression for the missing :null in MediaAnalysisDock.
Not a Dart parser or a replacement for Manager's real flutter analyze gate.
"""
from pathlib import Path
import unittest
ROOT=Path(__file__).resolve().parents[1]
SOURCE=ROOT/'Flutter/lib/generation_docks.dart'

def transcription_callback(source):
    dock=source.split('class _MediaAnalysisDockState',1)[1]
    start='FilledButton.tonal(onPressed:enabled&&s.writable&&asset!=null&&whisperAvailable?()async{'
    end=",child:const Text('文字起こし付きで解析'))"
    assert dock.count(start)==1 and dock.count(end)==1
    body=dock.split(start,1)[1].split(end,1)[0]
    assert body.rstrip().endswith('}:null'), 'transcription conditional callback missing false/null branch'
    return body

class CallbackRegression(unittest.TestCase):
    def test_callback_has_null_branch(self):
        transcription_callback(SOURCE.read_text(encoding='utf-8'))
    def test_original_regression_is_rejected(self):
        source=SOURCE.read_text(encoding='utf-8')
        fixed="}:null,child:const Text('文字起こし付きで解析'))"
        self.assertEqual(source.count(fixed),1)
        with self.assertRaisesRegex(AssertionError,'missing false/null branch'):
            transcription_callback(source.replace(fixed,"},child:const Text('文字起こし付きで解析'))"))
    def test_existing_setup_and_stale_selection_checks_remain(self):
        body=transcription_callback(SOURCE.read_text(encoding='utf-8'))
        for text in ('whisperModelPresent()', 'setupWhisperModel(context)', 'if(!context.mounted)return', 'latest.selectedAssetId!=id', "latest.snapshot['revision']!=revision", 'latest.ai!=a', 'a.busy', '!latest.writable', 'await a.analyzeMedia(latest.jobs,asset,revision,transcribe:true)'):
            self.assertIn(text,body)
if __name__=='__main__':unittest.main()
