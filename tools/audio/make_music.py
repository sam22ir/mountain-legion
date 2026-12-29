"""Makes the two layers of music from sines and noise. Every other sound is from ElevenLabs.

    python3 tools/audio/make_music.py   (then turn both files into .ogg with ffmpeg)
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
