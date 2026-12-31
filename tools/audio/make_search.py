"""Doors, drawers, lids and rummaging, made from nothing but numbers: python3 tools/audio/make_search.py (from the project folder)."""
import numpy as np, wave
from numpy.fft import rfft, irfft
sr = 44100
r = np.random.default_rng(11)
T = lambda s: np.arange(int(sr * s)) / sr
def noise(n, f):
    fr = np.fft.rfftfreq(n, 1 / sr); x = irfft(rfft(r.standard_normal(n)) * f(fr), n); return x / (np.std(x) + 1e-9)
band = lambda a, b: (lambda f: np.exp(-((np.log(np.maximum(f, 1)) - np.log(a)) / b) ** 2))
def put(x, y, at):
    i = int(at * sr); n = min(len(y), len(x) - i)
    if n > 0: x[i:i + n] += y[:n]
def knock(f, long, bright=0.25):
    t = T(long * 4); y = sum(a * np.sin(2 * np.pi * f * k * t + p) * np.exp(-t / long * d) for k, a, d, p in ((1, 1, 1, 0), (1.62, .6, 1.4, 1), (2.41, .45, 1.9, 2), (3.9, .25, 2.8, .5)))
    return y + bright * noise(len(t), band(f * 9, .7)) * np.exp(-t / long * 6)
def creak(long, f0, f1, rough=0.5):
    """Wood or a hinge that sticks and slips."""
    t = T(long); f = f0 + (f1 - f0) * (t / long) ** 0.8 + 6 * np.sin(2 * np.pi * 3.1 * t)
    ph = np.cumsum(f) / sr; slip = (ph % 1.0) ** 6
    y = np.diff(slip, prepend=0); y += rough * noise(len(t), band(f0 * 14, .6)) * slip * 0.06
    fr = np.fft.rfftfreq(len(y), 1 / sr); Y = rfft(y)
    Y *= sum(a * np.exp(-((fr - c) / w) ** 2) for c, w, a in ((520, 130, 1), (1150, 220, .8), (2300, 420, .5), (3900, 700, .22)))
    y = irfft(Y, len(y)); y /= np.max(np.abs(y)) + 1e-9
    return y * np.sin(np.pi * np.clip(t / long, 0, 1)) ** 0.6 * (0.6 + 0.4 * np.sin(2 * np.pi * 5.3 * t + 1))
def save(n, x):
    x = x / np.max(np.abs(x)) * 0.82; e = int(sr * 0.012); x[:e] *= np.linspace(0, 1, e); x[-e * 4:] *= np.linspace(1, 0, e * 4)
    w = wave.open(f"audio/{n}.wav", "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes((x * 32767).astype("<i2").tobytes()); w.close()
for i in range(2):
    x = np.zeros(int(sr * 0.95)); put(x, knock(210 + 30 * i, .030) * .8, .01); put(x, creak(.55 + .1 * i, 34 + 6 * i, 62 + 10 * i) * .62, .07); put(x, knock(150 + 20 * i, .040) * .55, .68 + .06 * i); save(f"open_wood_{i}", x)
    x = np.zeros(int(sr * 0.80)); n = int(sr * .42); y = noise(n, band(900 + 200 * i, .9)) * np.sin(np.pi * np.arange(n) / n) ** .5 * (0.75 + .25 * np.sin(np.arange(n) / sr * 2 * np.pi * 27)); put(x, y * .28, .04)
    put(x, knock(190 + 25 * i, .028) * .9, .47); put(x, knock(330, .018) * .35, .02); save(f"open_drawer_{i}", x)
    x = np.zeros(int(sr * 1.0)); 
    for at, f, a in ((.01, 740 + 60 * i, .8), (.05, 1130, .45), (.72, 520, .5)):
        t = T(.5); put(x, a * sum(q * np.sin(2 * np.pi * f * k * t) * np.exp(-t * d) for k, q, d in ((1, 1, 22), (1.51, .7, 28), (2.27, .55, 36), (3.13, .4, 48), (4.4, .3, 60))), at); put(x, a * .6 * noise(int(sr * .05), band(3800, .6)) * np.exp(-T(.05) * 90), at)
    put(x, creak(.5, 95 + 20 * i, 150, .8) * .34, .15); save(f"open_metal_{i}", x)
for i in range(3):
    x = np.zeros(int(sr * .55))
    for k in range(5):
        n = int(sr * r.uniform(.05, .16)); y = noise(n, band(r.uniform(1500, 4200), .8)) * np.sin(np.pi * np.arange(n) / n) ** 1.5; put(x, y * r.uniform(.12, .32), r.uniform(0, .36))
    for k in range(2): put(x, knock(r.uniform(260, 620), .012, .4) * r.uniform(.15, .35), r.uniform(.05, .4))
    save(f"rummage_{i}", x)
print("SOUNDS")
