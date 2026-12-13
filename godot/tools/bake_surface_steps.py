# Synthesises every footstep, one set per surface, as mono 16-bit 32 kHz one-shots in baked/ (Sfx.step picks one at
# random and jitters its pitch and level). Christian (2026-12-13): his recordings sounded bad in the game, so these are
# built from scratch, modelled on what the recordings had (measured): wood a heel and toe 25 ms apart ringing at
# 170-340 Hz, carpet a dull thud, snow a 0.2 s spread of crunching grains, sidewalk a dry 10 ms tap, tile a tap with a
# short ring, the road a gritty crunch. Each starts its heel on the first sample, so the sound lands with the boot
# (player.gd plays it on the same footfall KeeperBody puts the foot down), and is over well inside the 0.28 s between
# walking steps. Levels peak near 0.4, with the other loud one-shots (chop, knock): the recordings' 0.07 was inaudible.
#   step_in (wood floors), step_boards (porch decks), step_dock, step_out (snow), step_deep (wading), step_walk
#   (sidewalk, kerbs, stone), step_road, step_carpet (rugs, doormats), step_tile (tile and lino)
# Run: python godot/tools/bake_surface_steps.py   (needs numpy). Adds the names to baked/index.json (a full
# `node bake_sfx.mjs` rewrites it: run this again after).
import glob, json, os, wave
import numpy as np

SR = 32000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'sfx', 'baked')
N = 8   # variants a surface
rng = np.random.default_rng(11)


def t_(n):
    return np.arange(n) / SR


def env(n, at, attack, decay):
    t = t_(n) - at
    return np.where(t < 0, 0.0, np.minimum(1, t / max(attack, 1e-4)) * np.exp(-np.maximum(t, 0) / decay))


def onepole(x, hz):
    a = np.exp(-2 * np.pi * hz / SR); y = np.empty_like(x); s = 0.0
    for i, v in enumerate(x):
        s = (1 - a) * v + a * s; y[i] = s
    return y


def bp(x, f, q):
    """RBJ band-pass (0 dB peak)."""
    w = 2 * np.pi * f / SR; al = np.sin(w) / (2 * q); c = np.cos(w)
    b0, b2, a0, a1, a2 = al, -al, 1 + al, -2 * c, 1 - al
    y = np.zeros_like(x); x1 = x2 = y1 = y2 = 0.0
    for i, v in enumerate(x):
        o = (b0 * v + b2 * x2 - a1 * y1 - a2 * y2) / a0
        x2, x1, y2, y1 = x1, v, y1, o; y[i] = o
    return y


def noise(n):
    return rng.standard_normal(n)


def mode(n, at, f, decay, amp):
    """A struck resonance: a decaying sine, slightly detuned per step."""
    t = t_(n) - at
    f *= rng.uniform(.95, 1.05)
    return np.where(t < 0, 0.0, np.sin(2 * np.pi * f * np.maximum(t, 0)) * np.minimum(1, t / .0015) * np.exp(-np.maximum(t, 0) / decay)) * amp


def tap(n, at, f, q, decay, amp, attack=.0008):
    return bp(noise(n), f, q) * env(n, at, attack, decay) * amp


def grains(n, t0, t1, count, lo, hi, amp, peak_at=None):
    """Crunch: `count` short bursts of band noise between t0 and t1, thickest near the start (or peak_at)."""
    y = np.zeros(n)
    for _ in range(count):
        at = t0 + (t1 - t0) * rng.beta(1.3, 3.0) if peak_at is None else rng.normal(peak_at, (t1 - t0) / 4)
        at = min(max(at, t0), t1)
        g = int(rng.uniform(.0015, .006) * SR); s = int(at * SR)
        if s + g >= n:
            continue
        b = bp(noise(g + 64), rng.uniform(lo, hi), 2.5)[64:] * np.hanning(g) * rng.uniform(.25, 1.0)
        y[s:s + g] += b
    return y * amp


def fade(x):
    k = int(.02 * SR)
    x[-k:] *= np.linspace(1, 0, k) ** 2
    return x


def norm(x, peak):
    x = x - onepole(x, 40)   # no DC or sub rumble
    x = np.tanh(1.6 * x / max(np.abs(x).max(), 1e-9))   # a gentle squeeze: fuller and louder for the same peak
    return x * (peak / np.abs(x).max())


def wood(low=1.0, ring=1.0):
    """A boot on floorboards: a heel knock (a click on a 120 Hz thump and the boards' 260-340 Hz body) and the toe 30-50 ms on."""
    n = int(.24 * SR); x = np.zeros(n)
    toe = rng.uniform(.035, .05)
    for at, g in ((0.0, 1.0), (toe, rng.uniform(.3, .4))):
        x += g * (mode(n, at, 120 * low, .03, .4) + mode(n, at, 265 * low, .04 * ring, .4) + mode(n, at, 345 * low, .032 * ring, .35)
                  + mode(n, at, 720 * low, .018, .3) + tap(n, at, 1900, 1.0, .006, 1.1) + tap(n, at, 3600, 1.5, .003, .35))
    return fade(onepole(x, 7000))


def carpet():
    """A soft muffled thud and the brush of the sole on the pile; the toe rolls down 60-80 ms later."""
    n = int(.22 * SR); x = np.zeros(n)
    toe = rng.uniform(.06, .08)
    for at, g in ((0.0, 1.0), (toe, rng.uniform(.45, .6))):
        x += g * (mode(n, at, 105, .03, .5) + onepole(onepole(noise(n), 600), 900) * env(n, at, .003, .03) * 3.5
                  + bp(noise(n), 1100, .9) * env(n, at, .002, .02) * .12 + bp(noise(n), 2400, .7) * env(n, at + .004, .01, .035) * .04)
    return fade(x)


def snow(deep=False):
    """Packed snow: a soft give under the heel and a dry squeaky crunch of grains, a second wave as the toe rolls."""
    n = int((.34 if deep else .24) * SR); x = np.zeros(n)
    span = .26 if deep else .16
    toe = rng.uniform(.07, .1) * (1.5 if deep else 1)
    lo, hi = (700, 2800) if deep else (1100, 4500)
    x += mode(n, 0, 85 if deep else 95, .04 if deep else .028, .8 if deep else .5)
    x += onepole(noise(n), 500) * env(n, 0, .006, .05 if deep else .035) * (1.6 if deep else 1.0)
    x += grains(n, .002, span * .6, 34 if deep else 28, lo, hi, 1.3)
    x += grains(n, toe, toe + span * .45, 16 if deep else 14, lo, hi, .8)
    return fade(onepole(x, 3500 if deep else 6000))


def sidewalk():
    """Concrete: a dry heel tap (a 95 Hz thump under a short click) and a softer toe 90-110 ms on, with a little grit."""
    n = int(.2 * SR); x = np.zeros(n)
    toe = rng.uniform(.09, .11)
    for at, g in ((0.0, 1.0), (toe, rng.uniform(.4, .55))):
        x += g * (mode(n, at, 95, .018, .45) + tap(n, at, 650, 1.2, .012, .7) + tap(n, at, 1600, 1.2, .007, .6) + tap(n, at, 3200, 1.5, .004, .7))
    x += grains(n, toe, toe + .05, 8, 2500, 5000, .12)   # the sole rolling over the grit
    return fade(onepole(x, 7500))


def tile():
    """Ceramic: a crisp heel click with a brief bright ring, the toe 75-95 ms on, and a quick slap off the hard room."""
    n = int(.2 * SR); x = np.zeros(n)
    toe = rng.uniform(.075, .095)
    for at, g in ((0.0, 1.0), (toe, rng.uniform(.4, .55))):
        x += g * (mode(n, at, 110, .016, .4) + tap(n, at, 3600, 2.0, .004, 1.1) + tap(n, at, 1800, 1.5, .006, .6) + mode(n, at, 2350, .022, .14)
                  + mode(n, at, 3150, .018, .1) + tap(n, at, 800, 1.5, .01, .4))
    d = int(.017 * SR)
    x[d:] += x[:-d] * .18   # the room
    return fade(onepole(x, 8500))


def road():
    """Gravelly, salted road: a heel thud in a crunch of grit, the toe 70-90 ms on with more grit."""
    n = int(.22 * SR); x = np.zeros(n)
    toe = rng.uniform(.07, .09)
    for at, g in ((0.0, 1.0), (toe, rng.uniform(.45, .6))):
        x += g * (mode(n, at, 85, .022, .45) + tap(n, at, 900, 1.0, .01, .45))
    x += grains(n, .001, .07, 22, 600, 2800, 1.4) + grains(n, toe, toe + .06, 16, 600, 2800, .7)
    return fade(onepole(x, 6500))


def save(name, make, peak):
    for i in range(N):
        x = norm(make(), peak * rng.uniform(.92, 1.0))
        with wave.open(os.path.join(OUT, '%s_%d.wav' % (name, i)), 'wb') as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
            w.writeframes((np.clip(x, -1, 1) * 32767).astype('<i2').tobytes())
    return {name: N}


KINDS = {   # name: (maker, peak)
    'step_in': (lambda: wood(), .45),
    'step_boards': (lambda: wood(.88, 1.3), .45),
    'step_dock': (lambda: wood(.75, 1.6), .45),
    'step_carpet': (carpet, .42),
    'step_out': (lambda: snow(), .4),
    'step_deep': (lambda: snow(True), .42),
    'step_walk': (sidewalk, .42),
    'step_tile': (tile, .42),
    'step_road': (road, .42),
}
for f in glob.glob(os.path.join(OUT, 'step_*.wav')):   # a kind with fewer variants than before leaves no stale ones
    if os.path.basename(f).rsplit('_', 1)[0] in KINDS:
        os.remove(f)
idx = {}
for k, (make, peak) in KINDS.items():
    idx.update(save(k, make, peak))
p = os.path.join(OUT, 'index.json')
full = json.load(open(p, encoding='utf-8')); full.update(idx)
with open(p, 'w', encoding='utf-8', newline='\n') as f:
    f.write(json.dumps(full, indent=1) + '\n')
print('baked', idx, 'into', os.path.abspath(OUT))
