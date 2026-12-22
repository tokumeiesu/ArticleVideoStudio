"""Source wiring and independent reference math; does not execute Dart or Rust."""
from pathlib import Path
import random, bisect, math
ROOT=Path(__file__).resolve().parents[1]
checks={
 'Flutter/lib/photocraft_live_gradient.dart':['photoGradientStopsValid','class PhotoGradientRamp','stops.length>16','s[0]<=previous','s[1].truncateToDouble()','ramp.opacity(t)','ramp.channel(index,fraction,c)','if(!overlay)out[i+3]'],
 'Flutter/lib/photocraft_effect.dart':['gradientColorStops:readStops','gradientOpacityStops:readStops',"'gradientColorStops':gradientColorStops","'gradientOpacityStops':gradientOpacityStops",'colorStops:recipe.gradientColorStops','opacityStops:recipe.gradientOpacityStops'],
 'Flutter/lib/photocraft_effect_dock.dart':['PhotoGradientStopsEditor','gradientColorStops=List.of(r.gradientColorStops)','gradientOpacityStops=List.of(r.gradientOpacityStops)','gradientColorStops=colors','gradientOpacityStops=opacities'],
 'Flutter/lib/photocraft_gradient_stops.dart':['opacity-track','color-track','onHorizontalDragUpdate','onHorizontalDragCancel:cancelDrag','onDoubleTap','onSecondaryTapUp','onLongPressStart','showColorCircle','values.length>=16','values.length<=2','widget.ramp.opacity(t)','widget.ramp.rgb(t)'],
 'Core/avs_core/src/photo_effect.rs':['gradient_stops_valid','gradientColorStops','gradientOpacityStops','stops.windows(2)','s[1].fract()==0.0','gradient_stops_validate_and_preserve_legacy'],
}
for path,terms in checks.items():
 text=(ROOT/path).read_text()
 for term in terms: assert term in text,(path,term)
print('[PASS]',sum(map(len,checks.values())),'static connections')
def interpolate(stops,t):
 if t<=stops[0][0]:return stops[0][1]
 if t>=stops[-1][0]:return stops[-1][1]
 i=bisect.bisect_right([x[0] for x in stops],t)-1
 a,b=stops[i:i+2];f=(t-a[0])/(b[0]-a[0]);return a[1]+(b[1]-a[1])*f
rng=random.Random(399)
for _ in range(1500):
 # Independent piecewise scalar reference: exact at stop, bounded between,
 # endpoint extension and adding a sampled midpoint preserves the ramp.
 n=rng.randrange(2,17);xs=sorted(rng.sample(range(1,1000),n));stops=[(x/1000,rng.random()) for x in xs]
 for x,v in stops:assert math.isclose(interpolate(stops,x),v,abs_tol=1e-12)
 assert interpolate(stops,0)==stops[0][1] and interpolate(stops,1)==stops[-1][1]
 i=rng.randrange(n-1);a,b=stops[i:i+2];t=(a[0]+b[0])/2;v=interpolate(stops,t)
 assert math.isclose(v,(a[1]+b[1])/2,abs_tol=1e-12)
 if n<16:
  more=stops[:i+1]+[(t,v)]+stops[i+1:]
  x=rng.uniform(a[0],b[0]);assert math.isclose(interpolate(stops,x),interpolate(more,x),abs_tol=1e-12)
 t=rng.random();end=rng.random();assert math.isclose(interpolate([(0,1),(1,end)],t),1+(end-1)*t,abs_tol=1e-12)
print('[PASS] 1500 independent stop interpolation/legacy/endpoint cases')
