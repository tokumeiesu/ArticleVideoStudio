"""Compile both shipped CPython bridges and execute the unchanged legacy JP-Extra frontend.
AudioQuery fixture uses the real voice bridge but not the official CORE. Network/Dart not exercised.
"""
import json,os,shlex,subprocess,sys,tempfile,unittest,ctypes as C
from pathlib import Path
import environment275_android_voice as old_voice
ROOT=Path(__file__).resolve().parents[1];ASSETS=ROOT/'Flutter/assets/embedded_python';LEGACY=ROOT.parent/'Source/Common'
PHRASES=[{'accent':1,'pause_mora':None,'moras':[{'text':'ア','consonant':None,'vowel':'a'}]}]
class Frontend(unittest.TestCase):
 def test_old_source_and_wiring(self):
    self.assertEqual((ASSETS/'avs_japanese_frontend343.py').read_bytes(),(LEGACY/'avs_japanese_frontend343.py').read_bytes())
    s=(ROOT/'Flutter/lib/bundled_aivis_frontend.dart').read_text();old=(LEGACY/'StudioAivisOnnx343.Frontend.cs').read_text()
    for value in ('5e5cc2b628d083d0a815c4d4a4c3fe84a414f8ed','c5c880ef4bd0d3308ec6503a8728efae920bc5c5a984de4f76fc3d0ad518a2ec','22012','tsukumijima/deberta-v2-large-japanese-char-wwm-onnx'):
        self.assertIn(value,s);self.assertIn(value,old)
    self.assertIn("executeBundledVoice('query'",s);self.assertIn("'phrases':jsonDecode(utf8.decode(query))",s)
    self.assertIn('BERT推論・AIVMX合成未接続',s);self.assertIn('ONNX推論・音声合成未接続',s)
    self.assertIn('setCancellation(aivisBertEnvironment,cancel.stop)',s);self.assertIn("'Range','bytes=$offset-'",s)
    self.assertIn('setupBundledAivisFrontend(context)',(ROOT/'Flutter/lib/environment_setup.dart').read_text())
    self.assertIn('setupBundledAivisBert(context)',(ROOT/'Flutter/lib/environment_setup.dart').read_text())
 def test_native_voice_query_and_both_python_bridges(self):
    with tempfile.TemporaryDirectory() as d:
        t=Path(d);fixture=old_voice.FIXTURE.replace('strcmp(t,"こんにちは。")','strcmp(t,"あ.")')
        # Inject accent phrases into the fixture only, keeping the production voice bridge unchanged.
        before=r'{\"speedScale\":1,\"volumeScale\":1}'
        after=json.dumps({'accent_phrases':PHRASES},ensure_ascii=False).replace('"',r'\"')
        self.assertIn(before,fixture);(t/'voice_fixture.c').write_text(fixture.replace(before,after))
        subprocess.run(['cc','-std=c11','-shared','-fPIC',str(ROOT/'Core/native_voice/voice275.c'),str(t/'voice_fixture.c'),'-o',str(t/'voice.so')],check=True)
        lib=C.CDLL(str(t/'voice.so'));v=C.c_void_p;pp=C.POINTER(v)
        for name,args,ret in [('open',[C.c_char_p,C.c_char_p,C.c_int,pp],C.c_int),('close',[v],None),('query',[v,C.c_char_p,C.c_uint32,pp],C.c_int),('json_free',[v],None)]:
            fn=getattr(lib,'avs_voice275_'+name);fn.argtypes=args;fn.restype=ret
        session=v();q=v();self.assertEqual(lib.avs_voice275_open(b'dict',b'model',1,C.byref(session)),0)
        try:
            self.assertEqual(lib.avs_voice275_query(session,'あ.'.encode(),3,C.byref(q)),0);phrases=json.loads(C.string_at(q))['accent_phrases'];self.assertEqual(phrases,PHRASES)
        finally:lib.avs_voice275_json_free(q);lib.avs_voice275_close(session)
        self.assertEqual(lib.fixture_live(),0)
        source=(ASSETS/'avs_japanese_frontend343.py').read_text()+'\n'+(ASSETS/'mobile_aivis_frontend.py').read_text();(t/'source.py').write_text(source)
        requests=[({'op':'jp_segments','text':'あ。い！'},True),({'op':'jp_reading_plan','text':'あ。','phrases':phrases,'add_blank':False},True),({'op':'jp_reading_plan','text':'あ。','phrases':phrases,'add_blank':True},True),({'op':'jp_reading_plan','text':'亜。','phrases':phrases,'add_blank':False},True),({'op':'jp_original_plan','text':'亜。','phrases':phrases,'add_blank':False,'spans':[{'surface':'亜','reading':'ア'}]},True),({'op':'jp_reading_plan','text':'あ。','phrases':[],'add_blank':True},False),({'op':'jp_segments','text':'1.23'},False),({'op':'jp_segments','text':'x'*201},False),({'op':'jp_segments','text':'あ','source':'bad'},False),({'op':'arbitrary_python','text':'x'},False),({'op':'jp_reading_plan','text':'あ。','phrases':phrases,'add_blank':True},True)]
        # Use a structurally valid fixture vocabulary, not a real downloaded tokenizer.
        vocab={k:i for i,k in enumerate(('[PAD]','[CLS]','[SEP]','[UNK]','[MASK]','あ','.'))};vocab.update({f'fixture_{i}':i for i in range(7,22012)})
        tokenizer=json.dumps({'model':{'type':'WordLevel','vocab':vocab}},ensure_ascii=False)
        ns={};exec(source,ns);plan=ns['_jp_reading_plan']('あ。',phrases,True)
        token_request={'op':'bert_token_plan','tokenizer':tokenizer,'plan':plan}
        requests.extend([(token_request,True),({**token_request,'plan':{**plan,'repeats':[1,1,1,1]}},False),({**token_request,'plan':{**plan,'bert_text':'い.'}},False),({**token_request,'tokenizer':'{"model":{"type":"WordLevel","vocab":{}}}'},False)])
        (t/'harness.c').write_text(r'''
#include <stdio.h>
#include <stdlib.h>
extern char *avs_python_compile_graph(const char*,const char*,const char*);
extern void avs_python_free(char*);
static char *load(const char *p){FILE*f=fopen(p,"rb");if(!f)return NULL;fseek(f,0,SEEK_END);long n=ftell(f);rewind(f);char*b=malloc(n+1);if(!b||fread(b,1,n,f)!=(size_t)n)exit(3);b[n]=0;fclose(f);return b;}
int main(int argc,char**argv){char*s=load(argv[2]);for(int i=3;i<argc;i++){char*r=load(argv[i]);char*out=avs_python_compile_graph(argv[1],s,r);free(r);if(!out)return 4;puts(out);avs_python_free(out);}free(s);return 0;}
''')
        files=[]
        for i,(req,_) in enumerate(requests):p=t/f'{i}.json';p.write_text(json.dumps(req,ensure_ascii=False));files.append(p)
        flags=shlex.split(subprocess.check_output(['python3-config','--embed','--cflags','--ldflags'],text=True));home=subprocess.check_output(['python3-config','--prefix'],text=True).strip();minor=f'{sys.version_info.major}.{sys.version_info.minor}'
        # Both actual production bridges, host CPython only. Same results on each.
        results=[]
        for bridge,defines in [('Core/embedded_python/bridge.c',['-DAVS_PRIVATE_HOME']),('Adapters/iOS/ApplePythonBridge264.c',['-pthread'])]:
            exe=t/(Path(bridge).stem+'-host');subprocess.run(['cc',*defines,'-DAVS_PY_MINOR="'+minor+'"',str(ROOT/bridge),str(t/'harness.c'),'-o',str(exe),*flags],check=True)
            out=subprocess.check_output([str(exe),home,str(t/'source.py'),*[str(p) for p in files]],text=True,timeout=30,env=dict(os.environ,PYTHONPATH='/invalid',PYTHONHOME='/invalid'));rows=[json.loads(x) for x in out.splitlines()];self.assertEqual(len(rows),len(requests))
            for row,(_,good) in zip(rows,requests):self.assertEqual(row['ok'],good,row)
            self.assertEqual(rows[0]['recipe']['parts'],[{'text':'あ.','pause_ms':220},{'text':'い!','pause_ms':0}]);self.assertEqual(rows[1]['recipe']['phonemes'],['_','a','.','_'])
            for i in (1,2,3,4,10):
                plan=rows[i]['recipe'];self.assertEqual(len(plan['phones']),sum(plan['repeats']));self.assertEqual(len(plan['phones']),len(plan['tones']));self.assertEqual(len(plan['phones']),len(plan['language']));self.assertEqual(len(plan['repeats']),len(plan['bert_text'])+2)
            self.assertTrue(rows[3]['recipe']['reading_fallback']);self.assertEqual(rows[4]['recipe']['alignment_mode'],'original_spans_approximate');self.assertEqual(rows[2],rows[10]);tokens=rows[11]['recipe'];self.assertEqual(tokens['input_ids'],[1,5,6,2]);self.assertEqual(tokens['attention_mask'],[1]*4);self.assertEqual(tokens['token_type_ids'],[0]*4);self.assertEqual(tokens['phone_count'],len(rows[2]['recipe']['phones']));results.append(rows)
        self.assertEqual(*results);print('[PASS] actual native query bridge with fixture accent phrases -> both CPython bridges: 15 requests each, exact old JP-Extra code')
if __name__=='__main__':unittest.main(verbosity=2)
