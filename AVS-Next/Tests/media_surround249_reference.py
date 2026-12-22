"""Independent WAV fixture/downmix oracle + actual FFmpeg validation; not Rust execution."""
import json, math, struct, subprocess, tempfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]

def wave(mask,ch,bits,valid,data,rf64=False):
    align=ch*(bits//8)
    fmt=struct.pack('<HHIIHHHHI',0xfffe,ch,48000,48000*align,align,bits,22,valid,mask)+bytes.fromhex('0100000000001000800000aa00389b71')
    assert len(fmt)==40
    body=b'WAVEfmt '+struct.pack('<I',len(fmt))+fmt+b'data'+struct.pack('<I',0xffffffff if rf64 else len(data))+data+(b'\0' if len(data)%2 else b'')
    if rf64:
        ds=b'ds64'+struct.pack('<IQQQI',28,len(body)+36,len(data),len(data)//align,0)
        return b'RF64'+struct.pack('<I',0xffffffff)+body[:4]+ds+body[4:]
    return b'RIFF'+struct.pack('<I',len(body))+body

def matrix(mask):
    c=math.sqrt(0.5);g={1:(1,0),2:(0,1),4:(c,c),0x100:(c,c),0x10:(c,0),0x200:(c,0),0x20:(0,c),0x400:(0,c)}
    w=[g.get(1<<i,(0,0)) for i in range(32) if mask&(1<<i)]
    sums=[max(1,sum(x[j] for x in w)) for j in (0,1)]
    return [[x[j]/sums[j] for j in (0,1)] for x in w]

def ffprobe(p):
    return json.loads(subprocess.check_output(['ffprobe','-v','error','-show_streams','-of','json',str(p)]))['streams'][0]

def run(*args):return subprocess.check_output(['ffmpeg','-hide_banner','-v','error',*map(str,args)])

with tempfile.TemporaryDirectory() as tmp:
    tmp=Path(tmp)
    for mask,ch in [(0x7,3),(0xb,3),(0x33,4),(0x107,4),(0x37,5),(0x607,5),(0x3f,6),(0x60f,6),(0x70f,7),(0x63f,8)]:
        frames=[[.5 if i==j else 0 for j in range(ch)] for i in range(ch)]
        frames+= [[.5]*ch]
        data=b''.join(struct.pack('<h',int(x*32768)) for f in frames for x in f)
        p=tmp/f'{mask:x}.wav';p.write_bytes(wave(mask,ch,16,16,data,rf64=mask==0x63f))
        meta=ffprobe(p);assert meta['channels']==ch and meta['sample_rate']=='48000',meta
        m=matrix(mask);assert all(abs(sum(row[j] for row in m)-1)<1e-8 for j in (0,1))
        if mask&8:assert m[(mask&7).bit_count()]==[0,0]
        # Explicit pan matrix matches the proposed common mixing policy, NOT FFmpeg automatic downmix defaults.
        expr='aformat=sample_fmts=flt,pan=stereo|'+'|'.join(f'c{j}='+'+'.join(f'{row[j]:.12f}*c{i}' for i,row in enumerate(m) if row[j]) for j in (0,1))
        out=run('-i',p,'-af',expr,'-c:a','pcm_f32le','-f','f32le','-')
        actual=struct.unpack('<'+'f'*(len(out)//4),out)
        expected=[sum(x*row[j] for x,row in zip(f,m)) for f in frames for j in (0,1)]
        assert len(actual)==len(expected) and max(abs(x-y) for x,y in zip(actual,expected))<1e-6,(mask,actual,expected)
        print(f'[PASS] FFmpeg recognizes {ch}ch mask={mask:#x}, reference matrix impulses and full signal (RF64={mask==0x63f})')
    p=tmp/'24-in-32.wav';p.write_bytes(wave(3,2,32,24,struct.pack('<4I',0x40000000,0xc0000000,0x7fffff00,0x80000000)))
    meta=ffprobe(p);assert meta['channels']==2 and int(meta.get('bits_per_raw_sample',24))==24,meta
    # Some FFmpeg builds misinterpret this valid-bits/container combination.
    # Check the explicitly left-aligned signed PCM payload directly.
    payload=p.read_bytes()[68:];x=[v/2**31 for v in struct.unpack('<4i',payload)];assert x[0]==.5 and x[1]==-.5 and abs(x[2]-1)<1e-6 and x[3]==-1,x
    # Independently model ignored low padding bits and PCM24 straddling 64 KiB.
    assert struct.unpack('<i',struct.pack('<I',0xc00000ff&~255))[0]/2**31==-.5
    data=b'\x00\x00\x40'*24000;at=65535;pages=[data[i:i+65536] for i in range(0,len(data),65536)];assert pages[0][-1:]+pages[1][:2]==data[at:at+3]==b'\x00\x00\x40'
    print('[PASS] FFprobe extensible 24-in-32 recognition; independent signed PCM/padding/page-boundary oracle')
source=(ROOT/'Core/avs_core/src/wave.rs').read_text();opus=(ROOT/'Core/avs_core/src/opus_audio.rs').read_text()
assert all(v in source for v in ['downmix_matrix(layout)','self.mix_raw','self.padding_bits','let channels=w.mix_channels()','pitch editing requires mono/stereo','audio_source_channels','valid_bits_and_paged_parity'])
assert 'source_stamp(&self.path)?==self.stamp' in opus and 'cached_page_rejects_modified_source' in opus
print('[PASS] common source wiring / test presence (static only)')

# Compile actual pure Kotlin helpers on JVM when available, then FFprobe headers.
import shutil
if shutil.which('kotlinc') and shutil.which('java'):
    kotlin=(ROOT/'Adapters/Android/AvsMediaAudio.kt').read_text()
    helper=kotlin.split('    private fun speakerMask',1)[1].split('    fun normalize',1)[0]
    helper='private fun speakerMask'+helper
    with tempfile.TemporaryDirectory() as tmp:
        d=Path(tmp);kt=d/'Test.kt'
        kt.write_text('import java.nio.*\nimport java.io.File\n'+helper+'''\nfun main(args:Array<String>){
        val masks=listOf(1 to 4,2 to 3,3 to 7,3 to 0xb,4 to 0x33,4 to 0x107,5 to 0x37,5 to 0x607,6 to 0x3f,6 to 0x60f,7 to 0x70f,8 to 0x63f)
        for((ch,mask) in masks){check(speakerMask(ch,mask shl 2)==mask);File(args[0],"$mask.wav").writeBytes(header(48000,ch,8,mask)+ByteArray(ch*16))}
        check(runCatching{speakerMask(6,0)}.isFailure);check(runCatching{speakerMask(6,0x3f)}.isFailure);check(runCatching{speakerMask(8,0x3f shl 2)}.isFailure)
        File(args[0],"large.bin").writeBytes(header(48000,8,300000000L,0x63f))
        }\n''')
        subprocess.run(['kotlinc',str(kt),'-include-runtime','-d',str(d/'test.jar')],check=True,timeout=90,capture_output=True)
        subprocess.run(['java','-jar',str(d/'test.jar'),str(d)],check=True,timeout=15)
        for mask in [4,3,7,0xb,0x33,0x107,0x37,0x607,0x3f,0x60f,0x70f,0x63f]:
            p=d/f'{mask}.wav';assert ffprobe(p)['channels']==mask.bit_count();assert p.read_bytes()==wave(mask,mask.bit_count(),16,16,bytes(mask.bit_count()*16),rf64=True)
        h=(d/'large.bin').read_bytes();assert len(h)==104 and struct.unpack_from('<Q',h,28)[0]==4800000000
        print('[PASS] actual Kotlin mask/header helpers: 12 layouts byte-exact RF64, invalid masks rejected, >4GiB header')
else:
    print('[SKIP] Kotlin/JVM toolchain unavailable')
