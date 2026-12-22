"""Windows/Linux/macOS OpenUtau derivative keeps note volume, curve and rests."""
from pathlib import Path
import runpy
import unittest

ROOT=Path(__file__).resolve().parents[1]
W=runpy.run_path(str(ROOT/'Flutter/assets/daw_runtime/MidiR129a/openutau.py'))

class Velocity(unittest.TestCase):
    def case(self,velocities):
        d=dict(schema=1,ppq=480,tempos=[dict(tick=0,usPerQuarter=500000)],notes=[
            dict(id=i+1,start=i*600,duration=480,pitch=60+i,velocity=v,channel=0,program=0)
            for i,v in enumerate(velocities)])
        c=dict(schema=1,singer='qa',phonemizer='Classic',source='fixture',license='fixture',
            lyrics=[dict(noteId=i+1,lyric=ch,alias='') for i,ch in enumerate('あいう')],
            expressions=[dict(noteId=2,startCents=-140,endCents=150,depthCents=45,periodMs=280,lengthPercent=70,
              curve=[dict(at=0,cents=-140),dict(at=500,cents=90),dict(at=1000,cents=150)])])
        return W['convert'](d,c)['voice_parts'][0]['notes']
    def test_amplitude_ranges_and_pitch_independent(self):
        notes=self.case([1,64,127])
        self.assertEqual([n['phoneme_expressions'] for n in notes],[[dict(index=0,abbr='vol',value=v)] for v in [1,50,100]])
        self.assertEqual([n['position'] for n in notes],[0,600,1200])
        self.assertEqual(notes[1]['pitch']['data'][1],dict(x=250,y=9,shape='l'))
        self.assertEqual(notes[1]['vibrato']['period'],280)
    def test_reject_velocity_outside_midi(self):
        for v in (0,128):
            with self.assertRaises(ValueError):self.case([1,v,127])

if __name__=='__main__':unittest.main(verbosity=2)