"""The two small sounds of a round that went home: hit_mark.wav (a dry tick) and kill_mark.wav (lower, and it falls).
    python3 tools/audio/make_marks.py"""
import os
import numpy as np
from scipy.io import wavfile

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "audio")
SR = 32000
R = np.random.default_rng(7)


def save(name, x, peak):
    x = x / np.abs(x).max() * peak
    x[-200:] *= np.linspace(1, 0, 200)
    wavfile.write(os.path.join(OUT, name + ".wav"), SR, (x * 32767).astype(np.int16))


def tone(sec, f0, f1, decay):
    t = np.arange(int(sec * SR)) / SR
    f = f1 + (f0 - f1) * np.exp(-t * 60)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * decay)


def click(sec, decay):
    t = np.arange(int(sec * SR)) / SR
    n = np.diff(R.normal(0, 1, len(t) + 1))
    return n * np.exp(-t * decay)


hit = tone(0.09, 2100, 1500, 60) * 0.8 + click(0.09, 420) * 0.35
save("hit_mark", hit, 0.55)
n = int(0.24 * SR)
kill = np.zeros(n)
a = tone(0.24, 900, 330, 20)
kill += a
kill += tone(0.24, 420, 120, 16) * 0.9
kill += click(0.24, 260) * 0.4
b = tone(0.17, 1500, 980, 34) * 0.55
kill[int(0.07 * SR):int(0.07 * SR) + len(b)] += b
save("kill_mark", kill, 0.7)
