"""Live host session tests. No iOS/official model execution claim."""
import json, time, unittest, urllib.error
import comfy_ios_session521 as prior
MAIN,ASYNC=prior.MAIN,prior.ASYNC

SETUP='''import sys, types
release_log=Path(a.base_directory)/'release.jsonl'
def record(name):
 with release_log.open('a') as f:f.write(json.dumps([name,threading.current_thread().name])+"\\n")
class Executor:
 def reset(self):record('reset')
mm=types.ModuleType('comfy.model_management');mm.unload_all_models=lambda:record('unload');mm.soft_empty_cache=lambda:record('empty');sys.modules[mm.__name__]=mm
'''
def fixture(source):
    source=source.replace('class Queue:',SETUP+'\nclass Queue:')
    if 'async def prompt_worker_loop' in source:source=source.replace(' running=set();',' e=Executor();running=set();')
    else:source=source.replace('def prompt_worker(q,server):\n while True:', 'def prompt_worker(q,server):\n e=Executor()\n while True:')
    return source

class Park(unittest.TestCase):
    launch=prior.Live.launch;kill=prior.Live.kill;request=prior.Live.request;stop=prior.Live.stop
    def state(self,op=None):
        with self.request('/avs/session522',None if op is None else op.encode()) as r:return json.load(r)
    def until(self,state):
        for _ in range(100):
            row=self.state()
            if row['state']==state:return row
            if row['state']=='failed' and state!='failed':self.fail(row)
            time.sleep(.05)
        self.fail('timeout: '+str(row))
    def submit(self,name):
        with self.request('/prompt',json.dumps({'id':name}).encode()) as r:self.assertEqual(json.load(r)['prompt_id'],name)
    def logs(self):
        return [json.loads(x) for x in (self.p/'data/release.jsonl').read_text().splitlines()]
    def cycle(self,source):
        self.launch(fixture(source));self.submit('before');self.assertEqual(self.state('park')['state'],'parking')
        with self.assertRaises(urllib.error.HTTPError) as e:self.submit('rejected')
        self.assertEqual(e.exception.code,503);e.exception.close()
        self.assertTrue(self.until('parked')['release_attempted']);self.assertTrue((self.p/'data/output/before.png').is_file())
        self.assertEqual(self.logs(),[[x,'avs-comfy-ios521'] for x in ('unload','reset','empty')])
        self.assertEqual(self.state('resume')['state'],'resuming');self.until('active');self.submit('after');self.state('park');self.until('parked')
        self.assertTrue((self.p/'data/output/after.png').exists());self.assertEqual(len(self.logs()),6);self.assertFalse((self.p/'data/output/rejected.png').exists())
        self.stop();self.assertEqual(len(json.loads((self.p/'outputs511.json').read_text())['outputs']),2)
    def test_sync_repeat(self):self.cycle(MAIN)
    def test_async_repeat(self):self.cycle(ASYNC)
    def test_failed_release(self):
        self.launch(fixture(MAIN).replace("def reset(self):record('reset')","def reset(self):raise RuntimeError('fixture cache failure')"));self.state('park');self.assertIn('fixture cache failure',self.until('failed')['error'])
        self.assertEqual(self.logs(),[[x,'avs-comfy-ios521'] for x in ('unload','empty')])
        with self.assertRaises(urllib.error.HTTPError) as e:self.state('resume')
        self.assertEqual(e.exception.code,409);e.exception.close();self.stop()
    def test_unsupported_contract(self):
        self.launch(MAIN);self.state('park');self.assertIn('unsupported',self.until('failed')['error']);self.stop()
    def test_auth_and_invalid_operation(self):
        self.launch(fixture(MAIN))
        for body,auth,code in [(b'park',False,403),(b'xxxx',True,400),(b'parkx',True,400)]:
            with self.assertRaises(urllib.error.HTTPError) as e:self.request('/avs/session522',body,auth)
            self.assertEqual(e.exception.code,code);e.exception.close()
        self.assertEqual(self.state()['state'],'active');self.stop()
    def test_stop_during_drain(self):
        self.launch(fixture(MAIN));self.submit('finish');self.state('park');self.stop();self.assertTrue((self.p/'data/output/finish.png').is_file())

if __name__=='__main__':unittest.main(verbosity=2)
