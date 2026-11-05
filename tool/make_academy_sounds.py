"""Original sounds for the Academy page (made in code, no samples).

1. scroll_unroll  — parchment unrolling: soft paper rustle that swells and
   settles, with a light "thump" of the wooden rod at the end (3.9 s,
   matches the scroll frames).
2. academy_chimes — a quiet magical bed of soft bell chimes and a low warm
   hum, made to loop seamlessly under the typing text (12 s).

Run:  python3 tool/make_academy_sounds.py
Writes assets/audio/scroll_unroll.wav and assets/audio/academy_chimes.wav
(convert to MP3 with ffmpeg).
"""
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, lfilter

SR = 44100
rng = np.random.default_rng(31)


def bandpass(x, lo, hi):
    b, a = butter(2, [lo / (SR / 2), hi / (SR / 2)], btype="band")
    return lfilter(b, a, x)


def lowpass(x, hi):
    b, a = butter(2, hi / (SR / 2), btype="low")
    return lfilter(b, a, x)


def save(name, x, peak=0.8):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    wavfile.write(f"assets/audio/{name}.wav", SR, (x * 32767).astype(np.int16))


# ── 1. Scroll unrolling ──────────────────────────────────────────────────────
def scroll_unroll(dur=3.9):
    n = int(SR * dur)
    t = np.arange(n) / SR
    noise = rng.standard_normal(n)
    # Paper body: band-passed noise; crinkle: sparse sharp ticks.
    body = bandpass(noise, 1500, 7000)
    ticks = np.zeros(n)
    for _ in range(260):
        i = rng.integers(0, n - 200)
        ticks[i:i + 120] += rng.uniform(0.3, 1.0) * np.exp(-np.arange(120) / 18) * rng.choice([-1, 1])
    ticks = bandpass(ticks, 2500, 9000)
    # Swell while unrolling (0.2–3.2 s), then settle.
    env = np.clip(t / 0.4, 0, 1) * np.clip((3.4 - t) / 0.8, 0, 1)
    wobble = 0.65 + 0.35 * np.sin(2 * np.pi * 2.3 * t + rng.uniform(0, 6))
    x = (0.5 * body + 0.9 * ticks) * env * wobble
    # Wooden rod settles at ~3.4 s: soft low knock.
    i = int(3.4 * SR)
    k = np.arange(int(0.25 * SR)) / SR
    knock = np.sin(2 * np.pi * 140 * k) * np.exp(-k * 28) + 0.4 * lowpass(rng.standard_normal(len(k)), 600) * np.exp(-k * 40)
    x[i:i + len(k)] += 1.6 * knock[: n - i]
    return x


# ── 2. Magical chimes bed (seamless loop) ────────────────────────────────────
def academy_chimes(dur=12.0):
    n = int(SR * dur)
    t = np.arange(n) / SR
    x = np.zeros(n)
    # Warm low hum: two soft tones, slow breathing (periods divide the loop).
    for f, g in ((110.0, 0.10), (164.8, 0.06)):
        x += g * np.sin(2 * np.pi * f * t) * (0.7 + 0.3 * np.sin(2 * np.pi * t / 6.0))
    # Bell chimes: pentatonic, gentle, scattered; tails wrap around the loop.
    notes = [659.3, 784.0, 880.0, 1046.5, 1174.7, 1318.5, 1568.0]
    for _ in range(14):
        start = rng.uniform(0, dur)
        f = rng.choice(notes)
        L = int(2.5 * SR)
        k = np.arange(L) / SR
        bell = (np.sin(2 * np.pi * f * k) + 0.35 * np.sin(2 * np.pi * f * 2.76 * k) * np.exp(-k * 3)) * np.exp(-k * 1.6)
        bell *= np.clip(k / 0.005, 0, 1) * rng.uniform(0.12, 0.25)
        idx = (int(start * SR) + np.arange(L)) % n  # wrap → seamless loop
        np.add.at(x, idx, bell)
    return x


if __name__ == "__main__":
    save("scroll_unroll", scroll_unroll(), peak=0.7)
    save("academy_chimes", academy_chimes(), peak=0.45)
    print("done")
