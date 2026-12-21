# NOT USED since 2026-12-21: bake_walk_steps.py makes every footstep now. Running this puts the old ones back.
# Synthesises the town's hard-ground footsteps (no recording yet), mono 16-bit 32 kHz like the other baked steps:
#   step_walk_0..3: a boot on the stone sidewalk, a firm heel click, a soft thud and the toe rolling down after it
#   step_road_0..3: a boot on salted asphalt, a duller heel and the grit of road salt and slush under the sole
# Levels sit with step_in/step_out (peak ~.06). Run: python godot/tools/bake_pave_steps.py (needs numpy); adds them to
# baked/index.json (a full `node bake_sfx.mjs` rewrites it: run this again after).
import json, os, wave
import numpy as np

SR = 32000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'sfx', 'baked')
rng = np.random.default_rng(7)


def lp(x, hz):
    a = np.exp(-2 * np.pi * hz / SR); y = np.empty_like(x); s = 0.0
    for i, v in enumerate(x):
        s = (1 - a) * v + a * s; y[i] = s
    return y


def band(x, lo, hi):
    return lp(x, hi) - lp(x, lo)


def env(n, at, attack, decay):
    t = np.arange(n) / SR - at
    return np.where(t < 0, 0, np.minimum(1, t / attack) * np.exp(-np.maximum(t, 0) / decay))


def hit(n, at, lo, hi, decay, thump_hz, thump):
    t = np.arange(n) / SR
    click = band(rng.standard_normal(n), lo, hi) * env(n, at, .0015, decay)
    body = np.sin(2 * np.pi * thump_hz * np.maximum(t - at, 0)) * env(n, at, .003, .025) * thump
    return click + body


def step(road):
    n = int(SR * .32); x = np.zeros(n)
    heel = rng.uniform(.0, .01); toe = heel + rng.uniform(.055, .085)
    if road:   # duller heel, the toe a soft slap, then salt grit crackling under the sole
        x += hit(n, heel, 400, 2200, .018, rng.uniform(85, 110), .5)
        x += .45 * hit(n, toe, 600, 2600, .014, 120, .2)
        grains = np.zeros(n)
        for _ in range(rng.integers(40, 70)):
            k = int(SR * (heel + rng.uniform(0, .17)))
            if k < n: grains[k] += rng.uniform(-1, 1) * rng.uniform(.3, 1)
        x += .9 * band(grains, 2500, 7000) * 6 * env(n, heel, .004, .07)
    else:      # stone: a crisp heel click with a little ring, the toe after it
        x += hit(n, heel, 1200, 5000, .012, rng.uniform(95, 125), .35)
        x += .55 * hit(n, toe, 1500, 5500, .01, 140, .15)
        x += .12 * band(rng.standard_normal(n), 3000, 8000) * env(n, heel + .01, .01, .05)   # a short scuff
    x -= x.mean()
    x *= np.linspace(1, 0, n) ** .3
    return x / (np.abs(x).max() + 1e-9) * (.055 if road else .065)


def save(name, x):
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype('<i2').tobytes())


for i in range(4):
    save('step_walk_%d' % i, step(False))
    save('step_road_%d' % i, step(True))
p = os.path.join(OUT, 'index.json')
idx = json.load(open(p, encoding='utf-8')); idx.update({'step_walk': 4, 'step_road': 4})
with open(p, 'w', encoding='utf-8', newline='\n') as f:
    f.write(json.dumps(idx, indent=1) + '\n')
print('baked into', os.path.abspath(OUT))
