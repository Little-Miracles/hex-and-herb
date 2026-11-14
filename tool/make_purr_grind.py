"""Two hut sounds, made in code, no samples.
purr.wav (1.6 s): a cat purr - low noise pulsed about 26 times a second, one
breath out and one breath in, the breath in a little softer and higher.
grind.wav (0.55 s): a stone pestle scraping round a stone mortar - gritty
band-passed noise with tiny random crackles of crushed leaves.
Run: python3 tool/make_purr_grind.py <out_dir>
Then: ffmpeg -i <out_dir>/purr.wav -codec:a libmp3lame -q:a 5 assets/audio/purr.mp3
      ffmpeg -i <out_dir>/grind.wav -codec:a libmp3lame -q:a 5 assets/audio/grind.mp3
"""
import sys
import wave

import numpy as np

SR = 44100
OUT = sys.argv[1]
rng = np.random.default_rng(14)


def times(sec):
    return np.arange(int(sec * SR)) / SR


def smooth(x, k):
    return np.convolve(x, np.ones(k) / k, 'same')


def save(name, out):
    out = out / (np.abs(out).max() / 0.85)
    fade = int(0.02 * SR)
    out[:fade] *= np.linspace(0, 1, fade)
    out[-fade:] *= np.linspace(1, 0, fade)
    with wave.open(f'{OUT}/{name}.wav', 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((out * 32767).astype(np.int16).tobytes())


# ── Purr ────────────────────────────────────────────────────────────────────
t = times(1.6)
n = len(t)
noise = rng.normal(0, 1, n)
low = smooth(smooth(noise, 60), 40)            # warm, dark rumble
breath_out = (t < 0.9)
rate = np.where(breath_out, 25.0, 28.0)        # pulses per second
phase = 2 * np.pi * np.cumsum(rate) / SR
pulse = np.clip(np.sin(phase), 0, None) ** 2   # throaty flutter
env = np.where(breath_out,
               np.sin(np.pi * np.clip(t / 0.9, 0, 1)),
               0.7 * np.sin(np.pi * np.clip((t - 0.95) / 0.65, 0, 1)))
tone = 0.35 * np.sin(2 * np.pi * 52 * t)       # a body hum under the noise
purr = (low * 3.0 + tone) * pulse * env
save('purr', purr)

# ── Grind ───────────────────────────────────────────────────────────────────
t = times(0.55)
n = len(t)
noise = rng.normal(0, 1, n)
grit = noise - smooth(noise, 6)                 # keep the gritty highs
grit = smooth(grit, 3)                          # but not hiss
body = smooth(noise, 25) * 2.5                  # stone-on-stone body
# The pestle's stroke: rises, rubs, fades; a slow wobble of pressure.
env = np.sin(np.pi * t / t[-1]) ** 0.7 * (0.75 + 0.25 * np.sin(2 * np.pi * 7 * t))
crackle = np.zeros(n)
for at in rng.uniform(0.05, 0.5, 9):
    i = int(at * SR)
    m = int(0.006 * SR)
    crackle[i:i + m] += rng.normal(0, 1, m) * np.exp(-np.arange(m) / SR / 0.0015) * 1.6
grind = (0.8 * grit + 0.6 * body) * env + crackle
save('grind', np.tanh(grind * 1.2))
