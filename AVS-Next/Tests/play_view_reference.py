import random,math
r=random.Random(163)
for _ in range(5000):
 w,h=[r.uniform(10,4000) for _ in range(2)]
 fw=min(w,h*16/9);fh=fw*9/16
 assert fw<=w+1e-9 and fh<=h+1e-9 and math.isclose(fw/fh,16/9)
 for size,pivot,pan in [(w,r.uniform(0,w),r.uniform(-w,w)),(h,r.uniform(0,h),r.uniform(-h,h))]:
  old,new=[r.uniform(.25,8) for _ in range(2)]
  local=(pivot-size/2-pan)/old
  nextpan=pivot-size/2-(pivot-size/2-pan)*new/old
  assert math.isclose(size/2+nextpan+local*new,pivot,abs_tol=1e-8)
print('[PASS] 5000 independent aspect fit and pivot invariance cases (unclamped geometry; not Dart execution)')
