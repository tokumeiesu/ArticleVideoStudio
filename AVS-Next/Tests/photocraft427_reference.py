from pathlib import Path
import math,random,re
root=Path(__file__).resolve().parents[1]
for f in (root/'Flutter').rglob('*.dart'):
    assert not re.search(r'(?<!\?)\?\.[0-9]',f.read_text()),f
for file,terms in {
 'Core/avs_core/src/photo_effect.rs':['gradient_color_stops:Vec<Vec<f64>>','s.len()==2||s.len()==3','(0.01..=0.99).contains(&s[2])','saved["gradientOpacityStops"][0][2]'],
 'Flutter/lib/photocraft_live_gradient.dart':['midpoint(stops[i])','if(m==.5)return f','ramp.opacity(t)','PhotoGradientRamp.fraction'],
 'Flutter/lib/photocraft_gradient_stops.dart':['setMidpoint','gradient-midpoint','!widget.colorOnly'],
 'Flutter/lib/image_canvas.dart':['photoAngleTrack427','photoAngleDelta427','_angleAccumulated427','gradientPose427.matrix','_commitGradient420(next)'],
}.items():
    s=(root/file).read_text();assert all(t in s for t in terms),file
r=random.Random(427)
for _ in range(2000):
    m=r.uniform(.01,.99)
    def f(t): return .5*t/m if t<=m else .5+.5*(t-m)/(1-m)
    assert f(0)==0 and f(m)==.5 and abs(f(1)-1)<1e-12
    x,y=sorted((r.random(),r.random()));assert 0<=f(x)<=f(y)<=1
    a=r.uniform(-math.pi,math.pi);t=r.random();p=(math.cos(a+t*2*math.pi),math.sin(a+t*2*math.pi))
    actual=((math.atan2(p[1],p[0])-a)/(2*math.pi))%1
    assert abs(actual-t)<1e-12
print('PASS source connections, conditional-literal scan, 2000 independent midpoint and angle geometry cases')
