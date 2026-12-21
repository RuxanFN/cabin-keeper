"""The talking sound (assets/sfx/baked/talk_*.wav), one for everybody: a faint typewriter, the key's tap and then the type bar
on paper. Christian picked it from eight (2026-12-21). Run: python tools/bake_talk_sfx.py (needs numpy)."""
import json, os, wave
import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'sfx', 'baked')
r = np.random.default_rng(5)
t = np.arange(int(.12 * SR)) / SR


def puff(lo, hi, att, dec):   # a breath of filtered noise
    F = np.fft.rfft(r.normal(0, 1, len(t)))
    f = np.fft.rfftfreq(len(t), 1 / SR)
    n = np.fft.irfft(F / (1 + (lo / np.maximum(f, 1)) ** 4) / (1 + (f / hi) ** 4), len(t))
    return n / np.abs(n).max() * (1 - np.exp(-t / att)) * np.exp(-t / dec)


N = 8
for v in range(N):
    p = r.uniform(.95, 1.05)
    slap = puff(900, 4200, .0003, .009)
    for hz, a, d in [(210, .2, .016), (430, .1, .011), (1850, .024, .007), (2900, .012, .005)]:
        slap += a * np.sin(2 * np.pi * hz * p * t) * np.exp(-t / d)
    k = int(.009 * SR)
    x = .45 * puff(1500, 5000, .0004, .004) + np.concatenate([np.zeros(k), slap[:-k]])
    x *= np.minimum(1, (t[-1] - t) / .02)
    x *= .2 / np.abs(x).max()
    with wave.open(os.path.join(OUT, 'talk_%d.wav' % v), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype('<i2').tobytes())

path = os.path.join(OUT, 'index.json')
idx = json.load(open(path, encoding='utf-8'))
idx['talk'] = N
with open(path, 'w', encoding='utf-8', newline='\n') as f:
    f.write(json.dumps(idx, indent=1) + '\n')
