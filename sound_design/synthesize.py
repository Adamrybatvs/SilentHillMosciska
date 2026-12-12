"""Run voice.ps1 first, then this file with numpy, scipy and praat-parselmouth."""
from pathlib import Path
import numpy as np
from scipy import signal
from scipy.io.wavfile import write
import parselmouth as pm
from parselmouth.praat import call

root = Path(__file__).resolve().parents[1]
audio = root/'godot/audio'
audio.mkdir(exist_ok=True)
sr = 22050
rng = np.random.default_rng(427)
def save(name, x, peak):
    write(audio/(name+'.wav'),sr,np.round(x*(32767*peak/np.max(abs(x)))).astype('<i2'))

# Source vowel nuclei in the four Polish phrases, MIDI pitches, relative lengths.
score = [
 ([.272,.466,.68,.86,1.18,1.345,1.58,1.93],[50,53,57,55,53,52,50,48],[1,.85,1.25,.78,1,.84,1.44,1.56]),
 ([.27,.46,.74,.935,1.16,1.36],[50,53,57,60,57,55],[1,.95,1.45,.94,1.55,2]),
 ([.22,.56,.76,.98,1.34,1.68,1.89,2.06],[57,55,53,55,57,53,52,48],[1.22,.78,1,.89,1.21,.84,1.32,1.47]),
 ([.22,.56,.77,1.04,1.36,1.57],[50,53,55,52,48,50],[1.14,.91,1.25,.86,1.55,2.32])
]
def sing(index, shift):
    src=pm.Sound(str(root/'out/voice'/f'{index}.wav'))
    man=call(src,'To Manipulation',.005,65,330)
    pitch=call(man,'Extract pitch tier')
    call(pitch,'Remove points between',0,src.duration)
    dur=call(man,'Extract duration tier')
    centers,notes,beats=score[index]
    # Stretch vowels only, leaving the timing of stops and sibilants intact.
    times=[0.]
    scales=[1.]
    for j,c in enumerate(centers):
        radius=min(.062,(c-times[-1])*.8)
        gain=(beats[j]*.389-.19)/(1.65*radius)
        times.extend([c-radius,c-.65*radius,c+.65*radius,c+radius])
        scales.extend([1,1+gain,1+gain,1])
    times.append(src.duration)
    scales.append(1.)
    for t,s in zip(times,scales):
        call(dur,'Add point',t,s)
    t=np.arange(0,src.duration,.004)
    dest=np.cumsum(np.interp(t,times,scales))*.004
    centers=np.interp(centers,t,dest)
    edges=(centers[1:]+centers[:-1])/2
    midi=np.full_like(t,notes[0],dtype=float)
    for edge,diff in zip(edges,np.diff(notes)):
        midi+=diff*(.5+.5*np.tanh((dest-edge)/.037))
    midi+=shift+.139*np.sin(2*np.pi*5.16*dest+.6*np.sin(3*dest))+.056*np.sin(10*dest)
    midi-=.82*np.exp(-np.maximum(dest-centers[0]+.18,0)/.062)
    midi-=np.clip((dest-centers[-1]-.18)*2,0,1.1)
    for time,note in zip(t,midi):
        call(pitch,'Add point',time,440*2**((note-69)/12))
    call([pitch,man],'Replace pitch tier')
    call([dur,man],'Replace duration tier')
    x=call(man,'Get resynthesis (overlap-add)').values[0].copy()
    x=x[:int((centers[-1]+.58)*sr)]
    x=signal.sosfilt(signal.butter(2,[78,8400],fs=sr,btype='bandpass',output='sos'),x)
    env=np.sqrt(np.maximum(0,signal.fftconvolve(x*x,np.ones(1550)/1550,mode='same')))
    x=x/(.022+env)**.59
    x[-2205:]*=np.linspace(1,0,2205)
    return x

lines=[sing(i,0) for i in range(4)]
verse=np.concatenate([np.r_[x,np.zeros(int(sr*gap))] for x,gap in zip(lines,[.32,.81,.45,6.8])])
# Sparse outdoor reflections.
imp=np.zeros(int(sr*.36))
imp[0]=1
for delay,vol in [(.038,.085),(.074,.05),(.121,.034),(.188,.026)]:
    imp[int(sr*delay)]=vol
imp+=rng.normal(0,.0016,len(imp))*np.exp(-np.arange(len(imp))/(sr*.093))
save('wierzba',signal.fftconvolve(verse,imp)[:len(verse)],.86)

# Periodic stereo wind with shared gusts, separate rustle and a low, soft air bed.
length=43
n=length*sr
t=np.arange(n)/sr
def band(low,high):
    y=rng.normal(size=n)
    sos=signal.butter(3,[low,high],fs=sr,btype='bandpass',output='sos')
    z=signal.sosfilt(sos,np.r_[y[-sr:],y])[sr:]
    return z/np.std(z)
def wave(k,p):
    return np.sin(2*np.pi*k*t/length+p)
gust=.63+.14*wave(4,1)+.11*wave(7,3)+.09*wave(2,2)+.045*wave(19,5)
air=band(60,260)*.6+band(240,670)*.19
channels=[]
for side in [-1,1]:
    breeze=(gust+.05*wave(9,side))*(air+.41*band(95,470)+.14*band(400,1350))
    leaves=gust**2*(1+.16*wave(28,side)+.12*wave(51,side))*(.21*band(870,3200)+.07*band(3000,8500))
    channels.append(breeze+leaves)
save('wind',np.column_stack(channels),.64)
print('Singing seconds',len(verse)/sr)
