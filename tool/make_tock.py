"""A soft wooden "tock" (0.25 s) for a vessel landing on Baba Yaga's table:
a low hollow wooden tone with a tiny click at the start. Made in code, no
samples.
Run: python3 tool/make_tock.py <out_dir>
Then: ffmpeg -i <out_dir>/tock.wav -codec:a libmp3lame -q:a 5 assets/audio/tock.mp3
"""
import sys
import wave
import numpy as np

SR = 44100
OUT = sys.argv[1]
rng = np.random.default_rng(3)
n = int(0.25 * SR)
t = np.arange(n) / SR
f = 150 + 120 * np.exp(-t / 0.02)
tone = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.05)
tone += 0.35 * np.sin(2 * np.pi * np.cumsum(f * 2.4) / SR) * np.exp(-t / 0.02)
click = rng.normal(0, 1, n) * np.exp(-t / 0.003) * 0.25
out = np.tanh((tone + click) * 1.1)
out /= np.abs(out).max() / 0.7
fade = int(0.02 * SR)
out[-fade:] *= np.linspace(1, 0, fade)
with wave.open(f'{OUT}/tock.wav', 'wb') as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes((out * 32767).astype(np.int16).tobytes())
