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
for i in range(2):
    # The iron slips, bites, and the lock gives a little.
    x = np.zeros(int(sr * .9)); put(x, creak(.42 + .06 * i, 58 + 14 * i, 118, .9) * .75, .03)
    for at, f, a in ((.0, 420, .5), (.45 + .05 * i, 610 + 70 * i, 1.0), (.55 + .05 * i, 980, .45)):
        t = T(.32); put(x, a * sum(q * np.sin(2 * np.pi * f * k * t) * np.exp(-t * d) for k, q, d in ((1, 1, 26), (1.47, .7, 34), (2.31, .5, 44), (3.6, .35, 60))), at); put(x, a * .7 * noise(int(sr * .06), band(2600, .8)) * np.exp(-T(.06) * 70), at)
    put(x, knock(140, .03) * .8, .46 + .05 * i); save(f"pry_{i}", x)
    # Stones moved aside, and small ones running after.
    x = np.zeros(int(sr * 1.1))
    for k in range(5): put(x, knock(r.uniform(170, 420), r.uniform(.010, .022), .8) * r.uniform(.4, 1.0), r.uniform(0, .5))
    for k in range(34): put(x, knock(r.uniform(900, 2600), .004, .9) * r.uniform(.04, .22) , .1 + r.random() ** 1.6 * .85)
    n = int(sr * .8); put(x, noise(n, band(1400, 1.0)) * np.exp(-T(.8)[:n] * 4.5) * .10, .02); save(f"rubble_{i}", x)
    # A spade goes in, and the earth falls beside the hole.
    x = np.zeros(int(sr * .95)); n = int(sr * .22); put(x, noise(n, band(1700, .9)) * np.sin(np.pi * np.arange(n) / n) ** .7 * .5, .01); put(x, knock(118, .022, .5) * .7, .05)
    n = int(sr * .40); put(x, noise(n, band(900, 1.0)) * np.exp(-T(.40)[:n] * 7) * .42, .48 + .04 * i); put(x, noise(n, band(3000, .8)) * np.exp(-T(.40)[:n] * 9) * .14, .52); save(f"dig_{i}", x)
# The bucket goes down, meets the water, and drips on its way up.
x = np.zeros(int(sr * 1.5)); put(x, creak(.5, 40, 58) * .4, 0); put(x, knock(180, .035) * .35, .50); n = int(sr * .35); put(x, noise(n, band(700, .8)) * np.exp(-T(.35)[:n] * 12) * .7, .56)
for k in range(9):
    t = T(.09); f = r.uniform(700, 1500); put(x, np.sin(2 * np.pi * (f * t + f * 3.5 * t * t)) * np.exp(-t * 42) * r.uniform(.1, .32), .75 + k * .075 + r.uniform(0, .03))
save("bucket", x)
print("SOUNDS")
