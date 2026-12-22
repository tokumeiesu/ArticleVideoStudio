"""Exercise the Android/iOS reader with large inline speaker metadata."""
import hashlib
import runpy
import tempfile
import unittest
from pathlib import Path

OLD=runpy.run_path(str(Path(__file__).with_name('environment278_aivis_bert.py')))
meta=OLD['meta']
field=OLD['field']


class MobileModel(unittest.TestCase):
    def read(self,data):
        with tempfile.TemporaryDirectory() as tmp:
            path=Path(tmp)/'model.aivmx'
            path.write_bytes(data)
            return meta.inspect_aivmx278(str(path))

    def sized(self,n):
        import json
        from io import BytesIO
        data=OLD['fixture']()
        stream=BytesIO(data)
        for key,wire,start,stop in meta._fields(stream,len(data)):
            if key!=14:
                yield field(key,data[start:stop])
                continue
            fields=[data[a:b] for _,_,a,b in meta._fields(stream,stop)]
            if fields[0]==b'aivm_manifest':
                manifest=json.loads(fields[1])
                manifest['speakers'][0]['icon']='A'*n
                fields[1]=json.dumps(manifest).encode()
            yield field(14,field(1,fields[0])+field(2,fields[1]))

    def test_6mb_speaker_variant(self):
        payload=b''.join(self.sized(6*1024*1024))
        parsed=self.read(payload)
        self.assertEqual(parsed['sha256'],hashlib.sha256(payload).hexdigest())
        self.assertEqual(parsed['style'],[.125]*256)
        self.assertNotIn('speakers',parsed)

    def test_aggregate_cap_and_generic_cap(self):
        with self.assertRaisesRegex(ValueError,'metadata limit'):
            self.read(b''.join(self.sized(8*1024*1024)))
        with self.assertRaisesRegex(ValueError,'metadata limit'):
            self.read(OLD['fixture']()+field(14,field(1,b'optional')+field(2,b'A'*(5*1024*1024))))
        with self.assertRaisesRegex(ValueError,'metadata limit'):
            self.read(b''.join(self.sized(6*1024*1024))+field(14,field(1,b'optional')+field(2,b'A'*(2*1024*1024))))

    def test_value_before_key_and_duplicate_unknown(self):
        optional=field(14,field(2,b'ignored')+field(1,b'optional'))
        data=OLD['fixture']()
        self.assertTrue(self.read(data+optional)['metadata_only'])
        with self.assertRaisesRegex(ValueError,'duplicate metadata'):
            self.read(data+optional+optional)


if __name__=='__main__':
    unittest.main(verbosity=2)