"""Small sounds made from nothing but numbers: python3 tools/audio/make_small.py (from the project folder).

steel_0, steel_1   a round that glances off a steel plate
glint              the light in a marksman's glass, just before he fires"""
import wave

import numpy as np

SR = 44100
R = np.random.default_rng(11)


def save(name, x, loud=0.8):
    x = x / np.max(np.abs(x)) * loud
    n = int(SR * 0.004)
    x[-n:] *= np.linspace(1, 0, n)
    w = wave.open("audio/%s.wav" % name, "wb")
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes((x * 32767).astype("<i2").tobytes())
    w.close()


def steel(base):
    t = np.arange(int(SR * 0.42)) / SR
    x = np.zeros_like(t)
    # The partials of a plate do not fit one another: that is what makes it sound like iron.
    for k, a in [(1, 1.0), (1.51, 0.7), (2.27, 0.8), (3.11, 0.5), (4.63, 0.4), (6.2, 0.25)]:
        x += a * np.sin(2 * np.pi * base * k * t + R.uniform(0, 6)) * np.exp(-t * (9 + 7 * k))
    x += R.standard_normal(len(t)) * np.exp(-t * 140) * 1.6
    return x


def glint():
    t = np.arange(int(SR * 0.9)) / SR
    f = 1900 + 900 * t
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = np.sin(ph) + 0.5 * np.sin(2.01 * ph) + 0.25 * np.sin(3.02 * ph)
    return x * (1 - np.exp(-t * 5)) * np.exp(-np.maximum(t - 0.6, 0) * 9) * (0.75 + 0.25 * np.sin(2 * np.pi * 17 * t))


save("steel_0", steel(780), 0.7)
save("steel_1", steel(930), 0.7)
save("glint", glint(), 0.35)
