"""Sound effects: heavy, clean, tuned to the song (F# minor). usage: python3 tools/make_sfx.py"""
import numpy as np, subprocess, wave
SR = 44100; rng = np.random.default_rng(3)
def tt(d): return np.arange(int(d*SR))/SR
def mtof(m): return 440*2**((m-69)/12)
def filt(x, fc, kind='lp', q=1):
    n = len(x); X = np.fft.rfft(x, n+4096); f = np.fft.rfftfreq(n+4096, 1/SR); h = 1/np.sqrt(1+(f/fc)**(4*q)) if kind == 'lp' else 1/np.sqrt(1+(fc/np.maximum(f, 1))**(4*q)); return np.fft.irfft(X*h, n+4096)[:n]
def noise(d, lo, hi): return (lambda x: x/x.std())(filt(filt(rng.normal(size=int(d*SR)), lo, 'hp'), hi))
def sweep(a, b, d, k=1.): t = tt(d); return np.sin(2*np.pi*np.cumsum(a*(b/a)**((t/d)**k))/SR)
def norm(x, g=.9): return x/np.abs(x).max()*g
def pad(x, d): return np.r_[x, np.zeros(max(0, int(d*SR)-len(x)))][:int(d*SR)]
def ring(ms, d, decay, inh=.0): t = tt(d); return sum(np.sin(2*np.pi*mtof(m)*(1+inh*i)*t+i)*np.exp(-t*(decay+i*1.6))/(1+i*.35) for i, m in enumerate(ms))
def air(d, p, lo0, lo1, sharp=1.8):   # moving-band whoosh
    t = tt(d); u = t/d; y = 0
    for i in range(6): fc = lo0*(lo1/lo0)**(i/5); y = y+noise(d, fc*.7, fc*1.5)*np.exp(-((u*5-i)**2)*.7)
    return y*np.where(u < p, u/p, (1-u)/(1-p))**sharp
def room(x, tail, wet):
    x = np.r_[x, np.zeros(int(tail*SR))]; t = tt(tail); out = []
    for s in (1, 2): r = np.random.default_rng(s); ir = filt(r.normal(size=len(t))*np.exp(-t*5/tail), 7000); ir /= np.sqrt((ir**2).sum()); n = len(x)+len(ir); out.append(x+wet*np.fft.irfft(np.fft.rfft(x, n)*np.fft.rfft(ir, n), n)[:len(x)])
    return out
def save(name, L, R=None, g=.9):
    R = L if R is None else R; m = max(np.abs(L).max(), np.abs(R).max()); a = (np.stack([L, R], 1)/m*g*32767).astype('<i2'); f = '/tmp/_%s.wav' % name
    with wave.open(f, 'wb') as w: w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes(a.tobytes())
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', f, '-c:a', 'libvorbis', '-q:a', '5', 'assets/audio/'+name+'.ogg'], check=True)
t = tt(.30); save('jump', *room(sweep(120, 46, .30, .4)*np.exp(-t*16)*.9+air(.30, .16, 700, 6000)*.16, .25, .18), g=.75)
t = tt(.45); save('double', *room(air(.45, .12, 1200, 9500)*.17+pad(ring((85, 92, 97, 104), .45, 9, .0015), .45)*.13+pad(sweep(160, 60, .2, .5)*np.exp(-tt(.2)*20), .45)*.7, .5, .3), g=.8)
save('slam_go', air(.17, .9, 900, 8000, 2.6), g=.6)
d = 1.0; t = tt(d); crack = noise(d, 1500, 12000)*np.exp(-t*75)*1.1+noise(d, 300, 2600)*np.exp(-t*24)*.55
body = np.sin(2*np.pi*(31*t+150/24*(1-np.exp(-24*t))/1.0))*np.exp(-t*4.6)*1.9; grit = noise(d, 2200, 9000)*np.exp(-t*6)*np.abs(filt(rng.normal(size=len(t)), 55))*4*.35
save('slam', *room(np.tanh((crack+body+grit)*1.5)+ring((42, 66, 73, 78), d, 5.5, .002)*.10, 1.0, .33), g=.97)
t = tt(.30); save('land', *room(np.tanh(np.sin(2*np.pi*(44*t+3.4*(1-np.exp(-34*t))))*np.exp(-t*15)*1.3+noise(.30, 500, 5200)*np.exp(-t*20)*.35), .2, .15), g=.8)
d = .8; t = tt(d); save('hit', *room(np.tanh(np.sin(2*np.pi*(38*t+4.5*(1-np.exp(-30*t))))*np.exp(-t*6)*1.8+noise(d, 250, 3000)*np.exp(-t*19)*1.0), .9, .4), g=.92)
save('close', *room(air(.26, .42, 1400, 9000, 2.4), .2, .2), g=.45)
save('pad', *room(air(.7, .2, 350, 7500, 1.6)*.2+sweep(70, 210, .7, .5)*np.exp(-tt(.7)*4)*.55+ring((66, 73, 78, 85), .7, 5)*.09, .6, .3), g=.8)
t = tt(.4); save('burst', *room(noise(.4, 700, 6500)*np.exp(-t*13)*.5+np.sin(2*np.pi*(60*t+2*(1-np.exp(-40*t))))*np.exp(-t*20), .3, .2), g=.7)
save('perfect', *room(ring((90, 97, 102), .28, 17)*.6+pad(noise(.03, 5000, 14000)*np.exp(-tt(.03)*160), .28)*.12, .4, .3), g=.33)
# --- the things on the course
save('flag', *room(pad(noise(.03, 1800, 9000)*np.exp(-tt(.03)*120), .35)*.35+ring((66, 73, 78), .35, 13)*.5, .4, .3), g=.42)
save('hoop', *room(ring((66, 73, 78, 85), .8, 5.5, .0008)*.32+air(.8, .10, 900, 9000)*.16+pad(sweep(180, 70, .16, .5)*np.exp(-tt(.16)*22), .8)*.7, .8, .35), g=.7)
d = 1.1; t = tt(d); k = np.zeros(len(t))
for i in range(46): a = int(rng.uniform(0, .55)**1.7*SR*1.6); f = rng.uniform(1900, 7600); u = tt(.16); q = np.sin(2*np.pi*f*u)*np.exp(-u*rng.uniform(28, 70))*rng.uniform(.15, .7); q = q[:max(0, len(k)-a)]; k[a:a+len(q)] += q      # splinters
save('shatter', *room(np.tanh(noise(d, 900, 11000)*np.exp(-t*26)*1.3+noise(d, 180, 1500)*np.exp(-t*15)*.8+np.sin(2*np.pi*(52*t+3*(1-np.exp(-34*t))))*np.exp(-t*12)*1.2)+k*.42, .7, .3), g=.85)
t = tt(.55); save('thud', *room(np.tanh(np.sin(2*np.pi*(36*t+3.6*(1-np.exp(-30*t))))*np.exp(-t*9)*1.6+noise(.55, 160, 2200)*np.exp(-t*17)*.7), .5, .35), g=.8)
t = tt(.5); save('clank', *room(sum(np.sin(2*np.pi*f*t)*np.exp(-t*q)*a for f, q, a in ((311, 9, .5), (742, 13, .45), (1287, 17, .35), (2110, 24, .25), (3380, 34, .2)))+noise(.5, 1500, 9000)*np.exp(-t*60)*.6+np.sin(2*np.pi*70*t)*np.exp(-t*24)*.8, .3, .2), g=.7)
d = 2.0; t = tt(d+.25); x = noise(d+.25, 900, 7500)*.6+noise(d+.25, 240, 700)*.35; x = x*(1+.35*filt(rng.normal(size=len(t)), 24)/filt(rng.normal(size=len(t)), 24).std()); x += sum(np.sin(2*np.pi*f*t+3*np.sin(2*np.pi*6.5*t+f))*.12 for f in (742, 1287, 1933)); n = int(d*SR); f = int(.25*SR); u = np.linspace(0, 1, f); x[:f] = x[:f]*np.sqrt(u)+x[n:n+f]*np.sqrt(1-u); save('grind', x[:n], g=.5)      # loops
