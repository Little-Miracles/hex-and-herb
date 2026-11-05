"""Academy music (34 s, plays once): haunted-library ambience + old detuned piano.

Wind, wood and door creaks, page rustles, a ghostly "oo", a slow descending
piano line with a real ending. Phone-safe: no sub-bass (<130 Hz), no harsh top.
Made in code, no samples. Run: python3 tool/make_academy_music.py <out_dir>
Then: ffmpeg -i <out_dir>/E_academy_34s.wav -q:a 4 assets/audio/academy_chimes.mp3
"""
import numpy as np, sys
from scipy.io import wavfile
from scipy.signal import butter, lfilter
SR=44100; rng=np.random.default_rng(11); OUT=sys.argv[1]
def bp(x,lo,hi):
    b,a=butter(2,[lo/(SR/2),hi/(SR/2)],btype='band'); return lfilter(b,a,x)
def lp(x,hi):
    b,a=butter(2,hi/(SR/2),btype='low'); return lfilter(b,a,x)
def hp(x,lo):
    b,a=butter(2,lo/(SR/2),btype='high'); return lfilter(b,a,x)
D=34.0; n=int(SR*D); t=np.arange(n)/SR; x=np.zeros(n)
def add(sig,at):
    i=int(at*SR); L=min(len(sig),n-i); x[i:i+L]+=sig[:L]
# drone moved up into phone-audible range (D3/A3/D4) + harmonics so the "weight" is still felt
dr=np.zeros(n)
for f,g in ((146.8,0.45),(220.0,0.25),(293.7,0.15),(440.4,0.05)):
    dr+=g*np.sin(2*np.pi*f*t+0.3*np.sin(2*np.pi*0.2*t))
dr*=0.55+0.45*np.sin(2*np.pi*t/8)**2
x+=lp(dr,900)*0.30
# ghostly "oo" (from A)
oo=bp(rng.standard_normal(n),300,480)*np.clip(np.sin(np.pi*((t-2.5)%16)/3.5),0,1)**2*(((t-2.5)%16)<3.5)
x+=oo*0.9
# old detuned piano (from C), register lifted: melody D4..D5 area, weight octave at D3..
def note(f,dur=2.6,vel=0.33):
    L=int(dur*SR); k=np.arange(L)/SR; s=0
    for det in (0.994,1.0,1.009):
        s=s+np.sin(2*np.pi*f*det*k)+0.35*np.sin(2*np.pi*2*f*det*k)*np.exp(-k*4)+0.12*np.sin(2*np.pi*3*f*det*k)*np.exp(-k*6)
    env=np.clip(k/0.02,0,1)*np.exp(-k*1.4)
    return lp(s*env,2200)*vel
mel=[587.3,554.4,523.3,493.9, 466.2,440.0,  466.2,440.0,415.3,392.0, 370.0,293.7,
     587.3,554.4,523.3,493.9, 523.3,466.2,  440.0,415.3,392.0,370.0, 349.2,329.6, 293.7]
times=[0,1.2,2.4,3.6, 4.8,6.4, 8.0,9.2,10.4,11.6, 12.8,14.0,
       16.5,17.7,18.9,20.1, 21.3,22.9, 24.5,25.7,26.9,28.1, 29.1,30.0, 31.0]
for j,(f,tt) in enumerate(zip(mel,times)):
    last=j==len(mel)-1
    add(note(f,3.0 if last else 2.6),tt); add(note(f/2,3.0,0.22),tt)
# wind (A) a bit stronger
x+=bp(rng.standard_normal(n),250,1100)*(0.5+0.5*np.sin(2*np.pi*t/7))**2*0.10
# wood creak (A) and door creak (C)
def creak(d,f0=180,fs=60):
    k=np.arange(int(d*SR))/SR; f=f0+fs*np.sin(2*np.pi*1.3*k)
    ph=np.cumsum(f)/SR; s=np.sign(np.sin(2*np.pi*ph))*np.exp(-((k-d/2)/(d/3))**2)
    return bp(s,350,2600)*0.18
def door(d):
    k=np.arange(int(d*SR))/SR; f=150+90*k/d+15*np.sin(2*np.pi*3*k)
    ph=np.cumsum(f)/SR; s=((ph)%1-0.5)*np.exp(-((k-d/2)/(d/2.5))**2)
    return bp(s,350,2600)*0.55
add(creak(0.7),1.6); add(door(1.4),6.6); add(creak(0.6),19.4); add(door(1.2),25.0)
# page rustles
def rustle(d):
    L=int(d*SR); k=np.arange(L)/SR
    return bp(rng.standard_normal(L),2000,6500)*np.sin(np.pi*k/d)**2*0.12
add(rustle(0.8),3.1); add(rustle(0.6),10.9); add(rustle(0.7),17.0); add(rustle(0.6),23.6)
# owl (A), lifted slightly
def owl():
    L=int(0.9*SR); k=np.arange(L)/SR; s=np.zeros(L)
    for st,du in ((0,0.25),(0.4,0.45)):
        m=(k>=st)&(k<st+du); kk=k[m]-st; f=480-40*kk/du
        s[m]=(np.sin(2*np.pi*f*kk)+0.3*np.sin(2*np.pi*2*f*kk))*np.sin(np.pi*kk/du)
    return lp(s,1800)*0.35

# phone-safe mastering: cut sub-bass < 130 Hz and harsh top > 7 kHz, gentle compression
fi=int(0.6*SR); x[:fi]*=np.linspace(0,1,fi)
fo=int(3.0*SR); x[-fo:]*=np.linspace(1,0,fo)**1.5
x=hp(x,130); x=lp(x,7000)
x=np.tanh(x/np.max(np.abs(x))*1.6); x=x/np.max(np.abs(x))*0.55
wavfile.write(f"{OUT}/E_academy_34s.wav",SR,(x*32767).astype(np.int16)); print('ok')
