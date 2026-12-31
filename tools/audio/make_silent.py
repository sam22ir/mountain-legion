"""The quiet pistol: a cough of gas, the click of the lock. Two takes. python3 tools/audio/make_silent.py"""
import wave
import numpy as np

RATE = 44100
OUT = __file__.rsplit("/", 3)[0] + "/audio/"


def low(x, hz):
    k = 1 - np.exp(-2 * np.pi * hz / RATE)
    y = np.empty_like(x); s = 0.0
    for i, v in enumerate(x):
        s += k * (v - s); y[i] = s
    return y


def click(n, at, hz, fall, loud, r):
    t = (np.arange(n) - int(at * RATE)) / RATE
    on = t >= 0
    return on * loud * np.exp(-np.maximum(t, 0) * fall) * (np.sin(2 * np.pi * hz * t) * 0.6 + np.sin(2 * np.pi * hz * 2.71 * t) * 0.3 + r.normal(size=n) * 0.25)


for take in range(2):
    r = np.random.default_rng(40 + take)
    n = int(0.42 * RATE)
    t = np.arange(n) / RATE
    rush = low(low(r.normal(size=n), 1500 + 200 * take), 2600) * np.exp(-t * 34) * np.minimum(t * 900, 1)
    body = np.sin(2 * np.pi * (118 - 60 * t) * t) * np.exp(-t * 48) * 0.5
    s = rush / np.abs(rush).max() * 0.8 + body
    s += click(n, 0.004, 2100, 420, 0.28, r) + click(n, 0.105 + 0.01 * take, 1650, 260, 0.16, r) + click(n, 0.150 + 0.012 * take, 2400, 300, 0.12, r)
    s = s / np.abs(s).max() * 0.72
    s[-800:] *= np.linspace(1, 0, 800)
    with wave.open(OUT + "silent_%d.wav" % take, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
        w.writeframes((s * 32767).astype(np.int16).tobytes())
    print("silent_%d" % take, n)
