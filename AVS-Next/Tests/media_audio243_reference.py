"""Independent RF64/Opus boundary reference; does not execute Rust or Dart."""
import pathlib,struct,tempfile,subprocess,random,shutil
with tempfile.TemporaryDirectory() as d:
    root=pathlib.Path(d)
    for n in [48000*301,536870905,536870906,536870912+3]:
        size=n*8;rf=size+48>0xffffffff
        h=struct.pack('<4sI4s',b'RF64' if rf else b'RIFF',0xffffffff if rf else size+48,b'WAVE')
        if rf:h+=struct.pack('<4sIQQQI',b'ds64',28,size+84,size,n,0)
        h+=struct.pack('<4sIHHIIHH4sII4sI',b'fmt ',16,3,2,48000,384000,8,32,b'fact',4,min(n,0xffffffff),b'data',0xffffffff if rf else size)
        assert len(h)==(92 if rf else 56)
        p=root/'long.wav'
        with p.open('wb') as f:
            f.write(h);f.truncate(len(h)+size);f.seek(len(h)+size-8);f.write(struct.pack('<ff',.25,-.125))
        with p.open('rb') as f:
            f.seek(-8,2);assert f.read()==struct.pack('<ff',.25,-.125)
        if shutil.which('ffprobe'):
            actual=subprocess.check_output(['ffprobe','-v','error','-show_entries','stream=duration_ts','-of','csv=p=0',str(p)],text=True).strip();assert int(actual)==n,(actual,n)
        p.unlink()
        print(f'[PASS] {"RF64" if rf else "RIFF"} {n} frames: 64-bit size, final sample'+(', FFprobe duration' if shutil.which('ffprobe') else ''))
    # Model legacy sequence cursor; packet boundaries need not align with pages.
    for ch in [1,2]:
        page=65536;pcm=random.Random(243+ch).randbytes(page*7+ch*4*317);pack=960*ch*4;cursor=0;cache={};resets=0
        for idx in [0,1,2,3,4,5,1,6,7,0,7,2]:
            start=idx*page;end=min(len(pcm),start+page)
            if idx in cache:got=cache.pop(idx)
            else:
                if start<cursor:cursor=0;resets+=1
                got=bytearray()
                while cursor<end:
                    stop=min((cursor//pack+1)*pack,end,len(pcm));lo=max(cursor,start)
                    if stop>lo:got+=pcm[lo:stop]
                    cursor=stop
                got=bytes(got)
                if len(cache)==4:del cache[next(iter(cache))]
            assert got==pcm[start:end];cache[idx]=got;assert len(cache)<=4
        assert resets>0
        print(f'[PASS] independent Opus page cursor model {ch}ch: 12 requests including backward cache miss and final partial page')
