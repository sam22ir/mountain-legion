"""Makes every sound in the game from noise and sines, so none of it belongs to anyone else.

    python3 tools/audio/make_sounds.py
"""
import os
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt, fftconvolve

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "audio")
SR = 32000
R = np.random.default_rng(54)


def t(sec):
    return np.arange(int(sec * SR)) / SR


def noise(sec):
    return R.normal(0, 1, int(sec * SR))


def band(x, lo, hi, order=2):
    if lo and hi:
        return sosfilt(butter(order, [lo, hi], "band", fs=SR, output="sos"), x)
    if lo:
        return sosfilt(butter(order, lo, "high", fs=SR, output="sos"), x)
    return sosfilt(butter(order, hi, "low", fs=SR, output="sos"), x)


def env(sec, attack, decay, power=1.0):
    x = t(sec)
    return np.minimum(x / max(attack, 1e-4), 1) * np.exp(-np.maximum(x - attack, 0) / decay) ** power


def add(a, b, at=0.0, k=1.0):
    i = int(at * SR)
    n = max(len(a), i + len(b))
    out = np.zeros(n)
    out[: len(a)] += a
    out[i: i + len(b)] += b * k
    return out


def valley(sec, decay, dark=1800):
    """The tail of a valley: noise that dies slowly, with a few hills answering."""
    x = band(noise(sec), 90, dark) * np.exp(-t(sec) / decay)
    for d, k in ((0.09, 0.5), (0.21, 0.4), (0.38, 0.3), (0.62, 0.16)):
        if d < sec:
            i = int(d * SR)
            m = len(x) - i
            x[i:] += k * band(R.normal(0, 1, m), 90, dark * 0.6) * np.exp(-np.arange(m) / SR / (decay * 0.5))
    x[0] = 1
    return x / np.sqrt((x ** 2).sum())


def save(name, x, peak=0.9, fade=0.01):
    x = np.asarray(x, float)
    n = int(fade * SR)
    x[-n:] *= np.linspace(1, 0, n)
    x = np.tanh(x / np.abs(x).max() * 1.15)
    x = x / np.abs(x).max() * peak
    wavfile.write(os.path.join(OUT, name + ".wav"), SR, (x * 32767).astype("int16"))


def shot(crack, body, low, tail, seed):
    n = 1.5
    c = band(noise(0.05), 2200, 12000) * env(0.05, 0.0003, 0.006) * crack
    b = band(noise(0.35), 180, 2600) * env(0.35, 0.001, 0.035) * body
    f = 120 * np.exp(-t(0.4) * 9) + 42
    l = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(0.4, 0.002, 0.09) * low
    dry = add(add(c, b), l)
    dry = np.tanh(dry * 1.8)
    wet = fftconvolve(dry, valley(n, 0.32, 1500))[: int(n * SR)]
    return add(dry, wet / np.abs(wet).max(), 0.0, tail)


os.makedirs(OUT, exist_ok=True)
for i in range(3):
    save(f"rifle_{i}", shot(1.2 + 0.1 * i, 1.0, 1.25, 0.55, i))
for i in range(3):
    save(f"smg_{i}", shot(0.8, 0.9, 0.6, 0.26, i)[: int(0.8 * SR)], 0.8, 0.25)
for i in range(2):
    x = band(shot(0.4, 0.8, 1.0, 0.9, i), 60, 900)
    save(f"far_{i}", x, 0.7)


def click(f, dec, k=1.0, sec=0.08):
    return (np.sin(2 * np.pi * f * t(sec)) * 0.4 + np.sin(2 * np.pi * f * 2.76 * t(sec)) * 0.3 + band(noise(sec), 1500, 9000) * 0.5) * env(sec, 0.0004, dec) * k


bolt = add(add(add(click(1900, 0.010), click(1300, 0.014), 0.10), band(noise(0.12), 1200, 5000) * env(0.12, 0.04, 0.03) * 0.25, 0.14), click(1000, 0.018, 1.2), 0.30)
save("bolt", add(bolt, click(2300, 0.012), 0.40), 0.55)
rel = click(900, 0.012, 0.6)
for i, at in enumerate((0.45, 0.62, 1.05, 1.22, 1.65, 1.82)):
    rel = add(rel, click(1500 + 170 * i, 0.012, 0.8), at)
rel = add(add(rel, band(noise(0.12), 1200, 5000) * env(0.12, 0.05, 0.03) * 0.25, 2.15), click(1000, 0.02, 1.3), 2.35)
save("reload", rel, 0.5)
save("dry", add(click(2600, 0.006), click(1700, 0.008, 0.5), 0.03), 0.4)
for i in range(4):
    a = band(noise(0.16), 250, 2400 + 300 * i) * env(0.16, 0.006, 0.028)
    b = band(noise(0.12), 1500, 6000) * env(0.12, 0.012, 0.02) * 0.25
    save(f"step_{i}", add(a, b, 0.018), 0.6)
for i in range(2):
    f = 150 + 30 * i
    save(f"step_wood_{i}", add(np.sin(2 * np.pi * f * t(0.18)) * env(0.18, 0.002, 0.03), band(noise(0.1), 400, 2200) * env(0.1, 0.002, 0.012) * 0.5), 0.6)
for i in range(2):
    save(f"dirt_{i}", band(noise(0.3), 120, 1900) * env(0.3, 0.001, 0.045), 0.6)
    ring = np.sin(2 * np.pi * np.cumsum(np.linspace(3600 - 500 * i, 2100, int(0.35 * SR))) / SR) * env(0.35, 0.002, 0.08) * 0.35
    save(f"stone_{i}", add(band(noise(0.2), 900, 7000) * env(0.2, 0.0005, 0.022), ring), 0.6)
    save(f"flesh_{i}", add(band(noise(0.2), 80, 800) * env(0.2, 0.001, 0.03), band(noise(0.1), 1200, 4000) * env(0.1, 0.004, 0.015) * 0.25), 0.7)
save("knife", add(band(noise(0.25), 2500, 9000) * env(0.25, 0.05, 0.04) * 0.6, band(noise(0.2), 100, 900) * env(0.2, 0.002, 0.04), 0.09), 0.6)
save("cloth", band(noise(0.35), 500, 4200) * env(0.35, 0.09, 0.06), 0.35)
save("whiz", band(noise(0.22), 1800, 7000) * np.exp(-((t(0.22) - 0.07) / 0.03) ** 2), 0.5)
save("tick", add(click(3000, 0.012), click(2100, 0.012, 0.6), 0.09), 0.5)
save("lock", add(add(click(700, 0.03, 1.2), click(1500, 0.02), 0.12), band(noise(0.6), 300, 1400) * env(0.6, 0.15, 0.15) * 0.3, 0.2), 0.7)
b = np.tanh(add(band(noise(1.2), 40, 1400) * env(1.2, 0.002, 0.16) * 2, np.sin(2 * np.pi * np.cumsum(70 * np.exp(-t(1.0) * 3) + 26) / SR) * env(1.0, 0.003, 0.3) * 1.6) * 1.6)
save("blast", add(b, fftconvolve(b, valley(2.6, 0.7, 900))[: int(2.6 * SR)], 0, 0.9), 0.95, 0.4)


def voice(f0, f1, sec, vowel, k=1.0):
    """A shout without words: a buzzing source through two formants."""
    f = np.linspace(f0, f1, int(sec * SR)) * (1 + 0.012 * np.sin(2 * np.pi * 6 * t(sec)))
    ph = np.cumsum(f) / SR
    src = 2 * (ph % 1) - 1 + 0.12 * noise(sec)
    out = sum(band(src, a * 0.85, a * 1.18) * g for a, g in vowel)
    return out * np.minimum(t(sec) / 0.03, 1) * np.minimum((sec - t(sec)) / 0.07, 1) * k


A = ((750, 1.0), (1250, 0.7), (2600, 0.25))
E = ((520, 1.0), (1850, 0.5), (2500, 0.3))
O = ((480, 1.0), (850, 0.6), (2500, 0.12))
save("shout", band(add(voice(190, 250, 0.20, E), voice(255, 175, 0.34, A, 1.2), 0.24), 250, 3600), 0.6)
save("huh", band(voice(125, 165, 0.26, O), 180, 2800), 0.45)

# Interface
save("take", add(click(1200, 0.02, 0.6), click(1800, 0.03, 0.5), 0.07), 0.4)
x = sum(np.sin(2 * np.pi * f * t(1.0)) * k for f, k in ((110, 1), (164.8, 0.5), (116.5, 0.6))) * env(1.0, 0.01, 0.25)
save("spotted", add(x, band(noise(0.3), 60, 300) * env(0.3, 0.002, 0.08) * 2), 0.6)
beep = np.sign(np.sin(2 * np.pi * 760 * t(0.07))) * 0.3
r = band(noise(1.3), 700, 2600) * 0.35
for i, at in enumerate((0.1, 0.22, 0.42, 0.62, 0.74, 0.86)):
    r = add(r, beep, at)
save("radio", band(r, 500, 2800), 0.35)


# Wind and evening insects, made to loop.
def loop(x, cross):
    n = int(cross * SR)
    k = np.linspace(0, 1, n)
    head = x[:n] * np.sqrt(k) + x[-n:] * np.sqrt(1 - k)
    return np.concatenate([head, x[n:-n]])


sec = 15.0
slow = 0.55 + 0.45 * np.interp(t(sec), np.arange(0, 16), R.random(16))
wind = band(noise(sec), 130, 620) * slow + band(noise(sec), 500, 1400) * slow ** 3 * 0.35
cr = np.zeros(int(sec * SR))
for f, rate, k in ((4300, 2.3, 0.05), (4750, 1.7, 0.035)):
    gate = (np.sin(2 * np.pi * rate * t(sec)) > 0.35) * (0.5 + 0.5 * np.sin(2 * np.pi * 42 * t(sec)))
    cr += np.sin(2 * np.pi * f * t(sec)) * band(gate, None, 200) * k
w = loop(wind + cr * np.abs(wind).max() * 0.9, 1.5)
wavfile.write(os.path.join(OUT, "wind.wav"), SR, (w / np.abs(w).max() * 0.5 * 32767).astype("int16"))


# Two layers of music over one 16-beat bar: a drone with a reed line, and a frame drum for danger.
beat = 60 / 96
bars = 8
N = int(beat * 4 * bars * SR)


def place(track, x, at, k=1.0):
    i = int(at * SR)
    idx = (i + np.arange(len(x))) % len(track)
    np.add.at(track, idx, x * k)


def drum(low):
    s = 0.5
    f = (92 if low else 190) * np.exp(-t(s) * 5) + (62 if low else 150)
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(s, 0.002, 0.13 if low else 0.05)
    snare = band(noise(s), 900, 3800) * env(s, 0.004, 0.10) * 0.18
    return body + snare


calm = np.zeros(N)
tt = np.arange(N) / SR
L = N / SR
for f, k in ((73.4, 0.5), (110.0, 0.34), (146.8, 0.2), (73.4 * 1.003, 0.4)):
    f = round(f * L) / L
    calm += np.sin(2 * np.pi * f * tt) * k * (0.75 + 0.25 * np.sin(2 * np.pi * tt * 3 / L + f))
# D hijaz: D Eb F# G A Bb C D
scale = {"d": 293.7, "e": 311.1, "f": 370.0, "g": 392.0, "a": 440.0, "b": 466.2, "c": 523.3, "D": 587.3}
line = [("d", 0, 3), ("e", 3, 1), ("f", 4, 2.5), ("e", 6.5, .5), ("d", 7, 3), ("a", 12, 2), ("g", 14, 1), ("f", 15, 1), ("e", 16, 2.5), ("f", 18.5, .5), ("d", 19, 4),
        ("g", 24, 1.5), ("f", 25.5, .5), ("e", 26, 1), ("d", 27, 4)]
for n_, at, ln in line:
    s = ln * beat + 0.35
    f = scale[n_] * (1 + 0.006 * np.sin(2 * np.pi * 5.2 * t(s)) * np.minimum(t(s) / 0.5, 1))
    ph = 2 * np.pi * np.cumsum(f) / SR
    y = np.sin(ph) + 0.35 * np.sin(2 * ph) + 0.22 * np.sin(3 * ph) + band(noise(s), 800, 3500) * 0.10
    y *= np.minimum(t(s) / 0.09, 1) * np.minimum((s - t(s)) / 0.35, 1)
    place(calm, y, at * beat, 0.26)
wet = fftconvolve(np.concatenate([calm, calm]), valley(2.2, 0.8, 2600))[N: 2 * N]
calm = calm + wet / np.abs(wet).max() * np.abs(calm).max() * 0.5
wavfile.write(os.path.join(OUT, "music_calm.wav"), SR, (calm / np.abs(calm).max() * 0.7 * 32767).astype("int16"))
hot = np.zeros(N)
pat = [(0, 1, 1), (0.75, 0, .5), (1.5, 1, .8), (2, 0, .8), (2.75, 0, .4), (3, 1, .7), (3.5, 0, .7)]
for b_ in range(bars):
    for at, low, k in pat:
        place(hot, drum(bool(low)), (b_ * 4 + at) * beat + R.normal(0, 0.004), k * R.uniform(0.85, 1.0))
    if b_ % 2:
        for q in range(4):
            place(hot, drum(False), (b_ * 4 + 3 + q * 0.25) * beat, 0.35 + 0.1 * q)
f = round(36.7 * L) / L
hot += (np.tanh(np.sin(2 * np.pi * f * 2 * tt) * 3) * 0.18) * (0.6 + 0.4 * np.sin(2 * np.pi * tt / beat / 2 * 1.0) ** 2)
wet = fftconvolve(np.concatenate([hot, hot]), valley(1.2, 0.35, 2400))[N: 2 * N]
hot = hot + wet / np.abs(wet).max() * 0.35
wavfile.write(os.path.join(OUT, "music_fight.wav"), SR, (hot / np.abs(hot).max() * 0.8 * 32767).astype("int16"))
print("sounds", len(os.listdir(OUT)))
