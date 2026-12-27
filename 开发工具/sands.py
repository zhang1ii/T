"""Foley for weight on dry coral sand. Unpitched filtered noise and discrete shifting grains."""
import numpy as np,wave
from pathlib import Path
root=Path(__file__).parents[1]
rng=np.random.default_rng(1168)
sr=48000
length=int(sr*.435)
t=np.arange(length)/sr
f=np.fft.rfftfreq(length,1./sr)
def bed(lo,hi):
 wavelet=np.fft.rfft(rng.normal(0,1,length))
 env=1./(1.+((lo/(f+.1))**4))/(1.+(f/hi)**5)
 a=np.fft.irfft(wavelet*env)
 return a/np.std(a)
def hit(t0,rate,release):
 u=np.maximum(0,t-t0)
 return (1-np.exp(-u/rate))*np.exp(-u/release)
def save(p,pcm):
 with wave.open(str(p),'wb') as o:
  o.setparams((1,2,sr,0,'NONE',''))
  o.writeframes((pcm*32765).astype('<i2').tobytes())
samples=[]
for i in range(6):
 heavy=rng.uniform(.018,.035)
 heel=hit(.008,.003,rng.uniform(.033,.06))
 toes=hit(rng.uniform(.061,.098),.016,rng.uniform(.04,.084))
 heel2=hit(heavy,.019,.053)
 firm=bed(72,249)*heel*.48
 body=(.17*bed(276,448)+.107*bed(580,991))*(heel*.42+heel2+.47*toes)
 grit=(bed(720,2048)*.137+bed(1930,6615)*.096)*(heel2+.49*heel+1.24*toes)
 grain=rng.normal(0,.239,length)*(rng.uniform(size=length)>.987)
 grain=np.convolve(grain,np.hanning(9),mode="same")*(heel2+toes)
 crunch=bed(610,3044)*.26*hit(.044,.014,.025)
 m=int(rng.integers(72,159))
 pulses=np.interp(t,np.linspace(0,t[-1],m),rng.uniform(.019,1.663,m))
 grit*=pulses*pulses
 air=bed(4300,8910)*.071*hit(.097,.024,.059)
 step=np.tanh(.561*(firm+body+grit+grain+air+crunch))
 step*=.726/np.max(np.abs(step))
 step[-1039:]*=np.linspace(1.,0.,1039)
 save(root/'assets'/f'sand{i}.wav',step)
 samples.append(step)
 print(i,round(10*np.log10(np.mean(step**2)),2))
save(root/'.godot'/'qa'/'sandsteps.wav',np.concatenate(samples))
