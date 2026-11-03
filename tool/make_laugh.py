"""Original sound for the wrong path: spooky cackle + bone rattle.

Made in code (no samples). Run:  python3 tool/make_laugh.py
Writes assets/audio/wrong_path_laugh.wav (convert to MP3 with ffmpeg).
"""
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, lfilter

SR = 44100
DUR = 2.6
rng = np.random.default_rng(13)
out = np.zeros(int(SR * DUR))


def add(sig, t):
    i = int(t * SR)
    n = min(len(sig), len(out) - i)
    out[i:i + n] += sig[:n]


def formant(x, f, bw):
    lo, hi = max(50, f - bw / 2), f + bw / 2
    b, a = butter(2, [lo / (SR / 2), hi / (SR / 2)], btype="band")
    return lfilter(b, a, x)


def ha(f0, length, gain, vowel="a"):
    """One 'ha': breathy onset + voiced vowel with falling pitch."""
    n = int(length * SR)
    t = np.arange(n) / SR
    pitch = f0 * (1.0 - 0.18 * t / length) * (1 + 0.02 * np.sin(2 * np.pi * 7 * t))
    phase = 2 * np.pi * np.cumsum(pitch) / SR
    src = np.sign(np.sin(phase)) * 0.6 + np.sin(phase) * 0.4  # buzzy voice source
    breath = rng.normal(0, 1, n) * np.exp(-t * 25) * 0.8      # the 'h'
    x = src * np.minimum(1, t / 0.03) + breath
    f1, f2, f3 = {"a": (800, 1250, 2600), "e": (550, 1900, 2600)}[vowel]
    v = formant(x, f1, 160) + 0.7 * formant(x, f2, 200) + 0.3 * formant(x, f3, 300)
    env = np.sin(np.pi * np.minimum(1, t / length)) ** 0.7
    return v * env * gain


# Witchy cackle: high, fast, descending "ha-ha-ha-ha-ha-haaa".
t0, f = 0.05, 520
for k in range(6):
    length = 0.13 if k < 5 else 0.38
    add(ha(f, length, 0.9 - 0.06 * k, "a" if k % 2 == 0 else "e"), t0)
    t0 += length + 0.045
    f *= 0.95

# Lower ghostly chuckle underneath: "ho-ho-ho".
t1, g = 0.45, 190
for k in range(4):
    add(ha(g, 0.16, 0.45, "a"), t1)
    t1 += 0.22
    g *= 0.97

# Skeleton bone rattle: short wooden clicks.
for k in range(14):
    n = int(0.018 * SR)
    tt = np.arange(n) / SR
    click = np.sin(2 * np.pi * rng.uniform(900, 1600) * tt) * np.exp(-tt * 260)
    add(click * 0.35, 1.55 + k * 0.055 + rng.uniform(-0.01, 0.01))

fade = np.minimum(1, (len(out) - np.arange(len(out))) / (0.25 * SR))
out *= fade
out /= np.max(np.abs(out)) * 1.15
wavfile.write("assets/audio/wrong_path_laugh.wav", SR, (out * 32767).astype(np.int16))
print("ok", DUR, "s")
