"""Real HTTP integration with a fixture, not actual ComfyUI inference."""
import json, subprocess, sys, tempfile, time, unittest, urllib.request, urllib.error
from pathlib import Path
import comfy_session508 as fixture
import comfy_backend507 as backend


def item(name,folder='',kind='output'):
    return dict(filename=name,subfolder=folder,type=kind)


def job(*items,success=True,completed=True):
    return dict(status=dict(status_str='success' if success else 'error',completed=completed),outputs={'7':{'images':list(items)}})


class CatalogFiles(unittest.TestCase):
    def setUp(self):
        t=tempfile.TemporaryDirectory();self.addCleanup(t.cleanup);self.root=Path(t.name).resolve()/'output';self.root.mkdir()
    def put(self,path,data=b'fixture'):
        p=self.root/path;p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(data);return p
    def test_completed_outputs_only(self):
        for f in ('ok.png','bad.png','pending.png','preview.png','input.png','weights.safetensors'):self.put(f)
        history={'success':job(item('ok.png'),item('preview.png',kind='temp'),item('input.png',kind='input'),item('weights.safetensors')),'failed':job(item('bad.png'),success=False),'pending':job(item('pending.png'),completed=False)}
        rows,limited=backend.output_rows510(history,self.root)
        self.assertEqual(rows,[dict(prompt_id='success',node_id='7',path='ok.png',size=7)]);self.assertFalse(limited)
    def test_nested_unicode_media_and_dedup(self):
        self.put('音声/生成.wav');self.put('動画.mp4')
        rows,_=backend.output_rows510({'old':job(item('動画.mp4')),'new':job(item('生成.wav','音声'),item('動画.mp4'))},self.root)
        self.assertEqual([r['path'] for r in rows],['音声/生成.wav','動画.mp4']);self.assertEqual(rows[-1]['prompt_id'],'new')
    def test_paths_links_and_special_rejected(self):
        outside=self.root.parent/'secret.png';outside.write_bytes(b'secret')
        (self.root/'link.png').symlink_to(outside);(self.root/'linked').symlink_to(self.root.parent,target_is_directory=True)
        (self.root/'folder.png').mkdir();self.put('empty.png',b'');self.put('valid.png')
        rows,_=backend.output_rows510({'a':job(item('../secret.png'),item('secret.png','..'),item('secret.png','linked'),item('link.png'),item('folder.png'),item('empty.png'),item('secret.png','/'),item('bad\\name.png'),item('valid.png'))},self.root)
        self.assertEqual([r['path'] for r in rows],['valid.png'])
    def test_large_file_metadata_only(self):
        p=self.root/'video.mp4'
        with p.open('wb') as f:f.truncate(10*1024**3)
        rows,_=backend.output_rows510({'a':job(item(p.name))},self.root);self.assertEqual(rows[0]['size'],10*1024**3)
    def test_invalid_history_and_linked_root(self):
        with self.assertRaises(ValueError):backend.output_rows510([],self.root)
        link=self.root.parent/'alias';link.symlink_to(self.root,target_is_directory=True)
        with self.assertRaises(ValueError):backend.output_rows510({},link)
    def test_display_limit(self):
        names=[f'{i}.png' for i in range(501)]
        for n in names:self.put(n)
        rows,limited=backend.output_rows510({'job':job(*(item(n) for n in names))},self.root)
        self.assertEqual(len(rows),500);self.assertTrue(limited)


class CatalogHttp(unittest.TestCase):
    def setUp(self):
        t=tempfile.TemporaryDirectory();self.addCleanup(t.cleanup);self.p=Path(t.name).resolve();self.nonce='a'*32
        for d in ('upstream','frontend','data/output'):(self.p/d).mkdir(parents=True)
        # Real PNG written by a test fixture, with history from actual HTTP POST.
        main=fixture.MAIN.replace('import asyncio,argparse','import asyncio,argparse,json,base64\nfrom pathlib import Path')
        main=main.replace("async def prompt(r):queue.append(await r.json());return web.json_response({'prompt_id':'fixture'})", "async def prompt(r):\n  queue.append(await r.json());(Path(a.base_directory)/'output/result.png').write_bytes(base64.b64decode('iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAFklEQVR4nGP878DAwMDAxMDAwMDAAAAQHQFD4yvtCwAAAABJRU5ErkJggg=='));return web.json_response({'prompt_id':'fixture'})")
        main=main.replace("async def history(r):return web.json_response({'fixture':queue})", "async def history(r):\n  assert r.query.get('max_items')=='100';return web.json_response({'fixture':{'status':{'completed':True,'status_str':'success'},'outputs':{'7':{'images':[{'filename':'result.png','subfolder':'','type':'output'}]}}}} if queue else {})\n async def q(r):return web.json_response({'queue_running':[], 'queue_pending':[]})")
        main=main.replace("app.router.add_get('/history',history)","app.router.add_get('/history',history);app.router.add_get('/queue',q)")
        (self.p/'upstream/main.py').write_text(main)
        req=dict(op='mobile_backend_session508',nonce=self.nonce,commit='b'*40,source_sha256='c'*64,wheel_sha256='d'*64,pure_id=None)
        code='''import sys,json;from pathlib import Path
sys.path[:0]=json.loads(sys.argv[1]);import comfy_backend507 as b;p=Path(sys.argv[2]);b.run_server507(p,json.loads(sys.argv[3]),p/'upstream',p/'frontend',p/'data')'''
        self.proc=subprocess.Popen([sys.executable,'-B','-c',code,json.dumps(sys.path[:2]),str(self.p),json.dumps(req)],stdout=subprocess.DEVNULL,stderr=subprocess.PIPE);self.addCleanup(self.stop)
        for _ in range(200):
            if (self.p/'result.json').exists():break
            if self.proc.poll() is not None:self.fail(self.proc.stderr.read().decode())
            time.sleep(.05)
        result=json.loads((self.p/'result.json').read_text());self.assertTrue(result['official_backend'],result);self.url='http://127.0.0.1:'+str(result['port'])
        self.opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
    def stop(self):
        if self.proc.poll() is None:self.proc.terminate();self.proc.wait(timeout=10)
        self.proc.stderr.close()
    def get(self,path,auth=True,data=None):
        headers={'X-AVS-Session':self.nonce} if auth else {}
        if data is not None:headers['Content-Type']='application/json'
        with self.opener.open(urllib.request.Request(self.url+path,headers=headers,data=data),timeout=15) as r:return json.load(r)
    def test_completed_prompt_catalog(self):
        self.assertEqual(self.get('/avs/outputs510')['outputs'],[])
        self.assertEqual(self.get('/prompt',data=b'{"prompt":{}}')['prompt_id'],'fixture')
        result=self.get('/avs/outputs510');row=result['outputs'][0];p=self.p/'data/output/result.png'
        self.assertEqual((result['running'],result['pending']),(0,0));self.assertEqual(row['path'],'result.png');self.assertEqual(row['size'],p.stat().st_size);self.assertEqual(p.read_bytes()[:8],b'\x89PNG\r\n\x1a\n')
        p.unlink();self.assertEqual(self.get('/avs/outputs510')['outputs'],[])
    def test_requires_auth_and_read_only(self):
        for auth,data,code in [(False,None,403),(True,b'{}',405)]:
            with self.assertRaises(urllib.error.HTTPError) as e:self.get('/avs/outputs510',auth,data)
            self.assertEqual(e.exception.code,code);e.exception.close()

if __name__=='__main__':unittest.main()
