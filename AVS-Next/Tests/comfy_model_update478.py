"""Offline actual filesystem/streaming and dependency wheel update regression."""
import hashlib,io,json,sys,tempfile,unittest
from pathlib import Path
from unittest.mock import patch
from comfy_auto_dependencies476 import Index,Response,ext,desktop,nt,torch
import comfy_models478 as models

class ModelUpdate(unittest.TestCase):
    def test_model_metadata_and_stream(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)/'models';data=b'fixture'*200000
            item={'name':'nested/model.safetensors','directory':'diffusion_models','url':'https://huggingface.co/org/repo/resolve/main/model.safetensors','sha256':hashlib.sha256(data).hexdigest(),'size':len(data)}
            manual={'name':'other.gguf','directory':'text_encoders'}
            workflow={'nodes':[{'properties':{'models':[item,manual]}},{'properties':{'models':[item]}}]}
            plan=models.dispatch({'op':'comfy_models_plan','workflow':workflow},root)
            self.assertEqual([m['state'] for m in plan['models']],['missing','manual'])
            normalized=models.declarations(workflow)
            q={'op':'comfy_models_acquire','workflow':workflow,'models':normalized,'approved':True}
            with self.assertRaises(ValueError):models.dispatch(dict(q,approved=False),root)
            # Inject stream at the transport boundary; never read the full file in downloader.
            real=models.download
            with patch.object(models,'download',side_effect=lambda root,i:real(root,i,lambda _:Response(data))):
                result=models.dispatch(q,root)
            self.assertEqual([m['state'] for m in result['models']],['verified','manual'])
            p=root/'diffusion_models/nested/model.safetensors';self.assertEqual(p.read_bytes(),data)
            self.assertEqual(models.status(root,normalized[0]),'verified')
            p.write_bytes(b'bad');self.assertEqual(models.status(root,normalized[0]),'conflict')
            self.assertEqual(models.download(root,normalized[0])['state'],'conflict');self.assertEqual(p.read_bytes(),b'bad')
    def test_partial_and_unverified(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)/'models';item=models.normalize({'directory':'vae','name':'x.sft','url':'https://huggingface.co/x','sha256':'0'*64})
            with self.assertRaisesRegex(ValueError,'SHA-256'):models.download(root,item,lambda _:Response(b'wrong'))
            self.assertFalse((root/'vae/x.sft').exists());self.assertFalse(list(root.rglob('*.part')))
            item['sha256']=None
            r=models.download(root,item,lambda _:Response(b'good'));self.assertEqual(r['state'],'downloaded_unverified');self.assertEqual(models.status(root,item),'present_unverified')
    def test_invalid_metadata(self):
        base={'directory':'vae','name':'a.sft','url':'https://huggingface.co/x'}
        for mod in ({'name':'../a'},{'directory':'../vae'},{'name':'CON.sft'},{'url':'http://huggingface.co/x'},{'url':'https://huggingface.co.evil.org/x'},{'url':'https://127.0.0.1/x'},{'url':'https://foo@huggingface.co/x'}):
            with self.assertRaises(ValueError):models.normalize(dict(base,**mod))
        with self.assertRaises(ValueError):models.declarations({'models':[base,dict(base,url='https://huggingface.co/y')]})
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)/'models';root.mkdir();(root/'vae').symlink_to(Path(tmp),target_is_directory=True)
            with self.assertRaises(ValueError):models.status(root,models.normalize(base))
    def test_update_resolves_new_versions_preserves_previous_on_failure(self):
        with tempfile.TemporaryDirectory() as tmp:
            base=Path(tmp);ix=Index(base);ix.add('avsnode478','1.0');desc={'packages':[{'name':'torch','version':torch.__version__}]};q={'descriptor':desc}
            with patch.object(nt,'record',return_value=desc),patch.object(desktop,'release',side_effect=ix.release),patch.object(desktop,'fetch',side_effect=lambda url,limit:ix.files[url]):
                def op(name,**kw):return desktop.torch_custom(dict(q,op='torch_wheels_'+name,**kw),base)
                old=op('plan',requirements='avsnode478>=1\n[extensions-auto]')['lock'];op('acquire',lock=old)
                self.assertTrue(op('update_plan')['unchanged478']);ix.add('avsnode478','2.0')
                updated=op('update_plan');new=updated['lock'];self.assertFalse(updated['unchanged478']);self.assertEqual(new['packages'][0]['version'],'2.0')
                with self.assertRaises(ValueError):op('acquire',lock=new,previous478={})
                self.assertEqual(op('verify')['lock'],old)
                with patch.object(desktop,'fetch',return_value=b'bad'):
                    with self.assertRaises(ValueError):op('acquire',lock=new,previous478=old)
                self.assertEqual(op('verify')['lock'],old);op('acquire',lock=new,previous478=old)
                self.assertEqual(op('verify')['lock'],new);self.assertTrue(op('update_plan')['unchanged478'])
if __name__=='__main__':unittest.main(verbosity=2)
