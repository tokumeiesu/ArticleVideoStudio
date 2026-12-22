"""Independent clock-to-placement contract; not a Dart/physical input test."""
from fractions import Fraction
from itertools import product
import math
MAX=3_600_000_000
count=0
for rate,origin,ms in product([480,1000,48000,1000000],[0,1,240,800,MAX-1,MAX],[-500,-125,-1,0,1,125,500]):
    rational=Fraction(ms*rate,1000)
    rounded=(math.floor(rational+Fraction(1,2)) if rational>=0 else math.ceil(rational-Fraction(1,2)))
    ref=max(0,min(MAX,origin+rounded))
    delta=ms*rate/1000
    implementation=max(0,min(MAX,origin+(math.floor(delta+.5) if delta>=0 else math.ceil(delta-.5))))
    assert implementation==ref
    count+=1
print(f'overdub placement reference: {count} signed timing/rate/boundary conditions')

# Input origin from device's own elapsed clock at ready, not the UI cursor.
count=0
for rate,origin,advanced,elapsed in product([480,1000,48000,1000000],[0,123,800],[0,1,50,400,5000],[0,1,1000,125000,500000,120000000]):
    clock=origin+advanced
    expected=max(origin,clock-math.floor(Fraction(elapsed*rate,1000000)+Fraction(1,2)))
    estimated=max(origin,min(clock,clock-math.floor(elapsed*rate/1000000+.5)))
    assert expected==estimated
    count+=1
print(f'MIDI overdub ready-origin reference: {count} clock/rate/boundary conditions')
