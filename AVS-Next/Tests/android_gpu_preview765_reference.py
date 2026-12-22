import unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class PreviewReuse(unittest.TestCase):
 def test_preview_reuses_context_but_not_identity_of_in_flight_inputs(self):
  s=(ROOT/'Adapters/Android/AvsGpuPreview381.cpp').read_text(encoding='utf8')
  self.assertIn('static thread_local Draw preview;',s)
  self.assertIn('if(contextConfig!=cfg)forgetContext();',s)
  self.assertIn('if(ctx==EGL_NO_CONTEXT){',s)
  self.assertIn('if(!program){',s)
  self.assertIn('preview.finish(!ok)',s)
  self.assertIn('if(!completed)glFinish()',s)
  self.assertIn('glFinish();completed=true;',s)
  self.assertLess(s.index('glDeleteTextures'),s.index('destroyImage(display,image)'))
  self.assertIn('if(window)ANativeWindow_release(window)',s)
  self.assertIn('if(resetContext)forgetContext()',s)
  self.assertIn('if(owner&&!buffer)return JNI_FALSE;Draw d;',s)
 def test_worker_keeps_gpu_owner_until_consumer_returns(self):
  s=(ROOT/'Adapters/Android/AvsGpuPreview381.kt').read_text(encoding='utf8')
  self.assertIn('Executors.newSingleThreadExecutor()',s)
  self.assertIn('finally{AvsGpuPreviewNative381.close(owner)}',s)
  self.assertIn('worker.shutdown()',s)
if __name__=='__main__':unittest.main()

