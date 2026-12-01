# Music for the Hex & Herb demo video — composed in code, no samples, no
# borrowed tunes. A silent-film "tapper" on an old upright piano: stride left
# hand (bass, chord, fifth, chord), an original melody in A minor that turns to
# C major in the Wizard's tower, a spooky tremolo for the Dragon's swirl, a
# comic stinger for Baba Yaga's "BAM!", a gentle dawn and a slow
# "to be continued" ending. The cue times follow the video cut.
# Usage: python3 tool/compose_music.py out.wav
import sys
import numpy as np
from scipy.io import wavfile
from scipy.signal import fftconvolve

out = sys.argv[1]
SR = 44100
TOTAL = 156.3
L = np.zeros(int((TOTAL + 6) * SR)); R = np.zeros_like(L)
rng = np.random.default_rng(7)


def hz(m): return 440 * 2 ** ((m - 69) / 12)


def put(sig, start, pan=0.0):
    i = int(start * SR)
    if i >= len(L): return
    j = min(i + len(sig), len(L)); sig = sig[:j - i]
    L[i:j] += sig * (1 - pan) / 2 ** 0.5
    R[i:j] += sig * (1 + pan) / 2 ** 0.5


_cache = {}
def piano(m, vel, length=None):
    """An old upright: two slightly mistuned strings, bright hammer, the
    upper partials die first, a little noise of the hammer."""
    key = (m, length)
    if key not in _cache:
        f = hz(m)
        dur = length or (2.6 if m > 70 else 3.4)
        t = np.arange(int(dur * SR)) / SR
        s = np.zeros_like(t)
        for k in range(1, 9):
            fk = f * k * (1 + 0.0004 * k * k)          # string stiffness
            if fk > SR / 2.2: break
            dec = 1.1 + 0.9 * k + f / 900
            for cents in (-7, 7):                      # honky-tonk detune
                s += np.sin(2 * np.pi * fk * 2 ** (cents / 1200) * t) * np.exp(-t * dec) / k ** 1.1
        s *= np.minimum(1, t / 0.002)
        n = rng.standard_normal(int(0.012 * SR)) * np.exp(-np.arange(int(0.012 * SR)) / (0.003 * SR)) * 0.25
        s[:len(n)] += n
        if length: s *= np.clip((dur - t) / 0.08, 0, 1)
        _cache[key] = s / 8
    return _cache[key] * vel


# ── Harmony ────────────────────────────────────────────────────────────────
CH = {
    'Am': (45, [57, 60, 64]), 'E7': (40, [56, 59, 62]), 'Dm': (38, [57, 62, 65]),
    'F': (41, [57, 60, 65]), 'C': (36, [55, 60, 64]), 'G7': (43, [55, 59, 65]),
    'A7': (45, [55, 61, 64]),
}
# Theme A (A minor): chords per half bar, melody (beat, note, length)
A_CH = [('Am', 'Am'), ('E7', 'E7'), ('Am', 'Am'), ('Dm', 'E7'),
        ('Am', 'Am'), ('F', 'F'), ('E7', 'E7'), ('Am', 'Am')]
A_MEL = [
    [(0, 76, .5), (.5, 81, .5), (1, 84, .5), (1.5, 83, .5), (2, 81, 1), (3, 76, 1)],
    [(0, 80, .5), (.5, 83, .5), (1, 86, .5), (1.5, 84, .5), (2, 83, 1.5), (3.5, 80, .5)],
    [(0, 81, .5), (.5, 84, .5), (1, 88, .5), (1.5, 86, .5), (2, 84, .5), (2.5, 83, .5), (3, 81, 1)],
    [(0, 77, .5), (.5, 81, .5), (1, 86, 1), (2, 80, .5), (2.5, 83, .5), (3, 88, 1)],
    [(0, 88, .5), (.5, 87, .5), (1, 88, .5), (1.5, 84, .5), (2, 81, 1), (3, 84, 1)],
    [(0, 84, .5), (.5, 81, .5), (1, 77, .5), (1.5, 81, .5), (2, 84, 1), (3, 89, 1)],
    [(0, 88, .5), (.5, 86, .5), (1, 84, .5), (1.5, 83, .5), (2, 81, .5), (2.5, 80, .5), (3, 83, 1)],
    [(0, 81, 1.5), (1.5, 76, .5), (2, 69, 1)],
]
# Theme B (C major), the Wizard's tower and the brew
B_CH = [('C', 'C'), ('G7', 'G7'), ('C', 'C'), ('F', 'F'),
        ('C', 'C'), ('A7', 'A7'), ('Dm', 'G7'), ('C', 'C')]
B_MEL = [
    [(0, 79, .5), (.5, 84, .5), (1, 88, .5), (1.5, 84, .5), (2, 91, 1), (3, 88, 1)],
    [(0, 86, .5), (.5, 83, .5), (1, 79, .5), (1.5, 83, .5), (2, 86, 1), (3, 89, 1)],
    [(0, 88, .5), (.5, 89, .5), (1, 90, .5), (1.5, 91, .5), (2, 88, 1), (3, 84, 1)],
    [(0, 81, .5), (.5, 84, .5), (1, 89, 1), (2, 88, .5), (2.5, 86, .5), (3, 84, 1)],
    [(0, 84, .5), (.5, 88, .5), (1, 91, .5), (1.5, 88, .5), (2, 96, 1), (3, 91, 1)],
    [(0, 85, .5), (.5, 88, .5), (1, 91, .5), (1.5, 88, .5), (2, 85, 1), (3, 81, 1)],
    [(0, 86, .5), (.5, 89, .5), (1, 93, 1), (2, 91, .5), (2.5, 89, .5), (3, 86, 1)],
    [(0, 84, 1.5), (1.5, 79, .5), (2, 72, 1)],
]


def bar(t0, bpm, chords, mel, vel=1.0, melody=True):
    beat = 60 / bpm
    # left hand: per beat  bass / chord / bass(fifth) / chord
    names = [chords[0], chords[0], chords[1], chords[1]]
    for b, name in enumerate(names):
        root, ch = CH[name]
        tb = t0 + b * beat
        if b % 2 == 0:
            bass = root if (b == 0 or chords[0] != chords[1]) else (root - 5 if root - 5 >= 33 else root + 7)
            put(piano(bass, 0.55 * vel), tb, pan=-0.25)
        else:
            for n in ch: put(piano(n, 0.2 * vel), tb, pan=-0.05)
    if melody:
        for (bt, n, ln) in mel:
            put(piano(n, 0.42 * vel), t0 + bt * beat, pan=0.2)
            put(piano(n - 12, 0.14 * vel), t0 + bt * beat, pan=0.2)   # octave below
    return 4 * beat


def play_theme(start, end, bpm, CHS, MELS, pos=0, vel=1.0):
    t = start
    while t < end - 0.3:
        i = pos % 8
        t += bar(t, bpm, CHS[i], MELS[i], vel)
        pos += 1
    return pos


# ── The cues (seconds of the video) ────────────────────────────────────────
# 0–7 intro: a run up the A minor chord, then the vamp
for i, n in enumerate([57, 60, 64, 69, 72, 76, 81, 84, 88]):
    put(piano(n, 0.35), 0.15 + i * 0.09, pan=0.1)
for n in [56, 59, 62, 64, 76, 80, 83]:
    put(piano(n, 0.3), 1.1)
for k in range(10):                                   # tremolo on E7
    put(piano(83 if k % 2 else 80, 0.18), 1.4 + k * 0.11, pan=0.2)
bpm = 132
t = 2.9
while t < 7.0:
    t += bar(t, bpm, ('Am', 'Am'), [], 0.8, melody=False)

# 7–65.5 the journey: theme A
pos = play_theme(7.0, 65.5, bpm, A_CH, A_MEL)

# 65.5–73.5 the Dragon's swirl: spooky tremolo, rising chromatic bass
for k in range(int(8 / 0.09)):
    tt = 65.5 + k * 0.09
    put(piano([75, 78, 81, 84][k % 4], 0.11 + 0.002 * k), tt, pan=0.3 * np.sin(k))
for k in range(8):
    put(piano(33 + k, 0.5), 65.5 + k * 1.0, pan=-0.3)

# 73.5–77 three gates: a held pulse, waiting
for k in range(8):
    put(piano(40, 0.45), 73.5 + k * 0.45, pan=-0.2)
    if k % 2: put(piano(64, 0.15), 73.5 + k * 0.45)

# 77 BAM!: a low cluster and a crash, then the chase again
for n in (33, 34, 35, 45, 46):
    put(piano(n, 0.7), 77.0, pan=-0.2)
for n in (84, 85, 90, 91, 96):
    put(piano(n, 0.45), 77.02, pan=0.3)
pos = play_theme(77.9, 92.47, bpm, A_CH, A_MEL, pos=0)
# 85.6 "not that jar": a comic run down
for i, n in enumerate(range(88, 70, -1)):
    put(piano(n, 0.28), 85.6 + i * 0.045, pan=0.25)

# 92.5–119.6 the Wizard's tower and the brew: theme B, a little faster
posb = play_theme(92.47, 119.63, 138, B_CH, B_MEL)

# 119.6–127.6 warm again: theme B, softer and slower
play_theme(119.63, 127.63, 116, B_CH, B_MEL, pos=0, vel=0.75)

# 127.6–135.6 dawn: slow rolling chords, C – F – C – G7 – C
for k, name in enumerate(['C', 'F', 'C', 'G7']):
    root, ch = CH[name]
    t0 = 127.63 + k * 2.0
    put(piano(root, 0.35), t0, pan=-0.2)
    for i, n in enumerate(ch + [ch[0] + 12, ch[1] + 12, ch[2] + 12]):
        put(piano(n, 0.16), t0 + i * 0.17, pan=-0.2 + 0.08 * i)

# 135.6–141.3 cards for stars: theme B, quick and bright
play_theme(135.63, 141.3, 150, B_CH, B_MEL, pos=4)

# 141.3–156.3 to be continued: theme A slowing down, a question at the end
t = 141.3
for i, b in enumerate([4, 5, 6]):
    bpm_i = 108 - i * 14
    t += bar(t, bpm_i, A_CH[b], A_MEL[b], 0.8 - 0.1 * i)
# the last chord: A minor, and a high E that is left open (the story goes on)
for n in (45, 52, 57, 60, 64):
    put(piano(n, 0.32, length=None), t + 0.3, pan=-0.1)
put(piano(88, 0.3), t + 1.4, pan=0.3)
put(piano(93, 0.22), t + 2.6, pan=0.3)

# ── Room and master ────────────────────────────────────────────────────────
def impulse(seed):
    tt = np.arange(int(1.8 * SR)) / SR
    n = np.random.default_rng(seed).standard_normal(len(tt)) * np.exp(-tt / 0.35)
    n = np.convolve(n, np.ones(12) / 12, mode='same')
    return n / np.abs(n).sum() * 30
wetL = fftconvolve(L, impulse(1))[:len(L)]
wetR = fftconvolve(R, impulse(2))[:len(R)]
mix = np.stack([L + 0.25 * wetL, R + 0.25 * wetR], axis=1)
# a whisper of old-film hiss
mix += rng.standard_normal(mix.shape) * 0.0015
total = int(TOTAL * SR)
mix = mix[:total]
tt = np.arange(total) / SR
fade = np.minimum(1, tt / 0.3) * np.clip((tt[-1] - tt) / 2.5, 0, 1)
mix *= fade[:, None]
mix *= 10 ** (-2 / 20) / np.abs(mix).max()
wavfile.write(out, SR, (mix * 32767).astype(np.int16))
print(f'{out}: {total / SR:.1f} s')
