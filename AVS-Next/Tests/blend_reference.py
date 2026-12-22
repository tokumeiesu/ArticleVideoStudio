"""Independent encoded-RGB blend oracle; optional gpu_smoke compares actual FFI pixels."""
import itertools, math
MODES=('normal','multiply','screen','overlay','darken','lighten')
def blend(b,s,mode):
    return {'normal':s,'multiply':b*s,'screen':b+s-b*s,'overlay':2*b*s if b<=.5 else 1-2*(1-b)*(1-s),'darken':min(b,s),'lighten':max(b,s)}[mode]
def composite(bottom,top,mode,opacity=1):
    ab=bottom[3]/255; a=top[3]/255*opacity
    return [round(255*((1-a)*ab*b+(1-ab)*a*s+ab*a*blend(b,s,mode))) for b,s in zip((v/255 for v in bottom[:3]),(v/255 for v in top[:3]))]+[255]
def check():
    n=0
    for mode,b,s,ab,a,opacity in itertools.product(MODES,(0,64,128,192,255),(0,64,128,192,255),(0,128,255),(0,128,255),(0,.5,1)):
        result=composite([b]*3+[ab],[s]*3+[a],mode,opacity)
        assert all(0<=v<=255 for v in result)
        if ab==0: assert result[0]==round(s*a/255*opacity)
        if a==0 or opacity==0: assert result[0]==round(b*ab/255)
        if ab==a==255 and opacity==1: assert result[0]==round(blend(b/255,s/255,mode)*255)
        n+=1
    assert composite([128,192,64,255],[192,64,128,255],'multiply')==[96,48,32,255]
    assert composite([128,192,64,255],[192,64,128,255],'screen')==[224,208,160,255]
    print(f'[PASS] independent blend oracle: {n} cases (not a GPU dispatch)')
if __name__=='__main__':check()
