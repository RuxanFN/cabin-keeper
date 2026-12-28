"""The carnival's and the balloon field's sounds (scripts/carnival.gd, fair_water.gd, balloon_field.gd), made here from nothing: the fair
organ's waltz (our own tune, a loop), the water gun's hiss (a loop) and a balloon burner's roar.
Run: python godot/tools/bake_fair_sfx.py   (needs numpy). Writes godot/assets/sfx/fair/*.wav, mono 16-bit."""
import os, wave
import numpy as np

SR = 32000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'sfx', 'fair')
rng = np.random.default_rng(7)
BEAT = 60 / 160.0


def save(name, x, peak):
    x = x / np.abs(x).max() * peak
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype('<i2').tobytes())
    print('%-8s %.1f s' % (name, len(x) / SR))


def hz(n):   # 'G4', 'F#5'
    k = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}[n[0]] + (1 if '#' in n else 0) + 12 * (int(n[-1]) + 1)
    return 440 * 2 ** ((k - 69) / 12)


def pipe(f, secs, stops, soft=.03):
    """An organ pipe: a few harmonics, a breath of chiff as it speaks, a slow tremble."""
    n = int(secs * SR); t = np.arange(n) / SR
    trem = 1 + .05 * np.sin(2 * np.pi * 5.6 * t)
    x = sum(a * np.sin(2 * np.pi * f * h * t + .0025 * f / 100 * np.sin(2 * np.pi * 5.6 * t)) for h, a in stops if f * h < SR * .42)
    chiff = rng.normal(size=n) * np.exp(-t / .012) * .10
    env = np.minimum(1, t / soft) * np.minimum(1, (secs - t) / .05)
    return (x * trem + chiff) * env


def bell(f, secs):
    n = int(secs * SR); t = np.arange(n) / SR
    return sum(a * np.sin(2 * np.pi * f * h * t) * np.exp(-t * d) for h, a, d in ((1, 1, 4), (2.76, .35, 7), (5.4, .15, 12))) * np.minimum(1, (secs - t) / .05)


FLUTE = ((1, 1), (2, .45), (3, .18), (4, .12)); REED = ((1, .6), (2, .5), (3, .42), (4, .25), (5, .2), (6, .1)); BASS = ((1, 1), (2, .5), (3, .3), (4, .12))
CH = {'G': ('G2', 'D3', ('G3', 'B3', 'D4')), 'C': ('C3', 'G2', ('G3', 'C4', 'E4')), 'D': ('D3', 'A2', ('F#3', 'A3', 'C4')), 'e': ('E3', 'B2', ('G3', 'B3', 'E4')), 'a': ('A2', 'E3', ('A3', 'C4', 'E4'))}
BARS = 'G G C G  e a D D  G G C G  a D G G  C C G G  D D G G  C C G e  a D G G'.split()
# the tune, a bar at a time: note:beats
TUNE = '''D5:1 B4:1 D5:1 | G5:2 F#5:1 | E5:1 C5:1 E5:1 | D5:3 | B4:1 E5:1 G5:1 | A5:2 G5:1 | F#5:1 E5:1 F#5:1 | D5:3
D5:1 B4:1 D5:1 | G5:2 B5:1 | C6:1 B5:1 A5:1 | G5:3 | E5:1 A5:1 G5:1 | F#5:1 E5:1 F#5:1 | G5:3 | G5:2 -:1
E5:1.5 F#5:.5 G5:1 | C6:2 G5:1 | B5:1.5 A5:.5 G5:1 | D5:3 | F#5:1.5 G5:.5 A5:1 | C6:2 A5:1 | B5:1 A5:1 G5:1 | D5:3
E5:1.5 F#5:.5 G5:1 | C6:2 E6:1 | D6:1.5 B5:.5 G5:1 | E5:3 | C5:1 E5:1 A5:1 | F#5:1 A5:1 D5:1 | G5:3 | G5:1 -:2'''.replace('\n', ' | ').split(' | ')


def organ():
    assert len(TUNE) == len(BARS) == 32
    n = int(BEAT * 3 * 32 * SR); x = np.zeros(n)
    def put(at, s, k):
        i = int(at * SR); j = np.arange(i, i + len(s)) % n; np.add.at(x, j, s * k)   # what rings over the end starts the loop
    for b, c in enumerate(BARS):
        t0 = b * 3 * BEAT; root, fifth, tri = CH[c]
        put(t0, pipe(hz(root if b % 2 == 0 else fifth), BEAT * .85, BASS), .55)
        for k in (1, 2):
            for note in tri: put(t0 + k * BEAT, pipe(hz(note), BEAT * .42, FLUTE, .012), .17)
        at = t0
        for nd in TUNE[b].split():
            note, beats = nd.split(':'); beats = float(beats)
            if note != '-':
                put(at, pipe(hz(note), beats * BEAT * .93, REED if b >= 16 else FLUTE), .34)
                put(at, pipe(hz(note) / 2, beats * BEAT * .9, FLUTE), .12)
                if b % 4 == 3 or b >= 24: put(at, bell(hz(note) * 2, .9), .10)
            at += beats * BEAT
    f = np.fft.rfftfreq(n, 1 / SR); X = np.fft.rfft(x) / (1 + (f / 5200) ** 4)
    d = np.roll(np.fft.irfft(X, n), int(.11 * SR)) * .16   # a little of the snowfield's echo
    return np.fft.irfft(X, n) + d


def noise(secs, lo, hi):   # seamless: shaped in the spectrum
    n = int(secs * SR); f = np.fft.rfftfreq(n, 1 / SR)
    X = np.fft.rfft(rng.normal(size=n)) * (1 / (1 + (lo / np.maximum(f, 1)) ** 4)) / (1 + (f / hi) ** 3)
    x = np.fft.irfft(X, n); return x / np.abs(x).max()


save('organ', organ(), .7)
t = np.arange(2 * SR) / SR
save('water', noise(2, 700, 5200) * (1 + .18 * np.sin(2 * np.pi * 11 * t) + .1 * np.sin(2 * np.pi * 17.5 * t)), .5)
t = np.arange(int(3.2 * SR)) / SR
env = np.minimum(1, t / .10) * np.exp(-np.maximum(t - 1.9, 0) / .3) * np.minimum(1, (3.2 - t) / .1)
save('burner', (noise(3.2, 60, 520) + .35 * noise(3.2, 500, 2600)) * (1 + .15 * noise(3.2, 3, 14)) * env, .8)
