"""Original sounds for the crossroads intro and the spell game (made in code,
no samples). Phone-safe: no sub-bass, no harsh top.

  ghost_whoosh   2.2 s  a ghostly "oo-oo" that flies away into the distance
  drop_ripple    3.0 s  a soft drop + ringing ripples spreading out
  spell_line_1…5 1.2 s  rising magic chords, one per correct spell line
  spell_wrong    0.7 s  a dull "fizzle" for a wrong line
  candle_out     1.2 s  a candle puffed out + low sigh (time is up)
  veil_shimmer   2.6 s  shimmering sweep while the veil folds like an accordion
  cards_shuffle  1.4 s  playing cards shuffled on a wooden stump

Run:  python3 tool/make_crossroads_sounds.py
Writes WAV files to assets/audio/ (convert to MP3 with ffmpeg).
"""
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, lfilter

SR = 44100
rng = np.random.default_rng(66)


def bp(x, lo, hi):
    b, a = butter(2, [lo / (SR / 2), hi / (SR / 2)], btype="band")
    return lfilter(b, a, x)


def lp(x, hi):
    b, a = butter(2, hi / (SR / 2), btype="low")
    return lfilter(b, a, x)


def hp(x, lo):
    b, a = butter(2, lo / (SR / 2), btype="high")
    return lfilter(b, a, x)


def master(x, peak):
    x = lp(hp(x, 130), 7000)
    fi = int(0.01 * SR)
    x[:fi] *= np.linspace(0, 1, fi)
    fo = int(0.08 * SR)
    x[-fo:] *= np.linspace(1, 0, fo)
    return x / (np.max(np.abs(x)) + 1e-9) * peak


def save(name, x, peak=0.7):
    wavfile.write(f"assets/audio/{name}.wav", SR, (master(x, peak) * 32767).astype(np.int16))


def T(d):
    return np.arange(int(d * SR)) / SR


def bell(f, d, decay=2.0):
    t = T(d)
    return (np.sin(2 * np.pi * f * t) + 0.35 * np.sin(2 * np.pi * f * 2.76 * t) * np.exp(-t * 4)) * np.exp(-t * decay)


# ghost: vowel-like "oo" gliding down and fading, with airy wind moving away
def ghost_whoosh(d=2.2):
    t = T(d)
    f = 520 * np.exp(-t * 0.35)
    ph = 2 * np.cumsum(np.pi * f * (1 + 0.012 * np.sin(2 * np.pi * 5.5 * t))) / SR
    voice = np.sin(ph) + 0.3 * np.sin(2 * ph)
    voice *= np.clip(t / 0.25, 0, 1) * np.exp(-t * 1.1)
    air = bp(rng.standard_normal(len(t)), 500, 2500) * np.exp(-t * 1.4) * 0.6
    return lp(voice, 1800) + air


# drop + rings: a pluck and three widening ripples (chimes getting softer)
def drop_ripple(d=3.0):
    x = np.zeros(int(d * SR))
    t = T(0.25)
    plop = np.sin(2 * np.pi * (900 - 2400 * t) * t) * np.exp(-t * 30)
    x[:len(plop)] += plop
    for i, (at, f) in enumerate([(0.15, 660), (0.75, 784), (1.45, 988)]):
        b = bell(f, d - at, 1.8) * (0.55 - 0.12 * i)
        s = int(at * SR)
        x[s:s + len(b)] += b[: len(x) - s]
    return x


# five rising chords (pentatonic, higher each line)
SPELL = [(392.0, 493.9, 587.3), (440.0, 554.4, 659.3), (493.9, 622.3, 740.0),
         (587.3, 740.0, 880.0), (659.3, 830.6, 987.8)]


def spell_line(k, d=1.2):
    x = sum(bell(f, d, 2.6) for f in SPELL[k])
    sparkle = bp(rng.standard_normal(int(d * SR)), 3000, 6500) * np.exp(-T(d) * 6) * 0.25
    return x + sparkle


def spell_wrong(d=0.7):
    t = T(d)
    tone = np.sin(2 * np.pi * (240 - 90 * t) * t) * np.exp(-t * 5)
    fizz = bp(rng.standard_normal(len(t)), 800, 3000) * np.exp(-t * 7) * 0.5
    return tone + fizz


def candle_out(d=1.2):
    t = T(d)
    puff = bp(rng.standard_normal(len(t)), 300, 1500) * np.exp(-t * 9)
    sigh = np.sin(2 * np.pi * (330 - 120 * t) * t) * np.clip(t / 0.15, 0, 1) * np.exp(-t * 2.5) * 0.5
    return puff + lp(sigh, 1200)


def veil_shimmer(d=2.6):
    t = T(d)
    env = np.sin(np.pi * t / d) ** 1.5
    sweep = bp(rng.standard_normal(len(t)), 1500, 6000) * env * 0.5
    x = sweep
    for i in range(14):
        at = 0.1 + i * 0.17
        f = 660 * 2 ** (i / 12)
        b = bell(f, d - at, 3.0) * 0.25
        s = int(at * SR)
        x[s:s + len(b)] += b[: len(x) - s]
    return x


def cards_shuffle(d=1.4):
    x = np.zeros(int(d * SR))
    for _ in range(46):
        at = rng.uniform(0.05, 1.1)
        L = int(0.012 * SR)
        click = bp(rng.standard_normal(L), 1800, 6000) * np.exp(-np.arange(L) / (0.003 * SR))
        s = int(at * SR)
        x[s:s + L] += click * rng.uniform(0.4, 1.0)
    t = T(0.12)
    tap = np.sin(2 * np.pi * 180 * t) * np.exp(-t * 40)
    s = int(1.2 * SR)
    x[s:s + len(tap)] += tap * 1.5
    return x


if __name__ == "__main__":
    save("ghost_whoosh", ghost_whoosh(), 0.75)
    save("drop_ripple", drop_ripple(), 0.65)
    for k in range(5):
        save(f"spell_line_{k + 1}", spell_line(k), 0.6)
    save("spell_wrong", spell_wrong(), 0.6)
    save("candle_out", candle_out(), 0.7)
    save("veil_shimmer", veil_shimmer(), 0.6)
    save("cards_shuffle", cards_shuffle(), 0.7)
    print("done")
