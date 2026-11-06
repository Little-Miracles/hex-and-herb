"""Laugh variations made from ONE AI-generated laugh track (Gemini video audio,
disclosed in README). Pitch/tempo shifts, reverb, echo, tremolo, chorus and
code-made bone clacks. Usage: python3 tool/make_laughs_from_gemini.py <dir>
where <dir> holds the extracted WAV (gemini_generated_video_7c4049dc.wav)."""
import sys, numpy as np
from scipy.io import wavfile
from scipy.signal import resample, butter, lfilter, fftconvolve
S=sys.argv[1]; sr,x=wavfile.read(S+'/gemini_generated_video_7c4049dc.wav'); x=x.astype(float)/32768
rng=np.random.default_rng(3)
def seg(a,b): return x[int(a*sr):int(b*sr)].copy()
def shift(y,f): return resample(y,int(len(y)/f))
def hp(y,lo):
    b,a=butter(2,lo/(sr/2),'high'); return lfilter(b,a,y)
def lp(y,hi):
    b,a=butter(2,hi/(sr/2),'low'); return lfilter(b,a,y)
def reverb(y,t=1.8,mix=0.45):
    n=int(t*sr); ir=rng.standard_normal(n)*np.exp(-np.arange(n)/(t*sr/6)); ir=lp(ir,4000); ir/=np.sqrt(np.sum(ir**2))
    w=fftconvolve(y,ir); d=np.concatenate([y,np.zeros(len(w)-len(y))])
    return (1-mix)*d+mix*w*0.6
def echo(y,delay=0.28,fb=0.45,n=4):
    d=int(delay*sr); out=np.concatenate([y,np.zeros(d*n)])
    for k in range(1,n+1): out[d*k:d*k+len(y)]+=y*(fb**k)
    return out
def trem(y,f=6,depth=0.35):
    t=np.arange(len(y))/sr; return y*(1-depth+depth*np.sin(2*np.pi*f*t))
def clacks(L,count=10):
    out=np.zeros(L)
    for _ in range(count):
        s=rng.integers(0,L-800); k=np.arange(600)/sr
        out[s:s+600]+=(np.sin(2*np.pi*1900*k)+0.6*np.sin(2*np.pi*3100*k))*np.exp(-k*90)*rng.uniform(0.3,0.7)
    return out
def fade(y,a=0.02,b=0.4):
    y=y.copy(); fa=int(a*sr); fb=int(b*sr); y[:fa]*=np.linspace(0,1,fa); y[-fb:]*=np.linspace(1,0,fb); return y
def save(n,y,peak=0.8):
    y=lp(hp(y,130),7500); y=fade(y); y=y/np.max(np.abs(y))*peak
    wavfile.write(f'{S}/{n}.wav',sr,(y*32767).astype(np.int16)); print(n, round(len(y)/sr,2),'s')
base=seg(1.6,4.1)
save('laugh_witch_cackle', reverb(base,1.0,0.25))
g=shift(seg(4.9,7.3),1.4); save('laugh_skeleton_giggle', reverb(g+clacks(len(g),14)*0.5,0.8,0.2))
d=shift(base,0.72); save('laugh_eerie_deep', reverb(trem(d,5,0.3),2.6,0.55))
parts=[shift(seg(7.3,9.6),f) for f in (0.93,0.97,1.02)]; L=min(len(p) for p in parts); c=sum(p[:L] for p in parts)
save('laugh_ghost_echo', reverb(echo(hp(c,300),0.33,0.5,4),2.0,0.4))
o=shift(base,0.5)[:len(base)]; lay=base+0.5*o
save('laugh_shadow_layered', reverb(lay,2.2,0.45))
# 6 skeletons dancing at the crossroads: fuller "ho-ho" laugh (a bit lower), many rhythmic bone clacks, no giggle
y=shift(seg(1.6,6.0),0.88); L=len(y); cl=np.zeros(L)
beat=int(0.19*sr)
for i,s in enumerate(range(0,L-900,beat)):
    k=np.arange(700)/sr; v=0.9 if i%2==0 else 0.55
    cl[s:s+700]+=(np.sin(2*np.pi*1700*k)+0.5*np.sin(2*np.pi*2600*k))*np.exp(-k*80)*v
save('laugh_skeletons_dance', reverb(y+0.45*cl,1.4,0.3))
