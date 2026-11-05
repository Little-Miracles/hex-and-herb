"""Original sound for the intro: footsteps on dry leaves + night wind + owl.

Made in code (no samples). Run:  python3 tool/make_footsteps.py
Writes assets/audio/footsteps.wav (convert to MP3 with ffmpeg).
"""
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, lfilter

SR = 44100
DUR = 5.0
rng = np.random.default_rng(7)
out = np.zeros(int(SR * DUR))


def band(x, lo, hi):
    b, a = butter(2, [lo / (SR / 2), hi / (SR / 2)], btype="band")
    return lfilter(b, a, x)


def add(sig, t):
    i = int(t * SR)
    n = min(len(sig), len(out) - i)
    out[i:i + n] += sig[:n]


def crunch(length, density, gain):
    """Dry-leaf crunch: many tiny random crackles inside a soft envelope."""
    n = int(length * SR)
    x = np.zeros(n)
    count = int(density * length)
    for _ in range(count):
        p = rng.integers(0, n - 200)
        w = rng.integers(20, 160)
        x[p:p + w] += rng.normal(0, 1, w) * np.exp(-np.linspace(0, 6, w)) * rng.uniform(0.3, 1)
    env = np.sin(np.linspace(0, np.pi, n)) ** 0.6
    return band(x * env, 900, 7000) * gain


def step(gain):
    """Heel thud + leaf crunch (heel) + shorter crunch (toe)."""
    n = int(0.09 * SR)
    t = np.arange(n) / SR
    thud = np.sin(2 * np.pi * 70 * t) * np.exp(-t * 45) * 0.5
    s = np.zeros(int(0.45 * SR))
    s[:n] += thud
    c1 = crunch(0.22, 900, 1.0)
    s[:len(c1)] += c1
    c2 = crunch(0.15, 700, 0.7)
    o = int(0.18 * SR)
    s[o:o + len(c2)] += c2
    return s * gain


# Footsteps: eight steps walking AWAY into the forest (each one quieter and
# a little duller). Step times are fixed so the glowing footprints in the
# intro can appear exactly on each step: see STEP_TIMES.
STEP_TIMES = [0.20, 0.72, 1.24, 1.76, 2.28, 2.80, 3.32, 3.84]
for k, t0 in enumerate(STEP_TIMES):
    add(step(0.85 * (0.78 ** k)), t0)

# Night wind: slow-moving filtered noise.
noise = rng.normal(0, 1, len(out))
wind = band(noise, 250, 900)
mod = 0.6 + 0.4 * np.sin(2 * np.pi * 0.35 * np.arange(len(out)) / SR)
fade = np.minimum(1, np.arange(len(out)) / (0.8 * SR)) * np.minimum(1, (len(out) - np.arange(len(out))) / (0.6 * SR))
out += wind * mod * fade * 0.07


def hoot(f, length):
    n = int(length * SR)
    t = np.arange(n) / SR
    vib = 1 + 0.01 * np.sin(2 * np.pi * 5 * t)
    env = np.sin(np.pi * t / length) ** 1.5
    return (np.sin(2 * np.pi * f * vib * t) + 0.25 * np.sin(4 * np.pi * f * vib * t)) * env * 0.16


# Owl: "hoo ... hoo-hoo" at 2.15 s (the intro shows the owl blinking then),
# then a quieter second call.
add(hoot(390, 0.32), 2.15)
add(hoot(370, 0.22), 2.62)
add(hoot(360, 0.30), 2.86)
# second call further away, as the walker goes deeper
add(0.6 * hoot(380, 0.30), 4.20)
add(0.6 * hoot(360, 0.26), 4.58)

out /= np.max(np.abs(out)) * 1.15
wavfile.write("assets/audio/footsteps.wav", SR, (out * 32767).astype(np.int16))
print("ok", DUR, "s")
