"""Baba Yaga's flight across the moon (7 s = 42 frames at 6 fps): her cackle
at the start, then a broom whoosh and wind that follow her across the sky and
fade out at the very end, so the sound never stops abruptly.

Run:  python3 tool/make_yaga_fly.py   (from the project root, needs ffmpeg)
Writes assets/audio/yaga_fly.mp3.
"""
import subprocess, tempfile, os
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, lfilter

SR = 44100
D = 7.0
rng = np.random.default_rng(7)


def bp(x, lo, hi):
    b, a = butter(2, [lo / (SR / 2), hi / (SR / 2)], btype="band")
    return lfilter(b, a, x)


def load_mp3(path):
    with tempfile.TemporaryDirectory() as d:
        w = os.path.join(d, "c.wav")
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", path, "-ac", "1", "-ar", str(SR), w], check=True)
        sr, x = wavfile.read(w)
    return x.astype(np.float32) / 32768


t = np.arange(int(D * SR)) / SR
cackle = load_mp3("assets/audio/laugh_witch_cackle.mp3")
out = np.zeros_like(t)
out[: len(cackle)] += cackle[: len(out)]

# wind: band-passed noise with a slowly moving centre (Doppler-like sweep)
n = rng.standard_normal(len(t))
wind = 0.6 * bp(n, 250, 900) + 0.4 * bp(n, 600, 1800)
wind *= 0.55 + 0.45 * np.sin(2 * np.pi * 0.35 * t) ** 2
# broom whooshes: three passes, louder in the middle of the flight
for c in (2.4, 3.9, 5.3):
    g = np.exp(-((t - c) / 0.35) ** 2)
    wind += 1.2 * g * bp(n, 400, 2200)
env = np.clip(t / 1.2, 0, 1) * np.clip((D - t) / 2.0, 0, 1)  # fade in under the cackle, long fade out
out += 0.18 * wind * env / (np.max(np.abs(wind)) + 1e-9) * 3

b, a = butter(2, [130 / (SR / 2), 5000 / (SR / 2)], btype="band")
out = lfilter(b, a, out)
out = out / (np.max(np.abs(out)) + 1e-9) * 0.7
with tempfile.TemporaryDirectory() as d:
    w = os.path.join(d, "y.wav")
    wavfile.write(w, SR, (out * 32767).astype(np.int16))
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", w, "-b:a", "96k", "assets/audio/yaga_fly.mp3"], check=True)
print("done")
