"""Independent duration oracle using rational arithmetic and external fixture decoders.
Not a test of the Rust production command or Flutter UI.
"""
from fractions import Fraction
from math import ceil
from pathlib import Path
import random, json, subprocess
root=Path(__file__).resolve().parent
rng=random.Random(108)
for _ in range(10000):
    count=rng.randint(1,10000000);rate=rng.choice([24,30,60,8000,44100,48000,96000,192000]);ticks=rng.randint(1,1000000)
    actual=(count*ticks+rate-1)//rate
    assert actual==ceil(Fraction(count*ticks,rate))
    assert (actual-1)*rate<count*ticks<=actual*rate
info=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_streams','-of','json',str(root/'avi-profile.avi')]))
v=next(x for x in info['streams'] if x['codec_type']=='video')
assert v['codec_name']=='mjpeg'
period=ceil(int(v['nb_frames'])*1000/Fraction(v['r_frame_rate']))
assert period>0
raw=subprocess.check_output(['ffmpeg','-v','error','-i',str(root/'tone4801.opus'),'-map','0:a:0','-f','f32le','-'])
assert len(raw)==4801*4 and ceil(Fraction(len(raw)//4*1000,48000))==101
print('[PASS] independent 10,000 rational duration cases, AVI metadata and 4801-sample Opus fixture (external decoders)')
