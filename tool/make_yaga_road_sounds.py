"""Sounds for the road to Baba Yaga, made in code (numpy -> wav -> mp3 via ffmpeg).

wind_howl.mp3      ~4 s  low wind with a wavering "oo-oo" howl (darkness falls)
creak.mp3          ~1.6 s old wood / branch creak in the dark
creature_squeak.mp3 ~0.5 s tiny "pull me" squeak of a creature on a rope
rope_climb.mp3     ~0.8 s quick scratchy scramble (creature runs back up)
hut_stomp.mp3      ~5 s  heavy chicken-leg steps + log-house creaks (hut turn clip, 5 s)
thunder.mp3        ~2.5 s lightning crack + rumble (Wizard road, wrong choice)
voice_wizard.mp3   ~1 s  angry Wizard bubble sound: stern rising "hmm" + magic shimmer

Run: python3 tool/make_yaga_road_sounds.py
"""
import os
import subprocess
import tempfile

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, lfilter

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'audio')
rng = np.random.default_rng(7)


def t(sec):
    return np.arange(int(SR * sec)) / SR


def bp(x, lo, hi, order=2):
    b, a = butter(order, [lo / (SR / 2), hi / (SR / 2)], btype='band')
    return lfilter(b, a, x)


def lp(x, hi, order=2):
    b, a = butter(order, hi / (SR / 2))
    return lfilter(b, a, x)


def env(n, attack, release):
    e = np.ones(n)
    a = int(SR * attack)
    r = int(SR * release)
    e[:a] = np.linspace(0, 1, a)
    e[-r:] = np.linspace(1, 0, r)
    return e


def save(name, x, peak=0.8):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    with tempfile.NamedTemporaryFile(suffix='.wav', delete=False) as f:
        wavfile.write(f.name, SR, (x * 32767).astype(np.int16))
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', f.name, '-b:a', '96k',
                        os.path.join(OUT, name)], check=True)
    os.unlink(f.name)
    print(name, round(len(x) / SR, 2), 's')


def wind_howl():
    tt = t(4.0)
    noise = rng.standard_normal(len(tt))
    base = lp(noise, 500) * 0.6
    # wavering howl: band-passed noise whose centre glides 260-420 Hz
    centre = 330 + 80 * np.sin(2 * np.pi * 0.35 * tt) + 30 * np.sin(2 * np.pi * 1.3 * tt)
    howl = np.zeros_like(tt)
    for i in range(0, len(tt), 2048):
        seg = noise[i:i + 2048]
        c = centre[i]
        howl[i:i + 2048] = bp(seg, c * 0.85, c * 1.15)[:len(seg)]
    howl *= 4 * (0.5 + 0.5 * np.sin(2 * np.pi * 0.5 * tt - 1.5))
    return (base + howl) * env(len(tt), 0.8, 1.2)


def creak(sec=1.6, f0=95):
    tt = t(sec)
    # stick-slip: a train of clicks whose rate glides, filtered by wood resonances
    rate = f0 + 40 * np.sin(np.pi * tt / sec)
    phase = np.cumsum(rate) / SR
    clicks = (np.diff(np.floor(phase), prepend=0) > 0).astype(float)
    clicks *= 0.6 + 0.4 * rng.random(len(tt))
    x = bp(clicks, 300, 900) + 0.6 * bp(clicks, 1100, 2400)
    return x * env(len(tt), 0.15, 0.4)


def squeak():
    tt = t(0.5)
    f = 1500 + 700 * np.sin(np.pi * tt / 0.5) ** 2 + 120 * np.sin(2 * np.pi * 28 * tt)
    x = np.sin(2 * np.pi * np.cumsum(f) / SR)
    x = x * np.exp(-((tt - 0.16) / 0.11) ** 2) + 0.8 * x * np.exp(-((tt - 0.36) / 0.07) ** 2)
    return lp(x, 4500)


def rope_climb():
    tt = t(0.8)
    x = np.zeros_like(tt)
    for k in range(12):
        s = int(SR * (0.02 + k * 0.06 + rng.random() * 0.01))
        n = int(SR * 0.025)
        burst = rng.standard_normal(n) * np.exp(-np.linspace(0, 6, n))
        x[s:s + n] += burst[:len(x[s:s + n])] * (1 - k / 14)
    return bp(x, 1800, 4500)


def hut_stomp():
    tt = t(5.0)
    x = np.zeros_like(tt)
    steps = [0.35, 1.05, 1.75, 2.4, 3.05, 3.7, 4.3]
    for i, s0 in enumerate(steps):
        s = int(SR * s0)
        n = int(SR * 0.45)
        k = np.arange(n) / SR
        thud = np.sin(2 * np.pi * (55 - 25 * k) * k) * np.exp(-k * 9)
        thud += 0.4 * lp(rng.standard_normal(n), 250) * np.exp(-k * 14)
        scratch = bp(rng.standard_normal(n), 2000, 5000) * np.exp(-k * 25) * 0.25  # claws
        x[s:s + n] += (thud + scratch)[:len(x[s:s + n])] * (0.8 + 0.2 * (i % 2))
    # log-house creaks between steps
    for s0, f0 in [(0.7, 80), (2.0, 110), (3.3, 90)]:
        c = creak(0.9, f0) * 0.5
        s = int(SR * s0)
        x[s:s + len(c)] += c[:len(x[s:s + len(c)])]
    return x * env(len(tt), 0.05, 0.5)


def thunder():
    tt = t(2.6)
    crack = bp(rng.standard_normal(len(tt)), 800, 6000) * np.exp(-tt * 18)
    rumble = lp(rng.standard_normal(len(tt)), 120, 3) * 6
    rumble *= np.exp(-tt * 1.4) * (1 + 0.5 * np.sin(2 * np.pi * 3 * tt))
    return crack + rumble


def voice_wizard():
    """Wizard's bubble sound (angry): a stern low 'hmm' that rises, with a magic shimmer.
    Kept ear-friendly like the other voices (130 Hz - 4.5 kHz)."""
    tt = t(1.0)
    f = 125 + 35 * np.clip(tt / 0.6, 0, 1) + 6 * np.sin(2 * np.pi * 6 * tt)
    ph = 2 * np.pi * np.cumsum(f) / SR
    hum = np.sin(ph) + 0.6 * np.sin(2 * ph) + 0.35 * np.sin(3 * ph) + 0.2 * np.sin(4 * ph)
    hum *= np.minimum(tt / 0.06, 1) * np.exp(-np.maximum(tt - 0.5, 0) * 4)
    shimmer = np.zeros_like(tt)
    for k, fr in enumerate([1320, 1568, 1760, 2093, 2349]):
        s = 0.12 + k * 0.07
        m = tt >= s
        shimmer[m] += np.sin(2 * np.pi * fr * (tt[m] - s)) * np.exp(-(tt[m] - s) * 9)
    x = hum + 0.18 * shimmer
    b, a = butter(2, 130 / (SR / 2), btype='high')
    x = lp(lfilter(b, a, x), 4500)
    return x * env(len(tt), 0.02, 0.15)


if __name__ == '__main__':
    save('voice_wizard.mp3', voice_wizard(), 0.6)
    save('wind_howl.mp3', wind_howl(), 0.6)
    save('creak.mp3', creak(), 0.7)
    save('creature_squeak.mp3', squeak(), 0.55)
    save('rope_climb.mp3', rope_climb(), 0.5)
    save('hut_stomp.mp3', hut_stomp(), 0.85)
    save('thunder.mp3', thunder(), 0.9)
