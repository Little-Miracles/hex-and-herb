"""Character sound beds and the apprentice's human sounds (made in code).

A bubble now sounds like this: the speaker's short start sound (voice_*.mp3),
then a quiet seamless loop (voice_*_loop.mp3) for as long as the bubble is on
screen. The apprentice (a human) instead gets a small human sound at the start
of a line ("hm", "oh", a sigh), no loop.

Ear-friendly: about 130 Hz - 4.5 kHz, soft edges.

  voice_dragon_loop    2.4 s  soft low purr with a rare ember crackle
  voice_keeper_loop    2.4 s  leaves rustling, one slow creak
  voice_vodyanoy_loop  2.4 s  gentle bubbles in a swamp
  apprentice_hm        0.6 s  thoughtful "hm"
  apprentice_oh        0.5 s  surprised "oh!"
  apprentice_sigh      1.0 s  a tired sigh

Run:  python3 tool/make_voice_loops.py   (from the project root, needs ffmpeg)
"""
import os
import subprocess
import tempfile

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, lfilter

SR = 44100
rng = np.random.default_rng(1109)


def bp(x, lo, hi):
    b, a = butter(2, [lo / (SR / 2), hi / (SR / 2)], btype="band")
    return lfilter(b, a, x)


def band(x, lo=130, hi=4500):
    return bp(x, lo, hi)


def T(d):
    return np.arange(int(d * SR)) / SR


def noise(d):
    return rng.standard_normal(int(d * SR))


def to_mp3(name, x, peak):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    with tempfile.TemporaryDirectory() as d:
        w = os.path.join(d, "a.wav")
        wavfile.write(w, SR, (x * 32767).astype(np.int16))
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", w, "-b:a", "96k",
                        f"assets/audio/{name}.mp3"], check=True)


def fades(x, fi=0.02, fo=0.12):
    a, b = int(fi * SR), int(fo * SR)
    x[:a] *= np.linspace(0, 1, a)
    x[-b:] *= np.linspace(1, 0, b)
    return x


def seamless(x, xf=0.4):
    """Make a loop: crossfade the tail into the head (equal power)."""
    n = int(xf * SR)
    head, tail = x[:n].copy(), x[-n:].copy()
    k = np.linspace(0, np.pi / 2, n)
    x = x[:-n].copy()
    x[:n] = head * np.sin(k) + tail * np.cos(k)
    return x


def voice(f0_curve, formants, d, breath=0.15):
    """Simple formant voice: glottal pulse train through resonant bands."""
    t = T(d)
    f0 = f0_curve(t)
    ph = np.cumsum(f0) / SR
    src = 2 * (ph % 1) - 1  # sawtooth ~ glottal buzz
    src = src + breath * noise(d)
    out = np.zeros_like(t)
    for f, bw, g in formants:
        out += g * bp(src, max(f - bw / 2, 60), f + bw / 2)
    return out


# ── loops ──────────────────────────────────────────────────────────────────
def dragon_loop():
    d = 2.8
    t = T(d)
    f = 140 + 6 * np.sin(2 * np.pi * 0.7 * t)
    ph = 2 * np.pi * np.cumsum(f) / SR
    purr = (np.sin(ph) + 0.4 * np.sin(2 * ph)) * (0.6 + 0.4 * np.sin(2 * np.pi * 18 * t) ** 2)
    cr = np.zeros_like(t)
    for c in (0.9, 2.0):
        i = int(c * SR)
        for _ in range(5):
            j = i + int(rng.uniform(0, 0.15) * SR)
            cr[j:j + 50] += rng.uniform(0.3, 0.7) * np.hanning(50)
    return seamless(band(purr + 0.5 * bp(cr, 700, 3000)))


def keeper_loop():
    d = 2.8
    t = T(d)
    leaves = bp(noise(d), 1200, 4000) * (0.45 + 0.55 * np.sin(2 * np.pi * 0.9 * t) ** 2)
    m = (t > 1.1) & (t < 1.6)
    tt = t[m] - 1.1
    creak = np.zeros_like(t)
    f = 170 + 30 * np.sin(2 * np.pi * 1.2 * tt)
    creak[m] = np.sin(2 * np.pi * np.cumsum(f) / SR) * (np.sin(2 * np.pi * 34 * tt) > 0.6) * np.hanning(m.sum())
    return seamless(band(0.5 * leaves + 0.8 * bp(creak, 150, 1200)))


def vodyanoy_loop():
    d = 2.8
    t = T(d)
    out = np.zeros_like(t)
    for _ in range(9):
        s = rng.uniform(0.05, d - 0.2)
        n = int(0.12 * SR)
        tt = np.arange(n) / SR
        f = rng.uniform(200, 340) * (1 + 1.2 * tt / 0.12)
        i = int(s * SR)
        out[i:i + n] += rng.uniform(0.5, 1.0) * np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-tt * 28)
    return seamless(band(out + 0.12 * bp(noise(d), 130, 450)))


# ── apprentice: human sounds ───────────────────────────────────────────────
def hm():
    d = 0.6
    # nasal "mm": low first formant, damped mouth formants
    x = voice(lambda t: 175 + 25 * np.sin(np.pi * t / d) - 30 * (t / d),
              [(260, 120, 1.0), (1000, 200, 0.15), (2300, 300, 0.12)], d, breath=0.08)
    return fades(band(x), 0.05, 0.2)


def oh():
    d = 0.5
    x = voice(lambda t: 190 + 70 * (t / d) ** 0.7,
              [(480, 120, 1.0), (850, 150, 0.6), (2600, 300, 0.15)], d, breath=0.12)
    return fades(band(x), 0.03, 0.18)


def sigh():
    d = 1.0
    t = T(d)
    breath = noise(d)
    x = (bp(breath, 600, 850) + 0.7 * bp(breath, 1050, 1350) + 0.3 * bp(breath, 2300, 2800))
    x *= np.minimum(t / 0.25, 1) * np.exp(-np.maximum(t - 0.25, 0) * 2.5)
    voiced = voice(lambda t: 160 - 40 * t, [(650, 150, 0.4), (1100, 150, 0.25)], d, breath=0.3)
    voiced *= np.exp(-t * 6) * 0.5
    return fades(band(x + voiced), 0.05, 0.3)


if __name__ == "__main__":
    to_mp3("voice_dragon_loop", dragon_loop(), 0.35)
    to_mp3("voice_keeper_loop", keeper_loop(), 0.3)
    to_mp3("voice_vodyanoy_loop", vodyanoy_loop(), 0.4)
    to_mp3("apprentice_hm", hm(), 0.5)
    to_mp3("apprentice_oh", oh(), 0.5)
    to_mp3("apprentice_sigh", sigh(), 0.5)
    print("done")
