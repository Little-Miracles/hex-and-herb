"""Baba Yaga's spoon hit (0.9 s): a wooden "BONK" and a springy "boing".

Cartoon, not magic: a hollow woody tone that drops in pitch (three body modes)
plus a short slap, then a wobbling spring tone. No crackle (an earlier version
with a crackle tail sounded like an electric short). Made in code, no samples.
Run: python3 tool/make_bam.py <out_dir>
Then: ffmpeg -i <out_dir>/bam.wav -codec:a libmp3lame -q:a 4 assets/audio/bam.mp3
"""
import sys
import wave

import numpy as np

SR = 44100
OUT = sys.argv[1]
rng = np.random.default_rng(3)


def times(sec):
    return np.arange(int(sec * SR)) / SR


def slap(n, decay, amp):
    s = rng.normal(0, 1, n) * np.exp(-np.arange(n) / SR / decay) * amp
    return np.convolve(s, np.ones(6) / 6, 'same')


# The BONK: woody tone, pitch drops from ~600 Hz to 180 Hz.
t = times(0.45)
f0 = 420 * np.exp(-t / 0.08) + 180
bonk = np.zeros(len(t))
for k, a, d in [(1, 1, 0.10), (2.3, 0.45, 0.05), (3.9, 0.25, 0.03)]:
    bonk += a * np.sin(2 * np.pi * np.cumsum(f0 * k) / SR) * np.exp(-t / d)
bonk += slap(len(t), 0.008, 0.6)
bonk = np.tanh(bonk * 1.5)
bonk /= np.abs(bonk).max() / 0.95

# The boing: a spring wobble that starts 120 ms after the hit.
t = times(0.9)
out = np.zeros(len(t))
out[:len(bonk)] = bonk
tb = t - 0.12
on = tb > 0
fb = np.where(on, 300 + 120 * np.sin(2 * np.pi * 14 * tb) * np.exp(-tb / 0.35), 0)
boing = np.where(on, np.sin(2 * np.pi * np.cumsum(fb) / SR)
                 * np.exp(-np.clip(tb, 0, None) / 0.3) * 0.5, 0)
out += boing
out /= np.abs(out).max() / 0.95

with wave.open(f'{OUT}/bam.wav', 'wb') as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes((out * 32767).astype(np.int16).tobytes())
