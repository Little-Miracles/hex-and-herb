"""A knife chopping herbs on a wooden board (0.3 s): a short, bright slice of
filtered noise, a dull wooden thump under it and a tiny "tick" of the blade
lifting. Made in code, no samples.
Run: python3 tool/make_chop.py <out_dir>
Then: ffmpeg -i <out_dir>/chop.wav -codec:a libmp3lame -q:a 5 assets/audio/chop.mp3
"""
import sys
import wave

import numpy as np

SR = 44100
OUT = sys.argv[1]
rng = np.random.default_rng(8)


def times(sec):
    return np.arange(int(sec * SR)) / SR


n = int(0.3 * SR)
t = times(0.3)

# The slice: bright noise, quick decay, smoothed so it is not harsh.
slice_ = rng.normal(0, 1, n) * np.exp(-t / 0.018)
slice_ = slice_ - np.convolve(slice_, np.ones(24) / 24, 'same') * 0.8

# The thump: a wooden tone that drops from 260 Hz to 120 Hz.
f = 120 + 140 * np.exp(-t / 0.03)
thump = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.05)
thump += 0.4 * np.sin(2 * np.pi * np.cumsum(f * 2.1) / SR) * np.exp(-t / 0.025)

# The tick of the blade leaving the board.
tick = np.zeros(n)
start = int(0.11 * SR)
m = int(0.02 * SR)
tick[start:start + m] = rng.normal(0, 1, m) * np.exp(-np.arange(m) / SR / 0.004) * 0.25

out = 0.9 * slice_ + 0.9 * thump + tick
out = np.tanh(out * 1.3)
out /= np.abs(out).max() / 0.9
fade = int(0.01 * SR)
out[-fade:] *= np.linspace(1, 0, fade)

with wave.open(f'{OUT}/chop.wav', 'wb') as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes((out * 32767).astype(np.int16).tobytes())
