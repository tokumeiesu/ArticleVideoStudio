"""Real cancellable process fixture and independent numeric/source regression.
No actual OpenUtau voice or Flutter/Rust runtime executed here."""
import math, os, pathlib, random, runpy, shutil, sys, tempfile, threading, time, unittest
R=pathlib.Path(__file__).resolve().parents[1]
D=R/'Flutter/assets/daw_runtime'

def minimum(diff, early):
    # Reference decision from the complete normalized difference array.
    if not early:
        m=next((i for i in range(7,161) if diff[i]<.15),None)
        if m is not None:
            while m<160 and diff[m+1]<diff[m]:m+=1
        return m,160
    m=None
    for lag in range(1,161):
        if lag>=7 and m is None and diff[lag]<.15:m=lag
        elif m is not None:
            if diff[lag]<diff[m]:m=lag
            else:break
    return m,lag

class Vocal594(unittest.TestCase):
    def test_early_minimum_equivalence(self):
        rng=random.Random(594)
        for _ in range(5000):
            d=[rng.random() for _ in range(161)]
            self.assertEqual(minimum(d,False)[0],minimum(d,True)[0])
        # Compare calculation counts on physical sine-wave fixtures.
        count=0
        for hz in (110,220,330,440,550,660,880):
            x=[math.sin(2*math.pi*hz*i/8000) for i in range(360)]
            total=0;d=[1.]
            for lag in range(1,161):
                v=sum((x[j]-x[j+lag])**2 for j in range(200));total+=v;d.append(v*lag/total if total else 1.)
            a,_=minimum(d,False);b,n=minimum(d,True);self.assertEqual(a,b);count+=n
        self.assertLess(count,7*160//2)
        print('pitch lag iterations on seven tones:',count,'vs',7*160)
    def test_cancels_running_native_host(self):
        if os.name=='nt':self.skipTest('POSIX fake host fixture')
        with tempfile.TemporaryDirectory() as d:
            root=pathlib.Path(d);worker=root/'worker';shutil.copytree(D,worker)
            bundle=root/'bundle';(bundle/'host').mkdir(parents=True);(bundle/'voicebanks/teto').mkdir(parents=True)
            (bundle/'voicebanks/teto/voice.wav').write_bytes(b'fixture')
            host=bundle/'host/AvsOpenUtauHost';marker=root/'started';pidfile=root/'pid'
            host.write_text(f'#!{sys.executable}\nimport os,pathlib,time\npathlib.Path({str(pidfile)!r}).write_text(str(os.getpid()))\npathlib.Path({str(marker)!r}).touch()\ntime.sleep(30)\n');host.chmod(0o755)
            ou=runpy.run_path(str(worker/'MidiR129a/openutau.py'));sha=ou['seal'](bundle);cancel=root/'cancel'
            def interrupt():
                end=time.monotonic()+4
                while not marker.exists() and time.monotonic()<end:time.sleep(.02)
                cancel.touch()
            thread=threading.Thread(target=interrupt);thread.start();start=time.monotonic()
            try:
                with self.assertRaises(InterruptedError):ou['run'](bundle,sha,'openutau-list',bundle,root/'out',None,cancel_file=cancel)
            finally:thread.join(timeout=5)
            self.assertTrue(marker.exists());self.assertLess(time.monotonic()-start,6)
            with self.assertRaises(ProcessLookupError):os.kill(int(pidfile.read_text()),0)
    def test_boundary_wiring(self):
        read=lambda p:(R/p).read_text()
        runtime=read('Flutter/lib/daw_runtime.dart');work=runtime.split('Future<Json> _padVocalWorker585',1)[1].split('double vocalScoreSeconds585',1)[0]
        self.assertIn('Isolate.run',work);self.assertIn('vocalPeaks587(padded)',work);self.assertIn('File(path).writeAsBytes',work);self.assertNotIn('DockServices',work)
        render=runtime.split('Future<void> renderVocalInstrument585',1)[1];self.assertNotIn('Isolate.run',render);self.assertNotIn('_message(context',render);self.assertIn('on ProductionCancelled',render)
        midi=read('Flutter/lib/midi_docks.dart');add=midi.split('void addAt(',1)[1].split('return DragTarget<InstrumentDrag>',1)[0]
        self.assertIn('lyricId!=null',add);self.assertIn('MidiTarget.selected(latest)',add);self.assertIn("if(existing!=null){selectNote(existing['id'] as int);return;}",add)
        self.assertIn('notices594',midi);self.assertIn('notice590=\'\'',midi.split('void selectNote',1)[1].split('bool vocal',1)[0])
        commit=midi.split('Future<void> commitMidi',1)[1].split('class MidiKeyAudition',1)[0];self.assertIn("target.asset['path']!=t.asset['path']",commit);self.assertIn("'expected_revision':latest.snapshot['revision']",commit)
        main=read('Flutter/lib/main.dart');drop=main.split('void dropPoolFolder',1)[1].split('Widget folderClipDrop',1)[0];self.assertIn("timelineAsset(target)?['legacy']?['midi_voice_provider']==null",drop);self.assertIn('if(occupied){createInstrumentMidi(data,scope:scope,start:at,newLaneBottom589:true)',drop)
        self.assertIn('cancel_file=cancel_file',read('Flutter/assets/daw_runtime/openutau_admission.py'))
if __name__=='__main__':unittest.main(verbosity=2)
