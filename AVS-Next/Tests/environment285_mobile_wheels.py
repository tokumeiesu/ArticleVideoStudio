"""Real legacy resolver and wheel archive checks, offline synthetic metadata.
No live PyPI download, mobile SDK or third-party code execution.
"""
import base64,hashlib,io,json,pathlib,sys,tempfile,unittest,zipfile
ROOT=pathlib.Path(__file__).resolve().parents[1];ASSETS=ROOT/'Flutter/assets/embedded_python'
VENDOR=tempfile.TemporaryDirectory();zipfile.ZipFile(ASSETS/'Packaging-E11c-25.0.zip').extractall(VENDOR.name)
sys.path[:0]=[VENDOR.name,str(ASSETS)]
G={};exec((ASSETS/'dependency_setup.py').read_text()+'\n'+(ASSETS/'mobile_wheels285.py').read_text(),G)

def wheel(name,requires='',extra=None):
    b=io.BytesIO();dist=name+'-1.0.dist-info/'
    with zipfile.ZipFile(b,'w') as z:
        for k,v in {name+'/__init__.py':'raise RuntimeError("must not execute")',dist+'METADATA':'Name: '+name+'\nVersion: 1.0\nRequires-Python: >=3.10\n'+requires,dist+'WHEEL':'Wheel-Version: 1.0\nRoot-Is-Purelib: true\nTag: py3-none-any\n',dist+'RECORD':'',**(extra or {})}.items():z.writestr(k,v)
    data=b.getvalue();f=name+'-1.0-py3-none-any.whl';h=hashlib.sha256(data).hexdigest();return dict(name=name,version='1.0',filename=f,sha256=h),data

def metadata(p,data,requires=None):
    f=dict(filename=p['filename'],size=len(data),yanked=False,packagetype='bdist_wheel',digests={'sha256':p['sha256']},url='https://files.pythonhosted.org/packages/test/'+p['filename'],requires_python='>=3.10')
    return dict(info=dict(name=p['name'],version=p['version'],requires_dist=requires or [],requires_python='>=3.10'),urls=[f],releases={'1.0':[f]})

class Mobile(unittest.TestCase):
 def setUp(self):
    self.tmp=tempfile.TemporaryDirectory();self.root=pathlib.Path(self.tmp.name)/'mobile-wheel-cache285';self.a,self.ad=wheel('avsfixturea','Requires-Dist: avsfixtureb>=1\n');self.b,self.bd=wheel('avsfixtureb');self.lock=dict(schema=1,target='mobile-py3',packages=[self.a,self.b]);self.am=metadata(self.a,self.ad,['avsfixtureb>=1']);self.bm=metadata(self.b,self.bd)
 def tearDown(self):self.tmp.cleanup()
 def call(self,op,**kwargs):return json.loads(G['dispatch'](json.dumps(dict(op=op,root=str(self.root),**kwargs))))
 def good(self,op,**kwargs):
    r=self.call(op,**kwargs);self.assertTrue(r['ok'],r);self.assertFalse(r['recipe']['executed']);return r['recipe']
 def stage(self,p,data):return self.good('stage',lock=self.lock,name=p['name'],data=base64.b64encode(data).decode())
 def test_resolve(self):
    cat={};rels={};meta={'avsfixturea':self.am,'avsfixtureb':self.bm}
    for i in range(5):
        r=self.good('resolve',requirements='avsfixturea==1.0',catalog=cat,releases=rels)
        if r['state']=='draft':break
        n,v=r['name'],r['version'];m=self.good('metadata',name=n,version=v,raw=json.dumps(meta[n]))
        if v is None:cat[n]=m['versions']
        else:rels[n+'=='+v]=m['release']
    self.assertEqual(r['lock'],self.lock)
 def test_stage_commit_verify_no_import(self):
    for p,d,m in [(self.a,self.ad,self.am),(self.b,self.bd,self.bm)]:
        self.assertFalse(self.good('cached',lock=self.lock,name=p['name'])['cached']);self.assertEqual(self.good('file',lock=self.lock,name=p['name'],raw=json.dumps(m))['size'],len(d));self.stage(p,d)
    self.assertTrue(self.good('commit',lock=self.lock)['validated']);self.assertEqual(self.good('verify')['lock'],self.lock);self.assertNotIn('avsfixturea',sys.modules);self.assertNotIn('avsfixtureb',sys.modules)
 def test_partial_does_not_publish(self):
    self.stage(self.a,self.ad);self.assertFalse(self.call('commit',lock=self.lock)['ok']);self.assertFalse((self.root/'lock.json').exists());self.assertTrue(self.good('cached',lock=self.lock,name=self.a['name'])['cached'])
 def test_corrupt_repair(self):
    self.stage(self.a,self.ad);self.stage(self.b,self.bd);self.good('commit',lock=self.lock);(self.root/(self.a['sha256']+'.whl')).write_bytes(b'bad');self.assertFalse(self.call('verify')['ok']);self.assertFalse(self.good('cached',lock=self.lock,name=self.a['name'])['cached']);self.stage(self.a,self.ad);self.good('commit',lock=self.lock);self.good('verify')
 def test_wrong_hash(self):self.assertFalse(self.call('stage',lock=self.lock,name=self.a['name'],data=base64.b64encode(self.bd).decode())['ok'])
 def test_native_archive_and_traversal(self):
    for filename in ('bad.so','../escape','evil.pth'):
        p,data=wheel('avsbad',extra={filename:'x'});lock=dict(schema=1,target='mobile-py3',packages=[p]);self.assertFalse(self.call('stage',lock=lock,name=p['name'],data=base64.b64encode(data).decode())['ok'])
 def test_unsafe_url_identity(self):
    self.am['urls'][0]['url']='https://evil.example/packages/'+self.a['filename'];self.assertFalse(self.call('file',lock=self.lock,name=self.a['name'],raw=json.dumps(self.am))['ok']);self.assertFalse(self.call('metadata',name='other',version='1.0',raw=json.dumps(self.am))['ok'])
 def test_reject_execution_and_native(self):
    self.assertFalse(self.call('import_check',lock=self.lock,name=self.a['name'],approved=True)['ok']);self.assertFalse(self.call('resolve',requirements='numpy',catalog={},releases={})['ok'])
 def test_link_refused(self):
    self.root.mkdir();dst=self.root/(self.a['sha256']+'.whl');target=pathlib.Path(self.tmp.name)/'outside';target.write_bytes(b'keep');dst.symlink_to(target);self.assertFalse(self.call('stage',lock=self.lock,name=self.a['name'],data=base64.b64encode(self.ad).decode())['ok']);self.assertEqual(target.read_bytes(),b'keep')
 def test_source_wiring(self):
    lib=ROOT/'Flutter/lib';s=(lib/'bundled_wheels.dart').read_text();self.assertIn('req.followRedirects=false',s);self.assertIn('setCancellation(wheelEnvironment,transfer.stop)',s);self.assertIn("'op':'commit'",s);self.assertIn('setupBundledWheels(context,defaultRequirements:',(lib/'environment_setup.dart').read_text());p=(lib/'environment_embedded_python.dart').read_text();self.assertIn("runExclusiveSetup('内蔵Python推論・実行'",p);self.assertIn('setCancellation(torchEnvironment,job.cancel)',p);self.assertIn('setCancellation(numpyEnvironment,job.cancel)',p)
if __name__=='__main__':unittest.main(verbosity=2)
