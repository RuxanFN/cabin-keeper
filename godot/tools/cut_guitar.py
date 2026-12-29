# Cuts the playable guitar's sounds (guitar.gd, town_busker.gd) from Astra's recordings (Codex's Sound generator; Kevin, 2026-12-28) in
# assets/sfx/source/astra/guitar_*.wav: a real steel-string acoustic, one string at a time, so a strum is six plucks.
# It makes no sound of its own. It only cuts, tunes, levels and pads.
#   guitar/s<string>_<fret>.wav   string 0 (low E) to 5, at frets 0, 3 and 6; guitar.gd reaches the frets between by a semitone of pitch
#   guitar/m<string>_<fret>.wav   the same with the palm on the strings
#   guitar/dead.wav, squeak.wav   a string the chord leaves out; fingertips sliding on a wound string
# LEAD of silence comes first, so a strum can start its strings a few ms apart within one frame (play(from_position)).
# Run: python godot/tools/cut_guitar.py   (needs numpy). It checks every note's pitch.
import wave
from pathlib import Path

import numpy as np

SFX = Path(__file__).resolve().parents[1] / 'assets' / 'sfx'
LEAD = .060
OPEN = [40, 45, 50, 55, 59, 64]     # MIDI: E2 A2 D3 G3 B3 E4, as in guitar.gd
FRETS = [0, 3, 6]
hz = lambda m: 440 * 2 ** ((m - 69) / 12)


def read(name):
    with wave.open(str(SFX / 'source' / 'astra' / f'guitar_{name}.wav')) as w:
        assert w.getsampwidth() == 2, name
        return w.getframerate(), np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels()).mean(axis=1) / 32768


def hits(r, x):
    """Every sound in a clip, from the moment it starts to just before the next."""
    n = r // 200
    e = np.sqrt(np.mean(x[:len(x) // n * n].reshape(-1, n) ** 2, axis=1))
    on = []
    for i in range(6, len(e)):   # loud, and far louder than the moment before; .8 s apart
        if e[i] > e.max() * .2 and e[i] > 3 * e[i - 6:i - 1].mean() and (not on or i - on[-1] > 160):
            on.append(i)
    at = []
    for i in on:
        a, b = max(0, (i - 12) * n), (i + 6) * n
        at.append(a + int(np.argmax(abs(x[a:b]) > .15 * abs(x[a:b]).max())))
    return [x[a:b] for a, b in zip(at, at[1:] + [len(x)])]


def cents(r, x, f0):
    """How far the note is from f0, by its first six partials together."""
    c = x[int(.05 * r):int((.85 if len(x) > r else .3) * r)]
    n = 1 << 20
    p, q = abs(np.fft.rfft(c * np.hanning(len(c)), n)), r / n
    ct = np.arange(-60, 60, .5)
    return ct[np.argmax(sum(np.log(p[np.rint(f0 * 2 ** (ct / 1200) * h / q).astype(int)] + 1e-3) for h in range(1, 7)))]


def faster(x, k):
    """Played k times as fast, by its spectrum, so nothing folds back."""
    n = 2 * round(len(x) / 2)
    m = 2 * round(n / k / 2)
    s = np.fft.rfft(x, n)
    return np.fft.irfft(s[:m // 2 + 1] if m < n else np.r_[s, np.zeros(m // 2 - n // 2)], m) * m / n


def save(name, r, x, secs, db):
    x = x[:int(secs * r)].copy()
    x[:r // 1000] *= np.linspace(0, 1, r // 1000)
    f = len(x) // 3
    x[-f:] *= np.linspace(1, 0, f) ** 2
    n = min(r // 10, len(x))
    c = np.cumsum(np.r_[0., x * x])
    x *= min(10 ** (db / 20) / np.sqrt((c[n:] - c[:-n]).max() / n), .85 / abs(x).max())
    with wave.open(str(SFX / 'guitar' / f'{name}.wav'), 'wb') as w:
        w.setparams((1, 2, r, 0, 'NONE', 'not compressed'))
        w.writeframes(np.rint(np.r_[np.zeros(int(r * LEAD)), x] * 32767).astype('<i2').tobytes())


worst = 0
for s in range(6):
    for kind, clip, secs, db in (('s', f'open{s}', 3.6, -16), ('m', f'mute{s}', .75, -19.5)):
        r, x = read(clip)
        t = hits(r, x)
        t = t[:2] if clip == 'mute5' else t   # its third is an octave up
        for i, fret in enumerate(FRETS):   # another pluck for each, so neighbours are not the same recording; a wobbly one is passed over
            off = 99
            for k in range(len(t)):
                p = t[(i + k) % len(t)]
                for _ in range(2):
                    p = faster(p, 2 ** (-cents(r, p, hz(OPEN[s])) / 1200))
                p = faster(p, 2 ** (fret / 12))
                off = abs(cents(r, p, hz(OPEN[s] + fret)))
                if off < 4:
                    break
            worst = max(worst, off)
            save(f'{kind}{s}_{fret}', r, p, secs, db)
assert worst < 4, f'a note is {worst:.1f} cents out'
r, x = read('squeak')
save('squeak', r, hits(r, x)[0], .4, -24)
r, x = read('dead')
save('dead', r, hits(r, x)[0], .2, -22)
print(f'guitar: 36 notes, the worst {worst:.1f} cents out')
