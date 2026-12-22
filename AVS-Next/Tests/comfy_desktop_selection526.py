"""All-OS selection contract, desktop Manager combined and shared model paths.
Fixture wheels and local files only; not upstream inference certification.
"""
import importlib.util, io, json, os, tempfile, unittest, zipfile
from pathlib import Path
from unittest.mock import patch
spec=importlib.util.spec_from_file_location('desktop_fixture526',Path(__file__).with_name('comfy_manager_desktop525.py'))
f=importlib.util.module_from_spec(spec);spec.loader.exec_module(f)
import comfy_registry485 as r
import comfy_backend483 as b

class Selection(unittest.TestCase):
    def setUp(self):
        self.f=f.CombinedTests();self.f.setUp();self.addCleanup(self.f.doCleanups)
        self.base=self.f.base;self.root=self.f.root;self.req=self.f.req
        self.demo=r.candidates(self.base)[0]
        self.bad=self.add_bad('1.0.0')
    def add_bad(self,version):
        buf=io.BytesIO()
        with zipfile.ZipFile(buf,'w') as z:
            z.writestr('__init__.py','raise RuntimeError("disabled node executed")')
            z.writestr('requirements.txt','torch>=99\n')
        with patch.object(r,'fetch',side_effect=lambda url,host,limit,out:out.write(buf.getvalue())):
            return r.store_candidate488(r.pack_dir(r.root_dir(self.base),'broken'),dict(id='broken',version=version,url='https://cdn.comfy.org/bad.zip',requirements=[]),'cdn.comfy.org')
    def toggle(self,row,enabled):
        return r.dispatch(self.root,self.base,dict(op='comfy_registry_selection517',id=row['id'],version=row['version'],sha256=row['sha256'],enabled=enabled))
    def test_disabled_conflict_and_both_modes(self):
        with self.assertRaises(ValueError):self.f.stage()
        state=self.toggle(self.bad,False);self.assertEqual(state['disabled517'],['broken'])
        self.assertEqual(len(r.dispatch(self.root,self.base,{'op':'comfy_registry_list485'})['nodes']),2)
        for manager in (False,True):
            req=self.f.stage(manager);self.assertEqual(req['registry_nodes486'],[self.demo])
            _,runtime,names=r.launch_combined(self.root,self.base,req,self.f.scratch())
            self.assertEqual(names,['demo']);self.assertEqual([p.name for p in (runtime/'custom_nodes').iterdir()],['demo'])
        self.assertEqual(len(r.candidates(self.base)),2)
    def test_disabled_update_preserves_dependency_and_stale_toggle_rejected(self):
        self.toggle(self.bad,False);req=self.f.stage();new=self.add_bad('2.0.0')
        self.assertEqual(r.combined_status(self.root,self.base,self.req)['dependency_id'],req['dependency_id'])
        with self.assertRaises(ValueError):self.toggle(self.bad,True)
        self.toggle(new,True)
        self.assertIsNone(r.combined_status(self.root,self.base,self.req)['dependency_id'])
        with self.assertRaises(ValueError):r.launch_combined(self.root,self.base,req,self.f.scratch())
    def test_all_disabled_standalone_manager_and_workflow(self):
        self.toggle(self.bad,False);req=self.f.stage();self.toggle(self.demo,False)
        self.assertIsNone(r.combined_status(self.root,self.base,self.req)['dependency_id'])
        with self.assertRaisesRegex(ValueError,'no enabled'):self.f.stage()
        plan=r.dispatch(self.root,self.base,{'op':'comfy_registry_workflow_plan487','workflow':{'nodes':[{'type':'Foo','properties':{'cnr_id':'demo','ver':self.demo['version']}}]}})
        self.assertEqual(plan['packs'][0]['state'],'disabled')
        standalone=self.f.m.stage();self.assertNotEqual(standalone['dependency_id'],req['dependency_id'])
        self.assertEqual(r.disabled517(self.base),['broken','demo'])
    def test_standalone_rejected_when_nodes_enabled(self):
        self.toggle(self.bad,False);standalone=self.f.m.stage();scratch=self.f.scratch();nonce='c'*32
        (scratch/'avs-backend-heartbeat').write_text(nonce);cwd=Path.cwd()
        try:
            os.chdir(scratch)
            with patch.object(b.threading,'Thread'):
                with self.assertRaisesRegex(ValueError,'selection changed'):
                    b.launch(self.root,self.base,dict(self.req,approved=True,manager_approved489=True,dependency_id=standalone['dependency_id'],nonce=nonce))
        finally:os.chdir(cwd)

class SharedModels(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup);self.base=Path(self.tmp.name)/'private-python-v1';self.base.mkdir()
        self.scratch=self.base/'scratch';self.scratch.mkdir();self.root=self.base/'comfy-models-v1/models'
    def test_no_copy_no_size_limit_aliases_and_private_defaults(self):
        for name in ('checkpoints','clip','unet','custom_nodes','download_model_base','unknown'):
            (self.root/name).mkdir(parents=True)
        model=self.root/'checkpoints/large.safetensors'
        with model.open('wb') as f:f.truncate(9*1024**3)
        cfg=b.manager_model_config526(self.base,self.scratch);row=json.loads(cfg.read_text())['avs_shared_models']
        self.assertEqual(row,dict(is_default=False,base_path=str(self.root),checkpoints='checkpoints',text_encoders='clip',diffusion_models='unet'))
        self.assertEqual(model.stat().st_size,9*1024**3);self.assertEqual(list(self.scratch.iterdir()),[cfg])
        self.assertFalse((self.base/'manager-sessions490').exists())
    def test_empty_store(self):
        self.assertIsNone(b.manager_model_config526(self.base,self.scratch));self.assertTrue(self.root.is_dir());self.assertFalse(list(self.scratch.iterdir()))
    def test_link_and_special_refused(self):
        (self.root/'checkpoints').mkdir(parents=True);target=self.base/'outside';target.write_text('outside');link=self.root/'checkpoints/link.safetensors';link.symlink_to(target)
        with self.assertRaisesRegex(ValueError,'linked'):b.manager_model_config526(self.base,self.scratch)
        link.unlink()
        if hasattr(os,'mkfifo'):
            os.mkfifo(link)
            with self.assertRaisesRegex(ValueError,'special'):b.manager_model_config526(self.base,self.scratch)
        self.assertEqual(target.read_text(),'outside');self.assertFalse(list(self.scratch.iterdir()))

if __name__=='__main__':unittest.main()
