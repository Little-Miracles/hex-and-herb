"""Character "voice" sounds: a short signature sound that plays when a
character's speech bubble appears (no spoken voice, by design: players read
faster than a narrator speaks). Made in code, no samples.

Ear-friendly: energy kept low and warm (about 130 Hz - 4.5 kHz), soft attack,
no harsh top.

  voice_dragon     0.9 s  low warm rumble + a small puff of fire
  voice_keeper     0.9 s  creaking wood + rustling leaves (Forest Keeper)
  voice_apprentice 0.6 s  soft page rustle + a quiet low chime
  voice_vodyanoy   0.9 s  slow swamp bubbles (Water Spirit)
  voice_werewolf   0.8 s  short low growl
  voice_vampire    0.8 s  bat wings fluttering
  voice_mummy      0.9 s  dry bandages rustling + a low dusty sigh

Baba Yaga and the skeletons reuse laugh_witch_cackle / laugh_skeleton_giggle.

Run:  python3 tool/make_voice_sounds.py   (from the project root)
Writes WAV files to assets/audio/ (convert to MP3 with ffmpeg).
"""
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, lfilter

SR = 44100
rng = np.random.default_rng(909)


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
    x = lp(hp(x, 130), 4500)
    fi = int(0.02 * SR)
    x[:fi] *= np.linspace(0, 1, fi)
    fo = int(0.12 * SR)
    x[-fo:] *= np.linspace(1, 0, fo)
    return x / (np.max(np.abs(x)) + 1e-9) * peak


def save(name, x, peak=0.6):
    wavfile.write(f"assets/audio/{name}.wav", SR, (master(x, peak) * 32767).astype(np.int16))


def T(d):
    return np.arange(int(d * SR)) / SR


def env(t, a, d):
    """Soft attack a (s), then exponential decay d (1/s)."""
    return np.minimum(t / a, 1.0) * np.exp(-np.maximum(t - a, 0) * d)


def noise(d):
    return rng.standard_normal(int(d * SR))


# Dragon: rumbling "hmm" at ~150 Hz with a slow wobble, then a puff of fire
def dragon():
    d = 0.9
    t = T(d)
    f = 150 + 12 * np.sin(2 * np.pi * 5 * t)
    ph = 2 * np.pi * np.cumsum(f) / SR
    hum = np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.25 * np.sin(3 * ph)
    hum *= 1 + 0.35 * np.sin(2 * np.pi * 23 * t)  # throaty grain
    hum *= env(t, 0.08, 2.2)
    puff = bp(noise(d), 300, 1800) * np.exp(-np.maximum(t - 0.45, 0) * 9) * (t > 0.45)
    crackle = np.zeros_like(t)
    for _ in range(14):
        i = int(rng.uniform(0.5, 0.85) * SR)
        crackle[i:i + 60] += rng.uniform(0.3, 0.8) * np.hanning(60)
    return hum + 0.5 * puff + 0.4 * bp(crackle, 600, 3000)


# Forest Keeper: two slow wooden creaks + leaves
def keeper():
    d = 0.9
    t = T(d)
    out = np.zeros_like(t)
    for start, f0 in ((0.0, 210), (0.35, 180)):
        m = (t >= start) & (t < start + 0.4)
        tt = t[m] - start
        f = f0 + 40 * np.sin(2 * np.pi * 1.5 * tt)
        ph = 2 * np.pi * np.cumsum(f) / SR
        pulses = (np.sin(2 * np.pi * 38 * tt) > 0.6).astype(float)  # stick-slip
        out[m] += np.sin(ph) * pulses * np.hanning(m.sum())
    out = bp(out, 150, 1400)
    leaves = bp(noise(d), 1200, 4000) * (0.5 + 0.5 * np.sin(2 * np.pi * 7 * t) ** 2) * env(t, 0.15, 2.5)
    return out + 0.35 * leaves


# Apprentice: page rustle + soft low chime
def apprentice():
    d = 0.6
    t = T(d)
    rustle = bp(noise(d), 900, 3500) * env(t, 0.03, 9)
    f = 392.0
    chime = (np.sin(2 * np.pi * f * t) + 0.3 * np.sin(2 * np.pi * f * 2 * t)) * env(t, 0.01, 6) * (t > 0.08)
    return 0.6 * rustle + 0.7 * chime


# Vodyanoy: slow bubbles rising, each a short falling-pitch "bloop"
def vodyanoy():
    d = 0.9
    t = T(d)
    out = np.zeros_like(t)
    for k in range(6):
        s = 0.05 + k * 0.13 + rng.uniform(-0.03, 0.03)
        n = int(0.11 * SR)
        tt = np.arange(n) / SR
        f = rng.uniform(220, 380) * (1 + 1.4 * tt / 0.11)  # bubble pitch rises as it pops
        b = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-tt * 30)
        i = int(s * SR)
        out[i:i + n] += b[: len(out) - i]
    murk = lp(noise(d), 400) * 0.15
    return out + murk


# Werewolf: short low growl (rough noise shaped by a low formant)
def werewolf():
    d = 0.8
    t = T(d)
    f = 110 + 25 * np.sin(2 * np.pi * 3 * t)
    ph = 2 * np.pi * np.cumsum(f) / SR
    saw = 2 * ((ph / (2 * np.pi)) % 1) - 1
    rough = saw * (1 + 0.6 * bp(noise(d), 20, 60) * 8)
    growl = bp(rough, 150, 900) * env(t, 0.1, 2.8)
    return growl


# Vampire: bat wing flaps (soft whooshes) speeding up
def vampire():
    d = 0.8
    t = T(d)
    out = np.zeros_like(t)
    s = 0.0
    gap = 0.16
    while s < d - 0.08:
        n = int(0.07 * SR)
        i = int(s * SR)
        flap = bp(noise(0.07), 250, 1500) * np.hanning(n)
        out[i:i + n] += flap[: len(out) - i]
        s += gap
        gap *= 0.82
    return out


# Mummy: dry bandage rustle + a low dusty sigh "hhhaaa"
def mummy():
    d = 0.9
    t = T(d)
    rustle = bp(noise(d), 1500, 4200) * (np.abs(np.sin(2 * np.pi * 4 * t)) ** 3) * env(t, 0.05, 2)
    sigh_src = noise(d)
    sigh = (bp(sigh_src, 500, 900) + 0.6 * bp(sigh_src, 1000, 1400)) * env(t, 0.3, 3) * (t > 0.2)
    return 0.4 * rustle + sigh


if __name__ == "__main__":
    save("voice_dragon", dragon())
    save("voice_keeper", keeper())
    save("voice_apprentice", apprentice(), 0.5)
    save("voice_vodyanoy", vodyanoy(), 0.85)
    save("voice_werewolf", werewolf())
    save("voice_vampire", vampire(), 0.55)
    save("voice_mummy", mummy(), 0.55)
    print("done")
