"""Baba Yaga's talking voice in her hut (no words, by design): an old,
raspy grumble instead of the flying cackle.

  voice_yaga       1.0 s  "hm-hm, eh!" - a creaky old-woman mutter
  voice_yaga_loop  2.8 s  quiet mumbling while her bubble is on screen

Made in code, no samples. Ear-friendly: about 130 Hz - 4.5 kHz, soft edges.

Run:  python3 tool/make_yaga_voice.py   (from the project root)
Writes MP3 files to assets/audio/ (needs ffmpeg).
"""
import os
import subprocess
import tempfile

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, lfilter

SR = 44100
rng = np.random.default_rng(1717)


def bp(x, lo, hi):
    b, a = butter(2, [lo / (SR / 2), hi / (SR / 2)], btype="band")
    return lfilter(b, a, x)


def band(x, lo=130, hi=4500):
    return bp(x, lo, hi)


def T(d):
    return np.arange(int(d * SR)) / SR


def noise(n):
    return rng.standard_normal(n)


def to_mp3(name, x, peak):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    with tempfile.TemporaryDirectory() as d:
        w = os.path.join(d, "a.wav")
        wavfile.write(w, SR, (x * 32767).astype(np.int16))
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", w, "-b:a", "96k",
                        f"assets/audio/{name}.mp3"], check=True)


def fades(x, fi=0.03, fo=0.15):
    a, b = int(fi * SR), int(fo * SR)
    x[:a] *= np.linspace(0, 1, a)
    x[-b:] *= np.linspace(1, 0, b)
    return x


def seamless(x, xf=0.4):
    n = int(xf * SR)
    head, tail = x[:n].copy(), x[-n:].copy()
    k = np.linspace(0, np.pi / 2, n)
    x = x[:-n].copy()
    x[:n] = head * np.sin(k) + tail * np.cos(k)
    return x


# Vowels of an old voice (formant Hz, bandwidth, gain).
VOWELS = {
    "m": [(270, 120, 1.0), (1100, 220, 0.12), (2400, 300, 0.08)],
    "e": [(520, 140, 1.0), (1750, 220, 0.5), (2550, 300, 0.2)],
    "a": [(720, 160, 1.0), (1150, 180, 0.6), (2600, 300, 0.15)],
    "o": [(500, 140, 1.0), (880, 160, 0.55), (2500, 300, 0.12)],
}


def syllable(vowel, d, f_start, f_end, loud=1.0):
    """One creaky syllable: jittery low buzz (vocal fry) through vowel bands."""
    t = T(d)
    n = len(t)
    f0 = f_start + (f_end - f_start) * (t / d)
    f0 = f0 * (1 + 0.04 * np.cumsum(noise(n)) / np.sqrt(SR))  # old, unsteady pitch
    f0 = f0 * (1 + 0.03 * np.sin(2 * np.pi * 6.5 * t))  # tremble
    ph = np.cumsum(f0) / SR
    src = 2 * (ph % 1) - 1
    fry = (np.sin(2 * np.pi * 38 * t) > -0.2).astype(float)  # creak: gaps in the buzz
    src = src * (0.55 + 0.45 * fry) + 0.35 * noise(n)  # breathy, raspy
    out = np.zeros(n)
    for f, bw, g in VOWELS[vowel]:
        out += g * bp(src, max(f - bw / 2, 60), f + bw / 2)
    env = np.minimum(t / 0.04, 1) * np.minimum((d - t) / 0.08, 1)
    return out * np.clip(env, 0, 1) * loud


def place(buf, x, at):
    i = int(at * SR)
    buf[i:i + len(x)] += x[: max(0, len(buf) - i)]


def voice_yaga():
    d = 1.0
    out = np.zeros(int(d * SR))
    place(out, syllable("m", 0.18, 230, 210, 0.8), 0.00)   # hm
    place(out, syllable("m", 0.20, 245, 200, 0.8), 0.24)   # hm
    place(out, syllable("e", 0.34, 300, 215, 1.0), 0.55)   # eh!
    return fades(band(out))


def voice_yaga_loop():
    d = 3.2
    out = np.zeros(int(d * SR))
    at = 0.1
    while at < d - 0.5:
        v = rng.choice(["m", "e", "a", "o", "m"])
        sd = rng.uniform(0.11, 0.22)
        f = rng.uniform(190, 250)
        place(out, syllable(v, sd, f, f * rng.uniform(0.85, 1.05), rng.uniform(0.5, 0.9)), at)
        at += sd + rng.uniform(0.03, 0.09)
        if rng.random() < 0.18:
            at += rng.uniform(0.2, 0.35)  # a little pause to think
    return seamless(band(out))


if __name__ == "__main__":
    to_mp3("voice_yaga", voice_yaga(), 0.5)
    to_mp3("voice_yaga_loop", voice_yaga_loop(), 0.3)
    print("done")
