# Bakes the church bell's strike (church.gd) to godot/assets/sfx/church_bell.wav: mono 16-bit 44.1 kHz, 7 s.
# A bell's own inharmonic partials over a low note (hum, prime, minor-third tierce, quint, nominal and the ones above),
# each decaying at its own rate, the high ones fastest, a soft clapper knock at the start, and a gentle low-pass so it
# rings warm and far off rather than bright. Run: python godot/tools/bake_bell.py   (needs numpy)
import os, wave
import numpy as np

SR, DUR, F = 44100, 7.0, 196.0   # G3: low, round
PARTIALS = [(.5, .55, 5.5), (1.0, .7, 3.6), (1.19, .5, 2.6), (1.5, .25, 1.8), (2.0, .45, 1.6), (2.51, .18, 1.0),
            (2.66, .12, .9), (3.01, .1, .7), (4.1, .05, .45)]   # (ratio, level, decay time s)

t = np.arange(int(SR * DUR)) / SR
rng = np.random.default_rng(3)
y = np.zeros_like(t)
for r, a, d in PARTIALS:
    for beat in (-.35, .35):   # each partial a pair a hair apart: the slow warble of a real bell
        y += a * .5 * np.exp(-t / d) * np.sin(2 * np.pi * F * r * t + beat * t + rng.uniform(0, 6.28))
knock = rng.standard_normal(t.size) * np.exp(-t / .012) * .25
y += np.convolve(knock, np.ones(18) / 18, mode='same')
y *= np.minimum(1.0, t / .004)                    # no click at the onset
a = np.exp(-2 * np.pi * 3200 / SR); lp = np.empty_like(y); acc = 0.0
for i, v in enumerate(y):                         # one-pole low-pass at 3.2 kHz: warm, no glassy top
    acc = (1 - a) * v + a * acc; lp[i] = acc
lp *= np.minimum(1.0, (DUR - t) / .5)             # fade the tail's last half second
lp /= np.abs(lp).max() / .8
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'sfx', 'church_bell.wav')
with wave.open(out, 'wb') as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes((lp * 32767).astype('<i2').tobytes())
print('wrote', os.path.normpath(out))
assert os.path.getsize(out) > SR   # a self-check: the strike was written
