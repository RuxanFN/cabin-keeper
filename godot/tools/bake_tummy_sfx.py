"""A hungry tummy (assets/sfx/baked/tummy_*.wav): a low gurgle that swells, bends and trails off in a few bubbles.
Guest._rumble plays it when a guest has waited too long for their food. Run: python tools/bake_tummy_sfx.py (needs numpy)."""
import json, os, wave
import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'sfx', 'baked')
r = np.random.default_rng(11)
N = 4


def blip(hz, bend, dec):   # one bubble: a damped tone that slides
    t = np.arange(int(dec * 6 * SR)) / SR
    return np.sin(2 * np.pi * (hz * t + bend * t * t / 2)) * np.exp(-t / dec) * (1 - np.exp(-t / .004))


for v in range(N):
    dur = r.uniform(1.2, 1.8)
    x = np.zeros(int((dur + .6) * SR))
    knots = np.linspace(0, 1, 6)
    pitch = r.uniform(.75, 1.3, 6) * np.array([.8, 1.15, .95, 1.3, 1, .75])   # how the growl wanders
    at = .03
    while at < dur:   # a run of bubbles so close they growl
        k = at / dur
        p = np.interp(k, knots, pitch)
        loud = np.sin(np.pi * k ** .7) ** .8 * (.65 + .35 * np.sin(2 * np.pi * (2.3 * k + v * .3)) ** 2)
        b = blip(150 * p * r.uniform(.93, 1.07), 500 * p, .022)
        hi = .45 * blip(320 * p * r.uniform(.9, 1.1), 900 * p, .012)
        b[:len(hi)] += hi
        i = int(at * SR)
        x[i:i + len(b)] += (loud * r.uniform(.7, 1) * b)[:len(x) - i]
        at += r.uniform(.8, 1.2) / (30 * p)
    for j in range(r.integers(2, 4)):   # the last few, on their own
        b = blip(r.uniform(190, 300), 1600, .03) * r.uniform(.25, .5)
        i = int((dur + .05 + .13 * j) * SR)
        x[i:i + len(b)] += b[:len(x) - i]
    F, f = np.fft.rfft(x), np.fft.rfftfreq(len(x), 1 / SR)
    x = np.fft.irfft(F / (1 + (f / 750) ** 4) / (1 + (70 / np.maximum(f, 1)) ** 4), len(x))   # heard through a jumper
    x *= np.minimum(1, (len(x) - np.arange(len(x))) / (.05 * SR))
    x *= .45 / np.abs(x).max()
    with wave.open(os.path.join(OUT, 'tummy_%d.wav' % v), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype('<i2').tobytes())

path = os.path.join(OUT, 'index.json')
idx = json.load(open(path, encoding='utf-8'))
idx['tummy'] = N
with open(path, 'w', encoding='utf-8', newline='\n') as f:
    f.write(json.dumps(idx, indent=1) + '\n')
