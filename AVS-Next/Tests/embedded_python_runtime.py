"""Host CPython C ABI execution, not target SDK or inference test."""
import json,os,re,shlex,subprocess,sys,tempfile,shutil
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
legacy=Path(sys.argv[1])
old=(legacy/'StudioWorkflowExecuteR103.cs').read_text(encoding='utf8')
fixture=json.loads(re.search(r'Fixture="""\s*(.*?)\s*""";',old,re.S)[1]);worker=ROOT/'Flutter/assets/ai_runtime/workflow.py'
# Test the actual native bridge in a separate non-Python process.
with tempfile.TemporaryDirectory() as tmp:
    d=Path(tmp);test=d/'test.c';test.write_text(r'''
#include <stdio.h>
#include <stdlib.h>
extern char *avs_python_compile_graph(const char *,const char *,const char *);
extern void avs_python_free(char *);
static char *readfile(const char *p){FILE *f=fopen(p,"rb");if(!f)return NULL;fseek(f,0,SEEK_END);long n=ftell(f);rewind(f);char *s=malloc(n+1);if(!s)return NULL;if(fread(s,1,n,f)!=(size_t)n)return NULL;s[n]=0;fclose(f);return s;}
int main(int argc,char **argv){if(argc<4)return 1;char *s=readfile(argv[2]);if(!s)return 2;for(int i=3;i<argc;i++){char *r=readfile(argv[i]);if(!r)return 3;char *out=avs_python_compile_graph(argv[1],s,r);free(r);if(!out)return 4;puts(out);avs_python_free(out);}free(s);return 0;}
''');exe=d/'host';config=shutil.which('python3-config');assert config
    flags=shlex.split(subprocess.check_output([config,'--embed','--cflags','--ldflags'],text=True));subprocess.run(['cc',str(ROOT/'Core/embedded_python/bridge.c'),str(test),'-o',str(exe),*flags],check=True)
    # Determine interpreter matching config (local test only; product never finds system Python).
    home=subprocess.check_output([config,'--prefix'],text=True).strip()
    requests=[]
    def add(g,good,node='',prompt=''):
        raw=g if isinstance(g,str) else json.dumps(g);f=d/f'{len(requests)}.json';f.write_text(json.dumps(dict(workflow=raw,node=node,prompt=prompt)));requests.append((f,good))
    add(fixture,True);add({'prompt':fixture},True,'2','変更');
    for node,key,value in [('4','batch_size',2),('5','denoise',.5),('6','vae',['1',0]),('5','negative',['2',0]),('5','latent_image',['5',0]),('5','scheduler','unknown'),('5','seed',-1),('4','width',513),('5','cfg',21),('1','ckpt_name','../test.safetensors'),('5','steps',True)]:
        g=json.loads(json.dumps(fixture));g[node]['inputs'][key]=value;add(g,False)
    add(fixture,False,'999','no');add('{"1":{},"1":{}}',False);add(fixture,True)
    env=dict(os.environ,PYTHONPATH=str(d/'untrusted'),PYTHONHOME='/invalid');(d/'untrusted').mkdir();(d/'untrusted/json.py').write_text('raise Exception("must not import")')
    r=subprocess.run([str(exe),home,str(worker),*[str(f) for f,_ in requests]],capture_output=True,text=True,env=env,check=True);results=[json.loads(line) for line in r.stdout.splitlines()];assert len(results)==len(requests)
    for result,(_,good) in zip(results,requests):assert result['ok'] is good,result
    assert results[0]['recipe']['sampler']=='euler_a' and results[0]['recipe']['width']==512 and results[1]['recipe']['prompt']=='変更' and results[-1]==results[0]
    print(f'[PASS] embedded CPython C ABI: {len(results)} cases, isolated env, repeated init/finalize, legacy graph')
