"""Grey Tail · Ropeway suite. Original score, no samples.
Run with Python 3, numpy and a libvorbis build of ffmpeg.
python ropeway.py path/to/ffmpeg path/to/game/assets/audio
"""
import math
from pathlib import Path
import subprocess
import sys
import wave
import numpy as np

SR = 44100
TAU = math.tau
OUT = Path(sys.argv[2])
FF = sys.argv[1]
OUT.mkdir(exist_ok=True, parents=True)
rng = np.random.default_rng(386)
sin, exp = np.sin, np.exp

def ramp(x):
    x = np.clip(x, 0., 1.)
    return x*x*(3.-2.*x)

def noise(t, frequency):
    # Interpolated lattice noise. No input recordings.
    count = int(t[-1]*frequency) + 2
    return np.interp(t*frequency, np.arange(count), rng.standard_normal(count))

def hz(n):
    return 440 * 2.0**((n-69)/12)

def clock(seconds):
    return np.arange(round(SR*seconds))/SR

class Take:
    def __init__(self, seconds, loop=True):
        self.loop = loop
        self.x = np.zeros((round(seconds*SR), 2), dtype=np.float32)

    def play(self, at, x, gain, pan=0):
        start = round(at*SR)
        if self.loop:
            start %= len(self.x)
        end = min(start + len(x), len(self.x))
        k = end - start
        pan = (pan+1)*math.pi*.25
        for ch, w in enumerate((math.cos(pan), math.sin(pan))):
            self.x[start:end,ch] += x[:k]*(gain*w)
            if self.loop and k < len(x):
                self.x[:len(x)-k,ch] += x[k:]*(gain*w)

    def note(self, at, n, gain=.1, inst='lute', length=1, pan=0):
        f = hz(n)
        g = gain*rng.uniform(.91, 1.05)
        if inst in ('lute', 'felt', 'bell', 'bass'):
            # Individual partial envelopes, contact noise and inharmonicity.
            t = clock(length)
            phase = TAU*f*t
            if inst=='bell':
                a = [(1,1,4.2), (2.002,.29,6), (2.953,.18,6), (5.12,.083,12), (7.35,.057,20)]
            elif inst=='felt':
                a = [(1,1,3.7),(2,.40,6),(3.004,.14,7),(4.01,.07,18),(7,.024,21)]
            elif inst=='bass':
                a = [(1,1,3.1),(2,.56,4.6),(3,.22,5.6),(4,.10,12),(5,.05,22)]
            else:
                a = [(1,1,4.4),(2.0008,.53,6),(3.003,.30,9),(5.006,.17,15),(6.018,.048,13),(8.05,.04,22)]
            x = np.zeros_like(t)
            for k, amp, decay in a:
                if k*f < .42*SR:
                    x += amp*exp(-t*decay/length)*sin(phase*k)
            if inst in ('bell','lute','felt'):
                x += .24*sin(phase*1.0027)*exp(-t*4/length)
            x += noise(t, 4100)*exp(-t*131)*.092
            x *= ramp(t/(.0025 if inst!='felt' else .008))*ramp((length-t)/.083)
        elif inst=='reed':
            t = clock(length+.18)
            phase = TAU*(f*t-.002*f*(1.-exp(-35*t))+.054*sin(TAU*4.8*t)*ramp(t/.33))
            x = sin(phase)+.205*sin(2*phase)+.094*sin(3*phase)+.026*sin(5*phase)
            x = x*(1.+noise(t, 9)*.028)+noise(t, 5500)*(.012+.13*exp(-37*t))
            x *= ramp(t/.047)*ramp((length+.18-t)/.217)*(.89+.16*sin(TAU*2*t))
        elif inst=='bow':
            t = clock(length+.66)
            phase = TAU*(f*t+.048*sin(TAU*4.63*t))
            x = sin(phase)+.35*sin(TAU*f*1.005*t)+.32*sin(2*phase+.3)+.15*sin(3*phase+.68)+.07*sin(4*phase)
            x *= ramp(t/.26)*ramp((length+.66-t)/.8)*(.8+.1*noise(t, 3))
        self.play(at, x, g, pan)

    def drum(self, at, f, gain, pan=0., size=.44, brush=.18):
        t = clock(size)
        x = sin(TAU*(f*t+.79*(1-exp(-t*48))))*exp(-5*t/size)
        x += .36*sin(TAU*f*1.569*t)*exp(-8*t/size)
        x += .17*sin(TAU*f*2.21*t)*exp(-13*t/size)
        x += (noise(t, 5300)*.7+noise(t, 900)*.62)*exp(-26*t/size)*brush
        self.play(at,x*ramp(t/.001)*ramp((size-t)/.035),gain,pan)

    def room(self, amount=.24, second=1.7):
        dry = self.x.copy()
        for d, a in ((.027,.22),(.052,.29),(.117,.21),(.184,.18),(.379,.15)):
            k = int(d*SR)
            if self.loop:
                self.x += np.roll(dry[:,::-1],k,axis=0)*(a*amount)
            else:
                self.x[k:] += dry[:-k,::-1]*(a*amount)
        t = clock(second)
        # Sparse early reflections and an increasingly dark, diffuse tail.
        env = exp(-t*5.6/second)*ramp(t/.053)
        for ch in range(2):
            ir = (noise(t,5800)*exp(-t*2.8)+noise(t,3100)*.65)*env
            ir *= amount/np.sqrt(ir@ir)
            n = len(dry) if self.loop else len(dry)+len(ir)
            wet = np.fft.irfft(np.fft.rfft(ir,n)*np.fft.rfft(.69*dry[:,ch]+.31*dry[:,1-ch],n),n)
            self.x[:,ch] += wet[:len(self.x)]

    def render(self, name, peak=.65, drive=1.28):
        if not self.loop:
            self.x[-int(SR*.15):] *= ramp(np.linspace(1,0,int(SR*.15)))[:,None]
        self.x -= self.x.mean(axis=0)
        self.x = np.tanh(self.x*(drive/abs(self.x).max()))
        self.x *= peak / abs(self.x).max()
        print(name,'duration',len(self.x)/SR,'peak',round(20*np.log10(peak),1),'rms',round(10*np.log10((self.x**2).mean()),1),flush=True)
        if self.loop:
            subprocess.run([FF, '-v','error','-nostdin','-y','-f','f32le','-ac','2','-ar',str(SR),'-i','pipe:0','-c:a','libvorbis','-q:a','5','-map_metadata','-1',str(OUT/(name+'.ogg'))],input=self.x.astype('<f4').tobytes(),check=True)
        else:
            with wave.open(str(OUT/(name+'.wav')),'wb') as w:
                w.setparams((2,2,SR,0,'NONE','not compressed'))
                w.writeframes((32767*self.x).astype('<i2').tobytes())


# A rising fifth with a two-step answer is passed from the gate chimes to
# the flute and later heard, in half time, on the floor of the mine.
CHORDS = {
    'D': (38, 50,57,62,66,69), 'G':(43, 50,55,59,62,69),
    'Bm':(35, 47,54,59,62,66), 'A':(33, 52,57,61,64,69),
    'Em':(40, 52,55,59,64,66), 'F#m':(42, 49,54,57,61,64),
    'D/F#':(42, 50,57,62,66,69), 'As':(33, 52,57,62,64,69),
    'G/B':(35, 50,55,59,62,67), 'D/A':(33, 50,54,57,62,64),
}

THEME = [
    [(0,74,2.3),(3,81,1.45),(5,78,.82)],
    [(0,76,1.34),(1.7,74,1.05),(3,71,1.95)],
    [(0,69,1.85),(2,71,.8),(3,74,1.55),(5,76,.82)],
    [(0,73,3.5)],
    [(0,71,1.8),(2,74,.85),(3,79,1.7),(5,78,.9)],
    [(0,76,1.03),(1.5,74,1.08),(3,69,1.9)],
    [(0,67,1.6),(2,69,.86),(3,71,1.61),(5,69,.78)],
    [(0,69,3.4)],
]
BRIDGE = [
    [(0,78,1.55),(2,79,.74),(3,78,1.55),(5,74,.75)],
    [(0,71,2.36),(3,67,2.12)],
    [(0,66,2.53),(3,69,1.5),(5,73,.8)],
    [(0,76,4.1),(5,73,.72)],
    [(0,74,1.98),(2,76,.73),(3,79,2.0)],
    [(0,78,2.06),(3,73,.9),(4,69,1.61)],
    [(0,71,2.1),(3,74,1.7),(5,76,.85)],
    [(0,74,3.9)],
]
ENDING = [
    [(0,81,1.75),(2,79,.82),(3,78,1.66),(5,76,.76)],
    [(0,74,2.27),(3,71,1.68),(5,69,.8)],
    [(0,66,1.78),(2,69,.74),(3,74,1.73),(5,78,.75)],
    [(0,76,2.1),(3,73,1.82)],
    [(0,71,1.7),(2,74,.76),(3,79,2.2)],
    [(0,76,2.24),(3,73,1.68),(5,69,.73)],
    [(0,74,4.41)],[(3,69,.83),(4,71,.83),(5,73,.83)]
]
def station():
    a = Take(72)
    circle = 'D G D/F# A G D/F# Em As'.split()
    middle = 'Bm G D/A A Em F#m G As'.split()
    out = 'D G/B D/F# A G A D As'.split()
    paths = (circle, circle, middle, middle, circle, out)
    for bar in range(48):
        section, i = divmod(bar,8)
        when = bar*1.5
        chord = CHORDS[paths[section][i]]
        # A gently displaced plucked accompaniment with alternate picking.
        stroke = ([1,2,4,3,2,4],[1,3,4,2,3,5],[2,4,5,3,2,4],[1,2,3,4,5,2])[bar%4]
        for j, k in enumerate(stroke):
            if (section in (0,3,5) and j in (1,4) and i%2==0) or (i==7 and j>3): continue
            a.note(when+j*.25+rng.uniform(.012,.030),chord[k],(.136 if j%3==0 else .076),'lute',1.18,-.32)
        a.note(when, chord[0], .267,'bass',1.55,.024)
        if section not in (0,3):
            a.note(when+.75,chord[0]+7,.147,'bass',.93,0.)
        if section in (1,2,4,5):
            for n, pan in zip(chord[2:5],[-.68,.0,.73]):
                a.note(when,n,.05,'bow',1.32,pan)
            a.drum(when,92,.15,-.13)
            if i%4!=3:
                a.drum(when+.75,176,.078,.37,.195,.62)
                a.drum(when+1.25,293,.036,.31,.081,.94)
        tune = (THEME,THEME,BRIDGE,BRIDGE,THEME,ENDING)[section][i]
        for j, n, length in tune:
            t = when + j*.25
            if section in (1,2,4,5):
                a.note(t+.009,n,.169,'reed',length*.25,-.07)
                if j==0 or (section==4 and j==3):
                    a.note(t,n+12,.042,'bell',1.72,.37)
            else:
                a.note(t,n,.197,'felt',1.04+length*.195,.18)
                if j in (0,3):
                    a.note(t+.012,n+12,.075,'bell',1.79,-.12)
        if i%2 and section in (3,4,5):
            for j,k in zip([2.4,3.8,4.75], [4,5,3]):
                a.note(when+j*.25,chord[k]+12,.069,'lute',.91,.58)
    a.room(.278,1.97)
    a.render('station')

def depths():
    # 32 slow bars in B minor. The pressure stem has no pitched bass,
    # so it is free to enter on a change of room without re-starting the pad.
    a = Take(96)
    for bar, label in enumerate(('Bm G D/F# Em Bm A Em F#m Bm G/B Em G F#m D/A G As '+
                                 'Bm D/A G Em Bm G A F#m G Em G D/A Bm Em As F#m').split()):
        start = 3.*bar
        c = CHORDS[label]
        a.note(start,c[0],.146,'bow',2.87,-.05)
        a.note(start+.19,c[2],.068,'bow',2.89,-.6)
        a.note(start+.47,c[3],.049,'bow',2.96,.64)
        for j,k in enumerate(([1,0,2,0,3,0],[1,3,0,2,0,0],[0,0,2,1,3,0],[1,0,3,0,0,0])[bar%4]):
            if k:
                a.note(start+j*.5,c[k],.091,'felt',1.72,(-.19 if j%2==0 else .31))
        if bar%8 in (0,1,4,5):
            for j,n,d in THEME[bar%8]:
                a.note(start+j*.5,n-12,.104,'bell',2.54,.24)
                a.note(start+j*.5+.375,n,.021,'bell',1.47,-.53)
        if bar%8==3 or (bar>14 and bar%2):
            a.note(start+.84,c[5],.044,'reed',1.66,-.27)
        # Distant water and shifting air.
        t = clock(4.69)
        x = (.24*noise(t,1030)+noise(t,152)+.12*noise(t,2650))*np.sin(t*math.pi/t[-1])**2
        a.play(start,x,.019, .53 if bar%2 else -.61)
        for j in range(bar%3):
            t = clock(.51)
            f = rng.uniform(440,1130)
            drop = sin(TAU*f*(t+.12*t**2-.0017*(1.-exp(-201*t))))*exp(-t*26)
            a.play(start+.47+j*.75+rng.uniform(0,.4),drop*ramp(t/.003),.045,rng.uniform(-.91,.91))
    a.room(.54,3.7)
    a.render('below', .49, 1.09)
    b = Take(24)
    for bar in range(16):
        for j in range(12):
            idx = (bar%4)*12+j
            t = 1.5*bar+j*.125
            if j in (0,6) or (j==10 and bar%2):
                b.drum(t,75,.41 if j==0 else .29,-.05,.53,.12)
            if j in (3,8) or (bar%4==3 and j in (5,9,11)):
                b.drum(t,148 if j==3 else 183,.26,.27,.33,.27)
            if (j in (0,3,6,7,9) or idx%13==1):
                b.drum(t+.012,336,.088,-.34,.118,.92)
            if idx in (1,25,33,36,46):
                b.note(t,(59 if j==1 else 66),.097,'lute',.58,-.46)
    b.room(.295,1.65)
    b.render('pulse',.637,1.25)

def mechanisms():
    a = Take(1.23,False)
    for at in (.003,.079,.526,.553,.694):
        a.drum(at,72,.41,0,.405,.93)
        a.drum(at,171,.24,.12,.23,.21)
    t = clock(.61)
    a.play(0,(noise(t,1700)*.16+noise(t,290)*.44+noise(t,104)*.32)*ramp(t/.09)*ramp((.61-t)/.089),.39)
    for i in range(13):
        at = .108+i*.021+.0011*i*i
        a.drum(at,286+i*3,.112,(-.39 if i%2 else .39),.085,.97)
        a.note(at+.008,77+(i%2)*7,.028,'bell',.37,.21)
    a.room(.39,1.18)
    a.render('ratchet',.63)
    for i in range(3):
        a = Take(.22,False)
        a.drum(.001, 125+i*4,.315,0,.13,.25)
        a.drum(.028,256-i*7,.15,0,.084,.51)
        t = clock(.11)
        a.play(.004,(.41*noise(t,7100)+.57*noise(t,1480))*ramp(t/.012)*exp(-t*31),.25)
        a.room(.31,.23)
        a.render('step'+str(i+1),.264)
    a = Take(3.97, False)
    for j,n in enumerate((62,69,74,78,81,86)):
        at = .038+j*.118
        a.note(at,n,.151,'lute',1.69,-.38+.132*j)
        a.note(at+.01,n+12,.055,'bell',2.49,.34-.131*j)
    for n in (38,50,57,64,66):
        a.note(.44,n,.073,'bow',1.79,0.)
    a.room(.37,2.1)
    a.render('arrival',.59)
    a = Take(2.86,False)
    for j,n in enumerate((66,62,59,54)):
        a.note(.01+j*.238,n,.14,'felt',1.77,.12*j-.23)
    a.note(.39,35,.16,'bow',1.36)
    a.room(.36,1.82)
    a.render('empty',.46)
    a = Take(.79,False)
    for at,n in ((0,70),(.047,68),(.17,76)):
        a.drum(at,185,.216,-.12,.26,.73)
        a.note(at+.009,n,.055,'bell',.55,.28)
    a.room(.20,.69)
    a.render('latch',.448)
    a = Take(.62,False)
    for at,n in ((0,54),(.065,66),(.104,69)):
        a.drum(at,262,.131,.03,.082,.65)
        a.note(at+.006,n,.071,'lute',.42,-.29)
    a.room(.27,.64)
    a.render('fold',.33)

def rail():
    a = Take(2.39,False)
    t = clock(2.39)
    # Two wheels crossing each joint. Invert the dolly's acceleration curve.
    for i in range(7):
        for wheel in (0.,1.14):
            distance = .68+wheel+3.85*i
            if distance>24.: continue
            at = 2.35*(math.sqrt(2.25+4.*distance/25.)-1.5)
            g = .26 if wheel==0 else .173
            a.drum(at,86+i*4,g,.29-wheel*.43,.28,.35)
            a.drum(at+.016,201+i*11,g*.62,-.12,.143,.31)
            a.note(at+.007,78-(i%2)*4,g*.13,'bell',.23,.32)
    for side in (-1,1):
        wind = (.78*noise(t,185)+.48*noise(t,587)+.15*noise(t,2300))*(.53+.37*np.sin(t*2.3))
        rumble = (.43*noise(t,156)+.31*noise(t,843)+.12*noise(t,3771))
        rumble *= .63+.23*sin(TAU*(5.18*t+.55*t*t))
        x = sin(TAU*(66*t+10*t*t))+.29*sin(TAU*(244*t+41*t*t))
        # Bridge, tunnel mouth, approach to the first platform.
        x *= .16+.18*ramp((t-.54)/.6)
        hiss = sin(TAU*314*t+206*t*t)+.54*sin(TAU*1247*t+.56*sin(TAU*5.34*t))
        hiss *= .054*exp(-8*(t-1.36)**2)
        a.play(0.,(wind*.64+rumble+hiss+x)*ramp(t/.16)*ramp((2.38-t)/.36),.169,side*.73)
    a.room(.41,1.36)
    a.render('rail',.539,1.44)

def cues():
    # Carved switches, brass fittings and small fragments. The touch and
    # release have different resonant pitches, as do hits and air swings.
    a = Take(.19,False)
    a.drum(.002,370,.32,.04,.077,.49)
    a.note(.007,83,.071,'bell',.127,-.18)
    a.drum(.037,673,.158,.04,.067,.36)
    a.room(.13,.14)
    a.render('sfx_click',.36)
    a = Take(.41,False)
    for j,n in enumerate((78,86)):
        a.note(.005+.074*j,n,.21,'bell',.312,-.17+.34*j)
        a.note(.004+.074*j,n-12,.095,'lute',.219,.19-.35*j)
    a.drum(.004,497,.105,-.22,.075,.69)
    a.room(.28,.41)
    a.render('sfx_pickup',.48)
    a = Take(.61,False)
    for j,n in enumerate((62,66,69,78)):
        a.note(.009+j*.098,n,.22,'felt',.38,-.27+j*.145)
    a.room(.24,.51)
    a.render('sfx_heal',.443)
    a = Take(.79,False)
    for j,n in enumerate((74,81)):
        a.note(.012+j*.14,n,.13,'bell',.58,.18-.36*j)
    a.drum(.021,229,.091,.05,.13,.57)
    a.room(.36,.53)
    a.render('sfx_extract',.38)
    a = Take(.271,False)
    t = clock(.205)
    x = (noise(t,618)*.66+noise(t,4195)*.32+noise(t,9221)*.081)*exp(-((t-.086)*22)**2)
    x += sin(TAU*(290*t-487*t**2))*exp(-((t-.091)*16)**2)*.41
    a.play(.002,x,.36,-.21)
    a.play(.013,x,.268,.54)
    a.drum(.013,157,.167,0,.071,.49)
    a.room(.184,.251)
    a.render('sfx_attack',.5,1.96)
    a = Take(.33,False)
    a.drum(.001,148,.55,-.07,.167,.77)
    a.drum(.012,74,.64,.08,.26,.18)
    a.drum(.024,379,.34,.27,.094,.7)
    for j,n in enumerate((82,87,91)):
        a.note(.015+j*.008,n,.076,'bell',.161,-.37+j*.33)
    a.room(.304,.385)
    a.render('sfx_hit',.72,2.45)
    a = Take(.51,False)
    a.drum(.001,76,.446,-.04,.273,.61)
    a.drum(.035,169,.34,.13,.117,.67)
    t = clock(.345)
    x = sin(TAU*(321*t-570*t**2+535*t**3))+.31*sin(TAU*(646*t-1142*t**2+1070*t**3))
    a.play(.017,x*ramp(t/.024)*exp(-t*12),.315)
    a.room(.23,.36)
    a.render('sfx_hurt',.61,1.53)
    a = Take(.79,False)
    a.drum(.006,112,.464,0.,.295,.33)
    a.note(.028,62,.147,'lute',.59,-.17)
    a.note(.081,54,.125,'felt',.49,.13)
    a.note(.169,47,.15,'felt',.545,.24)
    for j in range(11):
        a.drum(.075+j*.019+rng.uniform(.001,.016),rng.uniform(219,790),.072,rng.uniform(-.57,.57),.068,.95)
    a.room(.28,.68)
    a.render('sfx_death',.56,1.66)
    a = Take(1.09,False)
    t = clock(.881)
    a.drum(.003,61,.699,0,.746,.74)
    for j in range(4):
        x = (noise(t,172)*.72+noise(t,1484)*.21+noise(t,11247)*.17*exp(-t*34))*exp(-t*6)
        a.play(.024+.013*j,x*ramp(t/.017),.361,-.64+.37*j)
    for j in range(17):
        a.drum(.087+j*.029+rng.uniform(.02,.051),rng.uniform(116,530),.153,rng.uniform(-.71,.71),.157,.84)
    a.room(.51,1.46)
    a.render('sfx_explosion',.76,2.36)


def actions():
    # Tiny tuned transients: a bright snap, a wider low chord, two latches.
    global rng
    rng = np.random.default_rng(46706)
    a = Take(.49,False)
    a.drum(.003,128,.53,-.05,.175,.99)
    a.drum(.009,77,.4,.04,.212,.26)
    t = clock(.21)
    sweep = sin(TAU*(155*t+2.77*(1.-exp(-t*328))))*exp(-t*59)
    sweep += .37*noise(t,13280)*exp(-t*85)
    a.play(.003,sweep*ramp(t/.0005),.66)
    a.note(.053,94,.048,'bell',.236,.37)
    a.drum(.091,574,.098,-.15,.048,.29)
    a.room(.236,.45)
    a.render('snap',.57,1.91)
    a = Take(.62,False)
    a.drum(.004,61,.58,0,.39,.85)
    a.drum(.001,97,.48,.03,.243,.56)
    t = clock(.27)
    for j in range(3):
        x = .61*noise(t,2680)+noise(t,889)*.5+.24*noise(t,9468)
        x += .31*sin(TAU*(168*t+.86*(1-exp(-t*245))))
        a.play(.002+.006*j,x*exp(-t*(32-j*3))*ramp(t/.001),.369,.54*(j-1))
    a.drum(.107,250,.15,-.25,.083,.81)
    a.room(.318,.726)
    a.render('chord',.63,2.12)
    a = Take(.46,False)
    t = clock(.185)
    a.play(.002,(noise(t,8296)+noise(t,3312)*.4)*exp(-((t-.044)*30)**2),.148,-.32)
    a.drum(.007,559,.26,-.25,.057,.88)
    a.drum(.104,235,.32,.09,.118,.71)
    a.drum(.136,472,.24,.15,.088,.62)
    a.note(.14,88,.052,'bell',.184,.24)
    a.room(.136,.22)
    a.render('slide',.384)
    a = Take(.28,False)
    a.drum(.004,280,.254,.01,.09,.75)
    a.drum(.017,670,.237,-.02,.09,.47)
    a.note(.022,91,.075,'bell',.186,.16)
    a.render('ready',.34)

if __name__=='__main__':
    station()
    depths()
    mechanisms()
    cues()
    rail()
    actions()
