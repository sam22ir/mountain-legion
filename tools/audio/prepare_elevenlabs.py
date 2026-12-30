"""Cuts, trims and levels the ElevenLabs recordings into the files the game plays.

    python3 tools/audio/prepare_elevenlabs.py <folder with the downloads>
The prompts and generation ids are in docs/sounds.json.
"""
import json
import os
import subprocess
import sys
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt

SRC = sys.argv[1]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "audio")
SR = 32000


def load(name):
    r = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", f"{SRC}/{name}.src", "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True)
    return np.frombuffer(r.stdout, "f4").astype(float)


def level(x, ms=8):
    n = int(SR * ms / 1000)
    return np.sqrt(np.convolve(x ** 2, np.ones(n) / n, "same") + 1e-12)


def trim(x, floor=0.03, tail=0.012, lead=0.004):
    """Sound must start when the thing happens: cut the silence before it."""
    e = level(x)
    on = np.flatnonzero(e > e.max() * floor)
    off = np.flatnonzero(e > e.max() * tail)
    return x[max(on[0] - int(lead * SR), 0): min(off[-1] + int(0.03 * SR), len(x))]


def write(name, x, peak=0.9, fade=0.03, low=None):
    if low:
        x = sosfilt(butter(2, low, "high", fs=SR, output="sos"), x)
    n = min(int(fade * SR), len(x) // 3)
    x = x.copy()
    x[-n:] *= np.linspace(1, 0, n)
    x[:32] *= np.linspace(0, 1, 32)
    x = x / np.abs(x).max()
    # Tame the single spikes so the body of the sound can be heard on a phone.
    x = np.tanh(x * 1.5) / np.tanh(1.5) * peak
    wavfile.write(f"{OUT}/{name}.wav", SR, (x * 32767).astype("int16"))
    print(f"{name:14} {len(x) / SR:.2f}s")


def slices(x, count, gap=0.16, longest=0.45):
    """Separate events in one recording, the clearest ones first."""
    e = level(x, 12)
    g = e > e.max() * 0.10
    starts, last = [], -SR
    for i in np.flatnonzero(np.diff(g.astype(int)) == 1):
        if i - last > gap * SR:
            starts.append(i)
        last = i
    cuts = []
    for k, s in enumerate(starts):
        end = min(s + int(longest * SR), starts[k + 1] - int(0.02 * SR) if k + 1 < len(starts) else len(x))
        c = x[max(s - int(0.012 * SR), 0): end]
        if len(c) > 0.08 * SR:
            cuts.append((np.abs(c).max(), k, c))
    best = sorted(sorted(cuts, key=lambda c: -c[0])[:count], key=lambda c: c[1])
    return [c for _, _, c in best]


def loop(name, x, peak, cross=0.6):
    n = int(cross * SR)
    k = np.linspace(0, 1, n)
    y = np.concatenate([x[:n] * np.sqrt(k) + x[-n:] * np.sqrt(1 - k), x[n:-n]])
    # Pops in the fire or a loud cicada must not push the rest down.
    ref = np.percentile(np.abs(y), 99.9)
    y = np.tanh(y / ref * 0.9) * peak
    tmp = f"/tmp/{name}.wav"
    wavfile.write(tmp, SR, (y * 32767).astype("int16"))
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "4", f"{OUT}/{name}.ogg"])
    print(f"{name:14} loop {len(y) / SR:.1f}s")


def nature():
    """Sounds of the living valley, added after the rest: python3 prepare_elevenlabs.py <folder> nature"""
    for n, longest in (("crow", 0.7), ("goat", 1.3)):
        cuts = slices(load(n + "_all_0"), 3, 0.14, longest)
        for k, c in enumerate(cuts):
            write(f"{n}_{k}", c, 0.6, 0.08, 200)
        print(n, len(cuts))
    write("wings", trim(load("wings_0")), 0.6, 0.4)
    write("eagle", trim(load("eagle_0")), 0.5, 0.4)
    write("guns_far", trim(load("guns_far_0")), 0.7, 0.8)
    loop("birds", load("birds_0"), 0.5, 0.4)


def war():
    """Whistle, dog and machine gun of version 0.6: python3 prepare_elevenlabs.py <folder> war"""
    write("whistle", trim(load("whistle_0")), 0.7, 0.2)
    write("bite", trim(load("bite_0")), 0.7, 0.1)
    for k, c in enumerate(slices(load("bark_all_0"), 4, 0.14, 0.6)):
        write(f"bark_{k}", c, 0.8, 0.06, 80)
    for k, c in enumerate(slices(load("mg_all_0"), 3, 0.12, 0.45)):
        write(f"mg_{k}", c, 0.95, 0.15)


def night():
    """The mountain of chapter two: python3 prepare_elevenlabs.py <folder> night"""
    loop("night", load("night_0"), 0.42, 0.5)
    loop("stream", load("stream_0"), 0.55, 0.5)
    if os.path.exists(f"{SRC}/music_night_0.src"):
        loop("music_night", load("music_night_0"), 0.6, 3.0)
    for k, c in enumerate(slices(load("splash_all_0"), 4, 0.16, 0.5)):
        write(f"splash_{k}", c, 0.6, 0.08)
    write("pebble", trim(load("pebble_0")), 0.8, 0.1)
    write("rope", trim(load("rope_0")), 0.7, 0.1)
    write("rope_snap", trim(load("rope_snap_0")), 0.95, 0.5)
    write("owl", trim(load("owl_0")), 0.45, 0.4)


def voices():
    """Spoken lines, t_*.src; alone: python3 prepare_elevenlabs.py <folder> voices"""
    for f in sorted(os.listdir(SRC)):
        if f.startswith(("t_", "t2_")):
            x = trim(load(f[:-4]), 0.04, 0.02, 0.03)
            write("voice_tmp", x, 0.9, 0.06)
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", f"{OUT}/voice_tmp.wav", "-c:a", "libvorbis", "-q:a", "4", f"{OUT}/voice/{f[:-4]}.ogg"])
            os.remove(f"{OUT}/voice_tmp.wav")


def land():
    """The open land: python3 prepare_elevenlabs.py <folder> land. Ready phrases come several to a recording; cuts.json has their seconds."""
    loop("motor", load("motor_0"), 0.6, 0.6)
    for n, peak in (("motor_start", 0.8), ("crash", 0.9), ("mule", 0.7), ("eat", 0.6), ("drink", 0.6), ("pour", 0.7), ("flag", 0.8), ("zip", 0.6), ("freed", 0.85)):
        write(n, trim(load(n + "_0")), peak, 0.08)
    for i, c in enumerate(slices(load("hoof_all_0"), 3, 0.14, 0.35)):
        write(f"hoof_{i}", c, 0.7)
    for f, list_ in json.load(open(f"{SRC}/cuts.json")).items():
        x = load(f)
        for key, (a, b) in list_.items():
            y = trim(x[max(int((a - 0.05) * SR), 0):int((b + 0.22) * SR)], 0.04, 0.02, 0.03)
            write("voice_tmp", y, 0.9, 0.06)
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", f"{OUT}/voice_tmp.wav", "-c:a", "libvorbis", "-q:a", "4", f"{OUT}/voice/{key}.ogg"])
            os.remove(f"{OUT}/voice_tmp.wav")


if len(sys.argv) > 2 and sys.argv[2] == "land":
    land()
    sys.exit()
if len(sys.argv) > 2 and sys.argv[2] == "voices":
    voices()
    sys.exit()
if len(sys.argv) > 2 and sys.argv[2] == "night":
    night()
    sys.exit()
if len(sys.argv) > 2 and sys.argv[2] == "war":
    war()
    sys.exit()
if len(sys.argv) > 2 and sys.argv[2] == "nature":
    nature()
    sys.exit()
for n, count, peak in (("rifle", 3, 0.98), ("smg", 3, 0.9), ("far", 2, 0.8), ("bolt", 2, 0.6), ("dirt", 3, 0.7), ("stone", 3, 0.7), ("whiz", 3, 0.7),
                       ("flesh", 2, 0.8), ("cloth", 2, 0.45), ("fall", 2, 0.7), ("blast", 2, 0.98), ("shout", 4, 0.8), ("huh", 3, 0.6), ("pain", 3, 0.75), ("death", 4, 0.75)):
    for i in range(count):
        write(f"{n}_{i}", trim(load(f"{n}_{i}")), peak, 0.25 if n in ("rifle", "far", "blast") else 0.04, 60 if n in ("shout", "huh", "pain", "death") else None)
for n, peak in (("reload_smg", 0.6), ("dry", 0.45), ("knife", 0.8), ("roll", 0.6), ("mast", 0.9), ("lock", 0.8), ("tick", 0.6), ("take", 0.55), ("bandage", 0.6), ("throw", 0.6),
                ("spotted", 0.7), ("paper", 0.5), ("tap", 0.4)):
    write(n, trim(load(n + "_0")), peak)
write("reload", trim(load("reload_1")), 0.65)
for n, count, peak in (("step", 6, 0.6), ("step_wood", 5, 0.65), ("bush", 4, 0.5)):
    for i, c in enumerate(slices(load(n + "_all_0"), count)):
        write(f"{n}_{i}", c, peak, 0.05)
for n, peak in (("wind", 0.45), ("fire", 0.6), ("radio", 0.5), ("engine", 0.6), ("heart", 0.8)):
    loop(n, load(n + "_0"), peak, 0.25 if n == "heart" else 0.6)
voices()
