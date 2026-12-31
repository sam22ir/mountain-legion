"""The rain of the open land, made from nothing but numbers: python3 tools/audio/make_rain.py (from the project folder)."""
import numpy as np, subprocess
from numpy.fft import rfft, irfft
sr=44100; n=sr*9; r=np.random.default_rng(5)
def noise(f):
    s=rfft(r.standard_normal(n)); fr=np.fft.rfftfreq(n,1/sr); return irfft(s*f(fr),n)
# periodic noise: loops without a seam
soft=noise(lambda f: np.where(f>0,1/np.maximum(f,200)**0.35,0)*(f<9000)*(1-np.exp(-(f/350)**2)))
soft/=np.std(soft)
low=noise(lambda f: np.exp(-((f-260)/200)**2)); low/=np.std(low)
sw=noise(lambda f:(f<0.7)*(f>0)*1.0); sw/=np.std(sw)
x=soft*(1+0.10*sw)+0.35*low
for i in range(1500):
    p=r.integers(0,n); L=r.integers(60,260); f=r.uniform(1400,5200)
    t=np.arange(L*6)/sr; d=np.sin(2*np.pi*f*t)*np.exp(-t*sr/L)*r.uniform(0.3,2.2)
    x[(p+np.arange(len(d)))%n]+=d
x=x/np.max(np.abs(x))*0.8
import wave
w=wave.open('/tmp/rain.wav','wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes((x*32767).astype('<i2').tobytes()); w.close()
subprocess.run(['ffmpeg','-y','-loglevel','error','-i','/tmp/rain.wav','-c:a','libvorbis','-q:a','3','audio/rain.ogg'],check=True)
